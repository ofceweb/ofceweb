#' Sauvegarde la base des contenus publiée par la CI de `contentdb`
#'
#' Étape du workflow de collecte de `ofceweb/contentdb`
#' (`.github/workflows/collect.yml`) qui suit la publication de la base : elle
#' ne tourne que si la base en ligne vient d'être publiée et vérifiée. Le
#' dépôt ne contient aucune logique.
#'
#' 1. La base publiée, `path`, est envoyée par SSH dans le dossier `backups/`
#'    du compte de la base, sous le nom `contents-AAAA-MM-JJTHHMMZ.json`
#'    (heure UTC du passage, à la minute) : écrite sous un nom temporaire puis
#'    renommée, pour qu'aucun lecteur ne voie une copie à moitié écrite.
#' 2. La copie est relue à son adresse publique, à côté de `contents_url`
#'    (`…/backups/contents-….json`), et comparée octet par octet à `path`.
#' 3. Les copies que la règle de conservation ne garde pas sont supprimées :
#'    toutes les copies des 30 derniers jours sont gardées, et au-delà la
#'    première copie de chaque mois calendaire, sans limite de durée. Un
#'    fichier du dossier dont le nom ne suit pas ce format n'est jamais
#'    supprimé.
#'
#' Toute erreur arrête la sauvegarde là où elle en est (une copie ratée ne
#' supprime rien) et termine la session R avec le code de sortie 1. La base
#' en ligne n'est pas en cause : le workflow laisse le passage réussir, et
#' [collect_report_ci()] signale la sauvegarde en échec.
#'
#' Pour remettre une copie en ligne, voir le README de `contentdb`.
#'
#' @param path Fichier de la base publiée par le passage.
#' @param contents_url Adresse publique de la base (variable `CONTENTS_URL`
#'   du dépôt) ; les copies sont dans le dossier `backups/` à côté.
#' @param user Compte SSH de la base (secret `SSH_USER`).
#' @param key Clé privée SSH de ce compte (secret `SSH_KEY`).
#'
#' @returns Le nom de la copie, invisible.
#'
#' @seealso [collect_contents_ci()], [collect_report_ci()].
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de collecte de contentdb
#' ofceweb::backup_contents_ci("publish/contents.json")
#' }
#' @export
backup_contents_ci <- function(path = "publish/contents.json",
                               contents_url = Sys.getenv("CONTENTS_URL"),
                               user = Sys.getenv("SSH_USER"),
                               key = Sys.getenv("SSH_KEY")) {
  fail <- function(step, cause) {
    cli::cli_alert_danger(
      "Sauvegarde de la base en échec ({step} : {cause}). La base en ligne n'est pas en cause : elle est publiée."
    )
    collect_ci_exit(1L)
  }
  for (setting in c("contents_url", "user", "key")) {
    if (!nzchar(get(setting) %||% "")) return(fail("réglages", paste(setting, "est vide")))
  }
  if (!file.exists(path)) return(fail("base du passage", paste(path, "n'existe pas")))

  stamp <- sub("^(\\d{4}-\\d{2}-\\d{2})T(\\d{2}):(\\d{2}).*$", "\\1T\\2\\3Z", collect_now())
  name <- paste0("contents-", stamp, ".json")
  ssh <- list(user = user, key = key, host = backup_ssh_host, known_hosts = backup_known_hosts)
  run <- function(step, command, input = NULL) {
    out <- backup_ssh(ssh, command, input)
    if (!identical(out$status, 0L)) fail(step, paste(c(out$output, paste("code", out$status)), collapse = " "))
    out$output
  }

  # 1. Envoi sous un nom temporaire, puis renommage.
  tmp <- paste0(backup_dir, "/.", name, ".tmp")
  run("envoi de la copie", sprintf(
    "mkdir -p '%s' && cat > '%s' && mv '%s' '%s/%s'", backup_dir, tmp, tmp, backup_dir, name
  ), input = path)

  # 2. Relecture à l'adresse publique, sans cache.
  url <- paste0(sub("[^/]*$", "", contents_url), backup_dir, "/", name, "?run=", Sys.getenv("GITHUB_RUN_ID"))
  dest <- tempfile(fileext = ".json")
  on.exit(unlink(dest), add = TRUE)
  got <- backup_fetch(url, dest)
  if (!is.null(got$error)) return(fail("relecture de la copie", got$error))
  if (!identical(readBin(dest, "raw", file.size(dest)), readBin(path, "raw", file.size(path)))) {
    return(fail("relecture de la copie", paste(url, "ne sert pas la base publiée")))
  }

  # 3. Nettoyage des copies que la conservation ne garde pas.
  files <- run("liste des copies", paste0("ls -1 '", backup_dir, "'"))
  # Référence à la minute, comme les noms : la copie de la même minute, 30
  # jours plus tôt, est encore gardée.
  gone <- backup_rotation(files, as.POSIXct(stamp, format = "%Y-%m-%dT%H%MZ", tz = "UTC"))
  if (length(gone)) {
    run("nettoyage des anciennes copies", paste0(
      "cd '", backup_dir, "' && rm -f -- ", paste0("'", gone, "'", collapse = " ")
    ))
  }
  cli::cli_alert_success("Base sauvegardée dans {backup_dir}/{name} ; {length(gone)} ancienne{?s} copie{?s} supprimée{?s}.")
  invisible(name)
}

# Dossier des copies, dans le dossier du compte SSH de la base.
backup_dir <- "backups"

backup_name_pattern <- "^contents-\\d{4}-\\d{2}-\\d{2}T\\d{4}Z\\.json$"

# Copies à supprimer parmi `files` (noms du dossier) : ni des 30 jours
# précédant `now`, ni la première de leur mois calendaire. Un nom hors du
# format des copies n'est jamais rendu.
backup_rotation <- function(files, now) {
  files <- sort(unique(files[grepl(backup_name_pattern, files, perl = TRUE)]), method = "radix")
  if (!length(files)) return(character())
  at <- as.POSIXct(substr(files, 10, 25), format = "%Y-%m-%dT%H%MZ", tz = "UTC")
  month <- substr(files, 10, 16)
  first <- !duplicated(month)
  recent <- !is.na(at) & at >= now - 30 * 86400
  files[!(recent | first)]
}

# Serveur SSH et clés d'hôte de l'hébergement : copiés de l'action
# ofceweb/ssh-deploy (action.yml, entrées host et known-hosts), qui publie la
# base. Un changement de serveur ou de clé se reporte aux deux endroits.
backup_ssh_host <- "ssh.cluster106.hosting.ovh.net"
backup_known_hosts <- c(
  "ssh.cluster106.hosting.ovh.net ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB0kKi4ARVuwzzRidBcEqYF/GmVLHF4bAPZm/NS3N99f",
  paste0(
    "ssh.cluster106.hosting.ovh.net ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQCbreeRKFjuO4ZQ9cy4qWuU+BNPay/i8Tx/TZsvIypDle",
    "DvhEhd7REM2/1QiuEyW0Dy0/Pfg2jJwZgXkj1W/4xQb2i+4S1iswjW78bXLbBC3xhnfQrECzXm/3oCvSQRxTuORq5k36i+Lg+QHTSBCFhUxVoqSq",
    "Gq4Pl5i071M2X/ehBYmyE2haUy6pdqkM7Ks85iPS79ViQLHdYhKlSNlf32iglxEDFuytTBMZJvzU+EPWm1/4Fs+cPiyvkwGj8PV9w9m8xsg7UHF1t",
    "wmc1HOMN1qRCEtolxBc31e8BPAoXiCDgqZt56wqFZmvqLLG9aPDpDtpBUEB4IY6X96laLbdsgGRh58ntvkHU5J+hgkYobovdfmQ15LLmbORgNlIYq",
    "UAp9cacnH0gNUrHRwnuNmTxQLrFMjZ47/yroinTVqndHEensO5B0VJlQBp3Qi0YElUec60J8igZ3s/+offlYk7wbHvHwSDsNLll875+tYRYjPvPkt",
    "AfmT4pgknQfXhGFtdZ++ExGd5RlgXCli7VQGJf53EF7nAdJm8cVOpiiZbaLKBbrkDv7GREu5MdnZkOWYQkKPX3nvGg+IitJNX2KB2vWSko4uzEvqq",
    "zo0P9VvypceBFgoxKnvXbCCvdw5sj5dfv0qPGfC2085zBIIJk+z2jEhr53/4DQ8rfPzMMTt/4mDw=="
  )
)

# Lance `command` sur le compte SSH `ssh` (user, key, host, known_hosts), avec
# le fichier `input` en entrée. Rend list(status, output). Remplacée dans les
# tests.
backup_ssh <- function(ssh, command, input = NULL) {
  key <- tempfile()
  hosts <- tempfile()
  on.exit(unlink(c(key, hosts)), add = TRUE)
  # Fins de ligne LF, sans \r : ssh refuse une clé aux fins de ligne CRLF.
  write_lf <- function(lines, path) {
    con <- file(path, open = "wb")
    on.exit(close(con))
    writeLines(gsub("\r", "", lines, fixed = TRUE), con, sep = "\n")
  }
  write_lf(ssh$key, key)
  Sys.chmod(key, "600")
  write_lf(ssh$known_hosts, hosts)
  out <- suppressWarnings(system2("ssh", c(
    "-i", shQuote(key), "-o", shQuote(paste0("UserKnownHostsFile=", hosts)),
    "-o", "StrictHostKeyChecking=yes", "-o", "BatchMode=yes",
    paste0(ssh$user, "@", ssh$host), shQuote(command)
  ), stdin = input %||% "", stdout = TRUE, stderr = TRUE))
  list(status = attr(out, "status") %||% 0L, output = as.character(out))
}

# Télécharge `url` dans `dest`. Rend list(path = dest) ou list(error = <message>).
# Remplacée dans les tests.
backup_fetch <- function(url, dest) {
  resp <- tryCatch(
    httr2::request(url) |>
      httr2::req_timeout(60) |>
      httr2::req_error(is_error = function(resp) FALSE) |>
      httr2::req_perform(),
    error = function(e) e
  )
  if (inherits(resp, "error")) return(list(error = trimws(gsub("\\s+", " ", conditionMessage(resp)))))
  status <- httr2::resp_status(resp)
  if (status != 200L) return(list(error = paste("HTTP", status, httr2::resp_status_desc(resp))))
  writeBin(httr2::resp_body_raw(resp), dest)
  list(path = dest)
}

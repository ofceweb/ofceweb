# Hébergement de la base des contenus : le compte SSH de la base, dont le
# dossier est celui de `CONTENTS_URL`, et ses adresses publiques. Partagé par
# les étapes du workflow de collecte de contentdb qui écrivent à côté de la
# base (collect_contents_ci(), backup_contents_ci(), sitemap_contents_ci()).

# Serveur SSH et clés d'hôte de l'hébergement : copiés de l'action
# ofceweb/ssh-deploy (action.yml, entrées host et known-hosts), qui publie la
# base. Un changement de serveur ou de clé se reporte aux deux endroits.
hosting_ssh_host <- "ssh.cluster106.hosting.ovh.net"
hosting_known_hosts <- c(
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

# Premier réglage vide parmi les arguments nommés, ou NULL.
hosting_missing_setting <- function(...) {
  settings <- list(...)
  empty <- names(settings)[!vapply(settings, function(v) nzchar(v %||% ""), TRUE)]
  if (length(empty)) empty[1]
}

# Rend run(step, command, input = NULL), qui lance `command` sur le compte
# SSH de la base et rend sa sortie ; en cas d'échec, appelle fail(step, cause).
hosting_runner <- function(user, key, fail) {
  ssh <- list(user = user, key = key, host = hosting_ssh_host, known_hosts = hosting_known_hosts)
  function(step, command, input = NULL) {
    out <- hosting_ssh(ssh, command, input)
    if (!identical(out$status, 0L)) fail(step, paste(c(out$output, paste("code", out$status)), collapse = " "))
    out$output
  }
}

# Écrit le fichier `file` sous `dir/name` (`dir` vide : dossier du compte),
# sous un nom temporaire caché puis renommé : aucun lecteur ne voit un
# fichier à moitié écrit.
hosting_put <- function(run, step, dir, name, file) {
  command <- if (nzchar(dir)) {
    sprintf("mkdir -p '%1$s' && cat > '%1$s/.%2$s.tmp' && mv '%1$s/.%2$s.tmp' '%1$s/%2$s'", dir, name)
  } else {
    sprintf("cat > '.%1$s.tmp' && mv '.%1$s.tmp' '%1$s'", name)
  }
  run(step, command, input = file)
}

# Relit `url` et la compare octet par octet à `file`. Rend NULL si elles sont
# identiques, sinon la cause : erreur du téléchargement, ou `mismatch`.
hosting_verify <- function(url, file, mismatch) {
  dest <- tempfile()
  on.exit(unlink(dest), add = TRUE)
  got <- hosting_fetch(url, dest)
  if (isTRUE(got$absent)) return("HTTP 404 Not Found")
  if (!is.null(got$error)) return(got$error)
  if (!identical(readBin(dest, "raw", file.size(dest)), readBin(file, "raw", file.size(file)))) return(mismatch)
  NULL
}

# Liste le dossier `dir` et supprime les noms que rend `select(noms)`.
# `steps` : noms des deux étapes (liste, suppression) pour fail(). Rend les
# noms supprimés.
hosting_prune <- function(run, dir, select, steps) {
  gone <- select(run(steps[[1]], paste0("ls -1 '", dir, "'")))
  if (length(gone)) {
    run(steps[[2]], paste0("cd '", dir, "' && rm -f -- ", paste0("'", gone, "'", collapse = " ")))
  }
  gone
}

# Lance `command` sur le compte SSH `ssh` (user, key, host, known_hosts), avec
# le fichier `input` en entrée. Rend list(status, output). Remplacée dans les
# tests.
hosting_ssh <- function(ssh, command, input = NULL) {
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

# Télécharge `url` dans `dest` (délai de 60 secondes). Rend list(path = dest),
# list(absent = TRUE) sur une réponse 404, ou list(error = <message>).
# Remplacée dans les tests.
hosting_fetch <- function(url, dest) {
  resp <- tryCatch(
    httr2::request(url) |>
      httr2::req_timeout(60) |>
      httr2::req_error(is_error = function(resp) FALSE) |>
      httr2::req_perform(),
    error = function(e) e
  )
  if (inherits(resp, "error")) {
    return(list(error = trimws(gsub("\\s+", " ", conditionMessage(resp)))))
  }
  status <- httr2::resp_status(resp)
  if (status == 404L) return(list(absent = TRUE))
  if (status != 200L) return(list(error = paste("HTTP", status, httr2::resp_status_desc(resp))))
  writeBin(httr2::resp_body_raw(resp), dest)
  list(path = dest)
}

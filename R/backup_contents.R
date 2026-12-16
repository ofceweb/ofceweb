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
  empty <- hosting_missing_setting(contents_url = contents_url, user = user, key = key)
  if (!is.null(empty)) return(fail("réglages", paste(empty, "est vide")))
  if (!file.exists(path)) return(fail("base du passage", paste(path, "n'existe pas")))

  stamp <- sub("^(\\d{4}-\\d{2}-\\d{2})T(\\d{2}):(\\d{2}).*$", "\\1T\\2\\3Z", collect_now())
  name <- paste0("contents-", stamp, ".json")
  run <- hosting_runner(user, key, fail)

  # 1. Envoi sous un nom temporaire, puis renommage.
  hosting_put(run, "envoi de la copie", backup_dir, name, path)

  # 2. Relecture à l'adresse publique, sans cache.
  url <- paste0(sub("[^/]*$", "", contents_url), backup_dir, "/", name, "?run=", Sys.getenv("GITHUB_RUN_ID"))
  cause <- hosting_verify(url, path, paste(url, "ne sert pas la base publiée"))
  if (!is.null(cause)) return(fail("relecture de la copie", cause))

  # 3. Nettoyage des copies que la conservation ne garde pas. Référence à la
  # minute, comme les noms : la copie de la même minute, 30 jours plus tôt,
  # est encore gardée.
  now <- as.POSIXct(stamp, format = "%Y-%m-%dT%H%MZ", tz = "UTC")
  gone <- hosting_prune(
    run, backup_dir, function(files) backup_rotation(files, now),
    c("liste des copies", "nettoyage des anciennes copies")
  )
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

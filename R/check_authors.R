#' Contrôle le référentiel des auteurs de la base des contenus
#'
#' Vérifie le référentiel des auteurs, le fichier `authors.yml` du dépôt
#' `ofceweb/contentdb`, et rend **toutes** les erreurs trouvées, en français,
#' chacune rattachée à sa fiche et à son champ. La fonction ne lève pas
#' d'erreur R sur un référentiel fautif : elle rend un verdict.
#'
#' Le référentiel est une liste de fiches, une par auteur (personne, signature
#' collective ou pseudonyme) :
#'
#' ```yaml
#' - id: herve-peleraux
#'   name: Hervé Péléraux
#'   aliases: [Hervé Péléreaux]
#' - id: xavier-timbeau
#'   name: Xavier Timbeau
#'   orcid: "0000-0002-6198-5953"
#' ```
#'
#' La fonction vérifie :
#'
#' 1. le fichier avec le schéma JSON Schema `authors-1.0.json` (draft-07),
#'    livré dans `system.file("schema", package = "ofceweb")` et publié à
#'    <https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/authors-1.0.json> :
#'    `id` au format `prenom-nom` et `name` obligatoires, `aliases` et `orcid`
#'    facultatifs, aucun champ inconnu ;
#' 2. l'unicité : un `id` n'est porté que par une fiche ;
#' 3. les noms : un `name` ou un alias, une fois normalisé (casse, accents et
#'    ponctuation ignorés, voir [collect_contents()]), ne désigne qu'une
#'    fiche, et contient au moins une lettre ou un chiffre ;
#' 4. les suppressions : chaque `id` de `previous` est encore présent. Un `id`
#'    ne se supprime ni ne se renomme : après un changement de nom, on change
#'    `name` et on ajoute l'ancien nom aux `aliases`.
#'
#' Un fichier absent, vide ou qui n'est pas du YAML lisible est refusé.
#'
#' @param path Chemin du référentiel, en général `authors.yml` à la racine
#'   d'un clone de `contentdb`.
#' @param previous Chemin de la version précédente du référentiel, pour
#'   repérer un `id` supprimé ou renommé, ou `NULL`. Un fichier absent, vide
#'   ou illisible ne compare rien.
#'
#' @returns Une liste de classe `ofceweb_authors_check` :
#'   * `valid` : `TRUE` si le référentiel est conforme ;
#'   * `n_authors` : le nombre de fiches lues ;
#'   * `errors` : un tibble à une ligne par erreur, de colonnes `entry` (la
#'     position de la fiche, `NA` pour une erreur qui porte sur tout le
#'     fichier), `id` (l'`id` de la fiche quand il est connu), `field` (le
#'     champ concerné, ou `NA`) et `message` ;
#'   * `authors` : les fiches lues, en liste R.
#'
#' @seealso [check_authors_ci()] pour la CI de `contentdb`,
#'   [collect_contents()], qui rapproche les noms des manifestes de ce
#'   référentiel.
#'
#' @examples
#' \dontrun{
#' # Depuis la racine d'un clone de ofceweb/contentdb
#' check_authors("authors.yml")
#'
#' # Comparer à la version de main
#' system("git show origin/main:authors.yml > authors-main.yml")
#' check_authors("authors.yml", previous = "authors-main.yml")
#' }
#' @export
check_authors <- function(path = "authors.yml", previous = NULL) {
  result <- function(errors, authors = list()) {
    structure(
      list(valid = nrow(errors) == 0L, n_authors = length(authors), errors = errors, authors = authors),
      class = "ofceweb_authors_check"
    )
  }
  file_error <- function(message) result(authors_error_rows(NA_integer_, NA_character_, NA_character_, message))

  if (!file.exists(path)) {
    return(file_error(sprintf("référentiel introuvable : %s.", path)))
  }
  authors <- authors_read(path)
  if (inherits(authors, "error")) {
    msg <- trimws(gsub("\\s+", " ", conditionMessage(authors)))
    return(file_error(paste0("YAML illisible : ", msg)))
  }
  if (is.null(authors)) {
    return(file_error("référentiel vide : le fichier doit contenir une liste de fiches, ou [] pour aucune."))
  }

  # 1. Schéma
  json <- as.character(jsonlite::toJSON(authors, auto_unbox = TRUE, null = "null", digits = NA))
  res <- authors_validator()(json, verbose = TRUE, greedy = TRUE)
  rows <- list(if (isTRUE(as.logical(res))) authors_error_rows() else authors_translate_errors(attr(res, "errors"), authors))
  if (!is.list(authors) || !is.null(names(authors))) {
    return(result(do.call(rbind, rows)))
  }

  is_str <- function(v) is.character(v) && length(v) == 1L && !is.na(v)
  fiche_id <- function(f) if (is.list(f) && is_str(f[["id"]])) f[["id"]] else NA_character_
  ids <- vapply(authors, fiche_id, "")

  # 2. Unicité de l'id
  for (id in unique(ids[!is.na(ids) & duplicated(ids)])) {
    at <- which(ids == id)
    rows <- c(rows, list(authors_error_rows(at[2], id, "id", sprintf(
      "%s est porté par plusieurs fiches (fiches %s) : un id n'appartient qu'à un auteur.",
      id, paste(at, collapse = ", ")
    ))))
  }

  # 3. Noms : chaque nom normalisé ne désigne qu'une fiche
  names_tbl <- authors_names(authors)
  empty <- names_tbl[!nzchar(names_tbl$key), , drop = FALSE]
  for (i in seq_len(nrow(empty))) {
    rows <- c(rows, list(authors_error_rows(empty$entry[i], ids[empty$entry[i]], empty$field[i], sprintf(
      "le nom « %s » ne contient aucune lettre ni aucun chiffre.", empty$name[i]
    ))))
  }
  named <- names_tbl[nzchar(names_tbl$key), , drop = FALSE]
  for (k in unique(named$key)) {
    hits <- named[named$key == k, , drop = FALSE]
    if (length(unique(hits$entry)) < 2L) next
    who <- sprintf("« %s » (%s de la fiche %s)", hits$name, hits$field, ifelse(is.na(ids[hits$entry]), hits$entry, ids[hits$entry]))
    last <- nrow(hits)
    rows <- c(rows, list(authors_error_rows(hits$entry[last], ids[hits$entry[last]], hits$field[last], sprintf(
      "%s se confondent une fois normalisés (« %s ») : un nom ou un alias ne désigne qu'une fiche.",
      paste(unique(who), collapse = " et "), k
    ))))
  }

  # 4. Aucun id supprimé ni renommé
  before <- authors_previous_ids(previous)
  for (id in setdiff(before, ids)) {
    rows <- c(rows, list(authors_error_rows(NA_integer_, id, "id", sprintf(
      paste0(
        "l'id %s a disparu du référentiel : un id ne se supprime ni ne se renomme. ",
        "Après un changement de nom, changez name et ajoutez l'ancien nom aux aliases."
      ),
      id
    ))))
  }

  result(do.call(rbind, rows), authors)
}

#' Point d'entrée de la CI du référentiel des auteurs de `contentdb`
#'
#' Lance [check_authors()], affiche le résultat, et termine la session R avec
#' le code de sortie 1 si le référentiel n'est pas conforme. C'est la seule
#' fonction qu'appelle le workflow de contrôle du référentiel de
#' `ofceweb/contentdb` (`.github/workflows/check-authors.yml`) : le dépôt ne
#' contient aucune logique.
#'
#' @param path Chemin du référentiel.
#' @param previous_file Chemin de la version précédente du référentiel (celle
#'   d'avant le push, ou celle de la branche cible d'une pull request). Un
#'   fichier absent ou vide, ou `NULL`, signifie qu'il n'y a rien à comparer.
#'
#' @returns Le résultat de [check_authors()], invisible, quand le référentiel
#'   est conforme.
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de contentdb, après
#' # git show <avant>:authors.yml > authors-before.yml
#' ofceweb::check_authors_ci("authors.yml", "authors-before.yml")
#' }
#' @export
check_authors_ci <- function(path = "authors.yml", previous_file = NULL) {
  res <- check_authors(path, previous = previous_file)
  print(res)
  if (!res$valid) authors_ci_exit(1L)
  invisible(res)
}

authors_ci_exit <- function(status) quit(save = "no", status = status)

#' @export
print.ofceweb_authors_check <- function(x, ...) {
  if (isTRUE(x$valid)) {
    n <- x$n_authors
    cli::cli_alert_success("Référentiel valide : {n} auteur{?s}.")
    return(invisible(x))
  }
  n <- nrow(x$errors)
  cli::cli_alert_danger("Référentiel invalide : {n} erreur{?s}.")
  for (line in authors_error_text(x$errors)) {
    # Valeur passée comme variable du gabarit : cli ne réinterprète pas ses
    # accolades, qui viennent du référentiel.
    cli::cli_bullets(c(x = "{line}"))
  }
  invisible(x)
}

# --- Rapprochement -----------------------------------------------------------

# Clé de rapprochement d'un nom (D5) : accents translittérés, minuscules,
# ponctuation remplacée par des espaces, espaces réduits.
author_key <- function(x) {
  x <- stringi::stri_trans_general(as.character(x), "Latin-ASCII")
  x <- tolower(x)
  x <- gsub("[[:punct:]]", " ", x)
  stringr::str_squish(x)
}

# Index clé normalisée -> id, depuis les `name` et `aliases` d'un référentiel
# valide.
authors_index <- function(authors) {
  tbl <- authors_names(authors)
  ids <- vapply(authors, function(f) f[["id"]], "")
  stats::setNames(ids[tbl$entry], tbl$key)[!duplicated(tbl$key)]
}

# --- Lecture -----------------------------------------------------------------

# Lit le YAML en gardant toute séquence en liste : `aliases: [x]` doit
# s'écrire en tableau JSON, même avec un seul élément. Rend la liste, NULL
# pour un fichier vide, ou la condition d'erreur.
authors_read <- function(path) {
  tryCatch(
    yaml::read_yaml(path, handlers = list(seq = function(x) as.list(x))),
    error = function(e) e
  )
}

authors_url <- "https://raw.githubusercontent.com/ofceweb/contentdb/main/authors.yml"

# Référentiel des auteurs lu en ligne, une fois par session, comme classement_fetch() :
# la liste des fiches, ou NULL s'il est injoignable ou invalide, avec un avertissement.
# Point de remplacement pour les tests.
authors_fetch <- function() {
  if (isTRUE(.manifest_cache$authors_fetched)) return(.manifest_cache$authors)
  authors <- tryCatch({
    tmp <- tempfile(fileext = ".yml")
    on.exit(unlink(tmp), add = TRUE)
    resp <- httr2::req_perform(httr2::req_timeout(httr2::request(authors_url), 10))
    writeBin(httr2::resp_body_raw(resp), tmp)
    chk <- check_authors(tmp)
    if (chk$valid) chk$authors else NULL
  }, error = function(e) NULL)
  if (is.null(authors))
    cli::cli_alert_warning("R\u00e9f\u00e9rentiel des auteurs injoignable ou invalide ({.url {authors_url}}) : noms repris tels quels.")
  .manifest_cache$authors <- authors
  .manifest_cache$authors_fetched <- TRUE
  authors
}

# Les id de la version précédente ; character() si elle est absente, vide ou
# illisible (avertissement dans ce dernier cas).
authors_previous_ids <- function(previous) {
  if (is.null(previous) || !file.exists(previous) || file.size(previous) == 0) return(character())
  x <- authors_read(previous)
  if (is.null(x)) return(character())
  if (inherits(x, "error") || !is.list(x) || !is.null(names(x))) {
    cli::cli_alert_warning("Version précédente du référentiel illisible ({previous}) : suppressions non vérifiées.")
    return(character())
  }
  ids <- vapply(x, function(f) if (is.list(f) && is.character(f[["id"]]) && length(f[["id"]]) == 1L) f[["id"]] else NA_character_, "")
  unique(ids[!is.na(ids)])
}

# Tous les noms d'un référentiel : un tibble `entry`, `field` (name ou
# aliases), `name`, `key`. Ignore ce qui n'est pas une chaîne (le schéma le
# signale).
authors_names <- function(authors) {
  rows <- lapply(seq_along(authors), function(i) {
    f <- authors[[i]]
    if (!is.list(f)) return(NULL)
    nm <- f[["name"]]
    al <- f[["aliases"]]
    out <- character()
    fld <- character()
    if (is.character(nm) && length(nm) == 1L && !is.na(nm) && nzchar(nm)) {
      out <- nm
      fld <- "name"
    }
    if (is.list(al)) {
      al <- unlist(Filter(function(a) is.character(a) && length(a) == 1L && nzchar(a), al))
      out <- c(out, al)
      fld <- c(fld, rep("aliases", length(al)))
    }
    if (!length(out)) return(NULL)
    tibble::tibble(entry = i, field = fld, name = out, key = author_key(out))
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) {
    return(tibble::tibble(entry = integer(), field = character(), name = character(), key = character()))
  }
  tbl <- do.call(rbind, rows)
  # Un alias identique, une fois normalisé, à un autre nom de la même fiche
  # est sans effet : on ne le compte qu'une fois.
  tbl[!duplicated(tbl[c("entry", "key")]), , drop = FALSE]
}

# --- Validation --------------------------------------------------------------

# Validateur ajv du schéma du référentiel, créé une fois par session.
authors_validator <- function() {
  rlang::check_installed("jsonvalidate", reason = "pour contrôler le référentiel des auteurs.")
  if (is.null(.manifest_cache$authors_validator)) {
    .manifest_cache$authors_validator <- jsonvalidate::json_validator(
      manifest_schema_path("authors-1.0.json"), engine = "ajv"
    )
  }
  .manifest_cache$authors_validator
}

# Traduit les erreurs d'ajv : chaque chemin `/k/champ` est rapporté à la
# fiche k + 1, et traduit comme pour le manifeste par
# manifest_translate_one().
authors_translate_errors <- function(err, authors) {
  if (is.null(err) || nrow(err) == 0L) return(authors_error_rows())
  rows <- lapply(seq_len(nrow(err)), function(i) {
    path <- err$instancePath[i]
    keyword <- err$keyword[i]
    if (!nzchar(path)) {
      return(authors_error_rows(NA_integer_, NA_character_, NA_character_, paste0(
        "le référentiel doit être une liste de fiches, chacune commençant par « - id: » (reçu : ",
        manifest_show_value(authors), ")."
      )))
    }
    segs <- strsplit(sub("^/", "", path), "/", fixed = TRUE)[[1]]
    entry <- as.integer(segs[1]) + 1L
    fiche <- authors[[entry]]
    id <- if (is.list(fiche) && is.character(fiche[["id"]]) && length(fiche[["id"]]) == 1L) fiche[["id"]] else NA_character_
    sub_path <- paste0("/", paste(segs[-1], collapse = "/"))
    if (!nzchar(sub("^/", "", sub_path)) && keyword == "type") {
      return(authors_error_rows(entry, id, NA_character_, paste0(
        "une fiche doit être un objet aux champs id, name, aliases et orcid (reçu : ",
        manifest_show_value(fiche), ")."
      )))
    }
    params <- lapply(err$params, function(col) col[[i]])
    data <- manifest_value_at(fiche, sub_path)
    tr <- manifest_translate_one(keyword, sub_path, params, data, err$message[i])
    if (keyword == "pattern" && identical(tr$field, "id")) {
      tr$message <- paste0(
        "doit être au format prenom-nom : minuscules sans accents, lettres et chiffres, ",
        "segments séparés par des tirets (ex. xavier-timbeau) (reçu : ", manifest_show_value(data), ")."
      )
    }
    authors_error_rows(entry, id, tr$field, tr$message)
  })
  do.call(rbind, c(list(authors_error_rows()), rows))
}

authors_error_rows <- function(entry = integer(0), id = character(0), field = character(0), message = character(0)) {
  n <- length(message)
  tibble::tibble(
    entry = rep_len(as.integer(entry), n),
    id = rep_len(as.character(id), n),
    field = rep_len(as.character(field), n),
    message = as.character(message)
  )
}

# Une ligne lisible par erreur : « fiche 3 (paul-malliet), orcid : … ».
authors_error_text <- function(errors) {
  where <- ifelse(
    is.na(errors$entry),
    ifelse(is.na(errors$id), "", paste0("fiche ", errors$id)),
    paste0("fiche ", errors$entry, ifelse(is.na(errors$id), "", paste0(" (", errors$id, ")")))
  )
  where <- paste0(where, ifelse(is.na(errors$field), "", paste0(ifelse(nzchar(where), ", ", ""), errors$field)))
  paste0(ifelse(nzchar(where), paste0(where, " : "), ""), errors$message)
}

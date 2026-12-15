#' Contrôle les listes du classement de la base des contenus
#'
#' Vérifie les listes fermées du classement, le fichier `classement.yml` du
#' dépôt `ofceweb/contentdb`, et rend **toutes** les erreurs trouvées, en
#' français, chacune rattachée à son entrée et à son champ. La fonction ne
#' lève pas d'erreur R sur une liste fautive : elle rend un verdict.
#'
#' Le fichier porte deux listes : les thèmes, valeurs du champ `categories`
#' des manifestes, et les zones, valeurs du champ `region`.
#'
#' ```yaml
#' themes:
#'   - fr: Politique budgétaire
#'     en: Fiscal policy
#'   - fr: Agriculture
#'     en: Agriculture
#' regions:
#'   - code: fr
#'     fr: France
#'     en: France
#' ```
#'
#' Un auteur écrit l'un des deux libellés d'un thème, et le code d'une zone.
#' La comparaison ignore la casse et les accents, et rien d'autre : une
#' valeur reconnue est écrite dans la forme de la liste dans le manifeste et
#' dans la base.
#'
#' La fonction vérifie :
#'
#' 1. le fichier avec le schéma JSON Schema `classement-1.0.json`
#'    (draft-07), livré dans `system.file("schema", package = "ofceweb")` et
#'    publié à
#'    <https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/classement-1.0.json> :
#'    `themes` et `regions` obligatoires, un thème a un libellé `fr` et un
#'    libellé `en`, une zone un `code` en minuscules et deux libellés, aucun
#'    champ inconnu ;
#' 2. les thèmes : un libellé, casse et accents ignorés, ne désigne qu'un
#'    thème, qu'il soit français ou anglais. Les deux libellés d'un même
#'    thème peuvent être égaux (« Agriculture ») ;
#' 3. les zones : un code, et un libellé, casse et accents ignorés, ne
#'    désignent qu'une zone.
#'
#' Une entrée peut être retirée d'une liste : les contenus qui l'emploient
#' deviennent hors liste. Un fichier absent, vide ou qui n'est pas du YAML
#' lisible est refusé.
#'
#' Le package `jsonvalidate` est nécessaire. Il n'est pas installé avec
#' ofceweb : la fonction propose de l'installer au premier appel.
#'
#' @param path Chemin des listes, en général `classement.yml` à la racine
#'   d'un clone de `contentdb`.
#'
#' @returns Une liste de classe `ofceweb_classement_check` :
#'   * `valid` : `TRUE` si les listes sont conformes ;
#'   * `errors` : un tibble à une ligne par erreur, de colonnes `list`
#'     (`themes`, `regions`, ou `NA` pour une erreur qui porte sur tout le
#'     fichier), `entry` (la position de l'entrée dans sa liste, ou `NA`),
#'     `field` (le champ concerné, ou `NA`) et `message` ;
#'   * `classement` : les listes lues, en liste R.
#'
#' @seealso [check_classement_ci()] pour la CI de `contentdb`,
#'   [collect_contents()], qui remet les valeurs reconnues dans la forme de la
#'   liste.
#'
#' @examples
#' \dontrun{
#' # Depuis la racine d'un clone de ofceweb/contentdb
#' check_classement("classement.yml")
#' }
#' @export
check_classement <- function(path = "classement.yml") {
  result <- function(errors, classement = list()) {
    structure(
      list(valid = nrow(errors) == 0L, errors = errors, classement = classement),
      class = "ofceweb_classement_check"
    )
  }
  file_error <- function(message) result(classement_error_rows(NA_character_, NA_integer_, NA_character_, message))

  if (!file.exists(path)) {
    return(file_error(sprintf("listes du classement introuvables : %s.", path)))
  }
  cl <- authors_read(path)
  if (inherits(cl, "error")) {
    msg <- trimws(gsub("\\s+", " ", conditionMessage(cl)))
    return(file_error(paste0("YAML illisible : ", msg)))
  }
  if (is.null(cl)) {
    return(file_error("fichier vide : il doit contenir les listes themes et regions, [] pour une liste vide."))
  }

  # 1. Schéma
  json <- as.character(jsonlite::toJSON(cl, auto_unbox = TRUE, null = "null", digits = NA))
  res <- classement_validator()(json, verbose = TRUE, greedy = TRUE)
  rows <- list(if (isTRUE(as.logical(res))) classement_error_rows() else classement_translate_errors(attr(res, "errors"), cl))
  if (!is.list(cl) || is.null(names(cl))) {
    return(result(do.call(rbind, rows)))
  }

  # 2. Thèmes : un libellé ne désigne qu'un thème.
  rows <- c(rows, classement_duplicates(cl[["themes"]], "themes", c("fr", "en"), "thème", "un libellé ne désigne qu'un thème"))

  # 3. Zones : un code, un libellé ne désignent qu'une zone.
  rows <- c(rows, classement_duplicates(cl[["regions"]], "regions", "code", "zone", "un code ne désigne qu'une zone"))
  rows <- c(rows, classement_duplicates(cl[["regions"]], "regions", c("fr", "en"), "zone", "un libellé ne désigne qu'une zone"))

  result(do.call(rbind, rows), cl)
}

#' Point d'entrée de la CI des listes du classement de `contentdb`
#'
#' Lance [check_classement()], affiche le résultat, et termine la session R
#' avec le code de sortie 1 si les listes ne sont pas conformes. C'est la
#' seule fonction qu'appelle le workflow de contrôle des listes de
#' `ofceweb/contentdb` (`.github/workflows/check-classement.yml`) : le dépôt
#' ne contient aucune logique.
#'
#' @param path Chemin des listes.
#'
#' @returns Le résultat de [check_classement()], invisible, quand les listes
#'   sont conformes.
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de contentdb
#' ofceweb::check_classement_ci("classement.yml")
#' }
#' @export
check_classement_ci <- function(path = "classement.yml") {
  res <- check_classement(path)
  print(res)
  if (!res$valid) classement_ci_exit(1L)
  invisible(res)
}

classement_ci_exit <- function(status) quit(save = "no", status = status)

#' @export
print.ofceweb_classement_check <- function(x, ...) {
  if (isTRUE(x$valid)) {
    n_themes <- length(x$classement[["themes"]])
    n_regions <- length(x$classement[["regions"]])
    cli::cli_alert_success("Listes du classement valides : {n_themes} thème{?s}, {n_regions} zone{?s}.")
    return(invisible(x))
  }
  n <- nrow(x$errors)
  cli::cli_alert_danger("Listes du classement invalides : {n} erreur{?s}.")
  for (line in classement_error_text(x$errors)) {
    # Valeur passée comme variable du gabarit : cli ne réinterprète pas ses
    # accolades, qui viennent du fichier.
    cli::cli_bullets(c(x = "{line}"))
  }
  invisible(x)
}

# --- Rapprochement -------------------------------------------------------------

# Clé de comparaison d'une valeur avec la liste (D11) : accents translittérés,
# minuscules, espaces de bord retirés. Rien d'autre : la ponctuation et les
# espaces intérieurs comptent, contrairement à author_key().
classement_key <- function(x) {
  stringi::stri_trans_general(trimws(as.character(x)), "Latin-ASCII; Lower")
}

# Index clé -> forme de la liste, pour les thèmes et pour les zones, depuis
# des listes valides. Un libellé de thème pointe vers lui-même : la base garde
# la langue écrite (D3). Quand les deux libellés d'un thème ont la même clé,
# le français l'emporte. Une zone se reconnaît à son code seul.
classement_index <- function(cl) {
  is_str <- function(v) is.character(v) && length(v) == 1L && !is.na(v) && nzchar(trimws(v))
  labels <- unlist(lapply(cl[["themes"]], function(t) {
    if (!is.list(t)) return(NULL)
    Filter(is_str, list(t[["fr"]], t[["en"]]))
  }))
  codes <- unlist(lapply(cl[["regions"]], function(r) if (is.list(r) && is_str(r[["code"]])) r[["code"]]))
  make <- function(v) {
    v <- as.character(v %||% character())
    k <- classement_key(v)
    stats::setNames(v, k)[!duplicated(k)]
  }
  list(themes = make(labels), regions = make(codes))
}

# Remet chaque valeur reconnue dans la forme de la liste. `values` : liste ou
# vecteur de chaînes (categories), chaîne ou NULL (region) ; `index` : un des
# deux vecteurs de classement_index(). Rend list(values, unlisted) : `values`
# en vecteur de caractères, valeurs hors liste gardées telles qu'écrites,
# doublons retirés après remplacement, ordre de saisie gardé ; `unlisted` :
# les valeurs hors liste.
classement_apply <- function(values, index) {
  values <- as.character(unlist(values, use.names = FALSE))
  if (!length(values)) return(list(values = character(), unlisted = character()))
  hit <- unname(index[classement_key(values)])
  out <- ifelse(is.na(hit), values, hit)
  list(values = unique(out), unlisted = unique(values[is.na(hit)]))
}

# --- Lecture au rendu ----------------------------------------------------------

classement_url <- "https://raw.githubusercontent.com/ofceweb/contentdb/main/classement.yml"
classement_page <- "https://github.com/ofceweb/contentdb/blob/main/classement.yml"

# Listes du classement lues en ligne, une fois par session : les listes, ou
# NULL si elles sont injoignables ou invalides. Sans jsonvalidate, les listes
# sont prises sans contrôle du schéma (le workflow de contentdb les a
# contrôlées). Point de remplacement pour les tests.
classement_fetch <- function() {
  if (isTRUE(.manifest_cache$classement_fetched)) return(.manifest_cache$classement)
  cl <- tryCatch({
    tmp <- tempfile(fileext = ".yml")
    on.exit(unlink(tmp), add = TRUE)
    resp <- httr2::req_perform(httr2::req_timeout(httr2::request(classement_url), 10))
    writeBin(httr2::resp_body_raw(resp), tmp)
    if (rlang::is_installed("jsonvalidate")) {
      chk <- check_classement(tmp)
      if (chk$valid) chk$classement else NULL
    } else {
      x <- authors_read(tmp)
      if (is.list(x) && !inherits(x, "error") && !is.null(names(x))) x else NULL
    }
  }, error = function(e) NULL)
  .manifest_cache$classement <- cl
  .manifest_cache$classement_fetched <- TRUE
  cl
}

# Thèmes et zone d'un manifeste écrit au rendu, dans la forme de la liste.
# Sans liste, les valeurs restent telles quelles. Rend list(categories (liste
# de chaînes), region (chaîne ou NULL), unlisted (tibble field/value), checked).
manifest_classement <- function(categories, region) {
  categories <- manifest_str_list(categories)
  region <- manifest_chr1(region)
  cl <- classement_fetch()
  if (is.null(cl)) {
    return(list(categories = categories, region = region, unlisted = classement_unlisted_rows(), checked = FALSE))
  }
  index <- classement_index(cl)
  th <- classement_apply(categories, index$themes)
  rg <- classement_apply(region, index$regions)
  list(
    categories = as.list(th$values),
    region = if (length(rg$values)) rg$values[[1]] else NULL,
    unlisted = classement_unlisted_rows(
      c(rep("categories", length(th$unlisted)), rep("region", length(rg$unlisted))),
      c(th$unlisted, rg$unlisted)
    ),
    checked = TRUE
  )
}

classement_unlisted_rows <- function(field = character(), value = character()) {
  tibble::tibble(field = as.character(field), value = as.character(value))
}

# Ligne de diagnostic `classement` de check_wp(), check_pb() et check_blog() :
# jamais "error", le classement ne bloque pas le rendu (D5).
classement_diag <- function(categories, region) {
  res <- manifest_classement(categories, region)
  if (!res$checked) {
    return(list(field = "classement", status = "warning", message = paste0(
      "classement non contrôlé : liste injoignable (", classement_url, ")."
    )))
  }
  if (!nrow(res$unlisted)) {
    return(list(field = "classement", status = "ok", message = "Thèmes et zone dans les listes du classement."))
  }
  vals <- paste0(res$unlisted$field, " : « ", res$unlisted$value, " »")
  list(field = "classement", status = "warning", message = paste0(
    "hors liste (", paste(vals, collapse = " ; "), "). Choisir un thème ou une zone de la liste : ",
    classement_page, " (la casse et les accents n'ont pas d'importance)."
  ))
}

# --- Validation ----------------------------------------------------------------

# Validateur ajv du schéma des listes, créé une fois par session.
classement_validator <- function() {
  rlang::check_installed("jsonvalidate", reason = "pour contrôler les listes du classement.")
  if (is.null(.manifest_cache$classement_validator)) {
    .manifest_cache$classement_validator <- jsonvalidate::json_validator(
      manifest_schema_path("classement-1.0.json"), engine = "ajv"
    )
  }
  .manifest_cache$classement_validator
}

classement_list_labels <- c(themes = "thème", regions = "zone")

# Traduit les erreurs d'ajv : un chemin `/themes/k/champ` est rapporté au
# thème k + 1, `/regions/k/champ` à la zone k + 1, et traduit comme pour le
# manifeste par manifest_translate_one().
classement_translate_errors <- function(err, cl) {
  if (is.null(err) || nrow(err) == 0L) return(classement_error_rows())
  rows <- lapply(seq_len(nrow(err)), function(i) {
    path <- err$instancePath[i]
    keyword <- err$keyword[i]
    params <- lapply(err$params, function(col) col[[i]])
    segs <- strsplit(sub("^/", "", path), "/", fixed = TRUE)[[1]]
    segs <- segs[nzchar(segs)]
    if (!length(segs) && keyword == "type") {
      return(classement_error_rows(NA_character_, NA_integer_, NA_character_, paste0(
        "le fichier doit contenir les deux listes, themes: et regions:, au premier niveau (reçu : ",
        manifest_show_value(cl), ")."
      )))
    }
    if (length(segs) < 2L) {
      tr <- manifest_translate_one(keyword, path, params, manifest_value_at(cl, path), err$message[i])
      return(classement_error_rows(NA_character_, NA_integer_, tr$field, tr$message))
    }
    list_name <- segs[1]
    entry <- as.integer(segs[2]) + 1L
    item <- cl[[list_name]][[entry]]
    sub_path <- paste0("/", paste(segs[-(1:2)], collapse = "/"))
    if (length(segs) == 2L && keyword == "type") {
      fields <- if (list_name == "regions") "code, fr et en" else "fr et en"
      return(classement_error_rows(list_name, entry, NA_character_, paste0(
        "une entrée doit être un objet aux champs ", fields, " (reçu : ", manifest_show_value(item), ")."
      )))
    }
    data <- manifest_value_at(item, sub_path)
    tr <- manifest_translate_one(keyword, sub_path, params, data, err$message[i])
    if (keyword == "pattern" && identical(tr$field, "code")) {
      tr$message <- paste0(
        "doit être un code en minuscules sans accents, lettres, chiffres et tirets, commençant par une lettre ",
        "(ex. fr, world) (reçu : ", manifest_show_value(data), ")."
      )
    }
    classement_error_rows(list_name, entry, tr$field, tr$message)
  })
  do.call(rbind, c(list(classement_error_rows()), rows))
}

# Valeurs en double, casse et accents ignorés, entre entrées différentes d'une
# liste. `fields` : champs comparés ensemble. Une erreur par valeur, sur la
# dernière entrée qui la porte.
classement_duplicates <- function(entries, list_name, fields, label, rule) {
  if (!is.list(entries) || !length(entries)) return(list())
  is_str <- function(v) is.character(v) && length(v) == 1L && !is.na(v) && nzchar(v)
  tbl <- do.call(rbind, c(list(classement_values_rows()), lapply(seq_along(entries), function(i) {
    e <- entries[[i]]
    if (!is.list(e)) return(NULL)
    vals <- lapply(fields, function(f) e[[f]])
    ok <- vapply(vals, is_str, logical(1))
    if (!any(ok)) return(NULL)
    classement_values_rows(i, fields[ok], unlist(vals[ok]))
  })))
  if (!nrow(tbl)) return(list())
  tbl$key <- classement_key(tbl$value)
  # Les deux libellés d'une même entrée peuvent se confondre.
  tbl <- tbl[!duplicated(tbl[c("entry", "key")]), , drop = FALSE]
  out <- list()
  for (k in unique(tbl$key[duplicated(tbl$key)])) {
    hits <- tbl[tbl$key == k, , drop = FALSE]
    who <- sprintf("« %s » (%s, %s %d)", hits$value, hits$field, label, hits$entry)
    last <- nrow(hits)
    out[[length(out) + 1L]] <- classement_error_rows(list_name, hits$entry[last], hits$field[last], sprintf(
      "%s se confondent, casse et accents ignorés : %s.", paste(who, collapse = " et "), rule
    ))
  }
  out
}

classement_values_rows <- function(entry = integer(), field = character(), value = character()) {
  tibble::tibble(entry = as.integer(entry), field = as.character(field), value = as.character(value))
}

classement_error_rows <- function(list = character(0), entry = integer(0), field = character(0), message = character(0)) {
  n <- length(message)
  tibble::tibble(
    list = rep_len(as.character(list), n),
    entry = rep_len(as.integer(entry), n),
    field = rep_len(as.character(field), n),
    message = as.character(message)
  )
}

# Une ligne lisible par erreur : « thème 3, en : … ».
classement_error_text <- function(errors) {
  where <- ifelse(
    is.na(errors$list),
    "",
    paste0(classement_list_labels[errors$list], ifelse(is.na(errors$entry), "", paste0(" ", errors$entry)))
  )
  where <- paste0(where, ifelse(is.na(errors$field), "", paste0(ifelse(nzchar(where), ", ", ""), errors$field)))
  paste0(ifelse(nzchar(where), paste0(where, " : "), ""), errors$message)
}

#' Collecte la base des contenus depuis le journal des déclarations
#'
#' Lit le journal des déclarations d'un dépôt comme `ofceweb/contentdb`,
#' télécharge le manifeste de chaque contenu déclaré, le valide, et construit
#' la base des contenus : un enregistrement par contenu, trié par `id`. La
#' fonction rend la base et la liste des anomalies. Elle ne lève pas d'erreur
#' R sur un contenu défaillant : le contenu est repris de la base précédente,
#' ou absent, et l'anomalie est signalée.
#'
#' La collecte est complète à chaque appel : tout le journal est relu et tous
#' les manifestes sont retéléchargés, en HTTP à leur `manifest_url`.
#'
#' 1. Le journal est contrôlé par [check_registry()]. Une déclaration refusée
#'    est ignorée ; un `id` déclaré dans plusieurs fichiers est ignoré dans
#'    tous.
#' 2. Chaque manifeste, `published` ou `retired`, est téléchargé (délai de
#'    30 secondes), puis validé comme par [validate_manifest()]. Son `id`, ou
#'    pour un manifeste collectif l'`id` de l'une de ses entrées, doit être
#'    celui de la déclaration. Un manifeste collectif dont une seule entrée
#'    est invalide est invalide en entier.
#' 3. Quand le manifeste ne répond pas, est invalide ou porte un autre `id`,
#'    les enregistrements de la base précédente qui venaient de ce manifeste
#'    (même `manifest_url`) sont repris tels quels, avec leur `collected_at` et
#'    leur `manifest_url`, mais avec le `status` de la déclaration en cours.
#'    Un enregistrement dont l'`id` a sa propre déclaration n'est pas repris
#'    pour une autre. Sans base précédente, le contenu est absent de la base.
#' 4. Chaque entrée d'un manifeste devient un enregistrement. Un enregistrement
#'    garde les champs v1 du manifeste (schéma `manifest-1.0.json`), dans
#'    l'ordre du schéma, et ajoute les cinq champs de l'agrégateur :
#'    * `author_ids` : de même longueur et dans le même ordre que `authors`,
#'      l'`id` de la fiche du référentiel des auteurs qui porte ce nom, ou
#'      `null` (voir l'étape 6) ;
#'    * `children` : les `id` des enregistrements dont le `parent` désigne ce
#'      contenu, triés par `date_published` puis par `id` ;
#'    * `status` : celui de la déclaration (celle d'`ofce-blog` pour un post) ;
#'    * `manifest_url` : l'URL du manifeste qui a produit l'enregistrement ;
#'    * `collected_at` : date et heure UTC du téléchargement réussi.
#'
#'    Les champs historiques ou inconnus du manifeste (`wp`, `stage`,
#'    `source-repo`…) ne passent pas dans la base.
#' 5. Pour un même `id`, la base garde, dans l'ordre : l'enregistrement de la
#'    déclaration de cet `id`, téléchargé ou repris ; puis une entrée d'un
#'    manifeste téléchargé ; puis une entrée reprise. Une entrée téléchargée
#'    écartée est signalée ; une entrée reprise écartée ne l'est pas, c'est
#'    une copie ancienne. Un manifeste téléchargé remplace tout ce qui venait
#'    de lui : une entrée reprise de même `manifest_url` n'est pas gardée.
#'    Entre deux entrées téléchargées de même `id`, la première est gardée.
#'    Un manifeste partagé par plusieurs déclarations (un post déclaré à part
#'    avec l'adresse du manifeste du blog) n'est lu et ne compte qu'une fois :
#'    ses déclarations réussissent ou échouent ensemble, l'entrée de
#'    chaque déclaration garde le statut de sa déclaration, sans doublon, et
#'    les autres entrées prennent celui de la déclaration de leur `parent`.
#' 6. Les noms de `authors` de chaque enregistrement, y compris ceux repris
#'    de la base précédente, sont rapprochés du référentiel des auteurs
#'    (`authors.yml`, contrôlé par [check_authors()]). Un nom est reconnu
#'    quand il est égal au `name` ou à l'un des `aliases` d'une fiche, une
#'    fois les deux normalisés : casse, accents et ponctuation (tirets,
#'    points, apostrophes) ignorés, espaces en trop supprimés.
#'    « Guillaume Allégre » est ainsi reconnu par la fiche « Guillaume
#'    Allègre », sans alias. Il n'y a pas de rapprochement approché.
#'    Un nom non reconnu donne `null` et une anomalie `author_unknown`.
#'
#'    Si le référentiel est absent ou invalide, la collecte continue : un
#'    enregistrement dont `authors` est identique à celui de la base
#'    précédente reprend ses `author_ids`, les autres reçoivent des `null`.
#'    Une seule anomalie `authors_invalid` reprend les erreurs du référentiel,
#'    sans anomalie `author_unknown`.
#' 7. Les thèmes (`categories`) et la zone (`region`) de chaque
#'    enregistrement, y compris ceux repris, sont comparés aux listes du
#'    classement (`classement.yml`, contrôlé par [check_classement()]), casse
#'    et accents ignorés. Une valeur reconnue est remplacée par la forme de la
#'    liste, les doublons qui en résultent sont retirés ; une valeur hors
#'    liste est gardée telle qu'elle est écrite. Les valeurs hors liste ne
#'    sont pas des anomalies : le rapport de collecte les calcule. Si les
#'    listes sont absentes ou invalides, rien n'est remplacé, et une seule
#'    anomalie `classement_invalid` reprend leurs erreurs.
#'
#' Le package `jsonvalidate` est nécessaire. Il n'est pas installé avec
#' ofceweb : la fonction propose de l'installer au premier appel.
#'
#' @param root Racine du dépôt, qui contient le dossier `registry/`.
#' @param previous Base précédente : chemin d'un `contents.json`, liste R
#'   d'enregistrements (le `contents` d'une collecte précédente), ou `NULL`.
#'   Un fichier absent vaut `NULL` ; un fichier illisible ou qui n'est pas une
#'   base est signalé, et la collecte se fait sans base précédente.
#' @param authors Chemin du référentiel des auteurs, par défaut `authors.yml`
#'   à la racine du dépôt.
#' @param classement Chemin des listes du classement, par défaut
#'   `classement.yml` à la racine du dépôt.
#'
#' @returns Une liste de classe `ofceweb_contents_collection` :
#'   * `contents` : la base, liste d'enregistrements triée par `id` ;
#'   * `anomalies` : un tibble à une ligne par anomalie, de colonnes `type`,
#'     `id` (le contenu concerné, `NA` s'il est inconnu), `file` (le fichier de
#'     déclaration, ou le chemin de la base précédente) et `message`, en
#'     français. Les types sont :
#'     - `declaration_invalid` : déclaration refusée par [check_registry()] ;
#'     - `manifest_unreachable` : manifeste qui ne répond pas (404, 5xx,
#'       délai dépassé) ;
#'     - `manifest_invalid` : manifeste illisible ou refusé par la validation ;
#'     - `id_mismatch` : manifeste qui ne porte pas l'`id` de sa déclaration ;
#'     - `duplicate_id` : entrée écartée parce que son `id` est déjà pris ;
#'     - `parent_unresolved` : `parent` qui ne désigne aucun enregistrement ;
#'     - `previous_invalid` : base précédente illisible ;
#'     - `author_unknown` : nom d'auteur absent du référentiel, une anomalie
#'       par nom et par contenu ;
#'     - `authors_invalid` : référentiel des auteurs absent ou invalide (une
#'       seule anomalie, `id` vaut `NA`, `file` le chemin du référentiel) ;
#'     - `classement_invalid` : listes du classement absentes ou invalides
#'       (une seule anomalie, `id` vaut `NA`, `file` le chemin des listes) ;
#'   * `n_declarations` : le nombre de fichiers trouvés dans `registry/` ;
#'   * `classement` : les listes du classement quand elles sont valides,
#'     sinon `NULL`. Le rapport de collecte s'en sert pour signaler les
#'     valeurs hors liste.
#'
#' @seealso [write_contents()] pour écrire `contents.json`,
#'   [check_registry()], [validate_manifest()].
#'
#' @examples
#' \dontrun{
#' # Depuis la racine d'un clone de ofceweb/contentdb
#' res <- collect_contents(".", previous = "contents.json")
#' res
#' res$anomalies
#' write_contents(res, "contents.json")
#' }
#' @export
collect_contents <- function(root = ".", previous = NULL, authors = file.path(root, "authors.yml"),
                             classement = file.path(root, "classement.yml")) {
  anomalies <- list(collect_anomaly_rows())
  note <- function(type, id, file, message) {
    anomalies[[length(anomalies) + 1L]] <<- collect_anomaly_rows(type, id, file, message)
  }

  prev <- collect_read_previous(previous)
  if (!is.null(prev$error)) {
    note("previous_invalid", NA_character_, if (is.character(previous)) previous else NA_character_, prev$error)
  }
  prev_ids <- vapply(prev$records, function(r) r$id, "")

  # 1. Journal
  chk <- check_registry(root)
  for (i in seq_len(nrow(chk$errors))) {
    e <- chk$errors[i, ]
    note("declaration_invalid", sub("\\.json$", "", basename(e$file)), e$file,
         paste0("déclaration ignorée : ", if (!is.na(e$field)) paste0(e$field, " : "), e$message))
  }
  files <- collect_registry_files(root)
  ids <- sub("\\.json$", "", basename(files))
  keep <- !(files %in% chk$errors$file) & !(ids %in% ids[duplicated(ids)])
  files <- files[keep]

  # 2, 3. Manifestes
  decls <- lapply(files, function(f) jsonlite::read_json(file.path(root, f), simplifyVector = FALSE))
  # Une adresse n'est lue qu'une fois par collecte : les déclarations qui
  # partagent un manifeste réussissent ou échouent ensemble.
  fetched <- new.env(parent = emptyenv())
  read_once <- function(url) {
    if (is.null(fetched[[url]])) {
      fetched[[url]] <- tryCatch(list(text = manifest_read_url(url), at = collect_now()), error = function(e) list(error = e))
    }
    fetched[[url]]
  }
  results <- Map(function(decl, f) {
    out <- collect_declaration(decl, read_once)
    if (!is.null(out$anomaly)) {
      part <- collect_reuse(decl, prev$records, prev_ids, ids[keep])
      out$records <- lapply(part, function(r) { r$status <- decl$status; r })
    }
    own <- match(decl$id, vapply(out$records, function(r) r$id, ""))
    list(id = decl$id, file = f, url = decl$manifest_url, status = decl$status, anomaly = out$anomaly,
         own = if (!is.na(own)) out$records[[own]], others = if (is.na(own)) out$records else out$records[-own])
  }, decls, files)
  fresh <- Filter(function(x) is.null(x$anomaly), results)
  reused <- Filter(function(x) !is.null(x$anomaly), results)
  reused <- reused[order(vapply(reused, function(x) x$id, ""), method = "radix")]

  # 5. Fusion, par ordre de priorité : l'entrée propre de chaque déclaration,
  # puis les autres entrées des manifestes téléchargés, puis les autres
  # entrées reprises.
  base <- list()
  src <- character()
  add <- function(r, file) {
    base[[r$id]] <<- r
    src[[r$id]] <<- file
  }
  for (res in results) if (!is.null(res$own)) add(res$own, res$file)
  declared <- names(base)
  # Une entrée téléchargée qui perd est un doublon, signalé (D6). Un manifeste
  # lu par plusieurs déclarations (un post déclaré à part avec l'URL du blog)
  # ne donne ses entrées qu'une fois : l'entrée de chacune de ces déclarations
  # reste la sienne, sans doublon, et une autre entrée prend le statut de la
  # déclaration de son `parent`, à défaut de la première par `id`. Le
  # résultat ne dépend ni de l'ordre des fichiers ni de l'ordre des `id`.
  fresh_urls <- vapply(fresh, function(x) x$url, "")
  for (url in unique(fresh_urls)) {
    group <- fresh[fresh_urls == url]
    group <- group[order(vapply(group, function(x) x$id, ""), method = "radix")]
    gids <- vapply(group, function(x) x$id, "")
    for (r in c(list(group[[1]]$own), group[[1]]$others)) {
      if (r$id %in% gids) next
      parent <- if (is.character(r$parent) && length(r$parent) == 1L) r$parent else NA_character_
      res <- group[[match(parent, gids, nomatch = 1L)]]
      r$status <- res$status
      if (is.null(base[[r$id]])) { add(r, res$file); next }
      why <- if (r$id %in% declared) {
        sprintf("l'entrée %s du manifeste de %s a l'id d'un contenu déclaré à part : elle est écartée au profit de ce contenu.", r$id, res$id)
      } else if (!identical(base[[r$id]]$manifest_url, url)) {
        sprintf("l'entrée %s du manifeste de %s a l'id d'une entrée déjà prise dans %s : elle est écartée.", r$id, res$id, src[[r$id]])
      } else {
        sprintf("deux entrées du manifeste de %s ont l'id %s : la première est gardée, la suivante est écartée.", res$id, r$id)
      }
      note("duplicate_id", r$id, res$file, why)
    }
  }
  # Une entrée reprise qui perd est une copie ancienne, écartée sans anomalie.
  # Un manifeste téléchargé remplace en bloc ce qui venait de lui (D3) : une
  # entrée reprise de même `manifest_url` n'est pas gardée. Une entrée reprise
  # par plusieurs déclarations est d'abord celle de la déclaration de son
  # `parent` (statut du blog pour un post).
  for (by_parent in c(TRUE, FALSE)) {
    for (res in reused) {
      for (r in res$others) {
        if (identical(r$parent, res$id) != by_parent) next
        if (is.null(base[[r$id]]) && !(r$manifest_url %in% fresh_urls)) add(r, res$file)
      }
    }
  }
  for (res in Filter(function(x) !is.null(x$anomaly), results)) {
    n <- sum(src == res$file)
    suite <- if (n == 1L) {
      "l'enregistrement précédent est conservé dans la base."
    } else if (n) {
      sprintf("les %d enregistrements précédents sont conservés dans la base.", n)
    } else {
      "contenu absent de la base : aucun enregistrement précédent."
    }
    note(res$anomaly$type, res$id, res$file, paste0(sub("\\.\\s*$", "", res$anomaly$message), " ; ", suite))
  }

  # 4. Hiérarchie
  ids <- names(base) %||% character()
  parents <- vapply(base, function(r) if (is.character(r$parent) && length(r$parent) == 1L) r$parent else NA_character_, "")
  dates <- vapply(base, function(r) as.character(r$date_published %||% ""), "")
  for (id in ids) {
    kids <- ids[!is.na(parents) & parents == id]
    kids <- kids[order(dates[kids], kids, method = "radix")]
    base[[id]]["children"] <- list(as.list(kids))
  }
  for (id in ids[!is.na(parents) & !(parents %in% ids)]) {
    note("parent_unresolved", id, src[[id]], sprintf(
      "le parent %s ne désigne aucun contenu de la base : l'enregistrement est gardé avec ce parent.", parents[[id]]
    ))
  }

  # 6. Auteurs
  ref <- check_authors(authors)
  label <- if (identical(authors, file.path(root, "authors.yml"))) "authors.yml" else authors
  if (!ref$valid) {
    note("authors_invalid", NA_character_, label, paste0(
      "référentiel des auteurs invalide, auteurs non rapprochés jusqu'à sa correction (un contenu dont les auteurs n'ont pas changé garde ceux du passage précédent) : ",
      paste(authors_error_text(ref$errors), collapse = " ; ")
    ))
  }
  index <- if (ref$valid) authors_index(ref$authors) else character()
  for (id in sort(ids, method = "radix")) {
    names_au <- base[[id]][["authors"]] %||% list()
    if (ref$valid) {
      keys <- author_key(unlist(names_au) %||% character())
      found <- unname(index[keys])
      author_ids <- lapply(found, function(x) if (is.na(x)) NULL else x)
      for (k in which(is.na(found))) {
        note("author_unknown", id, src[[id]], sprintf(
          "auteur non reconnu : « %s ». Ajoutez ce nom en alias d'une fiche de authors.yml, ou créez sa fiche.",
          names_au[[k]]
        ))
      }
    } else {
      old <- prev$records[[match(id, prev_ids)]] %||% list()
      same <- !is.null(old[["author_ids"]]) && identical(old[["authors"]], names_au) &&
        length(old[["author_ids"]]) == length(names_au)
      author_ids <- if (same) old[["author_ids"]] else rep(list(NULL), length(names_au))
    }
    base[[id]]["author_ids"] <- list(author_ids)
  }

  # 7. Classement
  cl_chk <- check_classement(classement)
  cl_label <- if (identical(classement, file.path(root, "classement.yml"))) "classement.yml" else classement
  if (cl_chk$valid) {
    index <- classement_index(cl_chk$classement)
    for (id in ids) {
      th <- classement_apply(base[[id]][["categories"]], index$themes)
      base[[id]]["categories"] <- list(as.list(th$values))
      region <- base[[id]][["region"]]
      if (is.character(region) && length(region) == 1L) {
        base[[id]]["region"] <- list(classement_apply(region, index$regions)$values[[1]])
      }
    }
  } else {
    note("classement_invalid", NA_character_, cl_label, paste0(
      "listes du classement invalides, thèmes et zones gardés tels qu'écrits jusqu'à leur correction : ",
      paste(classement_error_text(cl_chk$errors), collapse = " ; ")
    ))
  }

  base <- unname(base[order(ids, method = "radix")])
  structure(
    list(
      contents = base, anomalies = do.call(rbind, anomalies), n_declarations = chk$n_declarations,
      classement = if (cl_chk$valid) cl_chk$classement
    ),
    class = "ofceweb_contents_collection"
  )
}

#' Écrit la base des contenus dans `contents.json`
#'
#' Écrit la base rendue par [collect_contents()] en tableau JSON, UTF-8, un
#' enregistrement par contenu, dans l'ordre de la base (trié par `id`). Les
#' champs tableaux restent des tableaux JSON même avec un seul élément, et
#' les valeurs absentes s'écrivent `null`.
#'
#' @param x Résultat de [collect_contents()], ou liste d'enregistrements.
#' @param path Chemin du fichier à écrire.
#'
#' @returns `path`, invisible.
#'
#' @examples
#' \dontrun{
#' res <- collect_contents(".", previous = "contents.json")
#' write_contents(res, "contents.json")
#' }
#' @export
write_contents <- function(x, path = "contents.json") {
  records <- if (inherits(x, "ofceweb_contents_collection")) x$contents else x
  json <- if (length(records)) {
    jsonlite::toJSON(records, auto_unbox = TRUE, null = "null", digits = NA, pretty = TRUE)
  } else {
    "[]"
  }
  con <- file(path, open = "wb")
  on.exit(close(con))
  writeLines(enc2utf8(as.character(json)), con, useBytes = TRUE)
  invisible(path)
}

#' Point d'entrée de la CI de collecte de `contentdb`
#'
#' Collecte la base des contenus pour la publier : c'est la seule fonction
#' qu'appelle le workflow de collecte de `ofceweb/contentdb`
#' (`.github/workflows/collect.yml`), qui publie ensuite le fichier écrit par
#' SSH. Le dépôt ne contient aucune logique.
#'
#' 1. La base en ligne, à `previous_url`, est téléchargée (délai de 60
#'    secondes) et sert de base précédente à [collect_contents()]. Une réponse
#'    404 signifie qu'aucune base n'est encore publiée : la collecte se fait
#'    sans base précédente. Toute autre erreur (5xx, délai dépassé, réseau)
#'    termine la session R avec le code de sortie 1, sans collecter : publier
#'    sans base précédente ferait disparaître tout contenu dont le manifeste
#'    ne répond pas au même moment.
#' 2. [collect_contents()] collecte tout le journal, et le résultat est
#'    affiché, anomalies comprises.
#'    Si `report` est donné, le rapport de collecte (problèmes du passage,
#'    contenus sans thème) y est écrit, pour [collect_report_ci()], même
#'    quand la base n'est ensuite pas écrite.
#' 3. Si la base en ligne est illisible (anomalie `previous_invalid`), la
#'    session se termine avec le code de sortie 1 et `path` n'est pas écrit :
#'    la base en ligne reste inchangée. Si elle est réellement corrompue,
#'    remettre à sa place la dernière sauvegarde (voir [backup_contents_ci()]
#'    et le README de `contentdb`) débloque la collecte, sans perdre les
#'    contenus dont le manifeste ne répond pas.
#' 4. Sinon, la base est écrite dans `path` par [write_contents()]. Les autres
#'    anomalies ne changent pas le code de sortie.
#'
#' Si `root` n'existe pas ou n'a pas de dossier `registry/`, l'erreur de
#' [check_registry()] arrête la session, `Rscript` sort en échec, et `path`
#' n'est pas écrit.
#'
#' @param root Racine du dépôt, qui doit contenir le dossier `registry/`.
#' @param previous_url Adresse publique de la base en ligne. `NULL` ou `""` :
#'   collecte sans base précédente.
#' @param path Fichier où écrire la nouvelle base.
#' @param report Fichier où écrire le rapport de collecte, lu ensuite par
#'   [collect_report_ci()]. `NULL` : pas de rapport.
#'
#' @returns Le résultat de [collect_contents()], invisible, quand la base a été
#'   écrite.
#'
#' @seealso [collect_contents()], [write_contents()], [collect_report_ci()],
#'   [check_registry_ci()].
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de collecte de contentdb
#' ofceweb::collect_contents_ci(".", Sys.getenv("CONTENTS_URL"), "contents.json")
#' }
#' @export
collect_contents_ci <- function(root = ".", previous_url = NULL, path = "contents.json", report = NULL) {
  previous <- NULL
  if (!is.null(previous_url) && nzchar(previous_url)) {
    dest <- tempfile(fileext = ".json")
    on.exit(unlink(dest), add = TRUE)
    got <- collect_fetch_previous(previous_url, dest)
    if (!is.null(got$error)) {
      cause <- got$error
      cli::cli_alert_danger(
        "Base en ligne injoignable à {previous_url} ({cause}) : collecte non lancée, nouvelle base non publiée."
      )
      return(collect_ci_exit(1L))
    }
    previous <- got$path
  }

  res <- collect_contents(root, previous = previous)
  print(res)
  if (!is.null(report)) collect_report_write(collect_report(res, root), report)

  if ("previous_invalid" %in% res$anomalies$type) {
    cli::cli_alert_danger(paste0(
      "Base en ligne illisible à {previous_url} : nouvelle base non publiée. ",
      "Si elle est corrompue, remettez à sa place la dernière sauvegarde de data/backups/, ",
      "puis relancez le workflow (voir le README de contentdb)."
    ))
    return(collect_ci_exit(1L))
  }

  write_contents(res, path)
  invisible(res)
}

# Télécharge la base en ligne dans `dest`. Rend list(path = dest), ou
# list(absent = TRUE) sur une réponse 404, ou list(error = <message>).
collect_fetch_previous <- function(url, dest) {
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

# Fin de session de la CI, remplacée dans les tests.
collect_ci_exit <- function(status) quit(save = "no", status = status)

#' @export
print.ofceweb_contents_collection <- function(x, ...) {
  n <- length(x$contents)
  a <- nrow(x$anomalies)
  if (a == 0L) {
    cli::cli_alert_success("Base collectée : {n} enregistrement{?s}, aucune anomalie.")
    return(invisible(x))
  }
  cli::cli_alert_warning("Base collectée : {n} enregistrement{?s}, {a} anomalie{?s}.")
  for (i in seq_len(a)) {
    e <- x$anomalies[i, ]
    where <- paste0(e$type, if (!is.na(e$id)) paste0(", ", e$id))
    # Valeurs passées comme variables du gabarit : cli ne réinterprète pas
    # leurs accolades, qui viennent des manifestes.
    cli::cli_bullets(c("!" = "{where} : {e$message}"))
  }
  invisible(x)
}

# --- Une déclaration -----------------------------------------------------------

# Télécharge (par `read`, qui rend list(text, at) ou list(error)) et valide
# le manifeste d'une déclaration. Rend list(records = <enregistrements>) ou
# list(anomaly = list(type, message)).
collect_declaration <- function(decl, read) {
  url <- decl$manifest_url
  fail <- function(type, message) list(records = list(), anomaly = list(type = type, message = message))

  got <- read(url)
  if (!is.null(got$error)) {
    msg <- trimws(gsub("\\s+", " ", conditionMessage(got$error)))
    return(fail("manifest_unreachable", sprintf("manifeste injoignable à %s : %s", url, msg)))
  }
  text <- got$text

  val <- manifest_validate_text(text)
  if (!isTRUE(val$valid)) {
    e <- val$errors
    where <- ifelse(is.na(e$entry), "", paste0("entrée ", e$entry, ifelse(is.na(e$id), "", paste0(" (", e$id, ")")), ", "))
    where <- paste0(where, ifelse(is.na(e$field), "", paste0(e$field, " : ")))
    return(fail("manifest_invalid", sprintf(
      "manifeste invalide à %s : %s", url, paste0(where, e$message, collapse = " ; ")
    )))
  }

  parsed <- jsonlite::parse_json(text, simplifyVector = FALSE)
  collective <- is.null(names(parsed))
  entries <- if (collective) parsed else list(parsed)
  entry_ids <- vapply(entries, function(m) m$id, "")
  if (!(decl$id %in% entry_ids)) {
    return(fail("id_mismatch", if (collective) {
      sprintf("le manifeste collectif à %s ne contient aucune entrée d'id %s, l'id de la déclaration.", url, decl$id)
    } else {
      sprintf("le manifeste à %s porte l'id %s, la déclaration l'id %s.", url, entry_ids, decl$id)
    }))
  }

  list(records = lapply(entries, collect_record, status = decl$status, manifest_url = url, collected_at = got$at))
}

# Enregistrements précédents repris pour une déclaration en échec : ceux qui
# venaient du même manifeste que l'enregistrement précédent de son `id`
# (`manifest_url` égale), sauf ceux dont l'`id` a sa propre déclaration.
collect_reuse <- function(decl, records, ids, declared) {
  i <- match(decl$id, ids)
  if (is.na(i)) return(list())
  url <- records[[i]]$manifest_url
  Filter(function(r) identical(r$manifest_url, url) && (identical(r$id, decl$id) || !(r$id %in% declared)), records)
}

# Un enregistrement : champs v1 du manifeste dans l'ordre du schéma, puis les
# cinq champs de l'agrégateur. `children` est calculé à la fusion.
collect_record <- function(m, status, manifest_url, collected_at) {
  fields <- collect_manifest_fields()
  r <- m[intersect(fields, names(m))]
  r["author_ids"] <- list(rep(list(NULL), length(m$authors)))
  r["children"] <- list(list())
  r$status <- status
  r$manifest_url <- manifest_url
  r$collected_at <- collected_at
  r
}

# Champs v1 du manifeste : les `properties` du schéma, moins les cinq champs
# réservés à l'agrégateur.
collect_manifest_fields <- function() {
  if (is.null(.manifest_cache$collect_fields)) {
    schema <- jsonlite::read_json(manifest_schema_path())
    .manifest_cache$collect_fields <- setdiff(names(schema$properties), collect_aggregator_fields)
  }
  .manifest_cache$collect_fields
}

collect_aggregator_fields <- c("author_ids", "children", "status", "manifest_url", "collected_at")

# Date et heure de collecte, remplacée dans les tests.
collect_now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

# --- Journal et base précédente ---------------------------------------------------

collect_registry_files <- function(root) {
  reg <- file.path(root, "registry")
  files <- if (dir.exists(reg)) sort(list.files(reg, recursive = TRUE)) else character()
  rel <- file.path("registry", files)
  rel[grepl("^registry/[0-9]{4}/[^/]+\\.json$", rel)]
}

# Rend list(records = <liste>) et, si la base est illisible, `error`.
collect_read_previous <- function(previous) {
  if (is.null(previous)) return(list(records = list()))
  if (is.character(previous) && length(previous) == 1L && !is.na(previous)) {
    if (!file.exists(previous)) return(list(records = list()))
    x <- tryCatch(jsonlite::read_json(previous, simplifyVector = FALSE), error = function(e) e)
    if (inherits(x, "error")) {
      msg <- trimws(gsub("\\s+", " ", conditionMessage(x)))
      return(list(records = list(), error = paste0(
        "base précédente illisible (", msg, ") : la collecte se fait sans base précédente."
      )))
    }
  } else if (is.list(previous)) {
    x <- previous
  } else {
    cli::cli_abort("{.arg previous} doit être un chemin de fichier, une liste d'enregistrements ou NULL.")
  }

  is_str <- function(v) is.character(v) && length(v) == 1L
  ok <- is.list(x) && is.null(names(x)) &&
    all(vapply(x, function(r) is.list(r) && is_str(r$id) && is_str(r$manifest_url), TRUE))
  if (!ok) {
    return(list(records = list(), error = paste0(
      "la base précédente n'est pas un tableau d'enregistrements portant un id et une manifest_url : ",
      "la collecte se fait sans base précédente."
    )))
  }
  list(records = x)
}

collect_anomaly_rows <- function(type = character(0), id = character(0), file = character(0), message = character(0)) {
  n <- length(message)
  tibble::tibble(
    type = rep_len(as.character(type), n),
    id = rep_len(as.character(id), n),
    file = rep_len(as.character(file), n),
    message = as.character(message)
  )
}

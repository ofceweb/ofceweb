# Liste du blog et articles liés, tirés du manifeste du blog (blog_manifest()).
#
# La page d'accueil du blog affiche la liste avec les composants de `quarto-ife`, qui
# lisent deux fichiers JSON écrits avant le rendu : les publications et les filtres.
# Chaque billet reçoit de la même façon « Du même auteur » et « Articles similaires ».
# Le manifeste est la seule source : un billet qu'il écarte manque dans la liste, comme
# dans la base des contenus.

blog_same_author_max <- 3L
blog_related_max <- 4L

# Publications d'une langue, de la plus récente à la plus ancienne, dans la forme que
# lisent les composants. `base` : adresse du blog. Adresses relatives à sa racine.
blog_items <- function(manifest, lang, base) {
  entries <- Filter(function(e) identical(e$parent, "ofce-blog") && identical(e$lang, lang), manifest)
  dates <- vapply(entries, function(e) e$date_published %||% "", "")
  entries <- entries[order(dates, decreasing = TRUE)]
  people <- blog_people()
  themes <- blog_themes(lang)
  relative <- function(x) if (is.null(x)) NULL else if (startsWith(x, base)) substring(x, nchar(base) + 1L) else x

  lapply(entries, function(e) {
    type <- if (identical(e$type, "gow")) "Ecograph" else "Blog"
    categories <- as.character(unlist(e$categories))
    authors <- as.character(unlist(e$authors))
    purrr::compact(list(
      url = relative(e$url),
      type = type,
      lang = toupper(e$lang),
      title = e$title,
      excerpt = e$abstract,
      authors = paste(authors, collapse = ", "),
      date = e$date_published,
      image = relative(e$image),
      keywords = as.list(categories),
      source = toupper(e$institution),
      number = e$nb,
      filters = list(
        type = list(type),
        theme = as.list(unique(unname(stats::na.omit(themes[classement_key(categories)])))),
        auteur = as.list(unique(people(authors)))
      )
    ))
  })
}

# Nom d'un auteur dans le référentiel de l'institut, quelle que soit l'orthographe du
# billet. Un auteur absent du référentiel garde le nom écrit, rapproché des autres
# écritures à la casse, aux accents et à la ponctuation près.
blog_people <- function() {
  authors <- authors_fetch()
  known <- character()
  if (!is.null(authors)) {
    names_tbl <- authors_names(authors)
    known <- stats::setNames(
      vapply(authors, function(f) f[["name"]], "")[names_tbl$entry], names_tbl$key
    )
  }
  function(x) {
    key <- author_key(x)
    new <- !key %in% names(known)
    # `<<-` : la première écriture d'un auteur inconnu sert pour les billets suivants.
    known <<- c(known, stats::setNames(x[new], key[new]))
    unname(known[key])
  }
}

# Thèmes de la liste fermée de l'institut : clé de chaque libellé, français ou anglais,
# vers le libellé dans la langue de la page. Vide si la liste est injoignable.
blog_themes <- function(lang) {
  themes <- classement_fetch()[["themes"]]
  labels <- unlist(lapply(themes, function(t) t[[lang]] %||% t[["fr"]]))
  keys <- function(field) classement_key(vapply(themes, function(t) t[[field]] %||% "", ""))
  if (is.null(labels)) return(character())
  out <- stats::setNames(c(labels, labels), c(keys("fr"), keys("en")))
  out[nzchar(names(out)) & !duplicated(names(out))]
}

# Filtres de la liste : dates, types, thèmes et auteurs présents dans les publications.
# Sans liste des thèmes, le filtre des thèmes est omis.
blog_filters <- function(items, lang) {
  en <- identical(lang, "en")
  values <- function(name) unique(as.character(unlist(lapply(items, function(i) i$filters[[name]]))))
  sorted <- function(x) x[order(classement_key(x))]
  options <- function(x) lapply(x, function(v) list(label = v))
  themes <- sorted(values("theme"))
  authors <- sorted(values("auteur"))
  purrr::compact(list(
    list(id = "dates", label = "Dates", type = "period"),
    list(id = "type", label = if (en) "Publication types" else "Types de publication",
         category = TRUE, options = options(sorted(values("type")))),
    if (length(themes)) list(id = "theme", label = if (en) "Topics" else "Th\u00e8mes", options = options(themes)),
    if (length(authors)) list(id = "auteur", label = if (en) "Authors" else "Auteurs", options = options(authors))
  ))
}

# Écrit `{dir}/_listing/resultats.json` et `filtres.json`, que lit la page d'accueil.
# `dir` : copie de rendu d'une langue (`_fr`, `_en`). La page d'accueil est dans `{lang}/` :
# les adresses de la liste remontent d'un niveau, celles des publications rendues non.
write_blog_listing <- function(items, lang, dir) {
  out <- fs::dir_create(fs::path(dir, "_listing"))
  up <- function(i) {
    for (field in c("url", "image")) {
      if (!is.null(i[[field]]) && !grepl("^https?://", i[[field]])) i[[field]] <- paste0("../", i[[field]])
    }
    i
  }
  blog_write_json(list(items = lapply(items, up)), fs::path(out, "resultats.json"))
  blog_write_json(list(filters = blog_filters(items, lang)), fs::path(out, "filtres.json"))
  invisible(items)
}

blog_write_json <- function(x, path) {
  jsonlite::write_json(x, path, auto_unbox = TRUE, null = "null", digits = NA)
}

# Articles liés à un billet : `same_author`, les plus récents d'un de ses auteurs, puis
# `related`, ceux qui partagent le plus de thèmes, puis les plus récents, sans doublon.
# `folder` : dossier du billet (`2026/20261218_PAP`). Adresses relatives à sa page.
blog_related <- function(items, folder) {
  folders <- sub("/$", "", sub("^[a-z]+/", "", vapply(items, function(i) i$url, "")))
  at <- match(as.character(folder), folders)
  if (is.na(at)) return(list(same_author = list(), related = list()))
  me <- items[[at]]
  others <- items[-at]
  shared <- function(field) {
    vapply(others, function(o) length(intersect(field(o), field(me))), 0L)
  }
  # Thèmes de la liste et catégories hors liste : ces dernières rapprochent aussi.
  topics <- function(i) unique(classement_key(c(unlist(i$filters$theme), unlist(i$keywords))))

  # `items` est trié par date : order() garde cet ordre à égalité.
  same <- utils::head(which(shared(function(i) unlist(i$filters$auteur)) > 0L), blog_same_author_max)
  n <- shared(topics)
  n[same] <- 0L
  close <- order(n, decreasing = TRUE)
  close <- utils::head(close[n[close] > 0L], blog_related_max)

  card <- function(i) {
    i$url <- paste0(.post_up(folder), i$url)
    i[c("excerpt", "image", "filters")] <- NULL
    i
  }
  list(same_author = lapply(others[same], card), related = lapply(others[close], card))
}

# Écrit les articles liés à côté du billet copié, et rend les réglages de leurs blocs
# pour son en-tête (NULL si aucun article). `path` : dossier de la copie, relatif au
# projet rendu.
write_blog_related <- function(items, folder, dir, lang) {
  related <- blog_related(items, folder)
  blocks <- c(same_author = "ife-article-same-author", related = "ife-article-related")
  config <- list()
  for (name in names(blocks)) {
    if (!length(related[[name]])) next
    file <- paste0(lang, "/", folder, "/_", blocks[[name]], ".json")
    blog_write_json(list(items = related[[name]]), fs::path(dir, file))
    config[[blocks[[name]]]] <- list(items = file)
  }
  if (length(config)) list(`ife-website` = config)
}

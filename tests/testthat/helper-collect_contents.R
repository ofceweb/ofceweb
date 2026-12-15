# Fabrique de journaux et de manifestes, partagée par test-collect_contents.R
# et test-collect_contents_ci.R.

exemples <- function(...) system.file("schema", "exemples", ..., package = "ofceweb")

murl <- function(id, v = "v0") paste0("https://www.ofce.fr/test/", id, "/", v, "/manifest.json")

# Manifeste unitaire valide, à partir de l'exemple minimal.
manifest <- function(id = "ofce-wp-2026-6-fr", ...) {
  m <- jsonlite::read_json(exemples("valides", "minimal.json"))
  m$id <- id
  m$url <- paste0("https://www.ofce.fr/test/", id, "/")
  ch <- list(...)
  for (k in names(ch)) m[k] <- list(ch[[k]])
  m
}

post <- function(id, date, ...) {
  manifest(id, type = "post", parent = "ofce-blog", date_published = date, ...)
}

blog <- function(...) manifest("ofce-blog", type = "blog", media = "site", parent = NULL, date_published = "2020-01-01", ...)

declaration <- function(id, status = "published", url = murl(id)) {
  list(
    id = id, manifest_url = url, pdf_url = NULL,
    declared_at = "2026-11-18T10:00:00Z", declared_by = "leopedemay", status = status
  )
}

as_json <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", digits = NA))

# Référentiel des auteurs des journaux d'essai.
authors_yml <- "- id: xavier-timbeau\n  name: Xavier Timbeau\n"
classement_yml <- paste(
  "themes:", "  - fr: Politique budgétaire", "    en: Fiscal policy", "  - fr: Emploi", "    en: Employment",
  "regions:", "  - code: fr", "    fr: France", "    en: France",
  sep = "\n"
)

# Journal d'essai : `decls` est une liste de déclarations (listes R), ou de
# textes bruts nommés par leur chemin. `authors` est le texte de
# authors.yml ; NULL : pas de référentiel. `classement` est le texte de
# classement.yml ; NULL : pas de listes.
local_journal <- function(decls = list(), raw = list(), authors = authors_yml, classement = classement_yml,
                          env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir.create(file.path(root, "registry"))
  write <- function(path, text) {
    full <- file.path(root, path)
    dir.create(dirname(full), recursive = TRUE, showWarnings = FALSE)
    writeLines(enc2utf8(text), full, useBytes = TRUE)
  }
  if (!is.null(authors)) write("authors.yml", authors)
  if (!is.null(classement)) write("classement.yml", classement)
  for (d in decls) write(file.path("registry", "2026", paste0(d$id, ".json")), as_json(d))
  for (p in names(raw)) write(p, raw[[p]])
  root
}

# Remplace le site : `pages` associe une URL à une liste R (servie en JSON),
# à un texte brut, ou à une condition (levée). Une URL absente répond 404.
local_site <- function(pages, now = "2026-11-18T12:00:00Z", env = parent.frame()) {
  local_mocked_bindings(
    manifest_read_url = function(url) {
      p <- pages[[url]]
      if (is.null(p)) stop("HTTP 404 Not Found.")
      if (inherits(p, "condition")) stop(p)
      if (is.character(p)) p else as_json(p)
    },
    collect_now = function() now,
    .env = env
  )
}

ids_of <- function(res) vapply(res$contents, function(r) r$id, "")
rec <- function(res, id) res$contents[[match(id, ids_of(res))]]

expect_anomaly <- function(res, type, id = NULL, message = NULL) {
  a <- res$anomalies
  hit <- a$type == type &
    (if (is.null(id)) TRUE else a$id %in% id) &
    (if (is.null(message)) TRUE else grepl(message, a$message, fixed = TRUE))
  expect_true(
    any(hit),
    info = paste0("attendu : ", type, " ", id, " ", message, "\nreçu :\n",
                  paste(a$type, a$id, a$message, collapse = "\n"))
  )
}

aggregator_fields <- c("author_ids", "children", "status", "manifest_url", "collected_at")

wp_ids <- c("ofce-wp-2025-23-fr", "ofce-wp-2025-24-fr", "ofce-wp-2026-10-en", "ofce-wp-2026-12-fr", "ofce-wp-2026-6-fr")

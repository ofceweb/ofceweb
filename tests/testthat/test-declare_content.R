# Déclaration dans la base des contenus au déploiement (R/declare_content.R).
# Aucun appel réseau : contentdb_api(), wait_workflow_run(),
# manifest_read_url() et github_token() sont remplacés par des faux.

# ---- Faux journal contentdb ----------------------------------------------------

# Manifeste publié de test : l'exemple valide wp-2025-23, modifié par `...`.
test_manifest <- function(...) {
  m <- jsonlite::read_json(
    system.file("schema", "exemples", "valides", "wp-2025-23.json", package = "ofceweb")
  )
  utils::modifyList(m, list(...))
}

manifest_text <- function(m) {
  as.character(jsonlite::toJSON(m, auto_unbox = TRUE, null = "null", pretty = TRUE))
}

# Faux GitHub : `files` = liste nommée chemin -> déclaration (liste R).
# `put_status` : codes renvoyés aux PUT successifs (200 par défaut).
# Renvoie un environnement qui garde les appels (`puts`, `calls`).
fake_contentdb <- function(files = list(), login = "leopedemay", put_status = integer(),
                           user_status = 200L) {
  state <- new.env()
  state$files <- files
  state$puts <- list()
  state$calls <- character()
  state$put_status <- put_status
  state$api <- function(method, endpoint, body = NULL, token) {
    state$calls <- c(state$calls, paste(method, endpoint))
    if (endpoint == "/user") {
      return(list(status = user_status, body = if (user_status == 200L) list(login = login)))
    }
    if (grepl("/git/trees/main", endpoint, fixed = TRUE)) {
      tree <- lapply(c("README.md", names(state$files)), function(p) list(path = p))
      return(list(status = 200L, body = list(tree = tree)))
    }
    prefix <- "/repos/ofceweb/contentdb/contents/"
    path <- sub(prefix, "", endpoint, fixed = TRUE)
    if (method == "GET") {
      txt <- declaration_json(state$files[[path]])
      return(list(status = 200L, body = list(
        sha = paste0("sha-", path),
        content = jsonlite::base64_enc(charToRaw(enc2utf8(txt)))
      )))
    }
    if (method == "PUT") {
      state$puts[[length(state$puts) + 1L]] <- list(path = path, body = body)
      code <- if (length(state$put_status)) state$put_status[1] else 200L
      state$put_status <- state$put_status[-1]
      return(list(status = code, body = list(commit = list(html_url = "https://github.com/c"))))
    }
    stop("appel inattendu : ", method, " ", endpoint)
  }
  state
}

# Dépôt WP publié minimal (seul _quarto.yml est lu par la déclaration).
local_wp_root <- function(site_path = "2025/23/v1", env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  write_quarto_yml(dir, list(
    ofce_wp = TRUE, annee = 2025L, wp = 23L, version = "v1",
    website = list(`site-path` = site_path)
  ))
  dir
}

# Remplace le réseau ; `manifest` : liste R, texte, ou condition d'erreur.
local_declaration_mocks <- function(fake, manifest = test_manifest(), ftp = "success",
                                    token = "jeton", env = parent.frame()) {
  read_urls <- character()
  local_mocked_bindings(
    wait_workflow_run = function(run, ...) list(status = ftp, url = "https://github.com/run/1"),
    manifest_read_url = function(url) {
      read_urls <<- c(read_urls, url)
      if (inherits(manifest, "condition")) stop(manifest)
      if (is.character(manifest)) manifest else manifest_text(manifest)
    },
    github_token = function() token,
    contentdb_api = fake$api,
    declaration_can_validate = function() TRUE,
    .env = env
  )
  invisible(function() read_urls)
}

put_declaration <- function(put) {
  txt <- rawToChar(jsonlite::base64_dec(put$body$content))
  Encoding(txt) <- "UTF-8"
  txt
}

skip_if_no_jsonvalidate <- function() {
  skip_if_not_installed("jsonvalidate")
}

# ---- Premier déploiement (S1, S4) ---------------------------------------------

test_that("un WP jamais déclaré est déclaré sous l'année de date_published (S1)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb()
  urls <- local_declaration_mocks(fake)

  status <- suppressMessages(declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "declared")
  expect_equal(urls(), "https://www.ofce.fr/wp/2025/23/v1/manifest.json")
  expect_length(fake$puts, 1L)
  put <- fake$puts[[1]]
  expect_equal(put$path, "registry/2025/ofce-wp-2025-23-fr.json")
  expect_null(put$body$sha)
  expect_equal(put$body$branch, "main")
  expect_equal(put$body$message, "Declare ofce-wp-2025-23-fr")
  decl <- jsonlite::parse_json(put_declaration(put))
  expect_named(decl, c("id", "manifest_url", "pdf_url", "declared_at", "declared_by", "status"))
  expect_equal(decl$id, "ofce-wp-2025-23-fr")
  expect_equal(decl$manifest_url, "https://www.ofce.fr/wp/2025/23/v1/manifest.json")
  expect_equal(decl$pdf_url, "https://www.ofce.fr/wp/2025/23/v1/OFCEWP2025-23.pdf")
  expect_equal(decl$declared_by, "leopedemay")
  expect_equal(decl$status, "published")
  expect_match(decl$declared_at, "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
})

test_that("un PB publié en série ife est déclaré à son adresse unique (S4)", {
  skip_if_no_jsonvalidate()
  root <- withr::local_tempdir()
  write_quarto_yml(root, list(ofce_pb = TRUE, pb = 12L, website = list(`site-path` = "ife/12")))
  fake <- fake_contentdb()
  m <- test_manifest(
    id = "ife-pb-2026-12-fr", institution = "ife", type = "policy-brief",
    date_published = "2026-03-02", date_modified = "2026-03-02",
    url = "https://www.ofce.fr/pb/ife/12/", pdf = "https://www.ofce.fr/pb/ife/12/IFEPB12.pdf"
  )
  urls <- local_declaration_mocks(fake, manifest = m)

  status <- suppressMessages(declare_after_deploy(root, "pb", run = NULL))

  expect_equal(status, "declared")
  expect_equal(urls(), "https://www.ofce.fr/pb/ife/12/manifest.json")
  expect_equal(fake$puts[[1]]$path, "registry/2026/ife-pb-2026-12-fr.json")
})

test_that("pdf null dans le manifeste donne pdf_url null", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake, manifest = test_manifest(pdf = NULL))

  suppressMessages(declare_after_deploy(root, "wp", run = NULL))

  expect_match(put_declaration(fake$puts[[1]]), '"pdf_url": null', fixed = TRUE)
})

# ---- Format (CA1, CA5) ---------------------------------------------------------

test_that("le JSON de la déclaration a le format des fichiers du journal et passe check_registry()", {
  skip_if_no_jsonvalidate()
  decl <- declaration_build(
    test_manifest(id = "ofce-wp-2026-6-fr", pdf = "https://www.ofce.fr/wp/2026/6/v0/OFCEWP2026-6.pdf"),
    manifest_url = "https://www.ofce.fr/wp/2026/6/v0/manifest.json",
    login = "leopedemay",
    now = as.POSIXct("2026-11-18 10:37:41", tz = "UTC")
  )
  # Fichier réel du journal (contentdb, registry/2026/ofce-wp-2026-6-fr.json).
  expected <- paste0(
    "{\n",
    "  \"id\": \"ofce-wp-2026-6-fr\",\n",
    "  \"manifest_url\": \"https://www.ofce.fr/wp/2026/6/v0/manifest.json\",\n",
    "  \"pdf_url\": \"https://www.ofce.fr/wp/2026/6/v0/OFCEWP2026-6.pdf\",\n",
    "  \"declared_at\": \"2026-11-18T10:37:41Z\",\n",
    "  \"declared_by\": \"leopedemay\",\n",
    "  \"status\": \"published\"\n",
    "}\n"
  )
  expect_identical(declaration_json(decl), expected)

  root <- withr::local_tempdir()
  fs::dir_create(fs::path(root, "registry", "2026"))
  writeLines(declaration_json(decl), fs::path(root, "registry", "2026", "ofce-wp-2026-6-fr.json"),
             sep = "")
  expect_true(check_registry(root)$valid)
})

# ---- Nouvelle version (S2) -----------------------------------------------------

test_that("une nouvelle version modifie le fichier existant sans le déplacer (S2)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  old <- list(
    id = "ofce-wp-2025-23-fr",
    manifest_url = "https://www.ofce.fr/wp/2025/23/v0/manifest.json",
    pdf_url = "https://www.ofce.fr/wp/2025/23/v0/OFCEWP2025-23.pdf",
    declared_at = "2025-10-24T08:00:00Z", declared_by = "xtimbeau", status = "published"
  )
  fake <- fake_contentdb(files = list("registry/2025/ofce-wp-2025-23-fr.json" = old))
  # date_published passée en 2027 : le dossier d'année ne change pas.
  local_declaration_mocks(
    fake, manifest = test_manifest(date_published = "2027-01-05", date_modified = "2027-01-05"))

  status <- suppressMessages(declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "declared")
  put <- fake$puts[[1]]
  expect_equal(put$path, "registry/2025/ofce-wp-2025-23-fr.json")
  expect_equal(put$body$sha, "sha-registry/2025/ofce-wp-2025-23-fr.json")
  decl <- jsonlite::parse_json(put_declaration(put))
  expect_equal(decl$manifest_url, "https://www.ofce.fr/wp/2025/23/v1/manifest.json")
  expect_equal(decl$pdf_url, "https://www.ofce.fr/wp/2025/23/v1/OFCEWP2025-23.pdf")
  expect_equal(decl$declared_by, "leopedemay")
})

# ---- Déjà déclaré, retiré (S3, S5) ---------------------------------------------

declared_v1 <- function(...) {
  utils::modifyList(list(
    id = "ofce-wp-2025-23-fr",
    manifest_url = "https://www.ofce.fr/wp/2025/23/v1/manifest.json",
    pdf_url = "https://www.ofce.fr/wp/2025/23/v1/OFCEWP2025-23.pdf",
    declared_at = "2025-10-24T08:00:00Z", declared_by = "xtimbeau", status = "published"
  ), list(...))
}

test_that("un redéploiement de la même version ne fait aucun commit (S3)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(files = list("registry/2025/ofce-wp-2025-23-fr.json" = declared_v1()))
  local_declaration_mocks(fake)

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "d\u00e9j\u00e0 d\u00e9clar\u00e9"
  )
  expect_equal(status, "unchanged")
  expect_length(fake$puts, 0L)
})

test_that("même manifest_url mais pdf_url différent : nouvelle déclaration", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(files = list(
    "registry/2025/ofce-wp-2025-23-fr.json" = declared_v1(pdf_url = "https://www.ofce.fr/wp/2025/23/v1/ancien.pdf")
  ))
  local_declaration_mocks(fake)

  status <- suppressMessages(declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "declared")
  expect_length(fake$puts, 1L)
})

test_that("un contenu retiré n'est pas republié (S5)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(files = list(
    "registry/2025/ofce-wp-2025-23-fr.json" = declared_v1(
      manifest_url = "https://www.ofce.fr/wp/2025/23/v0/manifest.json", status = "retired")
  ))
  local_declaration_mocks(fake)

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "retir\u00e9"
  )
  expect_equal(status, "retired")
  expect_length(fake$puts, 0L)
})

# ---- Rien n'est déclaré (S6, S7) -----------------------------------------------

test_that("un FTP en échec ne déclare rien et n'appelle pas contentdb (S7)", {
  root <- local_wp_root()
  fake <- fake_contentdb()
  urls <- local_declaration_mocks(fake, ftp = "failure")

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "en \u00e9chec"
  )
  expect_equal(status, "ftp_failed")
  expect_length(fake$calls, 0L)
  expect_length(urls(), 0L)
})

test_that("un FTP non terminé ne déclare rien", {
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake, ftp = "timeout")

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "non termin\u00e9"
  )
  expect_equal(status, "ftp_unfinished")
  expect_length(fake$calls, 0L)
})

test_that("un manifeste publié invalide n'est pas déclaré et ses erreurs s'affichent (S6)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake, manifest = test_manifest(lang = "de"))

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "manifest_invalid")
  expect_true(any(grepl("Manifeste publi\u00e9 invalide", out)))
  expect_true(any(grepl("lang", out)))
  expect_length(fake$puts, 0L)
})

test_that("sans jsonvalidate, rien n'est déclaré", {
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake)
  local_mocked_bindings(declaration_can_validate = function() FALSE)

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "jsonvalidate"
  )
  expect_equal(status, "not_declared")
  expect_length(fake$puts, 0L)
})

test_that("un manifeste injoignable n'est pas déclaré, sans erreur R", {
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake, manifest = simpleError("HTTP 404"))

  expect_message(
    status <- declare_after_deploy(root, "wp", run = NULL),
    "manifeste injoignable"
  )
  expect_equal(status, "not_declared")
  expect_length(fake$puts, 0L)
})

# ---- Déclaration impossible (S8, D7) -------------------------------------------

expect_committable_warning <- function(out, path = "registry/2025/ofce-wp-2025-23-fr.json") {
  out <- paste(out, collapse = "")
  expect_match(out, "Contenu non d\u00e9clar\u00e9 dans la base", fixed = TRUE)
  expect_match(out, path, fixed = TRUE)
  json <- regmatches(out, regexpr("\\{\n.*\n\\}", out))
  expect_length(json, 1L)
  json
}

test_that("sans droit d'écriture, l'avertissement affiche un JSON à committer (S8)", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(put_status = 403L)
  local_declaration_mocks(fake)

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  expect_match(paste(out, collapse = ""), "pas de droit d'\u00e9criture", fixed = TRUE)
  json <- expect_committable_warning(out)
  # Committé tel quel, il passe le contrôle du journal.
  reg <- withr::local_tempdir()
  fs::dir_create(fs::path(reg, "registry", "2025"))
  writeLines(json, fs::path(reg, "registry", "2025", "ofce-wp-2025-23-fr.json"))
  expect_true(check_registry(reg)$valid)
})

test_that("un 404 à l'écriture est traité comme un manque de droit", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(put_status = 404L)
  local_declaration_mocks(fake)

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  expect_match(paste(out, collapse = ""), "pas de droit d'\u00e9criture", fixed = TRUE)
})

test_that("une erreur réseau pendant l'écriture affiche aussi le JSON, sans erreur R", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake)
  api <- fake$api
  local_mocked_bindings(contentdb_api = function(method, endpoint, ...) {
    if (method == "PUT") stop("Could not resolve host: api.github.com")
    api(method, endpoint, ...)
  })

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  expect_match(paste(out, collapse = ""), "Could not resolve host", fixed = TRUE)
  json <- expect_committable_warning(out)
  expect_match(json, "leopedemay", fixed = TRUE)
})

test_that("sans jeton, l'avertissement affiche la déclaration avec un login à compléter", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb()
  local_declaration_mocks(fake, token = "")

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  json <- expect_committable_warning(out)
  expect_match(json, "<votre-login-github>", fixed = TRUE)
  expect_length(fake$calls, 0L)
})

test_that("un conflit d'écriture relit le journal puis réussit en un seul commit", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(put_status = c(409L, 201L))
  local_declaration_mocks(fake)

  status <- suppressMessages(declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "declared")
  expect_length(fake$puts, 2L)
  expect_equal(sum(grepl("git/trees", fake$calls)), 2L)
})

test_that("deux conflits de suite abandonnent avec le JSON à committer", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(put_status = c(409L, 409L))
  local_declaration_mocks(fake)

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  expect_committable_warning(out)
})

test_that("un login introuvable n'écrit rien et affiche le JSON", {
  skip_if_no_jsonvalidate()
  root <- local_wp_root()
  fake <- fake_contentdb(user_status = 401L)
  local_declaration_mocks(fake)

  out <- capture_messages(status <- declare_after_deploy(root, "wp", run = NULL))

  expect_equal(status, "not_declared")
  expect_committable_warning(out)
  expect_length(fake$puts, 0L)
})

test_that("l'avertissement affiche un JSON avec accolades sans erreur cli", {
  decl <- list(id = "ofce-wp-2025-23-fr", manifest_url = "https://x/{y}/manifest.json",
               pdf_url = NULL, declared_at = "2026-01-01T00:00:00Z",
               declared_by = "a", status = "published")
  expect_no_error(out <- capture_messages(
    declaration_warn("registry/2025/{x}.json", decl, reason = "motif {z}")
  ))
  out <- paste(out, collapse = "")
  expect_match(out, "https://x/{y}/manifest.json", fixed = TRUE)
  expect_match(out, "motif {z}", fixed = TRUE)
})

# ---- Attente du workflow FTP ---------------------------------------------------

run_ref <- function(id = "42") {
  workflow_run_ref("ofce", "wp-test", "ftp_deploy.yml",
                   as.POSIXct("2026-11-30 10:00:00", tz = "UTC"), id = id)
}

test_that("wait_workflow_run() renvoie success à la fin d'un run réussi", {
  calls <- 0L
  local_mocked_bindings(
    github_token = function() "jeton",
    contentdb_api = function(method, endpoint, ...) {
      calls <<- calls + 1L
      expect_equal(endpoint, "/repos/ofce/wp-test/actions/runs/42")
      done <- calls >= 2L
      list(status = 200L, body = list(
        status = if (done) "completed" else "in_progress",
        conclusion = if (done) "success" else NULL,
        html_url = "https://github.com/ofce/wp-test/actions/runs/42"
      ))
    }
  )
  res <- suppressMessages(wait_workflow_run(run_ref(), interval = 0))
  expect_equal(res$status, "success")
  expect_equal(res$url, "https://github.com/ofce/wp-test/actions/runs/42")
  expect_equal(calls, 2L)
})

test_that("wait_workflow_run() renvoie failure pour un run en échec", {
  local_mocked_bindings(
    github_token = function() "jeton",
    contentdb_api = function(...) list(status = 200L, body = list(
      status = "completed", conclusion = "failure", html_url = "u"))
  )
  expect_equal(suppressMessages(wait_workflow_run(run_ref(), interval = 0))$status, "failure")
})

test_that("wait_workflow_run() retrouve le run sans identifiant", {
  local_mocked_bindings(
    github_token = function() "jeton",
    contentdb_api = function(method, endpoint, ...) {
      if (grepl("/actions/workflows/ftp_deploy.yml/runs", endpoint, fixed = TRUE)) {
        expect_match(endpoint, "event=workflow_dispatch", fixed = TRUE)
        expect_match(endpoint, "created=%3E%3D2026-11-30T09:59:00Z", fixed = TRUE)
        return(list(status = 200L, body = list(workflow_runs = list(
          list(id = 8, created_at = "2026-11-30T10:00:09Z"),
          list(id = 7, created_at = "2026-11-30T10:00:03Z")
        ))))
      }
      expect_equal(endpoint, "/repos/ofce/wp-test/actions/runs/7")
      list(status = 200L, body = list(status = "completed", conclusion = "success", html_url = "u"))
    }
  )
  expect_equal(suppressMessages(wait_workflow_run(run_ref(id = NULL), interval = 0))$status,
               "success")
})

test_that("wait_workflow_run() s'arrête au délai : timeout, ou unknown sans run", {
  local_mocked_bindings(
    github_token = function() "jeton",
    contentdb_api = function(method, endpoint, ...) {
      if (grepl("/runs?", endpoint, fixed = TRUE))
        return(list(status = 200L, body = list(workflow_runs = list())))
      list(status = 200L, body = list(status = "queued", html_url = "u"))
    }
  )
  expect_equal(suppressMessages(wait_workflow_run(run_ref(), timeout = 0, interval = 0))$status,
               "timeout")
  expect_equal(suppressMessages(
    wait_workflow_run(run_ref(id = NULL), timeout = 0, interval = 0))$status, "unknown")
})

test_that("wait_workflow_run() sans run déclenché renvoie unknown", {
  expect_equal(wait_workflow_run(NULL)$status, "unknown")
})

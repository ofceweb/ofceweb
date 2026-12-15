skip_if_not_installed("jsonvalidate")

# Journaux et manifestes d'essai : helper-collect_contents.R.

online_url <- "https://www.ofce.fr/data/contents.json"

# Remplace le téléchargement de la base en ligne : `online` est une liste
# d'enregistrements (servie en JSON), un texte brut, "404" (absente) ou une
# erreur (message). Enregistre le code de sortie demandé.
local_ci <- function(online = "404", env = parent.frame()) {
  exit <- new.env()
  local_mocked_bindings(
    collect_fetch_previous = function(url, dest) {
      if (identical(online, "404")) return(list(absent = TRUE))
      if (inherits(online, "condition")) return(list(error = conditionMessage(online)))
      writeLines(if (is.character(online)) online else as_json(online), dest, useBytes = TRUE)
      list(path = dest)
    },
    collect_ci_exit = function(status) {
      exit$status <- status
      rlang::abort("sortie de la CI", class = "test_ci_exit")
    },
    .env = env
  )
  exit
}

run_ci <- function(root, url = online_url) {
  out <- file.path(root, "contents.json")
  res <- tryCatch(
    suppressMessages(collect_contents_ci(root, url, out)),
    test_ci_exit = function(e) NULL
  )
  list(res = res, out = out)
}

test_that("S9, CA4 : la base en ligne sert de base précédente, le passage réussit", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())
  online <- list(collect_record(manifest("ofce-wp-2026-6-fr"), "published",
                                murl("ofce-wp-2026-6-fr"), "2026-11-01T06:00:00Z"))
  exit <- local_ci(online)

  run <- run_ci(root)

  expect_null(exit$status)
  expect_true(file.exists(run$out))
  expect_anomaly(run$res, "manifest_unreachable", "ofce-wp-2026-6-fr", "l'enregistrement précédent est conservé")
  base <- jsonlite::read_json(run$out)
  expect_equal(vapply(base, function(r) r$id, ""), "ofce-wp-2026-6-fr")
  expect_equal(base[[1]]$collected_at, "2026-11-01T06:00:00Z")
})

test_that("S10, CA5 : une base en ligne illisible arrête le passage sans écrire", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())

  for (online in list('[{"id": "ofce-wp-2026-6-fr", ', list(list(title = "sans id")))) {
    exit <- local_ci(online)
    run <- run_ci(root)
    expect_equal(exit$status, 1L)
    expect_false(file.exists(run$out))
  }
})

test_that("S10 : le message nomme l'adresse de la base illisible et le déblocage", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())
  local_ci("pas du JSON")
  msgs <- capture_messages(
    tryCatch(collect_contents_ci(root, online_url, file.path(root, "contents.json")), test_ci_exit = function(e) NULL)
  )
  danger <- grep("non publiée", msgs, value = TRUE)
  expect_length(danger, 1L)
  expect_match(danger, online_url, fixed = TRUE)
  expect_match(danger, "remettez à sa place la dernière sauvegarde", fixed = TRUE)
})

test_that("CA5 : une erreur de téléchargement autre que 404 arrête le passage avant la collecte", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  collected <- FALSE
  local_mocked_bindings(collect_contents = function(...) {
    collected <<- TRUE
    stop("ne doit pas être appelée")
  })
  exit <- local_ci(simpleError("HTTP 500 Internal Server Error."))

  run <- run_ci(root)

  expect_equal(exit$status, 1L)
  expect_false(collected)
  expect_false(file.exists(run$out))
})

test_that("S8 : une base en ligne absente, ou aucune adresse, donne une collecte sans base précédente", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(stats::setNames(list(manifest("ofce-wp-2026-6-fr")), murl("ofce-wp-2026-6-fr")))

  for (url in list(online_url, "", NULL)) {
    exit <- local_ci("404")
    run <- run_ci(root, url)
    expect_null(exit$status)
    expect_true(file.exists(run$out))
    expect_false("previous_invalid" %in% run$res$anomalies$type)
    unlink(run$out)
  }
})

test_that("S11 : une déclaration refusée n'arrête pas le passage", {
  bad <- declaration("ofce-wp-2026-7-fr", status = "publie")
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr"), bad))
  local_site(stats::setNames(list(manifest("ofce-wp-2026-6-fr")), murl("ofce-wp-2026-6-fr")))
  exit <- local_ci("404")

  run <- run_ci(root)

  expect_null(exit$status)
  expect_anomaly(run$res, "declaration_invalid", "ofce-wp-2026-7-fr")
  expect_equal(vapply(jsonlite::read_json(run$out), function(r) r$id, ""), "ofce-wp-2026-6-fr")
})

test_that("cas limite : un journal vide écrit une base vide", {
  root <- local_journal()
  local_site(list())
  exit <- local_ci("404")

  run <- run_ci(root)

  expect_null(exit$status)
  expect_equal(trimws(readLines(run$out)), "[]")
})

test_that("cas limite : un dossier sans registry/ arrête par une erreur, sans écrire", {
  root <- withr::local_tempdir()
  exit <- local_ci("404")
  out <- file.path(root, "contents.json")

  expect_error(suppressMessages(collect_contents_ci(root, online_url, out)), class = "ofceweb_registry_not_found")
  expect_null(exit$status)
  expect_false(file.exists(out))
})

# --- collect_fetch_previous() ------------------------------------------------

test_that("collect_fetch_previous : 200 écrit le fichier, 404 vaut absente, 500 et délai sont des erreurs", {
  dest <- withr::local_tempfile(fileext = ".json")

  httr2::local_mocked_responses(function(req) httr2::response(200, body = charToRaw("[]")))
  expect_equal(collect_fetch_previous(online_url, dest), list(path = dest))
  expect_equal(readLines(dest, warn = FALSE), "[]")

  httr2::local_mocked_responses(function(req) httr2::response(404))
  expect_equal(collect_fetch_previous(online_url, dest), list(absent = TRUE))

  httr2::local_mocked_responses(function(req) httr2::response(500))
  expect_match(collect_fetch_previous(online_url, dest)$error, "500")

  httr2::local_mocked_responses(function(req) stop("Timeout was reached"))
  expect_match(collect_fetch_previous(online_url, dest)$error, "Timeout")
})

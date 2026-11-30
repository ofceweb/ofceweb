# deploy_wp() must resynchronize the FTP GitHub variable that the workflow it
# is about to trigger relies on (FTP_SERVER_DIR for production,
# FTP_STAGING_DIR for FTP staging) from whatever _quarto.yml currently says --
# not whatever setup_wp()/wp_version_up() last wrote -- so a manual edit to
# `version`/`website.site-path` (or a merge) doesn't silently deploy to a
# stale FTP directory. See R/deploy_wp.R + sync_ftp_dir_var() in
# R/git_utils.R.

test_that("deploy_wp() resyncs FTP_SERVER_DIR from the current site-path before a production deploy", {
  dir <- withr::local_tempdir()
  write_quarto_yml(dir, list(
    ofce_wp = TRUE,
    annee   = 2024L,
    wp      = 12L,
    version = "v2",
    website = list(`site-path` = "2024/12/v2")
  ))
  # Deliberately NOT what wp_version_up()/setup_wp() would have produced for
  # an earlier version -- simulates _quarto.yml having been hand-edited (or
  # merged) since the last time one of those ran.
  jsonlite::write_json(
    list(stage = FALSE, annee = 2024L, wp = 12L),
    fs::path(dir, "manifest.json"),
    auto_unbox = TRUE
  )
  fs::dir_create(fs::path(dir, "_site"))

  gh_vars <- list()
  local_mocked_bindings(
    set_gh_var = function(root, name, value) { gh_vars[[name]] <<- value; invisible(NULL) },
    site2branch = function(...) invisible(NULL),
    push_wp_redirect = function(...) invisible(NULL)
  )

  suppressMessages(deploy_wp(dir, progress = FALSE, trigger = FALSE))

  expect_equal(gh_vars[["FTP_SERVER_DIR"]], "2024/12/v2/")
})

test_that("deploy_wp() resyncs FTP_STAGING_DIR from the current repo/version before an FTP-staging deploy", {
  dir <- withr::local_tempdir()
  write_quarto_yml(dir, list(
    ofce_wp        = TRUE,
    draft          = TRUE,
    version        = "v3",
    `stage-target` = "ftp",
    website        = list(`site-url` = "https://staging.ofce.fr/test-wp/v3/")
  ))
  jsonlite::write_json(
    list(stage = TRUE, `source-repo` = "ofce/test-wp"),
    fs::path(dir, "manifest.json"),
    auto_unbox = TRUE
  )
  fs::dir_create(fs::path(dir, "_site"))

  gh_vars <- list()
  local_mocked_bindings(
    set_gh_var = function(root, name, value) { gh_vars[[name]] <<- value; invisible(NULL) },
    site2branch = function(...) invisible(NULL),
    push_wp_staging_redirect = function(...) invisible(NULL),
    detect_gh_owner = function(root) list(owner = "ofce", repo = "test-wp", org = "ofce")
  )

  suppressMessages(deploy_wp(dir, progress = FALSE, trigger = FALSE))

  expect_equal(gh_vars[["FTP_STAGING_DIR"]], "test-wp/v3/")
})

# Déclaration dans la base des contenus (R/declare_content.R) : seulement en
# production, et seulement quand le workflow FTP est déclenché.

local_wp_deploy_dir <- function(stage, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  yml <- list(ofce_wp = TRUE, annee = 2024L, wp = 12L, version = "v2",
              website = list(`site-path` = "2024/12/v2"))
  if (!isFALSE(stage)) yml <- c(yml, list(draft = TRUE, `stage-target` = "ftp"))
  write_quarto_yml(dir, yml)
  jsonlite::write_json(list(stage = stage, annee = 2024L, wp = 12L, `source-repo` = "ofce/test-wp"),
                       fs::path(dir, "manifest.json"), auto_unbox = TRUE)
  fs::dir_create(fs::path(dir, "_site"))
  dir
}

local_declaration_spy <- function(env = parent.frame()) {
  calls <- list()
  run <- structure(list(id = "1"), class = "ofceweb_workflow_run")
  local_mocked_bindings(
    set_gh_var = function(...) invisible(NULL),
    site2branch = function(...) invisible(run),
    push_wp_redirect = function(...) invisible(NULL),
    push_wp_staging_redirect = function(...) invisible(NULL),
    detect_gh_owner = function(root) list(owner = "ofce", repo = "test-wp", org = "ofce"),
    declare_after_deploy = function(root, kind, run, progress = TRUE) {
      calls[[length(calls) + 1L]] <<- list(kind = kind, run = run)
      invisible("declared")
    },
    .env = env
  )
  function() calls
}

test_that("deploy_wp() déclare un WP publié après le déclenchement du FTP", {
  dir <- local_wp_deploy_dir(stage = FALSE)
  calls <- local_declaration_spy()

  res <- suppressMessages(deploy_wp(dir, progress = FALSE, trigger = TRUE))

  expect_length(calls(), 1L)
  expect_equal(calls()[[1]]$kind, "wp")
  expect_equal(calls()[[1]]$run$id, "1")
  expect_equal(res$id, "1")
})

test_that("deploy_wp(trigger = FALSE) ne déclare rien et le dit", {
  dir <- local_wp_deploy_dir(stage = FALSE)
  calls <- local_declaration_spy()

  expect_message(
    deploy_wp(dir, progress = FALSE, trigger = FALSE),
    "contenu non d\u00e9clar\u00e9"
  )
  expect_length(calls(), 0L)
})

test_that("deploy_wp() ne déclare jamais un déploiement de staging", {
  dir <- local_wp_deploy_dir(stage = TRUE)
  calls <- local_declaration_spy()

  suppressMessages(deploy_wp(dir, progress = FALSE, trigger = TRUE))

  expect_length(calls(), 0L)
})

# L'adresse « disponible » ne s'affiche qu'une fois le résultat du FTP connu :
# après la déclaration, et jamais quand le FTP a échoué.

local_declaration_status <- function(status, env = parent.frame()) {
  run <- structure(list(id = "1"), class = "ofceweb_workflow_run")
  local_mocked_bindings(
    set_gh_var = function(...) invisible(NULL),
    site2branch = function(...) invisible(run),
    push_wp_redirect = function(...) invisible(NULL),
    declare_after_deploy = function(...) {
      cli::cli_text("[d\u00e9claration]")
      invisible(status)
    },
    .env = env
  )
}

test_that("deploy_wp() affiche l'adresse du WP après la déclaration", {
  dir <- local_wp_deploy_dir(stage = FALSE)
  local_declaration_status("declared")
  withr::local_options(cli.width = 300)

  msgs <- capture_messages(deploy_wp(dir, progress = FALSE, trigger = TRUE))

  i_decl <- grep("[d\u00e9claration]", msgs, fixed = TRUE)
  i_url <- grep("WP disponible", msgs, fixed = TRUE)
  expect_length(i_url, 1L)
  expect_lt(i_decl, i_url)
})

test_that("deploy_wp() n'annonce pas le WP disponible quand le FTP a échoué", {
  dir <- local_wp_deploy_dir(stage = FALSE)
  local_declaration_status("ftp_failed")
  withr::local_options(cli.width = 300)

  msgs <- capture_messages(deploy_wp(dir, progress = FALSE, trigger = TRUE))

  expect_false(any(grepl("disponible", msgs, fixed = TRUE)))
  expect_false(any(grepl("URL stable", msgs, fixed = TRUE)))
})

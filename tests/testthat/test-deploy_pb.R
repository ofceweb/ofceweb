# Equivalent of test-deploy_wp.R for deploy_pb() -- see there for the
# rationale (resyncing FTP_SERVER_DIR/FTP_STAGING_DIR from the current
# _quarto.yml right before triggering the relevant FTP workflow).

test_that("deploy_pb() resyncs FTP_SERVER_DIR from the current site-path before a production deploy", {
  dir <- withr::local_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb   = TRUE,
    pb        = 5L,
    pb_series = "ife",
    website   = list(`site-path` = "ife/5")
  ))
  jsonlite::write_json(
    list(stage = FALSE, pb = 5L),
    fs::path(dir, "manifest.json"),
    auto_unbox = TRUE
  )
  fs::dir_create(fs::path(dir, "_site"))

  gh_vars <- list()
  local_mocked_bindings(
    set_gh_var = function(root, name, value) { gh_vars[[name]] <<- value; invisible(NULL) },
    site2branch = function(...) invisible(NULL)
  )

  withr::local_options(cli.width = 300)
  msgs <- capture_messages(deploy_pb(dir, progress = FALSE, trigger = FALSE))

  expect_equal(gh_vars[["FTP_SERVER_DIR"]], "ife/5/")
  # Published PB: a single unversioned address, no redirect page.
  expect_null(gh_vars[["FTP_REDIRECT_DIR"]])
  expect_true(any(grepl("https://www.ofce.fr/pb/ife/5/", msgs, fixed = TRUE)))
})

test_that("deploy_pb() resyncs FTP_STAGING_DIR from the current repo/version before an FTP-staging deploy", {
  dir <- withr::local_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb        = TRUE,
    draft          = TRUE,
    version        = "v3",
    `stage-target` = "ftp",
    website        = list(`site-url` = "https://staging.ofce.fr/test-pb/v3/")
  ))
  jsonlite::write_json(
    list(stage = TRUE, `source-repo` = "ofce/test-pb"),
    fs::path(dir, "manifest.json"),
    auto_unbox = TRUE
  )
  fs::dir_create(fs::path(dir, "_site"))

  gh_vars <- list()
  local_mocked_bindings(
    set_gh_var = function(root, name, value) { gh_vars[[name]] <<- value; invisible(NULL) },
    site2branch = function(...) invisible(NULL),
    push_pb_staging_redirect = function(...) invisible(NULL),
    detect_gh_owner = function(root) list(owner = "ofce", repo = "test-pb", org = "ofce")
  )

  suppressMessages(deploy_pb(dir, progress = FALSE, trigger = FALSE))

  expect_equal(gh_vars[["FTP_STAGING_DIR"]], "test-pb/v3/")
})

# Déclaration dans la base des contenus (R/declare_content.R) : seulement en
# production, et seulement quand le workflow FTP est déclenché.

local_pb_deploy_dir <- function(stage, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  yml <- if (isFALSE(stage)) {
    list(ofce_pb = TRUE, pb = 5L, pb_series = "ife", website = list(`site-path` = "ife/5"))
  } else {
    list(ofce_pb = TRUE, draft = TRUE, version = "v3", `stage-target` = "ftp",
         website = list(`site-url` = "https://staging.ofce.fr/test-pb/v3/"))
  }
  write_quarto_yml(dir, yml)
  jsonlite::write_json(list(stage = stage, pb = 5L, `source-repo` = "ofce/test-pb"),
                       fs::path(dir, "manifest.json"), auto_unbox = TRUE)
  fs::dir_create(fs::path(dir, "_site"))
  dir
}

local_pb_declaration_spy <- function(env = parent.frame()) {
  calls <- list()
  local_mocked_bindings(
    set_gh_var = function(...) invisible(NULL),
    site2branch = function(...) invisible(NULL),
    push_pb_staging_redirect = function(...) invisible(NULL),
    detect_gh_owner = function(root) list(owner = "ofce", repo = "test-pb", org = "ofce"),
    declare_after_deploy = function(root, kind, run, progress = TRUE) {
      calls[[length(calls) + 1L]] <<- kind
      invisible("declared")
    },
    .env = env
  )
  function() calls
}

test_that("deploy_pb() déclare un PB publié après le déclenchement du FTP", {
  dir <- local_pb_deploy_dir(stage = FALSE)
  calls <- local_pb_declaration_spy()

  suppressMessages(deploy_pb(dir, progress = FALSE, trigger = TRUE))

  expect_equal(calls(), list("pb"))
})

test_that("deploy_pb(trigger = FALSE) ne déclare rien et le dit", {
  dir <- local_pb_deploy_dir(stage = FALSE)
  calls <- local_pb_declaration_spy()

  expect_message(
    deploy_pb(dir, progress = FALSE, trigger = FALSE),
    "contenu non d\u00e9clar\u00e9"
  )
  expect_length(calls(), 0L)
})

test_that("deploy_pb() ne déclare jamais un déploiement de staging", {
  dir <- local_pb_deploy_dir(stage = TRUE)
  calls <- local_pb_declaration_spy()

  suppressMessages(deploy_pb(dir, progress = FALSE, trigger = TRUE))

  expect_length(calls(), 0L)
})

# L'adresse « disponible » ne s'affiche qu'une fois le résultat du FTP connu.

test_that("deploy_pb() affiche l'adresse du PB après la déclaration, et pas si le FTP a échoué", {
  for (status in c("declared", "ftp_failed")) {
    dir <- local_pb_deploy_dir(stage = FALSE)
    local_mocked_bindings(
      set_gh_var = function(...) invisible(NULL),
      site2branch = function(...) invisible(NULL),
      declare_after_deploy = function(...) {
        cli::cli_text("[d\u00e9claration]")
        invisible(status)
      }
    )
    withr::local_options(cli.width = 300)

    msgs <- capture_messages(deploy_pb(dir, progress = FALSE, trigger = TRUE))

    i_url <- grep("PB disponible", msgs, fixed = TRUE)
    if (status == "ftp_failed") {
      expect_length(i_url, 0L)
    } else {
      expect_length(i_url, 1L)
      expect_lt(grep("[d\u00e9claration]", msgs, fixed = TRUE), i_url)
    }
  }
})

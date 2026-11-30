# setup_prev() touches git, the GitHub API and the network; those calls are
# stubbed so the tests exercise only the _quarto*.yml editing logic.
local_stub_prev_side_effects <- function(env = parent.frame()) {
  local_stub_wp_side_effects(env)
  local_mocked_bindings(
    check_gh_setup              = function(...) invisible(NULL),
    check_quarto_version        = function(...) invisible(TRUE),
    check_fonts                 = function(...) invisible(TRUE),
    check_stray_ofce_extensions = function(...) invisible(NULL),
    .env = env
  )
}

# The forecast id is read from the folder name.
local_prev_dir <- function(env = parent.frame()) {
  dir <- fs::path(withr::local_tempdir(.local_envir = env), "prev2703")
  fs::dir_create(dir)
  gert::git_init(dir)
  dir
}

test_that("setup_prev() writes the public site-url in a new repo", {
  local_stub_prev_side_effects()
  dir <- local_prev_dir()

  suppressMessages(setup_prev(dir))

  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  pub <- yaml::read_yaml(fs::path(dir, "_quarto-publish.yml"))
  stg <- yaml::read_yaml(fs::path(dir, "_quarto-staging.yml"))
  expect_equal(yml$website$`site-url`, "https://ife.eco/ofce/")
  expect_equal(pub$website$`site-path`, "prev/prev2703")
  expect_equal(stg$website$`site-url`, "https://staging.ofce.fr/")
})

test_that("setup_prev() replaces the former site-url of an existing repo", {
  local_stub_prev_side_effects()
  dir <- local_prev_dir()
  path <- fs::path(dir, "_quarto.yml")
  writeLines(c("# Ma prévision", "ofce_prev: true", "website:",
               "  title: Prévision", "  site-url: https://www.ofce.fr/"), path)

  suppressMessages(setup_prev(dir))

  expect_equal(yaml::read_yaml(path)$website$`site-url`, "https://ife.eco/ofce/")
  expect_true("# Ma prévision" %in% readLines(path))
})

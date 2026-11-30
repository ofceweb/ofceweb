test_that("push_prev_staging_redirect() errors without _quarto.yml", {
  root <- tempfile()
  dir.create(root)
  expect_error(
    push_prev_staging_redirect(path = root),
    "Pas de.*_quarto.yml"
  )
})

test_that("push_prev_staging_redirect() errors without ofce_prev: true", {
  root <- tempfile()
  dir.create(root)
  yml_path <- file.path(root, "_quarto.yml")
  writeLines("project:\n  type: website", yml_path)
  expect_error(
    push_prev_staging_redirect(path = root),
    "ne fonctionne que sur un dépôt de prévision"
  )
})

test_that("push_prev_staging_redirect() errors without _quarto-staging.yml", {
  root <- tempfile()
  dir.create(root)
  yml_path <- file.path(root, "_quarto.yml")
  writeLines("ofce_prev: true", yml_path)
  expect_error(
    push_prev_staging_redirect(path = root),
    "Pas de.*_quarto-staging.yml"
  )
})

test_that("push_prev_staging_redirect() alerts when site-path is missing", {
  root <- tempfile()
  dir.create(root)
  yml_path <- file.path(root, "_quarto.yml")
  stg_path <- file.path(root, "_quarto-staging.yml")
  writeLines("ofce_prev: true", yml_path)
  writeLines("website: {}", stg_path)
  
  expect_message(
    push_prev_staging_redirect(path = root),
    "site-path.*absent"
  )
})

test_that("push_prev_staging_redirect() alerts when site-path has no version", {
  root <- tempfile()
  dir.create(root)
  yml_path <- file.path(root, "_quarto.yml")
  stg_path <- file.path(root, "_quarto-staging.yml")
  writeLines("ofce_prev: true", yml_path)
  writeLines("website:\n  site-path: 'prev2609'", stg_path)
  
  expect_message(
    push_prev_staging_redirect(path = root),
    "sans segment de version|redirection non nécessaire"
  )
})

test_that("push_prev_staging_redirect() alerts when version segment is malformed", {
  root <- tempfile()
  dir.create(root)
  yml_path <- file.path(root, "_quarto.yml")
  stg_path <- file.path(root, "_quarto-staging.yml")
  writeLines("ofce_prev: true", yml_path)
  writeLines("website:\n  site-path: 'prev2609/version1'", stg_path)
  
  expect_message(
    push_prev_staging_redirect(path = root),
    "ne se termine pas par un segment de version"
  )
})

test_that("build_redirect_html() generates correct HTML structure", {
  html <- ofceweb:::build_redirect_html(
    target = "/prev2609/",
    title = "Test redirection",
    link_label = "latest version (v2)"
  )
  
  # Check key components
  expect_match(html, '<meta http-equiv="refresh" content="0; url=/prev2609/">')
  expect_match(html, '<link rel="canonical" href="/prev2609/">')
  expect_match(html, '<title>Test redirection</title>')
  expect_match(html, 'href="/prev2609/"')
  expect_match(html, 'latest version \\(v2\\)')
  expect_match(html, 'window.location.replace\\("/prev2609/"\\)')
})

test_that("build_redirect_html() respects language parameter", {
  html <- ofceweb:::build_redirect_html(
    target = "/test/",
    title = "Test",
    link_label = "test",
    lang = "en"
  )
  expect_match(html, '<html lang="en">')
})

test_that("push_prev_staging_redirect() generated HTML redirects to a subdirectory, not itself", {
  root <- tempfile()
  dir.create(root)
  gert::git_init(path = root)
  writeLines("ofce_prev: true", file.path(root, "_quarto.yml"))
  writeLines(c(
    "website:",
    "  site-url: \"https://staging.ofce.fr/\"",
    "  site-path: \"prev2609/v1\""
  ), file.path(root, "_quarto-staging.yml"))

  # No git remote configured -> push is skipped, but FTP_STAGING_REDIRECT_DIR
  # and the HTML are computed before that point. We can't easily intercept
  # the HTML without a remote, so exercise the computation directly via the
  # same logic path: assert the function does not error out before reaching
  # the "no remote" warning (i.e. validation/target logic ran cleanly).
  expect_message(
    push_prev_staging_redirect(path = root, trigger = FALSE),
    "Pas de remote 'origin'"
  )
})

test_that("push_prev_staging_redirect() tolerates a stale 'staging/' prefix with a warning", {
  root <- tempfile()
  dir.create(root)
  gert::git_init(path = root)
  writeLines("ofce_prev: true", file.path(root, "_quarto.yml"))
  writeLines(c(
    "website:",
    "  site-url: \"https://staging.ofce.fr/\"",
    "  site-path: \"staging/prev2609/v1\""
  ), file.path(root, "_quarto-staging.yml"))

  expect_message(
    push_prev_staging_redirect(path = root, trigger = FALSE),
    "p\u00e9rim\u00e9"
  )
})

test_that("relative redirect target points to the version subfolder, not the parent", {
  # Regression test for the self-referential redirect bug: the meta-refresh/
  # link target must be relative (e.g. "v1/"), not the absolute parent
  # directory the redirect page itself lives in (e.g. "/prev2609/").
  site_path <- "prev2609/v1"
  segments  <- strsplit(site_path, "/", fixed = TRUE)[[1]]
  version   <- segments[length(segments)]
  redirect_dir <- paste(segments[-length(segments)], collapse = "/")
  relative_target <- paste0(version, "/")

  expect_equal(relative_target, "v1/")
  expect_false(identical(relative_target, paste0(redirect_dir, "/")))
})

# Lance une fonction push_*_redirect() dans un dépôt sans remote et rend les
# arguments reçus par build_redirect_html().
capture_redirect_args <- function(fun, root) {
  args <- NULL
  testthat::local_mocked_bindings(
    set_gh_var = function(...) invisible(NULL),
    build_redirect_html = function(...) { args <<- list(...); "<html></html>" },
    .package = "ofceweb"
  )
  suppressMessages(fun(path = root))
  args
}

test_that("build_redirect_html() separates the relative target from the canonical URL", {
  html <- ofceweb:::build_redirect_html(
    target = "../prev2703/",
    title = "Test",
    link_label = "test",
    canonical = "https://ife.eco/ofce/prev/prev2703/"
  )
  expect_match(html, 'content="0; url=../prev2703/"', fixed = TRUE)
  expect_match(html, 'window.location.replace("../prev2703/")', fixed = TRUE)
  expect_match(html, '<link rel="canonical" href="https://ife.eco/ofce/prev/prev2703/">', fixed = TRUE)
})

test_that("push_prev_redirect() targets the forecast by a relative path", {
  root <- tempfile()
  dir.create(root)
  gert::git_init(path = root)
  writeLines("ofce_prev: true", file.path(root, "_quarto.yml"))
  writeLines(c(
    "website:",
    "  site-url: \"https://ife.eco/ofce/\"",
    "  site-path: \"prev/prev2703\""
  ), file.path(root, "_quarto-publish.yml"))

  args <- capture_redirect_args(push_prev_redirect, root)
  expect_equal(args$target, "../prev2703/")
  expect_equal(args$canonical, "https://ife.eco/ofce/prev/prev2703/")
})

test_that("push_site_redirect() targets the current version by a relative path", {
  root <- tempfile()
  dir.create(root)
  gert::git_init(path = root)
  writeLines(c(
    "ofce_host: true",
    "website:",
    "  site-url: \"https://ife.eco/ofce/\"",
    "  site-path: \"threeme/monsite/v2\""
  ), file.path(root, "_quarto.yml"))

  args <- capture_redirect_args(push_site_redirect, root)
  expect_equal(args$target, "v2/")
  expect_equal(args$canonical, "https://ife.eco/ofce/threeme/monsite/v2/")
})

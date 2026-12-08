# setup_pb() touches git, the GitHub API, and (via ofce::setup_quarto()) the
# network; those calls are stubbed so the tests exercise only the
# _quarto.yml editing logic, mirroring local_stub_wp_side_effects() in
# helper-repo-fixtures.R.
local_stub_pb_side_effects <- function(env = parent.frame()) {
  local_mocked_bindings(
    init_gh_pages_branch   = function(...) invisible(NULL),
    set_gh_var             = function(...) invisible(NULL),
    sync_pb_registry_state = function(...) stop("registry lookup stubbed out for this test"),
    fetch_pb_series_index  = function(...) pb_test_series_index(),
    # setup_pb() aborts if the installed ofce package is below its minimum
    # version (checked right before ofce::setup_quarto()); stubbed out so
    # tests don't depend on whatever ofce version happens to be installed.
    check_ofce_version    = function(...) invisible(TRUE),
    # quarto-ife lookup and install (git ls-remote, quarto add) need the network.
    update_quarto_ife     = function(...) invisible(NULL),
    .env = env
  )
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(name = character(), url = character()),
    .package = "gert",
    .env = env
  )
  local_mocked_bindings(
    setup_quarto = function(...) invisible(NULL),
    .package = "ofce",
    .env = env
  )
}

build_pb_repo <- function(dir, pb = 3L) {
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = pb,
    lang    = "fr",
    version = "v0",
    website = list(
      title       = "Un PB",
      `site-url`  = "https://www.ofce.fr/",
      `site-path` = sprintf("%d/v0", pb)
    )
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Un PB")
  invisible(dir)
}

# Minimal published-PB repo carrying a legacy zero-padded site-path.
build_legacy_padded_pb_repo <- function(dir, pb = 7L) {
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = pb,
    lang    = "fr",
    version = "v0",
    website = list(
      title       = "Un PB hérité",
      `site-url`  = "https://www.ofce.fr/",
      `site-path` = sprintf("%03d/v0", pb)
    )
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Un PB hérité")
  invisible(dir)
}

# Minimal draft (unpublished, pb = NULL) PB repo -- used to exercise the
# stage-target "auto" resolution and the draft website.site-url computation.
build_draft_pb_repo <- function(dir) {
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    lang    = "fr"
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Brouillon")
  invisible(dir)
}

test_that("setup_pb() computes citation.issue/citation.url and stable_url for a published PB", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  build_pb_repo(dir, pb = 5L)

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$citation$issue, "5")
  expect_equal(yml$citation$url, "https://www.ofce.fr/pb/5/")
  # stable_url mirrors citation.url as a top-level key.
  expect_equal(yml$stable_url, "https://www.ofce.fr/pb/5/")
  # nb: read by the pb extension to tell a published PB from a draft.
  expect_equal(yml$nb, 5L)
})

test_that("setup_pb() drops the version of a PB once published and deploys it without a version segment", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  build_pb_repo(dir, pb = 5L) # legacy published repo: version v0, site-path 5/v0

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_null(yml$version)
  expect_equal(yml$website$`site-path`, "5")
  expect_equal(yml$pb_series, "ofce") # absent key made explicit
})

test_that("setup_pb() derives site-path, PDF name, citation and FTP variables from the ife series", {
  local_stub_pb_side_effects()
  gh_vars <- list()
  local_mocked_bindings(
    set_gh_var = function(root, name, value, ...) {
      gh_vars[[name]] <<- value
      invisible(list(ok = TRUE, message = ""))
    }
  )
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb   = TRUE,
    pb        = 12L,
    pb_series = "ife",
    lang      = "fr",
    version   = "v3",
    citation  = list(`container-title` = "Policy Brief de l'OFCE")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-typst:",
    "    output-file: IFEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))
  yml     <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))

  expect_equal(yml$website$`site-path`, "ife/12")
  expect_null(yml$version)
  expect_equal(yml$nb, 12L)
  expect_equal(yml$citation$url, "https://www.ofce.fr/pb/ife/12/")
  expect_equal(yml$citation$issue, "12")
  expect_equal(yml$citation$`container-title`, "Policy Brief de l'IFE")
  expect_equal(idx_yml$format$`pb-typst`$`output-file`, "IFEPB12.pdf")
  expect_equal(gh_vars[["FTP_SERVER_DIR"]], "ife/12/")
  expect_null(gh_vars[["FTP_REDIRECT_DIR"]])
  expect_null(gh_vars[["FTP_STAGING_DIR"]])
})

test_that("setup_pb() names an ife draft PDF {draft-prefix}-{repo}-{version}.pdf and removes nb", {
  local_stub_pb_side_effects()
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(
      name = "origin",
      url  = "https://github.com/ofce/pb-csskvv-chn.git"
    ),
    .package = "gert"
  )
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb   = TRUE,
    pb_series = "ife",
    nb        = 3L,
    lang      = "fr",
    version   = "v1"
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-typst:",
    "    output-file: IFEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))
  yml     <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))

  expect_equal(idx_yml$format$`pb-typst`$`output-file`, "ife-draft-pb-csskvv-chn-v1.pdf")
  expect_equal(yml$version, "v1") # a draft keeps its version
  expect_null(yml$nb)
  expect_equal(yml$citation$`container-title`, "Policy Brief de l'IFE")
})

test_that("setup_pb() leaves series-derived fields alone when pb/index.json is unreachable", {
  local_stub_pb_side_effects()
  local_mocked_bindings(fetch_pb_series_index = function(...) NULL)
  withr::local_options(cli.width = 300)
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb   = TRUE,
    pb        = 12L,
    pb_series = "ife",
    lang      = "fr",
    website   = list(`site-path` = "ife/12")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-typst:",
    "    output-file: IFEPB12.pdf"
  ))

  msgs <- capture_messages(setup_pb(dir))
  yml     <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))

  expect_true(any(grepl("Index des séries PB inaccessible", msgs)))
  expect_equal(yml$website$`site-path`, "ife/12")
  expect_equal(yml$citation$url, "https://www.ofce.fr/pb/ife/12/")
  expect_equal(idx_yml$format$`pb-typst`$`output-file`, "IFEPB12.pdf")
})

test_that("setup_pb() warns that versionning is obsolete", {
  local_stub_pb_side_effects()
  withr::local_options(cli.width = 300)
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  msgs <- capture_messages(setup_pb(dir, versionning = TRUE))
  expect_true(any(grepl("versionning", msgs)))
})

test_that("setup_pb() does not set citation.issue/url/stable_url for a draft (pb = NULL)", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = NULL,
    lang    = "fr",
    website = list(title = "Un brouillon PB")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Un brouillon PB")

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_null(yml$pb)
  expect_null(yml$citation$issue)
  expect_null(yml$citation$url)
  expect_null(yml$stable_url)
})

test_that("setup_pb() rewrites a legacy zero-padded site-path to the unpadded form", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  build_legacy_padded_pb_repo(dir, pb = 7L)

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$website$`site-path`, "7")
  expect_equal(yml$citation$url, "https://www.ofce.fr/pb/7/")
  expect_equal(yml$citation$issue, "7")
  expect_equal(yml$stable_url, "https://www.ofce.fr/pb/7/")
})

test_that("setup_pb() computes a missing site-path from an existing pb, without re-passing pb", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 4L,
    lang    = "fr",
    website = list(title = "Sans site-path")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Sans site-path")

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$website$`site-path`, "4")
  expect_equal(yml$website$`site-url`, "https://www.ofce.fr/")
})

test_that("setup_pb() warns that the deployment URL changes when the site-path is rewritten", {
  local_stub_pb_side_effects()
  withr::local_options(cli.width = 300)
  dir <- local_git_tempdir()
  build_legacy_padded_pb_repo(dir, pb = 7L)

  msgs <- capture_messages(setup_pb(dir))

  expect_true(any(grepl("site-path modifi", msgs)))
  expect_true(any(grepl("URL diff", msgs)))
  expect_true(any(grepl("007/v0", msgs, fixed = TRUE)))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  expect_equal(yml$website$`site-path`, "7")
})

test_that("setup_pb() does not warn when the site-path is already up to date", {
  local_stub_pb_side_effects()
  withr::local_options(cli.width = 300)
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 7L,
    lang    = "fr",
    website = list(title = "Un PB", `site-url` = "https://www.ofce.fr/", `site-path` = "7")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Un PB")

  msgs <- capture_messages(setup_pb(dir))

  expect_false(any(grepl("site-path modifi", msgs)))
})

test_that("setup_pb() installs Quarto extensions via ofce::setup_quarto()", {
  calls <- list()
  local_mocked_bindings(
    init_gh_pages_branch   = function(...) invisible(NULL),
    set_gh_var             = function(...) invisible(NULL),
    sync_pb_registry_state = function(...) stop("registry lookup stubbed out for this test"),
    fetch_pb_series_index  = function(...) pb_test_series_index(),
    update_quarto_ife     = function(...) invisible(NULL),
    check_ofce_version     = function(...) invisible(TRUE)
  )
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(name = character(), url = character()),
    .package = "gert"
  )
  local_mocked_bindings(
    setup_quarto = function(dir, ...) { calls[[length(calls) + 1L]] <<- dir; invisible(NULL) },
    .package = "ofce"
  )
  dir <- local_git_tempdir()
  build_pb_repo(dir)

  suppressMessages(setup_pb(dir))

  expect_length(calls, 1L)
  expect_equal(fs::path_norm(calls[[1L]]), fs::path_norm(dir))
})

test_that("setup_pb() lets a confirmed registry entry override the existing _quarto.yml values", {
  local_mocked_bindings(
    init_gh_pages_branch = function(...) invisible(NULL),
    set_gh_var            = function(...) invisible(NULL),
    fetch_pb_series_index = function(...) pb_test_series_index(),
    fetch_pb_entries      = function(...) list(
      list(pb = 4L, type = "repo", `source-repo` = "ofce/pb2026-1")
    ),
    update_quarto_ife     = function(...) invisible(NULL),
    check_ofce_version    = function(...) invisible(TRUE)
  )
  local_mocked_bindings(
    setup_quarto = function(...) invisible(NULL),
    .package = "ofce"
  )
  dir <- local_git_tempdir()
  build_pb_repo(dir, pb = 5L)
  gert::git_init(path = dir)
  gert::git_remote_add(url = "https://github.com/ofce/pb2026-1.git", name = "origin", repo = dir)

  # setup_pb() has no pb= argument: the pre-existing _quarto.yml value
  # (pb = 5L) is deliberately different from the registry entry's pb (4L)
  # -- the registry entry must win.
  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$pb, 4L)
  expect_false(yml$draft)
  expect_equal(yml$website$`site-path`, "4")
  expect_equal(yml$citation$issue, "4")
  expect_equal(yml$stable_url, "https://www.ofce.fr/pb/4/")
})

test_that("setup_pb() does not assume the ofce org when no git remote is configured and gh is not authenticated", {
  local_stub_pb_side_effects()
  local_mocked_bindings(check_gh_login = function(...) invisible(NA_character_))
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  expect_message(setup_pb(dir), "URL GitHub Pages")

  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  expect_equal(yml$`stage-target`, "auto")
  expect_false(identical(yml$website$`site-url`, sprintf("https://ofce.github.io/%s/", fs::path_file(dir))))
})

test_that("setup_pb() uses the authenticated gh account (not 'ofce') for the draft GitHub Pages URL when there is no remote", {
  local_stub_pb_side_effects()
  local_mocked_bindings(check_gh_login = function(...) invisible("someuser"))
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$`stage-target`, "auto")
  expect_equal(yml$website$`site-url`, sprintf("https://someuser.github.io/%s/", fs::path_file(dir)))
})

test_that("setup_pb() resolves stage-target to ftp and skips the GitHub Pages URL when the remote is under the ofce org", {
  local_stub_pb_side_effects()
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(
      name = "origin",
      url  = "https://github.com/ofce/pb-example.git"
    ),
    .package = "gert"
  )
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$`stage-target`, "auto")
  expect_match(yml$website$`site-url`, "^https://staging\\.ofce\\.fr/")
})

test_that("setup_pb() resolves stage-target to gh-pages and uses the real owner for a non-ofce remote", {
  local_stub_pb_side_effects()
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(
      name = "origin",
      url  = "https://github.com/someoneelse/pb-example.git"
    ),
    .package = "gert"
  )
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  suppressMessages(setup_pb(dir))
  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))

  expect_equal(yml$`stage-target`, "auto")
  expect_equal(yml$website$`site-url`, "https://someoneelse.github.io/pb-example/")
})

test_that("setup_pb() comments out pb-pdf (non-blocking warning) when both PDF formats are declared", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf",
    "  pb-typst:",
    "    output-file: OFCEPB-draft-typst.pdf"
  ))

  expect_message(setup_pb(dir), "pb-pdf.*pb-typst|pb-typst.*pb-pdf")

  idx_lines <- readLines(fs::path(dir, "index.qmd"))
  expect_true(any(grepl("# pb-pdf:", idx_lines, fixed = TRUE)))
  expect_true(any(grepl("pb-typst:", idx_lines, fixed = TRUE) & !grepl("#", idx_lines, fixed = TRUE)))
  expect_true(any(grepl("output-file: OFCEPB5.pdf", idx_lines, fixed = TRUE)))

  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))
  links <- idx_yml$`format-links`
  expect_true(any(vapply(links, identical, logical(1L), y = "typst")))
  pdf_link <- links[[which(vapply(links, is.list, logical(1L)))]]
  expect_equal(pdf_link$format, "pb-typst")
  expect_equal(pdf_link$text, "OFCEPB5.pdf")
  expect_equal(pdf_link$icon, "file-pdf")
})

test_that("setup_pb() syncs format-links to the active PDF engine and computed output-file", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 24L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-html: default",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))

  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))
  links <- idx_yml$`format-links`
  expect_true(any(vapply(links, identical, logical(1L), y = "pdf")))
  pdf_link <- links[[which(vapply(links, is.list, logical(1L)))]]
  expect_equal(pdf_link$format, "pb-pdf")
  expect_equal(pdf_link$text, "OFCEPB24.pdf")
  expect_equal(pdf_link$icon, "file-pdf")
})

test_that("setup_pb() adds fig-format: png and warns when rsvg-convert is absent and pb-pdf is the sole format", {
  local_stub_pb_side_effects()
  local_mocked_bindings(check_rsvg_convert = function(...) invisible(FALSE))
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  expect_message(setup_pb(dir), "rsvg-convert")

  idx_lines <- readLines(fs::path(dir, "index.qmd"))
  expect_true(any(grepl("fig-format: png", idx_lines, fixed = TRUE)))
})

test_that("setup_pb() does not touch fig-format when rsvg-convert is present", {
  local_stub_pb_side_effects()
  local_mocked_bindings(check_rsvg_convert = function(...) invisible(TRUE))
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))

  idx_lines <- readLines(fs::path(dir, "index.qmd"))
  expect_false(any(grepl("fig-format", idx_lines, fixed = TRUE)))
})

test_that("setup_pb() leaves a sole pb-typst declaration untouched -- no pb-pdf is added", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-typst:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))

  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))
  expect_null(idx_yml$format$`pb-pdf`)
  expect_equal(idx_yml$format$`pb-typst`$`output-file`, "OFCEPB5.pdf")
})

# Note: unlike setup_wp(), setup_pb() has no "stray format key" comment-out
# pass (e.g. a generic `pdf:`/`html:`/`ofce-pdf:` key alongside pb-pdf/
# pb-typst) -- there is no `is_stray_pdf_format_key`/`is_stray_html_format_key`
# equivalent wired into setup_pb(). A repo with such a stray key simply keeps
# it untouched, and pdf_output stays NA (no format-links/output-file patch)
# unless the key is literally named pb-pdf or pb-typst. Not covered here
# since it isn't implemented; flagged as a possible follow-up.

test_that("setup_pb() derives the draft PDF filename from the repo name and version when pb is not yet assigned", {
  local_stub_pb_side_effects()
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(
      name = "origin",
      url  = "https://github.com/ofce/pb-example.git"
    ),
    .package = "gert"
  )
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = NULL,
    lang    = "fr",
    version = "v1",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))

  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))
  expect_equal(idx_yml$format$`pb-pdf`$`output-file`, "ofce-draft-pb-example-v1.pdf")
})

test_that("setup_pb() is idempotent on an already-clean repo using pb-pdf", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-pdf:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))
  after_first <- list(
    yml = readLines(fs::path(dir, "_quarto.yml")),
    idx = readLines(fs::path(dir, "index.qmd"))
  )
  suppressMessages(setup_pb(dir))
  after_second <- list(
    yml = readLines(fs::path(dir, "_quarto.yml")),
    idx = readLines(fs::path(dir, "index.qmd"))
  )

  expect_identical(after_first$yml, after_second$yml)
  expect_identical(after_first$idx, after_second$idx)
})

test_that("setup_pb() is idempotent on an already-clean repo using pb-typst", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 5L,
    lang    = "fr",
    format  = list(`pb-html` = "default")
  ))
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: PB",
    "format:",
    "  pb-typst:",
    "    output-file: OFCEPB-draft.pdf"
  ))

  suppressMessages(setup_pb(dir))
  after_first <- list(
    yml = readLines(fs::path(dir, "_quarto.yml")),
    idx = readLines(fs::path(dir, "index.qmd"))
  )
  suppressMessages(setup_pb(dir))
  after_second <- list(
    yml = readLines(fs::path(dir, "_quarto.yml")),
    idx = readLines(fs::path(dir, "index.qmd"))
  )

  expect_identical(after_first$yml, after_second$yml)
  expect_identical(after_first$idx, after_second$idx)
})

# Inserts a template-style (2-space indented sequence) `author:` placeholder
# block into an already-written `_quarto.yml`, right before `website:` --
# mirroring the real inst/setup_pb/_quarto.yml gabarit. yaml::write_yaml()
# (used by write_quarto_yml()) emits list items at the *same* indentation as
# the parent key, which is a different (also valid) YAML style that
# yaml_block_end()/yaml_patch_block() don't handle -- irrelevant to the
# feature under test, so it's sidestepped here by writing the placeholder
# by hand instead of through write_quarto_yml()'s `author =` argument.
insert_pb_author_placeholder <- function(dir) {
  path  <- fs::path(dir, "_quarto.yml")
  lines <- readLines(path, warn = FALSE)
  placeholder <- c(
    "author:",
    "  - name: \"Prénom Nom\"",
    "    email: \"prenom.nom@sciencespo.fr\""
  )
  website_line <- which(grepl("^website:", lines))[[1]]
  lines <- append(lines, placeholder, after = website_line - 1L)
  writeLines(lines, path)
  invisible(path)
}

test_that("setup_pb() moves an author key found in index.qmd into _quarto.yml, replacing the template placeholder", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 8L,
    lang    = "fr",
    website = list(title = "Un PB")
  ))
  insert_pb_author_placeholder(dir)
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: Un PB",
    "author:",
    "  - name: Jane Doe",
    "    email: jane.doe@sciencespo.fr"
  ))

  expect_message(setup_pb(dir), "author")

  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  expect_equal(yml$author[[1]]$name, "Jane Doe")
  expect_equal(yml$author[[1]]$email, "jane.doe@sciencespo.fr")

  idx_yml <- get_yaml(fs::path(dir, "index.qmd"))
  expect_null(idx_yml$author)
  idx_lines <- readLines(fs::path(dir, "index.qmd"))
  expect_true(any(grepl("^\\s*#\\s*author:", idx_lines)))
})

test_that("setup_pb() leaves _quarto.yml's author untouched when index.qmd has no author key", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 9L,
    lang    = "fr",
    website = list(title = "Un autre PB")
  ))
  insert_pb_author_placeholder(dir)
  write_qmd(dir, "index.qmd", yaml_lines = "title: Un autre PB")

  expect_no_message(setup_pb(dir), message = "author")

  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  expect_equal(yml$author[[1]]$name, "Prénom Nom")
  expect_equal(yml$author[[1]]$email, "prenom.nom@sciencespo.fr")
})

test_that("setup_pb() does not mistake an author-title key for an author key", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(
    ofce_pb = TRUE,
    pb      = 10L,
    lang    = "fr",
    website = list(title = "Un PB")
  ))
  insert_pb_author_placeholder(dir)
  write_qmd(dir, "index.qmd", yaml_lines = c(
    "title: Un PB",
    "author-title: Auteurs et affiliations"
  ))

  expect_no_message(setup_pb(dir), message = "author")

  yml <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  expect_equal(yml$author[[1]]$name, "Prénom Nom")
  expect_equal(yml$author[[1]]$email, "prenom.nom@sciencespo.fr")
  expect_null(yml[["author-title"]])

  # index.qmd's author-title key must remain active (not commented out)
  idx_lines <- readLines(fs::path(dir, "index.qmd"), warn = FALSE)
  expect_true(any(grepl("^author-title:", idx_lines)))
})
test_that("setup_pb() on a fresh repo keeps the template's pb_series, institut and version from the first call", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()

  suppressMessages(setup_pb(dir))
  yml     <- yaml::read_yaml(fs::path(dir, "_quarto.yml"))
  idx_yml <- yaml::read_yaml(fs::path(dir, "index.qmd"))

  # The template's values, not the "ofce" fallback of an empty in-memory yml.
  expect_equal(yml$pb_series, "ife")
  expect_equal(yml[["institut"]], "ife")
  expect_equal(yml$institution, "ife")
  expect_equal(yml$version, "v0")
  # The version is already in the draft PDF name on the first call.
  expect_equal(
    idx_yml$format$`pb-typst`$`output-file`,
    sprintf("ife-draft-%s-v0.pdf", fs::path_file(dir))
  )
})

test_that("setup_pb() adds institut: ife when it is declared neither in _quarto.yml nor in index.qmd", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  build_draft_pb_repo(dir)

  suppressMessages(setup_pb(dir))
  expect_equal(yaml::read_yaml(fs::path(dir, "_quarto.yml"))[["institut"]], "ife")
})

test_that("setup_pb() writes institution from pb_series when _quarto.yml has none", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(ofce_pb = TRUE, lang = "fr", pb_series = "ife"))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Brouillon")

  suppressMessages(setup_pb(dir))
  expect_equal(yaml::read_yaml(fs::path(dir, "_quarto.yml"))[["institution"]], "ife")
})

test_that("setup_pb() replaces an institution that differs from pb_series", {
  local_stub_pb_side_effects()
  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(ofce_pb = TRUE, lang = "fr", pb_series = "ife", institution = "ofce"))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Brouillon")

  msgs <- capture_messages(setup_pb(dir))
  expect_true(any(grepl("institution", msgs)))
  expect_equal(yaml::read_yaml(fs::path(dir, "_quarto.yml"))[["institution"]], "ife")
})

test_that("setup_pb() never changes an existing institut, in _quarto.yml or in index.qmd", {
  local_stub_pb_side_effects()

  dir <- local_git_tempdir()
  write_quarto_yml(dir, list(ofce_pb = TRUE, lang = "fr", institut = "ife-ofce"))
  write_qmd(dir, "index.qmd", yaml_lines = "title: Brouillon")
  suppressMessages(setup_pb(dir))
  expect_equal(yaml::read_yaml(fs::path(dir, "_quarto.yml"))[["institut"]], "ife-ofce")

  dir2 <- local_git_tempdir()
  write_quarto_yml(dir2, list(ofce_pb = TRUE, lang = "fr"))
  write_qmd(dir2, "index.qmd", yaml_lines = c("title: Brouillon", "institut: ofce"))
  suppressMessages(setup_pb(dir2))
  expect_null(yaml::read_yaml(fs::path(dir2, "_quarto.yml"))[["institut"]])
  expect_equal(get_yaml(fs::path(dir2, "index.qmd"))[["institut"]], "ofce")
})

# Shared fixture builders for check_wp() / check_blog() tests.
# testthat auto-sources files matching ^helper.*\\.R$ before running tests.

# withr::local_tempdir(), but also `git init`-ed. setup_wp()/setup_pb()/
# check_wp()/check_pb() require their target directory to already be a git
# repo (blocking precondition, see git_repo_root()) -- most of their
# fixtures need one even when the test isn't exercising git-specific
# behaviour itself. No remote/commit is added; a bare `git init` is enough
# to satisfy the check.
local_git_tempdir <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  gert::git_init(dir)
  dir
}

# Writes a .qmd with YAML frontmatter + body to `dir/name`, returns the path.
write_qmd <- function(dir, name = "index.qmd", yaml_lines = character(), body_lines = "Corps.") {
  path <- fs::path(dir, name)
  writeLines(c("---", yaml_lines, "---", "", body_lines), path)
  path
}

# Writes a project-level `_quarto.yml` from a list, returns the path.
write_quarto_yml <- function(dir, yml) {
  path <- fs::path(dir, "_quarto.yml")
  yaml::write_yaml(yml, path)
  path
}

# Builds a minimal but fully valid *published* WP repo in `dir`: no
# check_wp() errors or warnings are expected against this fixture. Individual
# tests then delete/alter one element to trigger a specific diagnostic.
build_valid_wp_repo <- function(dir) {
  write_quarto_yml(dir, list(
    project  = list(type = "ofce-website"),
    ofce_wp  = TRUE,
    annee    = 2024L,
    wp       = 12L,
    version  = "v1",
    date     = "2024-01-01",
    citation = list(type = "report"),
    author   = "Jane Doe",
    format   = list(`wp-html` = "default", `wp-pdf` = "default"),
    website  = list(
      `site-path`   = "2024/12/v1",
      `other-links` = list(
        list(text = "Annexes", href = "annexes.html"),
        list(text = "News",    href = "news.html")
      )
    )
  ))

  write_qmd(dir, "index.qmd", yaml_lines = "title: WP")
  write_qmd(dir, "annexes.qmd", yaml_lines = "title: Annexes")

  writeLines("", fs::path(dir, "references.bib"))
  writeLines("", fs::path(dir, "news.qmd"))
  writeLines("", fs::path(dir, "renv.lock"))

  fs::dir_create(fs::path(dir, ".github", "workflows"), recurse = TRUE)
  writeLines("", fs::path(dir, ".github", "workflows", "ftp_deploy.yml"))

  invisible(dir)
}

# What set_gh_var() returns when the GitHub variable was written.
# deploy_wp()/deploy_pb() abort a production deploy on anything else.
gh_var_ok <- function() invisible(list(ok = TRUE, message = ""))

# render_flash() renders a document without a `format` as `ofce-html`, with
# the `ofce` extension found in the repo. This minimal one adds nothing to
# Quarto's html format, and spares the tests the download of the real one.
local_ofce_extension <- function(repo) {
  ext <- fs::dir_create(fs::path(repo, "_extensions", "ofce"))
  writeLines(
    c("title: ofce", "author: test", "version: 1.0.0", "contributes:", "  formats:", "    html: default"),
    fs::path(ext, "_extension.yml")
  )
}

diag_status <- function(df, field) {
  df$status[df$field == field]
}

# setup_wp() touches git, the GitHub API, and (via ofce::setup_quarto())
# the network; those calls are stubbed so the tests exercise only the
# _quarto.yml editing logic. sync_wp_registry_state() itself is stubbed to
# error out -- setup_wp()/publish_wp() catch that error and leave
# `registry_state`/`reg` NULL, so draft/wp/annee are left completely
# untouched by registry logic and tests keep exercising only the
# yaml-driven editing logic (setup_wp() has no wp=/annee=/website_title=
# arguments). Stubbing the lower-level fetch_wp_entries() to simulate a
# network failure would NOT be isolation-safe here: sync_wp_registry_state()
# treats a failed registry check as "verification impossible" and clears
# wp/annee (and forces draft: true) rather than leaving them untouched --
# by design, since an unverified WP must never be treated as confirmed.
local_stub_wp_side_effects <- function(env = parent.frame()) {
  local_mocked_bindings(
    init_gh_pages_branch   = function(...) invisible(NULL),
    set_gh_var             = function(...) invisible(NULL),
    sync_wp_registry_state = function(...) stop("registry lookup stubbed out for this test"),
    # setup_wp() aborts if the installed ofce package is below its minimum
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

# prev_version_up(), wp_version_up() and site_version_up() touch the GitHub
# API (FTP server-dir variables) and, for wp_version_up()/site_version_up(),
# regenerate the manifest / rescan the site / push a redirect — all stubbed
# so the tests exercise only the YAML editing logic.
local_stub_version_up_side_effects <- function(env = parent.frame()) {
  local_mocked_bindings(
    set_gh_var         = function(...) invisible(NULL),
    wp_manifest        = function(...) invisible(NULL),
    pb_manifest        = function(...) invisible(NULL),
    rescan_site        = function(...) invisible(NULL),
    push_site_redirect = function(...) invisible(NULL),
    check_gh_login     = function(...) invisible(NA_character_),
    .env = env
  )
}

# Index des séries PB (pb/index.json du registre) utilisé par les tests :
# même forme que le vrai fichier -- `ofce` sans préfixe d'URL (fermée), `ife`
# sous `ife/` (ouverte).
pb_test_series_index <- function() {
  list(
    ofce = list(
      open = FALSE, label = "OFCE", `path-prefix` = "",
      `pdf-prefix` = "OFCEPB", `draft-prefix` = "ofce-draft",
      `container-title` = "Policy Brief de l'OFCE"
    ),
    ife = list(
      open = TRUE, label = "IFE", `path-prefix` = "ife/",
      `pdf-prefix` = "IFEPB", `draft-prefix` = "ife-draft",
      `container-title` = "Policy Brief de l'IFE"
    )
  )
}

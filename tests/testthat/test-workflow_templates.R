# Les modèles de workflows publient par SSH avec l'action ofceweb/ssh-deploy.

workflow_templates <- function() {
  dirs <- system.file(
    c("setup_wp", "setup_pb", "setup_prev", "setup_site"), "workflows",
    package = "ofceweb"
  )
  list.files(dirs, pattern = "\\.yml$", full.names = TRUE)
}

deploy_steps <- function(file) {
  wf <- yaml::read_yaml(file)
  steps <- unlist(lapply(wf$jobs, function(j) j$steps), recursive = FALSE)
  Filter(function(s) grepl("ssh-deploy", s$uses %||% ""), steps)
}

test_that("no workflow template publishes by FTP", {
  files <- workflow_templates()
  expect_gt(length(files), 0L)
  for (f in files) {
    lines <- readLines(f, warn = FALSE)
    label <- paste(basename(dirname(dirname(f))), basename(f), sep = "/")
    expect_false(any(grepl("FTP-Deploy-Action", lines, fixed = TRUE)), label = label)
    expect_false(any(grepl("port:\\s*21\\b", lines)), label = label)
    expect_false(any(grepl("_PASSWORD", gsub("STATICRYPT_PASSWORD", "", lines))), label = label)
    expect_false(any(grepl("ftp-deploy-sync-state", lines, fixed = TRUE)), label = label)
  }
})

test_that("every deploy step names its account, its key and its remote directory", {
  files <- workflow_templates()
  n <- 0L
  for (f in files) {
    for (step in deploy_steps(f)) {
      n <- n + 1L
      label <- paste(basename(dirname(dirname(f))), basename(f), sep = "/")
      expect_equal(step$uses, "ofceweb/ssh-deploy@v1", label = label)
      user <- step$with$username
      key  <- step$with[["ssh-key"]]
      expect_match(user, "^\\$\\{\\{ secrets\\.[A-Z]+_USER \\}\\}$", label = label)
      # La clé est celle du compte : même préfixe que l'identifiant.
      expect_equal(key, sub("_USER", "_SSH_KEY", user, fixed = TRUE), label = label)
      expect_true(nzchar(step$with[["server-dir"]] %||% ""), label = label)
    }
  }
  expect_equal(n, 19L)
})

test_that("patch_ftp_workflow_secrets() points a site at the account of its location", {
  dir <- withr::local_tempdir()
  wf_dir <- fs::path(dir, ".github", "workflows")
  fs::dir_create(wf_dir)
  src <- system.file("setup_site", "workflows", "ftp_redirect.yml", package = "ofceweb")
  fs::file_copy(src, fs::path(wf_dir, "ftp_redirect.yml"))

  suppressMessages(ofceweb:::patch_ftp_workflow_secrets(dir, "threeme"))

  step <- deploy_steps(fs::path(wf_dir, "ftp_redirect.yml"))[[1]]
  expect_equal(step$with$username, "${{ secrets.THREEME_USER }}")
  expect_equal(step$with[["ssh-key"]], "${{ secrets.THREEME_SSH_KEY }}")
})

test_that("setup_site's deploy workflow publishes with the account of its location", {
  src <- system.file("setup_site", "workflows", "ftp_deploy.yml", package = "ofceweb")
  for (loc in c("staging", "wp", "threeme")) {
    dir <- withr::local_tempdir()
    wf_dir <- fs::path(dir, ".github", "workflows")
    fs::dir_create(wf_dir)
    fs::file_copy(src, fs::path(wf_dir, "ftp_deploy.yml"))

    suppressMessages(ofceweb:::patch_ftp_workflow_secrets(dir, loc))

    prefix <- toupper(loc)
    step <- deploy_steps(fs::path(wf_dir, "ftp_deploy.yml"))[[1]]
    expect_equal(step$with$username, paste0("${{ secrets.", prefix, "_USER }}"), label = loc)
    expect_equal(step$with[["ssh-key"]], paste0("${{ secrets.", prefix, "_SSH_KEY }}"), label = loc)
  }
})

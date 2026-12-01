# trigger_action() renvoie la référence du run déclenché, dont deploy_wp() et
# deploy_pb() se servent pour attendre la fin du FTP avant de déclarer le
# contenu (R/declare_content.R). Aucun appel réseau.

local_dispatch <- function(status, body = NULL, env = parent.frame()) {
  local_mocked_bindings(
    git_remote_list = function(...) data.frame(
      name = "origin", url = "git@github.com:ofce/wp-test.git"),
    .package = "gert", .env = env
  )
  local_mocked_bindings(
    req_perform = function(req, ...) {
      httr2::response(
        status_code = status,
        headers = list(`Content-Type` = "application/json"),
        body = if (is.null(body)) raw() else charToRaw(body)
      )
    },
    .package = "httr2", .env = env
  )
  local_mocked_bindings(github_token = function() "jeton", .env = env)
}

test_that("une réponse 200 avec workflow_run_id renvoie l'identifiant du run", {
  local_dispatch(200L, '{"workflow_run_id": 22334455667, "run_url": "u", "html_url": "h"}')

  run <- suppressMessages(trigger_action(".", workflow = "ftp_deploy.yml", branch = "main"))

  expect_s3_class(run, "ofceweb_workflow_run")
  expect_equal(run$id, "22334455667")
  expect_equal(run$owner, "ofce")
  expect_equal(run$repo, "wp-test")
  expect_equal(run$workflow, "ftp_deploy.yml")
  expect_s3_class(run$dispatched_at, "POSIXct")
})

test_that("une réponse 204 renvoie une référence sans identifiant, pour le repli", {
  local_dispatch(204L)

  run <- suppressMessages(trigger_action(".", workflow = "ftp_deploy.yml", branch = "main"))

  expect_s3_class(run, "ofceweb_workflow_run")
  expect_null(run$id)
  expect_equal(run$repo, "wp-test")
})

test_that("sans jeton, trigger_action() s'arrête comme avant", {
  local_dispatch(204L)
  local_mocked_bindings(github_token = function() "")

  expect_error(trigger_action(".", branch = "main"), "token GitHub")
})

test_that("github_token() lit DEPLOY_PAT en priorité", {
  withr::local_envvar(DEPLOY_PAT = "pat-ci")
  expect_equal(github_token(), "pat-ci")
})

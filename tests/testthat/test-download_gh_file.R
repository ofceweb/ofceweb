test_that("download_gh_file() queries the {path} placeholder, not a fixed root listing", {
  requested_path <- NULL

  local_mocked_bindings(
    gh = function(endpoint, owner, repo, path, ref) {
      requested_path <<- path
      expect_equal(endpoint, "GET /repos/{owner}/{repo}/contents/{path}")
      list(name = fs::path_file(path), download_url = "https://example.com/raw/file")
    },
    .package = "gh"
  )
  local_mocked_bindings(
    curl_download = function(url, destfile, handle) {
      writeLines("contenu factice", destfile)
      destfile
    },
    .package = "curl"
  )

  dest <- withr::local_tempfile()
  nested_path <- "posts/2024-01-01/index.qmd"

  result <- download_gh_file(nested_path, dest = dest)

  # The full nested path must reach the API call unchanged -- this is the
  # regression: the previous "contents/." template silently ignored `path`
  # and always listed the repository root.
  expect_equal(requested_path, nested_path)
  expect_equal(result, dest)
  expect_true(fs::file_exists(dest))
})

test_that("download_gh_file() returns NULL when the API has no download_url (e.g. a directory or 404)", {
  local_mocked_bindings(
    gh = function(endpoint, owner, repo, path, ref) {
      # A 404 is raised as an error, a directory is a listing (array, no
      # top-level download_url) -- both should resolve to NULL, not a crash.
      if (path == "posts") return(list(list(name = "2024", download_url = NULL)))
      rlang::abort("Not Found (HTTP 404)", class = "http_error_404")
    },
    .package = "gh"
  )

  expect_null(download_gh_file("posts/does-not-exist/index.qmd"))
  expect_null(download_gh_file("posts"))
})

test_that("download_gh_file() does not hide an error other than a 404", {
  local_mocked_bindings(
    gh = function(...) rlang::abort("Bad credentials (HTTP 401)", class = "http_error_401"),
    .package = "gh"
  )

  expect_error(download_gh_file("DESCRIPTION"), "Bad credentials")
})

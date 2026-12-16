url <- "https://ife.eco/data/contents.json"

test_that("hosting_fetch : 200 écrit le fichier, 404 vaut absente, 500 et délai sont des erreurs", {
  dest <- withr::local_tempfile(fileext = ".json")

  httr2::local_mocked_responses(function(req) httr2::response(200, body = charToRaw("[]")))
  expect_equal(hosting_fetch(url, dest), list(path = dest))
  expect_equal(readLines(dest, warn = FALSE), "[]")

  httr2::local_mocked_responses(function(req) httr2::response(404))
  expect_equal(hosting_fetch(url, dest), list(absent = TRUE))

  httr2::local_mocked_responses(function(req) httr2::response(500))
  expect_match(hosting_fetch(url, dest)$error, "500")

  httr2::local_mocked_responses(function(req) stop("Timeout was reached"))
  expect_match(hosting_fetch(url, dest)$error, "Timeout")
})

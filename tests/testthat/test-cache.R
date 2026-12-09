# Minimal blog layout: source in posts/, copy to render in _fr/fr/, rendered
# HTML in _site/fr/. No _posts_cache folder is created.
build_blog_layout <- function(dir, name = "2026/mon-article", render = TRUE) {
  fs::dir_create(fs::path(dir, "_fr", "fr", name))
  fs::dir_create(fs::path(dir, "posts", name))
  front <- c("---", "title: Mon article", "---", "texte")
  writeLines(front, fs::path(dir, "_fr", "index.qmd"))
  writeLines(front, fs::path(dir, "_fr", "fr", name, "index.qmd"))
  writeLines(front, fs::path(dir, "posts", name, "index.qmd"))
  if (render) {
    fs::dir_create(fs::path(dir, "_site", "fr", name))
    writeLines("<html></html>", fs::path(dir, "_site", "fr", name, "index.html"))
  }
  invisible(dir)
}

test_that("get_from_cache() lists posts as uncached when _posts_cache is missing", {
  dir <- withr::local_tempdir()
  build_blog_layout(dir)
  withr::local_dir(dir)
  expect_false(dir.exists("_posts_cache"))

  cached <- suppressMessages(get_from_cache("fr", dir, progress = FALSE))

  expect_equal(nrow(cached), 1L)
  expect_false(cached$from_cache)
  expect_equal(as.character(cached$name), "2026/mon-article")
})

test_that("cache_posts() saves posts when _posts_cache did not exist", {
  dir <- withr::local_tempdir()
  build_blog_layout(dir)
  withr::local_dir(dir)

  cached <- suppressMessages(get_from_cache("fr", dir, progress = FALSE))
  posts <- suppressMessages(cache_posts(cached, "fr", dir, progress = FALSE))

  expect_equal(nrow(posts), 1L)
  expect_true(posts$copied)
  expect_true(file.exists(fs::path(posts$cache, "index.html")))

  # Second render: the post is now found in the cache.
  build_blog_layout(dir)
  cached2 <- suppressMessages(get_from_cache("fr", dir, progress = FALSE))
  expect_true(cached2$from_cache)
})

test_that("cache_posts() does not flag a post as copied when its HTML is missing", {
  dir <- withr::local_tempdir()
  build_blog_layout(dir, render = FALSE)
  withr::local_dir(dir)

  cached <- suppressMessages(get_from_cache("fr", dir, progress = FALSE))
  posts <- suppressMessages(cache_posts(cached, "fr", dir, progress = FALSE))

  expect_equal(nrow(posts), 1L)
  expect_false(posts$copied)
  expect_false(dir.exists(posts$cache))
})

test_that("hash_folder() ignores .sourcoise/ and is stable after sync_back_sourcoise()", {
  dir <- withr::local_tempdir()
  name <- "2026/mon-article"
  post <- fs::path(dir, "posts", name)
  copy <- fs::path(dir, "_fr", "fr", name)
  fs::dir_create(c(post, copy))
  writeLines("texte", fs::path(post, "index.qmd"))
  writeLines("data.frame(x = 1)", fs::path(post, "script.r"))

  # The render wrote a cache entry (JSON + data) in the ephemeral copy
  fs::dir_create(fs::path(copy, ".sourcoise"))
  writeLines('{"src":["fr/2026/mon-article/script.r"]}',
             fs::path(copy, ".sourcoise", "script-4262323b_0a1b2c3d-1.json"))
  writeLines("bin", fs::path(copy, ".sourcoise", "script-4262323b_abc.qs2"))

  before <- hash_folder(post)
  cached <- tibble::tibble(
    from_cache = FALSE, origin = copy, source = post, name = name)
  withr::with_dir(dir, suppressMessages(sync_back_sourcoise(cached, "fr")))

  expect_true(file.exists(fs::path(post, ".sourcoise",
                                   "script-4262323b_0a1b2c3d-1.json")))
  expect_identical(hash_folder(post), before)

  # Real inputs are still taken into account
  writeLines("data.frame(x = 2)", fs::path(post, "script.r"))
  expect_false(identical(hash_folder(post), before))
})

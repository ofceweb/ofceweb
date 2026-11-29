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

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

# Writes text files under dir, creating their folders.
write_files <- function(dir, files) {
  purrr::iwalk(files, \(content, path) {
    fs::dir_create(fs::path(dir, fs::path_dir(path)))
    writeLines(content, fs::path(dir, path))
  })
}

test_that("sync_site_libs() puts back a library version missing from the site", {
  dir <- withr::local_tempdir()
  write_files(dir, list(
    "_site/site_libs/girafe-binding-0.9.9/girafe.js" = "0.9.9",
    "_posts_cache/_site_libs/girafe-binding-0.9.8/girafe.js" = "0.9.8"))

  sync_site_libs(dir)

  expect_equal(
    readLines(fs::path(dir, "_site/site_libs/girafe-binding-0.9.8/girafe.js")),
    "0.9.8")
})

test_that("sync_site_libs() saves a new library version, even without a cache", {
  dir <- withr::local_tempdir()
  write_files(dir, list(
    "_site/site_libs/girafe-binding-0.9.9/girafe.js" = "0.9.9"))

  sync_site_libs(dir)

  expect_equal(
    readLines(fs::path(
      dir, "_posts_cache/_site_libs/girafe-binding-0.9.9/girafe.js")),
    "0.9.9")
})

test_that("sync_site_libs() never replaces a file, but completes a folder", {
  dir <- withr::local_tempdir()
  write_files(dir, list(
    "_site/site_libs/quarto-html/quarto.js" = "recent",
    "_posts_cache/_site_libs/quarto-html/quarto.js" = "ancien",
    "_posts_cache/_site_libs/quarto-html/scrollable-regions/scrollable-regions.js" = "x"))

  sync_site_libs(dir)

  expect_equal(
    readLines(fs::path(dir, "_site/site_libs/quarto-html/quarto.js")), "recent")
  expect_equal(
    readLines(fs::path(dir, "_posts_cache/_site_libs/quarto-html/quarto.js")),
    "ancien")
  expect_true(file.exists(fs::path(
    dir, "_site/site_libs/quarto-html/scrollable-regions/scrollable-regions.js")))
})

test_that("sync_site_libs() ignores hashed files in both directions", {
  dir <- withr::local_tempdir()
  new_css <- paste0("bootstrap/bootstrap-", strrep("a", 32), ".min.css")
  old_css <- paste0("bootstrap/bootstrap-", strrep("b", 32), ".min.css")
  write_files(dir, rlang::set_names(
    list("new", "old"),
    c(fs::path("_site/site_libs", new_css),
      fs::path("_posts_cache/_site_libs", old_css))))

  sync_site_libs(dir)

  expect_false(file.exists(fs::path(dir, "_posts_cache/_site_libs", new_css)))
  expect_false(file.exists(fs::path(dir, "_site/site_libs", old_css)))
})

test_that("sync_site_libs() changes nothing on a second call", {
  dir <- withr::local_tempdir()
  write_files(dir, list(
    "_site/site_libs/girafe-binding-0.9.9/girafe.js" = "0.9.9",
    "_posts_cache/_site_libs/girafe-binding-0.9.8/girafe.js" = "0.9.8"))
  snapshot <- \() tools::md5sum(list.files(
    fs::path(dir, "_posts_cache"), recursive = TRUE, full.names = TRUE))

  sync_site_libs(dir)
  before <- snapshot()
  sync_site_libs(dir)

  expect_length(before, 2L)
  expect_identical(snapshot(), before)
})

test_that("sync_site_libs() does nothing when site_libs is missing", {
  dir <- withr::local_tempdir()
  fs::dir_create(fs::path(dir, "_site"))

  expect_no_error(sync_site_libs(dir))
  expect_false(dir.exists(fs::path(dir, "_posts_cache")))
})

test_that("a library used only by the English blog reaches the site and the cache", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  css <- "font-awesome-6.5.2/css/all.min.css"
  write_files(dir, list(
    "_site/site_libs/quarto-html/quarto.js" = "fr",
    "_en/_quarto-en.yml" = c("project:", "  type: website"),
    "_en/index.qmd" = c("---", "listing:", "  contents: en", "---")))
  local_mocked_bindings(
    quarto_render = function(...) {
      write_files(".", rlang::set_names(
        list("html", "html", "css", "en"),
        c("_site/index.html", "_site/en/2025/post/index.html",
          fs::path("_site/site_libs", css),
          "_site/site_libs/quarto-html/quarto.js")))
    },
    .package = "quarto")

  suppressMessages(render_lang("en", posts = NULL, root = dir))
  sync_site_libs(dir)

  expect_true(file.exists(fs::path("_site/site_libs", css)))
  expect_true(file.exists(fs::path("_posts_cache/_site_libs", css)))
  expect_equal(readLines("_site/site_libs/quarto-html/quarto.js"), "fr")
  expect_true(file.exists("_site/en/2025/post/index.html"))
  expect_false(dir.exists("_en/_site"))
})

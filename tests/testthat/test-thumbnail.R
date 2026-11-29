# sync_back_thumbnail() works on paths relative to the blog root
# ("_fr/fr/...", "posts/..."), so tests build that layout in a temp dir and
# setwd() into it. The generated image only exists in the render copy.
build_thumbnail_layout <- function(dir, image = "fig-a.png",
                                   name = "2026/mon-article",
                                   generate = TRUE) {
  origin <- fs::path(dir, "_fr", "fr", name)
  source <- fs::path(dir, "posts", name)
  fs::dir_create(c(origin, source))
  if (generate) writeLines("nouvelle", fs::path(origin, image))
  tibble::tibble(
    origin = fs::path("_fr", "fr", name),
    source = fs::path("posts", name),
    name = name,
    from_cache = FALSE,
    yaml = list(list(image = image)))
}

test_that("sync_back_thumbnail() copies a generated image to posts/ without saved graphs", {
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir)
  withr::local_dir(dir)

  expect_message(
    n <- sync_back_thumbnail(cached, "fr"),
    "fig-a.png.*reportée")
  expect_equal(n, 1L)
  expect_equal(readLines("posts/2026/mon-article/fig-a.png"), "nouvelle")
})

test_that("sync_back_thumbnail() handles nofig-, svg and jpg images, and image without extension", {
  for (image in c("nofig-a.png", "fig-a.svg", "thumbnail.jpg", "fig-a.jpeg")) {
    dir <- withr::local_tempdir()
    cached <- build_thumbnail_layout(dir, image)
    withr::local_dir(dir)
    expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 1L)
    expect_true(fs::file_exists(fs::path("posts/2026/mon-article", image)))
  }

  # `image: fig-a` is published as fig-a.png (cf. post_image_name())
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir, "fig-a.png")
  cached$yaml <- list(list(image = "fig-a"))
  withr::local_dir(dir)
  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 1L)
  expect_true(fs::file_exists("posts/2026/mon-article/fig-a.png"))
})

test_that("sync_back_thumbnail() never overwrites an author image in posts/", {
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir, "image.png")
  writeLines("auteur", fs::path(dir, "posts/2026/mon-article/image.png"))
  withr::local_dir(dir)

  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 0L)
  expect_equal(readLines("posts/2026/mon-article/image.png"), "auteur")
})

test_that("sync_back_thumbnail() refreshes a generated-style image only when it changed", {
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir, "nofig-b.png")
  writeLines("ancienne", fs::path(dir, "posts/2026/mon-article/nofig-b.png"))
  withr::local_dir(dir)

  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 1L)
  expect_equal(readLines("posts/2026/mon-article/nofig-b.png"), "nouvelle")
  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 0L)
})

test_that("sync_back_thumbnail() skips posts served from cache", {
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir)
  cached$from_cache <- TRUE
  withr::local_dir(dir)

  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 0L)
  expect_false(fs::file_exists("posts/2026/mon-article/fig-a.png"))
})

test_that("sync_back_thumbnail() skips posts that were not re-executed (no image in the render copy)", {
  dir <- withr::local_tempdir()
  cached <- build_thumbnail_layout(dir, generate = FALSE)
  withr::local_dir(dir)

  expect_equal(suppressMessages(sync_back_thumbnail(cached, "fr")), 0L)
  expect_false(fs::file_exists("posts/2026/mon-article/fig-a.png"))
})

test_that("thumbnail_generated() recognises fig-, nofig- and thumbnail names in png/svg/jpg", {
  expect_true(thumbnail_generated("fig-a.png"))
  expect_true(thumbnail_generated("nofig-a.png"))
  expect_true(thumbnail_generated("thumbnail.png"))
  expect_true(thumbnail_generated("nofig-a.jpg"))
  expect_true(thumbnail_generated("fig-a.svg"))
  expect_true(thumbnail_generated("fig-a.jpeg"))
  expect_false(thumbnail_generated("nofigure.png"))
  expect_false(thumbnail_generated("fig-a.gif"))
  expect_false(thumbnail_generated("image.png"))
})

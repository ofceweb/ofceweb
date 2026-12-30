test_that("la racine du blog renvoie à l'accueil français", {
  dir <- withr::local_tempdir()
  # Quarto y écrit un renvoi vers la première page trouvée.
  writeLines("vers about.html", fs::path(dir, "index.html"))
  write_blog_root(dir)
  html <- paste(readLines(fs::path(dir, "index.html")), collapse = "\n")
  expect_match(html, "url=fr/", fixed = TRUE)
  expect_no_match(html, "about")
})

test_that("render_lang() publie l'accueil anglais dans en/, sans index.en.html", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  fs::dir_create(c("_en/_site/en", "_en/_site/site_libs", "_site/site_libs"))
  writeLines("project: {}", "_en/_quarto-en.yml")
  writeLines("accueil en", "_en/_site/en/index.html")
  writeLines("renvoi", "_en/_site/index.html")
  local_mocked_bindings(quarto_render = function(...) invisible(), .package = "quarto")

  suppressMessages(render_lang("en", NULL, dir))

  expect_equal(readLines("_site/en/index.html"), "accueil en")
  expect_false(fs::file_exists("_site/index.en.html"))
})

test_that("une notification donne l'adresse du billet sous ife.eco/blog", {
  dir <- withr::local_tempdir()
  write_quarto_yml(dir, list(website = list(`site-url` = "https://ife.eco/blog")))
  row <- tibble::tibble(
    postID = "x", file_fr = "2026/20260101_A/x.qmd", author = list(list("A B")), date = "2026-01-01",
    categories_fr = list("x"), title_fr = "x", title_en = NA_character_,
    description_fr = "x", description_en = NA_character_, translated = FALSE
  )
  expect_equal(.post_fields(row, .blog_base_url(dir))$url, "https://ife.eco/blog/fr/2026/20260101_A/")
})

# Page d'un billet : copy_post() travaille depuis la racine du dépôt, sur une copie de
# chaque billet. Les tests lisent la copie, sans Quarto.
local_posts <- function(posts, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  withr::local_dir(dir, .local_envir = env)
  fs::dir_create("posts")
  writeLines("categories: []", "posts/_metadata.yml")
  write_quarto_yml(".", list(website = list(`site-url` = "https://ife.eco/blog")))
  rows <- lapply(posts, function(p) {
    fs::dir_create("posts", p$folder)
    writeLines(p$fr, fs::path("posts", p$folder, "billet.qmd"))
    if (!is.null(p$en)) writeLines(p$en, fs::path("posts", p$folder, "billet.en.qmd"))
    en <- if (is.null(p$en)) NA_character_ else paste0(p$folder, "/billet.en.qmd")
    tibble::tibble(
      file_fr = paste0(p$folder, "/billet.qmd"), file_en = en,
      title_fr = "x", title_en = "x", translated = !is.null(p$en),
      description_fr = "x", description_en = "x", categories_fr = list("x"),
      pdf_link_fr = "x", pdf_link_en = "x"
    )
  })
  do.call(rbind, rows)
}

qmd <- function(..., body = "Texte du billet.") {
  c("---", "title: \"Des marges sous perfusion ?\"", "date: 2026-12-18",
    "author:", "  - name: Ève Martin", "  - name: Jean Dupont",
    "categories: [\"Inflation\", \"Blé\"]", "image: a.png", ..., "---", "", body)
}

copied <- function(folder, lang = "fr") {
  path <- fs::path(paste0("_", lang), lang, folder, "index.qmd")
  list(yaml = get_yaml(path), lines = readLines(path, encoding = "UTF-8"))
}

test_that("un billet a la page de l'IFE et son PDF dans le format du blog", {
  posts <- local_posts(list(list(folder = "2026/20261218_A", fr = qmd("format:", "  blog-html: default"))))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))
  p <- copied("2026/20261218_A")

  expect_named(p$yaml$format, c("ife-html", "blog-typst"))
  expect_equal(p$yaml$format$`ife-html`$lang, "fr")
  expect_equal(p$yaml$format$`ife-html`$`page-class`, "page-article")
  expect_equal(p$yaml$format$`blog-typst`$`output-file`, "billet.fr.pdf")
  a <- p$yaml$`ife-article`
  expect_equal(a$type, "Blog")
  expect_equal(a$source, "OFCE")
  expect_null(a$collection)
  expect_equal(a$citation, "Ève Martin, Jean Dupont (2026). « Des marges sous perfusion ? », *Blog de l'OFCE*.")
  expect_equal(a$downloads[[1]]$file, "billet.fr.pdf")
  expect_null(p$yaml$share)
  expect_null(p$yaml$socialband)
  expect_false(any(grepl("socialshare", p$lines)))
})

test_that("le texte de l'auteur est intact, dans la colonne de l'article", {
  body <- c("## Partie", "", "Texte.", "", "::: {.column-margin}", "Marge", ":::")
  posts <- local_posts(list(list(folder = "2026/20261218_A", fr = qmd(body = body))))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))
  lines <- copied("2026/20261218_A")$lines

  at <- function(pattern) which(grepl(pattern, lines, fixed = TRUE))
  start <- at("{.ife-article__main}")
  expect_equal(lines[start + 3 + seq_along(body)], body)
  expect_lt(at("ife-article-band"), start)
  expect_lt(at("Marge"), at("ife-article-authors"))
  expect_lt(at("ife-article-authors"), at("ife-article__end"))
  # Autant de blocs ouverts que fermés.
  fences <- lines[grepl("^:::", lines)]
  expect_equal(sum(grepl("\\{", fences)), sum(!grepl("\\{", fences)))
})

test_that("les deux séries d'Écographes ont leur format, leur source et leur numéro", {
  posts <- local_posts(list(
    list(folder = "2026/20260101_G", fr = qmd("gow: true", "nb: 12")),
    list(folder = "2026/20260102_E", fr = qmd("ecograph: true", "nb: 3"))
  ))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))

  g <- copied("2026/20260101_G")$yaml
  expect_named(g$format, c("ife-html", "gow-typst"))
  expect_equal(g$`ife-article`$type, "Ecograph")
  expect_equal(g$`ife-article`$source, "OFCE")
  expect_equal(g$`ife-article`$collection, "L'ÉcoGraphe n°12 (2026)")

  e <- copied("2026/20260102_E")$yaml
  expect_named(e$format, c("ife-html", "ecograph-typst"))
  expect_equal(e$`ife-article`$source, "IFE")
  expect_equal(e$`ife-article`$collection, "EcoGraph n°3 (IFE - 2026)")
  expect_match(e$`ife-article`$citation, "*Blog de l'IFE*", fixed = TRUE)
})

test_that("les liens de langue mènent à la traduction, ou à la liste sans traduction", {
  posts <- local_posts(list(
    list(folder = "2026/20260101_T", fr = qmd(), en = qmd("lang: fr")),
    list(folder = "2026/20260102_S", fr = qmd())
  ))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))
  suppressMessages(copy_post(posts, "en", progress = FALSE))
  links <- list(fr = "../../../fr/2026/20260101_T/", en = "../../../en/2026/20260101_T/")

  expect_equal(copied("2026/20260101_T")$yaml$`ife-lang-links`, links)
  expect_equal(copied("2026/20260102_S")$yaml$`ife-lang-links`$en, "../../../en/")

  en <- copied("2026/20260101_T", "en")$yaml
  expect_equal(en$`ife-lang-links`, links)
  # Un en-tête anglais resté en `lang: fr` : la page est en anglais, le PDF ne change pas.
  expect_equal(en$format$`ife-html`$lang, "en")
  expect_equal(en$lang, "fr")
  expect_equal(en$`ife-article`$citation, "Ève Martin, Jean Dupont (2026). “Des marges sous perfusion ?”, *OFCE Blog*.")
})

test_that("« Voir aussi » et la bibliographie sont dans l'article, hors du PDF", {
  extraref <- c("extraref:", "  - texte: Un article", "    lien: https://ife.eco", "  - texte: Sans lien")
  posts <- local_posts(list(
    list(folder = "2026/20260101_V", fr = qmd(extraref, "bibliography: a.bib")),
    list(folder = "2026/20260102_R", fr = qmd("bibliography: a.bib", body = c("# Références", "", "::: {#refs}", ":::")))
  ))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))

  lines <- copied("2026/20260101_V")$lines
  expect_true("- [Un article](https://ife.eco)" %in% lines)
  expect_true("- Sans lien" %in% lines)
  expect_equal(sum(grepl("content-visible when-format=\"html\"", lines)), 2L)
  expect_lt(which(lines == "## Voir aussi"), which(lines == "## Bibliographie"))
  expect_lt(which(lines == "## Bibliographie"), which(grepl("ife-article-authors", lines)))

  # Une bibliographie que l'auteur a placée reste seule.
  expect_equal(sum(grepl("#refs", copied("2026/20260102_R")$lines)), 1L)
})

test_that("copy_post() sans PDF ne propose pas de téléchargement", {
  posts <- local_posts(list(list(folder = "2026/20261218_A", fr = qmd())))
  suppressMessages(copy_post(posts, "fr", typst = FALSE, progress = FALSE))
  y <- copied("2026/20261218_A")$yaml
  expect_named(y$format, "ife-html")
  expect_null(y$`ife-article`$downloads)
})

test_that("le PDF d'un Écographe porte l'adresse de sa page, quelle que soit celle de l'auteur", {
  faux <- "urlblog: \"https://www.ofce.fr/blog2024/fr/2026/faux.html\""
  posts <- local_posts(list(
    list(folder = "2026/20260102_X_eg", fr = qmd("ecograph: true", faux), en = qmd("ecograph: true", faux)),
    list(folder = "2026/20260103_Y_eg", fr = qmd("ecograph: true")),
    list(folder = "2026/20260104_Z_gow", fr = qmd("gow: true", faux)),
    list(folder = "2026/20260105_B", fr = qmd())
  ))
  suppressMessages(copy_post(posts, "fr", progress = FALSE))
  suppressMessages(copy_post(posts, "en", progress = FALSE))

  expect_equal(copied("2026/20260102_X_eg")$yaml$urlblog, "https://ife.eco/blog/fr/2026/20260102_X_eg/")
  expect_equal(copied("2026/20260102_X_eg", "en")$yaml$urlblog, "https://ife.eco/blog/en/2026/20260102_X_eg/")
  expect_equal(copied("2026/20260103_Y_eg")$yaml$urlblog, "https://ife.eco/blog/fr/2026/20260103_Y_eg/")
  expect_equal(copied("2026/20260104_Z_gow")$yaml$urlblog, "https://ife.eco/blog/fr/2026/20260104_Z_gow/")
  expect_null(copied("2026/20260105_B")$yaml$urlblog)
  expect_true(faux %in% readLines("posts/2026/20260102_X_eg/billet.qmd"))
})

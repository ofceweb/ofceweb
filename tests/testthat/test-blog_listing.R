# Liste du blog et articles liés, tirés du manifeste.
base <- "https://ife.eco/blog/"

post <- function(folder, authors = "A B", categories = list(), lang = "fr", type = "post",
                 institution = "ofce", ...) {
  date <- as.character(as.Date(substr(basename(folder), 1, 8), "%Y%m%d"))
  c(list(
    parent = "ofce-blog", lang = lang, type = type, institution = institution,
    title = folder, authors = as.list(authors), categories = as.list(categories),
    date_published = date, url = paste0(base, lang, "/", folder, "/")
  ), list(...))
}

manifest <- function(...) c(list(list(url = paste0(base, "fr/"), lang = "fr", type = "blog")), list(...))
titles <- function(items) vapply(items, function(i) i$title, "")

themes <- list(themes = list(
  list(fr = "Inflation", en = "Inflation"),
  list(fr = "Croissance", en = "Growth"),
  list(fr = "Emploi", en = "Employment")
))

test_that("la liste contient les billets du manifeste dans la langue, du plus récent au plus ancien", {
  m <- manifest(
    post("2025/20250101_A"), post("2026/20260101_B"), post("2026/20260101_B", lang = "en"),
    post("2026/20260301_C", type = "gow", institution = "ife", nb = 4L,
         image = paste0(base, "fr/2026/20260301_C/x.png"))
  )
  items <- blog_items(m, "fr", base)
  expect_equal(vapply(items, function(i) i$url, ""),
               c("fr/2026/20260301_C/", "fr/2026/20260101_B/", "fr/2025/20250101_A/"))
  expect_equal(items[[1]]$type, "Ecograph")
  expect_equal(items[[1]]$source, "IFE")
  expect_equal(items[[1]]$number, 4L)
  expect_equal(items[[1]]$image, "fr/2026/20260301_C/x.png")
  expect_equal(items[[2]]$type, "Blog")
  expect_length(blog_items(m, "en", base), 1L)
})

test_that("un thème hors liste reste sur la carte et n'entre pas dans le filtre", {
  local_mocked_bindings(classement_fetch = function() themes)
  m <- manifest(
    post("2026/20260101_A", categories = c("Croissance", "Blé")),
    post("2026/20260102_B", categories = "Growth")
  )
  items <- blog_items(m, "fr", base)
  expect_equal(items[[2]]$keywords, list("Croissance", "Blé"))
  expect_equal(items[[2]]$filters$theme, list("Croissance"))
  # Un thème écrit dans l'autre langue prend le libellé de la page.
  expect_equal(items[[1]]$filters$theme, list("Croissance"))
  theme <- Filter(function(f) f$id == "theme", blog_filters(items, "fr"))[[1]]
  expect_equal(theme$options, list(list(label = "Croissance")))

  en <- blog_filters(blog_items(manifest(post("2026/20260101_A", categories = "Croissance", lang = "en")), "en", base), "en")
  expect_equal(vapply(en, function(f) f$label, ""), c("Dates", "Publication types", "Topics", "Authors"))
  expect_equal(en[[3]]$options, list(list(label = "Growth")))
})

test_that("sans la liste des thèmes, le filtre des thèmes est omis", {
  local_mocked_bindings(classement_fetch = function() NULL)
  f <- blog_filters(blog_items(manifest(post("2026/20260101_A", categories = "Croissance")), "fr", base), "fr")
  expect_equal(vapply(f, function(x) x$id, ""), c("dates", "type", "auteur"))
})

test_that("un auteur se reconnaît quelle que soit l'orthographe de son nom", {
  m <- manifest(
    post("2026/20260101_A", authors = "Pablo Aguilar Pérez"),
    post("2026/20260102_B", authors = "Pablo Aguilar-Pérez"),
    post("2026/20260103_C", authors = "P. Aguilar")
  )
  same <- function(items) titles(blog_related(items, "2026/20260102_B")$same_author)

  # Sans référentiel : la ponctuation ne compte pas.
  expect_equal(same(blog_items(m, "fr", base)), "2026/20260101_A")

  # Avec : les alias aussi.
  local_mocked_bindings(authors_fetch = function() list(
    list(id = "pablo", name = "Pablo Aguilar Pérez", aliases = list("P. Aguilar"))
  ))
  items <- blog_items(m, "fr", base)
  expect_equal(same(items), c("2026/20260103_C", "2026/20260101_A"))
  expect_equal(items[[1]]$authors, "P. Aguilar")
  auteur <- Filter(function(f) f$id == "auteur", blog_filters(items, "fr"))[[1]]
  expect_equal(auteur$options, list(list(label = "Pablo Aguilar Pérez")))
})

test_that("articles liés : trois du même auteur, quatre similaires, sans doublon", {
  same <- lapply(1:4, function(i) post(sprintf("2025/2025010%d_S", i), authors = "Ève", categories = "Inflation"))
  close <- lapply(1:5, function(i) post(sprintf("2024/2024010%d_R", i), authors = "Autre", categories = "Inflation"))
  best <- post("2020/20200101_M", authors = "Autre", categories = c("Inflation", "Emploi"))
  loin <- post("2026/20260601_L", authors = "Autre", categories = "Blé")
  me <- post("2026/20260101_A", authors = "Ève", categories = c("Inflation", "Emploi"))
  items <- blog_items(do.call(manifest, c(same, close, list(best, loin, me))), "fr", base)
  r <- blog_related(items, "2026/20260101_A")

  expect_equal(titles(r$same_author), c("2025/20250104_S", "2025/20250103_S", "2025/20250102_S"))
  # Le plus de thèmes communs d'abord, puis le plus récent.
  expect_equal(titles(r$related), c("2020/20200101_M", "2025/20250101_S", "2024/20240105_R", "2024/20240104_R"))
  expect_equal(r$related[[1]]$url, "../../../fr/2020/20200101_M/")
  expect_null(r$related[[1]]$excerpt)
})

test_that("write_blog_related() n'écrit rien pour un billet sans article lié ou hors du manifeste", {
  dir <- withr::local_tempdir()
  fs::dir_create(dir, "fr/2026/20260101_A")
  items <- blog_items(manifest(post("2026/20260101_A")), "fr", base)
  expect_null(write_blog_related(items, "2026/20260101_A", dir, "fr"))
  expect_null(write_blog_related(items, "2026/20260102_Z", dir, "fr"))
  expect_length(fs::dir_ls(dir, recurse = TRUE, type = "file"), 0L)

  items <- blog_items(manifest(post("2026/20260101_A"), post("2026/20260102_B")), "fr", base)
  cfg <- write_blog_related(items, "2026/20260101_A", dir, "fr")
  file <- cfg$`ife-website`$`ife-article-same-author`$items
  expect_equal(jsonlite::read_json(fs::path(dir, file))$items[[1]]$title, "2026/20260102_B")
  expect_null(cfg$`ife-website`$`ife-article-related`)
})

test_that("write_blog_listing() écrit des tableaux JSON même pour une seule valeur", {
  dir <- withr::local_tempdir()
  write_blog_listing(blog_items(manifest(post("2026/20260101_A", categories = "Blé")), "fr", base), "fr", dir)
  txt <- readLines(fs::path(dir, "_listing", "resultats.json"), encoding = "UTF-8")
  expect_match(txt, '"keywords":["Blé"]', fixed = TRUE)
  expect_match(txt, '"type":["Blog"]', fixed = TRUE)
  expect_true(fs::file_exists(fs::path(dir, "_listing", "filtres.json")))
})

test_that("les adresses de la liste partent du dossier de la langue, où est la page d'accueil", {
  dir <- withr::local_tempdir()
  items <- blog_items(manifest(
    post("2026/20260101_A", image = paste0(base, "fr/2026/20260101_A/x.png")),
    post("2026/20260102_B", image = "https://exemple.fr/y.png"),
    post("2026/20260103_C")
  ), "fr", base)
  out <- write_blog_listing(items, "fr", dir)

  written <- jsonlite::read_json(fs::path(dir, "_listing", "resultats.json"))$items
  expect_equal(written[[3]]$url, "../fr/2026/20260101_A/")
  expect_equal(written[[3]]$image, "../fr/2026/20260101_A/x.png")
  expect_equal(written[[2]]$image, "https://exemple.fr/y.png")
  expect_null(written[[1]]$image)
  # Les articles liés partent de la racine du blog : les publications rendues ne changent pas.
  expect_equal(out, items)
})

contents_url <- "https://ife.eco/data/contents.json"
data_url <- "https://ife.eco/data/"

# --- Fonctions pures -----------------------------------------------------------

test_that("réécriture : les quatre domaines de l'OFCE passent sous ife.eco/ofce", {
  expect_equal(
    sitemap_rewrite(c(
      "https://www.ofce.fr/blog2024/fr/2026/x/",
      "http://ofce.fr/wp/2026/14/",
      "https://ofce.sciences-po.fr/pdf/a.pdf",
      "http://www.ofce.sciences-po.fr/index.html",
      "https://WWW.OFCE.FR/recherche/threeme.html",
      "https://www.ofce.fr",
      "https://www.ife.eco/legal/cookies.html",
      "http://ife.eco/"
    )),
    c(
      "https://ife.eco/ofce/blog2024/fr/2026/x/",
      "https://ife.eco/ofce/wp/2026/14/",
      "https://ife.eco/ofce/pdf/a.pdf",
      "https://ife.eco/ofce/index.html",
      "https://ife.eco/ofce/recherche/threeme.html",
      "https://ife.eco/ofce/",
      "https://ife.eco/legal/cookies.html",
      "https://ife.eco/"
    )
  )
})

test_that("réécriture : les autres domaines ne changent pas", {
  other <- c(
    "https://staging.ofce.fr/wp/x/", "https://ife.ofce.fr/a", "https://ofce.github.io/webstat/wp.html",
    "https://www.ofce.fr.example.com/a", "https://ife.eco/ofce/wp/2025/24/"
  )
  expect_equal(sitemap_rewrite(other), other)
})

test_that("normalisation : une page en index.html prend la forme de la base", {
  expect_equal(
    sitemap_normalize(c(
      "https://ife.eco/ofce/blog2024/fr/2026/x/index.html", "https://ife.eco/ofce/index.html",
      "https://ife.eco/ofce/blog2024/index.en.html", "https://ife.eco/ofce/blog2024/about.html"
    )),
    c(
      "https://ife.eco/ofce/blog2024/fr/2026/x/", "https://ife.eco/ofce/",
      "https://ife.eco/ofce/blog2024/index.en.html", "https://ife.eco/ofce/blog2024/about.html"
    )
  )
})

test_that("périmètre : une adresse hors ife.eco ou hors du dossier de son sitemap est écartée (D9)", {
  # Nowcast : l'accueil de l'OFCE, hors du dossier du nowcast.
  expect_false(sitemap_in_scope("https://ife.eco/ofce/", "https://ife.eco/ofce/nowcast/sitemap.xml"))
  # Prévision : adresses sans le dossier de la prévision.
  expect_false(sitemap_in_scope(
    "https://ife.eco/ofce/es/budgetaire/ajustement.html", "https://ife.eco/ofce/prev/prev2609/sitemap.xml"
  ))
  # webstat : hors domaine.
  expect_false(sitemap_in_scope("https://ofce.github.io/webstat/wp.html", "https://ife.eco/ofce/webstat/sitemap.xml"))
  expect_true(sitemap_in_scope(
    "https://ife.eco/ofce/prev/prev2609/es/budgetaire/ajustement.html", "https://ife.eco/ofce/prev/prev2609/sitemap.xml"
  ))
  # Le sitemap de la racine couvre tout ife.eco.
  expect_true(sitemap_in_scope("https://ife.eco/ofce/wp/2026/14/", "https://ife.eco/sitemap.xml"))
  expect_false(sitemap_in_scope("https://ife.ecosysteme.fr/", "https://ife.eco/sitemap.xml"))
})

test_that("base : une adresse par contenu publié, datée de sa modification sinon de sa publication", {
  records <- list(
    list(id = "a", status = "published", url = "https://www.ofce.fr/wp/2026/14/",
         pdf = "https://www.ofce.fr/wp/2026/14/v0/OFCEWP2026-14.pdf",
         date_published = "2026-11-20", date_modified = "2026-12-07"),
    list(id = "b", status = "retired", url = "https://www.ofce.fr/wp/2026/15/", date_published = "2026-11-21"),
    # Publication en PDF seul : son adresse est son PDF.
    list(id = "c", status = "published", url = "https://www.ofce.fr/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf",
         pdf = "https://www.ofce.fr/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf",
         date_published = "2025-06-02", date_modified = NULL),
    list(id = "d", status = "published", url = NULL, date_published = "2025-06-02")
  )
  e <- sitemap_base_entries(records)
  expect_equal(e$loc, c("https://www.ofce.fr/wp/2026/14/", "https://www.ofce.fr/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf"))
  expect_equal(e$lastmod, c("2026-12-07", "2025-06-02"))
})

test_that("fusion : une adresse n'apparaît qu'une fois, dans la première partie qui la donne", {
  parts <- list(
    base = sitemap_entries(c("https://ife.eco/ofce/b/", "https://ife.eco/ofce/a/"), c("2026-01-02", NA)),
    ofce = sitemap_entries(
      c("https://ife.eco/ofce/a/", "https://ife.eco/ofce/c.html", "https://ife.eco/ofce/c.html"),
      c("2026-01-01", "2026-01-03", "2026-01-04")
    ),
    blog = sitemap_entries(c("https://ife.eco/ofce/c.html", "https://ife.eco/ofce/d.html"), c(NA, NA))
  )
  m <- sitemap_merge(parts)
  expect_equal(names(m), c("base", "ofce", "blog"))
  expect_equal(m$base$loc, c("https://ife.eco/ofce/a/", "https://ife.eco/ofce/b/"))
  expect_equal(m$ofce$loc, "https://ife.eco/ofce/c.html")
  expect_equal(m$ofce$lastmod, "2026-01-03")
  expect_equal(m$blog$loc, "https://ife.eco/ofce/d.html")
})

test_that("XML : sitemap et index bien formés, adresses échappées, dates non conformes retirées", {
  e <- sitemap_entries(c("https://ife.eco/ofce/a.html?x=1&y=2", "https://ife.eco/ofce/b/"), c("2026-12-07", "07/12/2026"))
  xml <- sitemap_xml_urlset(e)
  doc <- xml2::read_xml(xml)
  expect_equal(xml2::xml_name(doc), "urlset")
  expect_equal(xml2::xml_ns(doc)[[1]], "http://www.sitemaps.org/schemas/sitemap/0.9")
  expect_match(xml, "a.html?x=1&amp;y=2", fixed = TRUE)
  xml2::xml_ns_strip(doc)
  expect_equal(xml2::xml_text(xml2::xml_find_all(doc, "/urlset/url/loc"))[1], "https://ife.eco/ofce/a.html?x=1&y=2")
  expect_length(xml2::xml_find_all(doc, "/urlset/url/lastmod"), 1L)

  idx <- sitemap_xml_index(c("base", "ofce"), data_url, "2026-12-15T06:17:42Z")
  doc <- xml2::read_xml(idx)
  expect_equal(xml2::xml_name(doc), "sitemapindex")
  xml2::xml_ns_strip(doc)
  expect_equal(
    xml2::xml_text(xml2::xml_find_all(doc, "/sitemapindex/sitemap/loc")),
    c("https://ife.eco/data/sitemaps/base.xml", "https://ife.eco/data/sitemaps/ofce.xml")
  )
})

test_that("lecture d'un sitemap : adresses et dates ; un index de sitemaps est refusé", {
  f <- withr::local_tempfile(fileext = ".xml")
  writeLines(c(
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">',
    "  <url><loc> https://www.ofce.fr/a.html </loc><lastmod>2026-01-01T00:00:00.000Z</lastmod></url>",
    "  <url><loc>https://www.ofce.fr/b.html?x=1&amp;y=2</loc></url>",
    "</urlset>"
  ), f)
  e <- sitemap_parse(f)
  expect_equal(e$loc, c("https://www.ofce.fr/a.html", "https://www.ofce.fr/b.html?x=1&y=2"))
  expect_equal(e$lastmod, c("2026-01-01T00:00:00.000Z", NA))

  writeLines('<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"></sitemapindex>', f)
  expect_error(sitemap_parse(f), "urlset")
  writeLines("<html><body>404</body></html", f)
  expect_error(sitemap_parse(f))
})

test_that("liste des sites : noms et adresses contrôlés", {
  f <- withr::local_tempfile(fileext = ".yml")
  writeLines(c("- name: ofce", "  url: https://ife.eco/ofce/sitemap.xml", "- name: ife", "  url: https://ife.eco/sitemap.xml"), f)
  expect_equal(sitemap_sites_read(f)$name, c("ofce", "ife"))
  expect_equal(sitemap_sites_read(f)$pages, list(NULL, NULL))

  # `pages` : adresses à garder du sitemap du site, sous https://ife.eco/.
  writeLines(c(
    "- name: blog", "  url: https://ife.eco/ofce/blog2024/sitemap.xml",
    "  pages:", "    - https://ife.eco/ofce/blog2024/about.html", "    - https://ife.eco/ofce/blog2024/index.en.html",
    "- name: ife", "  url: https://ife.eco/sitemap.xml"
  ), f)
  expect_equal(
    sitemap_sites_read(f)$pages,
    list(c("https://ife.eco/ofce/blog2024/about.html", "https://ife.eco/ofce/blog2024/index.en.html"), NULL)
  )

  bad <- list(
    c("- name: Ofce", "  url: https://ife.eco/ofce/sitemap.xml"),
    c("- name: base", "  url: https://ife.eco/ofce/sitemap.xml"),
    c("- name: a", "  url: https://ife.eco/a/sitemap.xml", "- name: a", "  url: https://ife.eco/b/sitemap.xml"),
    c("- name: a", "  url: https://www.ofce.fr/sitemap.xml"),
    c("- name: a", "  url: https://ife.eco/a/"),
    c("- name: a"),
    c("name: a"),
    c("- name: a", "  url: https://ife.eco/a/sitemap.xml", "  pages:", "    - 3"),
    c("- name: a", "  url: https://ife.eco/a/sitemap.xml", "  pages:", "    - https://www.ofce.fr/a/b.html"),
    c("- name: a", "  url: https://ife.eco/a/sitemap.xml", "  pages: []")
  )
  for (b in bad) {
    writeLines(b, f)
    expect_error(sitemap_sites_read(f))
  }
  expect_error(sitemap_sites_read(file.path(tempdir(), "absent.yml")))
})

# --- Étape de la CI ------------------------------------------------------------

sitemap_text <- function(locs, lastmod = NULL) {
  paste0(
    '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n',
    paste0("<url><loc>", locs, "</loc>", if (!is.null(lastmod)) paste0("<lastmod>", lastmod, "</lastmod>"), "</url>\n", collapse = ""),
    "</urlset>\n"
  )
}

# Faux hébergement : `srv$files` garde le contenu des fichiers du dossier de la
# base (`sitemap.xml`, `sitemaps/<nom>.xml`), servis à leur adresse publique.
# `remote` : contenu servi à l'adresse de chaque site (une condition : site en
# échec). `fail` : commande SSH en échec ("envoi", "index", "liste",
# "suppression"). `served_index` : texte servi à la place de l'index.
local_sitemap <- function(remote = list(), files = list(), fail = NULL, served_index = NULL, env = parent.frame()) {
  srv <- new.env()
  srv$files <- files
  srv$commands <- character()
  srv$fetched <- character()
  exit <- new.env()
  local_mocked_bindings(
    collect_now = function() "2026-12-15T06:17:42Z",
    collect_ci_exit = function(status) {
      exit$status <- status
      rlang::abort("sortie de la CI", class = "test_ci_exit")
    },
    hosting_ssh = function(ssh, command, input = NULL) {
      srv$commands <- c(srv$commands, command)
      kind <- if (startsWith(command, "mkdir")) {
        "envoi"
      } else if (grepl("sitemap.xml'$", command)) {
        "index"
      } else if (startsWith(command, "ls")) {
        "liste"
      } else {
        "suppression"
      }
      if (identical(fail, kind)) return(list(status = 1L, output = "Permission denied"))
      if (kind %in% c("envoi", "index")) {
        name <- sub("^.* '([^']+)'$", "\\1", command)
        srv$files[[name]] <- rawToChar(readBin(input, "raw", file.size(input)))
        return(list(status = 0L, output = character()))
      }
      parts <- grep("^sitemaps/", names(srv$files), value = TRUE)
      if (kind == "liste") return(list(status = 0L, output = c(sub("^sitemaps/", "", parts), ".tmp-ancien")))
      gone <- regmatches(command, gregexpr("'[^']+'", command))[[1]]
      gone <- paste0("sitemaps/", setdiff(gsub("'", "", gone), "sitemaps"))
      srv$files[gone] <- NULL
      list(status = 0L, output = character())
    },
    hosting_fetch = function(url, dest) {
      srv$fetched <- c(srv$fetched, url)
      url <- sub("\\?.*$", "", url)
      text <- if (startsWith(url, data_url)) {
        name <- sub(data_url, "", url, fixed = TRUE)
        if (name == "sitemap.xml" && !is.null(served_index)) served_index else srv$files[[name]]
      } else {
        remote[[url]]
      }
      if (inherits(text, "condition")) return(list(error = conditionMessage(text)))
      if (is.null(text)) return(list(absent = TRUE))
      writeBin(charToRaw(enc2utf8(text)), dest)
      list(path = dest)
    },
    .env = env
  )
  srv$exit <- exit
  srv
}

local_inputs <- function(records, sites, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  jsonlite::write_json(records, file.path(dir, "contents.json"), auto_unbox = TRUE, null = "null")
  # Un site : son adresse, ou list(url, pages).
  writeLines(
    unlist(lapply(names(sites), function(n) {
      s <- if (is.list(sites[[n]])) sites[[n]] else list(url = sites[[n]])
      c(
        paste0("- name: ", n), paste0("  url: ", s$url),
        if (length(s$pages)) c("  pages:", paste0("    - ", s$pages))
      )
    })),
    file.path(dir, "sitemaps.yml")
  )
  dir
}

run_sitemap <- function(dir, user = "ofceslud-contentdb", key = "cle", url = contents_url) {
  tryCatch(
    suppressMessages(sitemap_contents_ci(
      file.path(dir, "contents.json"), file.path(dir, "sitemaps.yml"),
      contents_url = url, user = user, key = key, report = file.path(dir, "sitemap-report.json")
    )),
    test_ci_exit = function(e) NULL
  )
}

locs_of <- function(text) {
  doc <- xml2::read_xml(text)
  xml2::xml_ns_strip(doc)
  xml2::xml_text(xml2::xml_find_all(doc, "//loc"))
}

base_records <- list(
  list(id = "ofce-wp-2027-1-fr", status = "published", url = "https://ife.eco/ofce/wp/2027/1/", date_published = "2027-01-15"),
  list(id = "ofce-post-x", status = "published", url = "https://www.ofce.fr/blog2024/fr/2026/20260930_HG_eg/",
       date_published = "2026-09-30"),
  list(id = "ofce-post-y", status = "retired", url = "https://www.ofce.fr/blog2024/fr/2026/y/", date_published = "2026-09-30")
)
sites <- list(
  ife = "https://ife.eco/sitemap.xml",
  blog = "https://ife.eco/ofce/blog2024/sitemap.xml",
  nowcast = "https://ife.eco/ofce/nowcast/sitemap.xml"
)
remote <- list(
  "https://ife.eco/sitemap.xml" = sitemap_text(c("https://ife.eco/", "https://ife.eco/legal/cookies.html")),
  "https://ife.eco/ofce/blog2024/sitemap.xml" = sitemap_text(c(
    "https://www.ofce.fr/blog2024/fr/2026/20260930_HG_eg/index.html",
    "https://www.ofce.fr/blog2024/fr/2026/y/index.html",
    "https://www.ofce.fr/blog2024/about.html"
  ), "2026-12-01T10:00:00.000Z"),
  "https://ife.eco/ofce/nowcast/sitemap.xml" = sitemap_text("https://www.ofce.fr/index.html")
)

test_that("un passage publie l'index et une partie par source, sans doublon ni adresse écartée", {
  srv <- local_sitemap(remote)
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_null(srv$exit$status)
  # D9 : l'adresse du nowcast est hors de son dossier ; sa partie, vide, n'est
  # pas publiée (le protocole n'admet pas un sitemap vide).
  expect_setequal(names(srv$files), c("sitemap.xml", paste0("sitemaps/", c("base", "ife", "blog"), ".xml")))
  expect_equal(
    locs_of(srv$files[["sitemap.xml"]]),
    paste0(data_url, "sitemaps/", c("base", "ife", "blog"), ".xml")
  )
  # S1 et S3 : la nouvelle publication, et le billet réécrit ; le billet retiré
  # n'y est pas.
  expect_equal(
    locs_of(srv$files[["sitemaps/base.xml"]]),
    c("https://ife.eco/ofce/blog2024/fr/2026/20260930_HG_eg/", "https://ife.eco/ofce/wp/2027/1/")
  )
  expect_match(srv$files[["sitemaps/base.xml"]], "<lastmod>2027-01-15</lastmod>", fixed = TRUE)
  expect_equal(locs_of(srv$files[["sitemaps/ife.xml"]]), c("https://ife.eco/", "https://ife.eco/legal/cookies.html"))
  # Site sans `pages` : le billet de la base n'est pas repris du blog ; le
  # billet retiré, encore dans le sitemap du blog, l'est (voir le test suivant).
  expect_equal(
    locs_of(srv$files[["sitemaps/blog.xml"]]),
    c("https://ife.eco/ofce/blog2024/about.html", "https://ife.eco/ofce/blog2024/fr/2026/y/")
  )
  # Écrits sous un nom temporaire puis renommés, l'index en dernier.
  envois <- srv$commands[grepl("mv ", srv$commands, fixed = TRUE)]
  expect_true(all(grepl("cat > '[^']*/?\\.[^']+\\.tmp'", envois)))
  expect_match(envois[length(envois)], "'sitemap.xml'$")
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_length(rep$failed, 0L)
  expect_equal(rep$excluded$nowcast, 1L)
  expect_null(rep$error)
})

test_that("un site avec `pages` ne donne que ces pages : un billet retiré de la base sort du sitemap", {
  blog_pages <- sites
  blog_pages$blog <- list(url = sites$blog, pages = "https://ife.eco/ofce/blog2024/about.html")
  srv <- local_sitemap(remote)
  dir <- local_inputs(base_records, blog_pages)
  run_sitemap(dir)

  expect_null(srv$exit$status)
  expect_equal(locs_of(srv$files[["sitemaps/blog.xml"]]), "https://ife.eco/ofce/blog2024/about.html")
  expect_match(srv$files[["sitemaps/blog.xml"]], "<lastmod>2026-12-01T10:00:00.000Z</lastmod>", fixed = TRUE)
  all_locs <- unlist(lapply(grep("^sitemaps/", names(srv$files), value = TRUE), function(f) locs_of(srv$files[[f]])))
  expect_false("https://ife.eco/ofce/blog2024/fr/2026/y/" %in% all_locs)
  # Les autres adresses du blog ne sont pas comptées comme écartées.
  expect_null(jsonlite::read_json(file.path(dir, "sitemap-report.json"))$excluded$blog)

  # Copie du passage précédent reprise quand le blog ne répond pas : même filtre.
  rem <- remote
  rem[["https://ife.eco/ofce/blog2024/sitemap.xml"]] <- simpleCondition("Timeout was reached")
  srv <- local_sitemap(rem, files = list("sitemaps/blog.xml" = sitemap_text(c(
    "https://ife.eco/ofce/blog2024/about.html", "https://ife.eco/ofce/blog2024/fr/2026/y/"
  ))))
  run_sitemap(dir)
  expect_equal(locs_of(srv$files[["sitemaps/blog.xml"]]), "https://ife.eco/ofce/blog2024/about.html")
})

test_that("un site qui ne répond pas garde ses adresses du passage précédent, filtrées contre la base", {
  previous <- list(
    "sitemaps/blog.xml" = sitemap_text(c(
      "https://ife.eco/ofce/blog2024/about.html", "https://ife.eco/ofce/blog2024/fr/2026/20260930_HG_eg/"
    ))
  )
  rem <- remote
  rem[["https://ife.eco/ofce/blog2024/sitemap.xml"]] <- simpleCondition("Timeout was reached")
  srv <- local_sitemap(rem, files = previous)
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_null(srv$exit$status)
  expect_equal(locs_of(srv$files[["sitemaps/blog.xml"]]), "https://ife.eco/ofce/blog2024/about.html")
  expect_length(locs_of(srv$files[["sitemaps/ife.xml"]]), 2L)
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_equal(rep$failed[[1]]$name, "blog")
  expect_equal(rep$failed[[1]]$url, "https://ife.eco/ofce/blog2024/sitemap.xml")
  expect_match(rep$failed[[1]]$cause, "Timeout")
})

test_that("un site illisible sans copie précédente n'a pas de partie", {
  rem <- remote
  rem[["https://ife.eco/ofce/blog2024/sitemap.xml"]] <- "<html>pas un sitemap</html>"
  srv <- local_sitemap(rem)
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_null(srv$exit$status)
  expect_null(srv$files[["sitemaps/blog.xml"]])
  expect_false(any(grepl("blog.xml", locs_of(srv$files[["sitemap.xml"]]), fixed = TRUE)))
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_equal(rep$failed[[1]]$name, "blog")
})

test_that("un site qui répond 404 est en échec, avec la réponse pour cause", {
  previous <- list("sitemaps/blog.xml" = sitemap_text("https://ife.eco/ofce/blog2024/about.html"))
  rem <- remote
  rem[["https://ife.eco/ofce/blog2024/sitemap.xml"]] <- NULL
  srv <- local_sitemap(rem, files = previous)
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_null(srv$exit$status)
  expect_equal(locs_of(srv$files[["sitemaps/blog.xml"]]), "https://ife.eco/ofce/blog2024/about.html")
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_equal(rep$failed[[1]]$name, "blog")
  expect_equal(rep$failed[[1]]$cause, "HTTP 404 Not Found")
})

test_that("une copie précédente illisible pour une autre raison qu'un 404 sort en 1 sans rien envoyer ni supprimer", {
  previous <- list(
    "sitemap.xml" = "ancien index",
    "sitemaps/blog.xml" = simpleCondition("HTTP 500 Internal Server Error")
  )
  rem <- remote
  rem[["https://ife.eco/ofce/blog2024/sitemap.xml"]] <- simpleCondition("Timeout was reached")
  srv <- local_sitemap(rem, files = previous)
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_equal(srv$exit$status, 1L)
  expect_length(srv$commands, 0L)
  expect_equal(srv$files[["sitemap.xml"]], "ancien index")
  expect_false(is.null(srv$files[["sitemaps/blog.xml"]]))
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_match(rep$error, "copie précédente de blog", fixed = TRUE)
  expect_match(rep$error, "HTTP 500", fixed = TRUE)
})

test_that("une partie devenue vide est supprimée, et chaque fichier publié est valide selon sitemaps.org", {
  previous <- list("sitemaps/nowcast.xml" = sitemap_text("https://ife.eco/ofce/nowcast/"))
  srv <- local_sitemap(remote, files = previous)
  run_sitemap(local_inputs(base_records, sites))

  expect_null(srv$exit$status)
  expect_null(srv$files[["sitemaps/nowcast.xml"]])
  # Un sitemap sans adresse serait refusé par le schéma (au moins un <url>).
  for (name in names(srv$files)) {
    doc <- xml2::read_xml(srv$files[[name]])
    expect_gt(length(xml2::xml_children(doc)), 0L)
  }
})

test_that("une base et des sites sans aucune adresse font sortir en 1 sans toucher au sitemap", {
  srv <- local_sitemap(list(), files = list("sitemap.xml" = "ancien index"))
  dir <- local_inputs(list(), list(nowcast = "https://ife.eco/ofce/nowcast/sitemap.xml"))
  run_sitemap(dir)
  expect_equal(srv$exit$status, 1L)
  expect_equal(srv$files[["sitemap.xml"]], "ancien index")
  expect_length(srv$commands, 0L)
})

test_that("un site retiré de la liste perd sa partie ; ses adresses restent par la base (S5)", {
  previous <- list(
    "sitemaps/ancien.xml" = sitemap_text("https://ife.eco/ofce/blog2024/fr/2026/20260930_HG_eg/"),
    "sitemaps/blog.xml" = sitemap_text("https://ife.eco/ofce/blog2024/about.html")
  )
  srv <- local_sitemap(remote, files = previous)
  run_sitemap(local_inputs(base_records, sites))

  expect_null(srv$exit$status)
  expect_null(srv$files[["sitemaps/ancien.xml"]])
  expect_false(any(grepl("ancien", locs_of(srv$files[["sitemap.xml"]]))))
  expect_true("https://ife.eco/ofce/blog2024/fr/2026/20260930_HG_eg/" %in% locs_of(srv$files[["sitemaps/base.xml"]]))
  # Un nom hors format du dossier n'est jamais supprimé.
  expect_false(any(grepl(".tmp-ancien", srv$commands, fixed = TRUE)))
})

test_that("un envoi en échec sort en 1 sans toucher à l'index ni rien supprimer", {
  previous <- list("sitemap.xml" = "ancien index", "sitemaps/ancien.xml" = sitemap_text("https://ife.eco/x"))
  srv <- local_sitemap(remote, files = previous, fail = "envoi")
  dir <- local_inputs(base_records, sites)
  run_sitemap(dir)

  expect_equal(srv$exit$status, 1L)
  expect_equal(srv$files[["sitemap.xml"]], "ancien index")
  expect_false(is.null(srv$files[["sitemaps/ancien.xml"]]))
  rep <- jsonlite::read_json(file.path(dir, "sitemap-report.json"))
  expect_match(rep$error, "envoi")
})

test_that("un index servi différent de celui envoyé sort en 1 sans rien supprimer", {
  previous <- list("sitemaps/ancien.xml" = sitemap_text("https://ife.eco/x"))
  srv <- local_sitemap(remote, files = previous, served_index = "autre")
  run_sitemap(local_inputs(base_records, sites))

  expect_equal(srv$exit$status, 1L)
  expect_false(is.null(srv$files[["sitemaps/ancien.xml"]]))
  expect_false(any(startsWith(srv$commands, "ls")))
})

test_that("une liste des sites invalide ou une base illisible sort en 1 sans connexion", {
  srv <- local_sitemap(remote)
  dir <- local_inputs(base_records, sites)
  writeLines("- name: Faux", file.path(dir, "sitemaps.yml"))
  run_sitemap(dir)
  expect_equal(srv$exit$status, 1L)
  expect_length(srv$commands, 0L)
  expect_match(jsonlite::read_json(file.path(dir, "sitemap-report.json"))$error, "liste des sites")

  srv <- local_sitemap(remote)
  dir <- local_inputs(base_records, sites)
  writeLines("{pas du json", file.path(dir, "contents.json"))
  run_sitemap(dir)
  expect_equal(srv$exit$status, 1L)
  expect_length(srv$commands, 0L)
})

test_that("un réglage manquant sort en 1 sans connexion", {
  for (args in list(list(url = ""), list(user = ""), list(key = ""))) {
    srv <- local_sitemap(remote)
    do.call(run_sitemap, c(list(local_inputs(base_records, sites)), args))
    expect_equal(srv$exit$status, 1L)
    expect_length(srv$commands, 0L)
  }
})

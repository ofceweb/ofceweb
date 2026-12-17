# Clé `zone` de l'en-tête : gabarits et mise à jour d'un `_quarto.yml` créé
# avec le gabarit 1.2.0, où la zone se saisissait dans `region`.

template_lines <- function(kind) {
  readLines(system.file(kind, "_quarto.yml", package = "ofceweb"), warn = FALSE)
}

# Le gabarit tel qu'ofceweb 1.2.0 le livrait : le commentaire 1.2.0 à la place
# du nouveau, et `region:` à la place de `zone:`.
template_1_2_0 <- function(kind) {
  lines <- template_lines(kind)
  i <- which(lines == zone_comment[[1L]])
  lines <- append(lines[-c(i, i + 1L)], zone_comment_1_2_0, after = i - 1L)
  lines[lines == "zone:"] <- "region:"
  lines
}

local_yaml <- function(lines, env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".yml", .local_envir = env)
  writeLines(lines, path)
  path
}

test_that("les gabarits ont une clé zone vide et pas de clé region (CA6)", {
  for (kind in c("setup_wp", "setup_pb")) {
    lines <- template_lines(kind)
    yml <- yaml::read_yaml(text = paste(lines, collapse = "\n"))
    expect_true("zone" %in% names(yml), label = kind)
    expect_null(yml[["zone"]])
    expect_false("region" %in% names(yml), label = kind)
    expect_equal(sum(lines %in% zone_comment), 2L)
  }
})

test_that("le gabarit 1.2.0 avec region vide devient le gabarit à jour (CA7)", {
  expect_equal(zone_comment_1_2_0, "# region : code d'une zone de la même liste (ex. fr), ou vide.")
  for (kind in c("setup_wp", "setup_pb")) {
    path <- local_yaml(template_1_2_0(kind))
    expect_message(status <- yaml_migrate_zone(path), "remplacée par `zone`")
    expect_equal(status, "migrated")
    expect_identical(readLines(path, warn = FALSE), template_lines(kind))
  }
})

test_that("sans le commentaire exact du gabarit 1.2.0, seule la clé change", {
  before <- c("title: Un WP", "# Ma zone", "region: ~", "jel: []")
  path <- local_yaml(before)
  expect_equal(suppressMessages(yaml_migrate_zone(path)), "migrated")
  expect_identical(readLines(path, warn = FALSE), c("title: Un WP", "# Ma zone", "zone: ~", "jel: []"))

  path <- local_yaml(c("region: \"\"", "lang: fr"))
  expect_equal(suppressMessages(yaml_migrate_zone(path)), "migrated")
  expect_identical(readLines(path, warn = FALSE), c("zone: \"\"", "lang: fr"))
})

test_that("region vide avec zone déjà présente : region retirée, une seule clé zone", {
  before <- c("categories: []", zone_comment_1_2_0, "#   Listes : x", "zone: fr", "region:", "lang: fr")
  path <- local_yaml(before)
  expect_no_message(status <- yaml_migrate_zone(path))
  expect_equal(status, "removed")
  after <- readLines(path, warn = FALSE)
  expect_identical(after, c("categories: []", "#   Listes : x", "zone: fr", "lang: fr"))
})

test_that("region remplie sans zone remplie : fichier inchangé, message (CA8)", {
  for (zone in list(NULL, "zone:")) {
    before <- c("categories: []", "region: fr", zone, "lang: fr")
    path <- local_yaml(before)
    expect_message(status <- yaml_migrate_zone(path), "la zone se saisit maintenant dans `zone`")
    expect_equal(status, "kept")
    expect_identical(readLines(path, warn = FALSE), before)
  }

  # Une valeur en bloc compte comme remplie.
  before <- c("region:", "  - fr", "lang: fr")
  path <- local_yaml(before)
  expect_equal(suppressMessages(yaml_migrate_zone(path)), "kept")
  expect_identical(readLines(path, warn = FALSE), before)
})

test_that("region et zone remplies, ou region absente : rien ne change, rien ne s'affiche (CA8)", {
  before <- c("region: GB", "zone: fr")
  path <- local_yaml(before)
  expect_no_message(status <- yaml_migrate_zone(path))
  expect_equal(status, "none")
  expect_identical(readLines(path, warn = FALSE), before)

  before <- c("zone: fr", "lang: fr")
  path <- local_yaml(before)
  expect_no_message(status <- yaml_migrate_zone(path))
  expect_equal(status, "none")
  expect_identical(readLines(path, warn = FALSE), before)
})

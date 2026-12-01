skip_if_not_installed("jsonvalidate")

exemples_auth <- function(...) system.file("schema", "exemples-authors", ..., package = "ofceweb")

# Écrit un référentiel d'essai : texte YAML brut.
local_authors <- function(text, env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".yml", .local_envir = env)
  writeLines(enc2utf8(text), path, useBytes = TRUE)
  path
}

expect_authors_error <- function(res, field, message, id = NULL) {
  e <- res$errors
  hit <- (if (is.na(field)) is.na(e$field) else e$field %in% field) &
    grepl(message, e$message, fixed = TRUE) &
    (if (is.null(id)) TRUE else e$id %in% id)
  expect_true(
    any(hit),
    info = paste0("attendu : [", field, "] ", message, "\nreçu :\n", paste(e$id, e$field, e$message, collapse = "\n"))
  )
}

expect_authors_valid <- function(res) {
  expect_true(res$valid, info = paste(res$errors$id, res$errors$field, res$errors$message, collapse = "\n"))
}

# --- Schéma et exemples (CA4) ------------------------------------------------

test_that("le schéma se charge et porte une description pour chaque champ", {
  schema <- jsonlite::read_json(manifest_schema_path("authors-1.0.json"))
  expect_equal(schema[["$schema"]], "http://json-schema.org/draft-07/schema#")
  expect_match(schema[["$id"]], "^https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/authors-1.0.json$")
  expect_equal(schema$type, "array")
  expect_false(schema$items$additionalProperties)
  expect_setequal(unlist(schema$items$required), c("id", "name"))
  expect_setequal(names(schema$items$properties), c("id", "name", "aliases", "orcid"))
  for (nm in names(schema$items$properties)) {
    expect_true(nzchar(schema$items$properties[[nm]]$description %||% ""), info = nm)
  }
})

test_that("chaque exemple valide est accepté", {
  files <- list.files(exemples_auth("valides"), full.names = TRUE)
  expect_gte(length(files), 3L)
  for (f in files) expect_authors_valid(check_authors(f))
})

cas_auth <- yaml::read_yaml(exemples_auth("invalides.yml"))

test_that("invalides.yml et le dossier des exemples invalides se correspondent", {
  expect_setequal(names(cas_auth), list.files(exemples_auth("invalides")))
  for (nm in names(cas_auth)) {
    expect_true(length(cas_auth[[nm]]$errors) >= 1L, info = nm)
    expect_true(nzchar(cas_auth[[nm]]$description %||% ""), info = nm)
  }
})

test_that("chaque exemple invalide est rejeté avec l'erreur attendue", {
  for (nm in names(cas_auth)) {
    res <- expect_no_error(check_authors(exemples_auth("invalides", nm)))
    expect_false(res$valid, label = nm)
    for (err in cas_auth[[nm]]$errors) expect_authors_error(res, err$field %||% NA_character_, err$message)
  }
})

test_that("un alias à un seul élément reste une liste et passe le schéma", {
  path <- local_authors("- id: herve-peleraux\n  name: Hervé Péléraux\n  aliases:\n    - Hervé Péléreaux\n")
  res <- check_authors(path)
  expect_authors_valid(res)
  expect_equal(res$n_authors, 1L)
  expect_equal(res$authors[[1]]$aliases, list("Hervé Péléreaux"))
})

test_that("une erreur de schéma nomme la fiche par sa position et son id", {
  path <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n- id: paul-malliet\n  name: Paul Malliet\n  orcid: x\n")
  res <- check_authors(path)
  expect_authors_error(res, "orcid", "ORCID", id = "paul-malliet")
  expect_equal(res$errors$entry, 2L)
})

# --- Règles hors schéma (D7, S8, S9) ---------------------------------------------

test_that("S8 : un id porté par deux fiches est refusé", {
  path <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n- id: xavier-timbeau\n  name: X. Timbeau\n")
  expect_authors_error(check_authors(path), "id", "xavier-timbeau est porté par plusieurs fiches", id = "xavier-timbeau")
})

test_that("S8 : un alias porté par deux fiches est refusé, en nommant les deux", {
  path <- local_authors(paste0(
    "- id: muriel-pucci\n  name: Muriel Pucci-Porte\n  aliases: [Muriel Pucci]\n",
    "- id: muriel-pucci-2\n  name: Muriel Pucci Martin\n  aliases: [Muriel Pucci]\n"
  ))
  res <- check_authors(path)
  expect_authors_error(res, "aliases", "Muriel Pucci")
  expect_match(res$errors$message, "muriel-pucci", fixed = TRUE)
  expect_match(res$errors$message, "muriel-pucci-2", fixed = TRUE)
})

test_that("S8 : le name d'une fiche égal à l'alias d'une autre une fois normalisé est refusé", {
  path <- local_authors(paste0(
    "- id: guillaume-allegre\n  name: Guillaume Allègre\n",
    "- id: guillaume-allegre-2\n  name: G. Allègre\n  aliases: [Guillaume Allégre]\n"
  ))
  expect_authors_error(check_authors(path), "aliases", "se confondent")
})

test_that("un alias égal au name de sa propre fiche est accepté", {
  path <- local_authors("- id: guillaume-allegre\n  name: Guillaume Allègre\n  aliases: [Guillaume Allégre, GUILLAUME ALLEGRE]\n")
  expect_authors_valid(check_authors(path))
})

test_that("un nom vide une fois normalisé est refusé", {
  path <- local_authors("- id: x\n  name: \"...\"\n")
  expect_authors_error(check_authors(path), "name", "aucune lettre")
})

test_that("S9 : un id supprimé par rapport à la version précédente est refusé", {
  before <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n- id: paul-malliet\n  name: Paul Malliet\n")
  after <- local_authors("- id: paul-malliet\n  name: Paul Malliet\n")
  expect_authors_error(check_authors(after, previous = before), "id", "xavier-timbeau a disparu", id = "xavier-timbeau")
})

test_that("S9 : un id renommé compte comme une suppression", {
  before <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n")
  after <- local_authors("- id: timbeau-xavier\n  name: Xavier Timbeau\n")
  expect_authors_error(check_authors(after, previous = before), "id", "xavier-timbeau a disparu")
})

test_that("une version précédente absente ou vide ne compare rien", {
  after <- local_authors("- id: paul-malliet\n  name: Paul Malliet\n")
  expect_authors_valid(check_authors(after, previous = NULL))
  expect_authors_valid(check_authors(after, previous = file.path(tempdir(), "absent.yml")))
  expect_authors_valid(check_authors(after, previous = local_authors("")))
})

test_that("un ajout de fiche ou d'alias passe", {
  before <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n")
  after <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n  aliases: [X. Timbeau]\n- id: paul-malliet\n  name: Paul Malliet\n")
  expect_authors_valid(check_authors(after, previous = before))
})

test_that("un référentiel absent est refusé, sans erreur R", {
  res <- expect_no_error(check_authors(file.path(tempdir(), "nulle-part", "authors.yml")))
  expect_false(res$valid)
  expect_authors_error(res, NA_character_, "référentiel introuvable")
})

test_that("S8 : plusieurs erreurs sont rendues ensemble", {
  path <- local_authors(paste0(
    "- id: Xavier\n  name: Xavier Timbeau\n",
    "- id: paul-malliet\n  name: Paul Malliet\n  email: x\n",
    "- id: paul-malliet\n  name: P. Malliet\n"
  ))
  before <- local_authors("- id: eric-heyer\n  name: Eric Heyer\n")
  res <- check_authors(path, previous = before)
  expect_authors_error(res, "id", "prenom-nom")
  expect_authors_error(res, "email", "champ inconnu")
  expect_authors_error(res, "id", "plusieurs fiches")
  expect_authors_error(res, "id", "eric-heyer a disparu")
})

# --- Normalisation (D5) ------------------------------------------------------

test_that("author_key() ignore casse, accents, ponctuation et espaces en trop", {
  expect_equal(author_key("Guillaume Allègre"), "guillaume allegre")
  expect_equal(author_key("Guillaume Allégre"), author_key("GUILLAUME  allegre "))
  expect_equal(author_key("Muriel Pucci-Porte"), author_key("Muriel Pucci Porte"))
  expect_equal(author_key("Édouard Gaudot"), "edouard gaudot")
  expect_equal(author_key("séminaire OFCE / CEVIPOF"), author_key("Séminaire OFCE/CEVIPOF"))
  expect_equal(author_key("X. Timbeau"), "x timbeau")
  expect_false(author_key("Hervé Péléraux") == author_key("Hervé Péléreaux"))
})

# --- Affichage et CI ---------------------------------------------------------

test_that("print() annonce le verdict et une ligne par erreur", {
  ok <- check_authors(local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n"))
  expect_match(capture_messages(print(ok)), "Référentiel valide : 1 auteur\\.")
  bad <- check_authors(local_authors("- id: X\n  name: Xavier {Timbeau}\n  email: y\n"))
  msgs <- capture_messages(print(bad))
  expect_match(msgs[1], "Référentiel invalide : 2 erreurs")
  expect_length(msgs, 3L)
})

test_that("check_authors_ci() sort en échec sur un référentiel invalide, pas sur un référentiel valide", {
  status <- NULL
  local_mocked_bindings(authors_ci_exit = function(s) status <<- s)
  good <- local_authors("- id: xavier-timbeau\n  name: Xavier Timbeau\n")
  suppressMessages(check_authors_ci(good, previous_file = NULL))
  expect_null(status)

  before <- local_authors("- id: paul-malliet\n  name: Paul Malliet\n")
  suppressMessages(check_authors_ci(good, previous_file = before))
  expect_equal(status, 1L)
})

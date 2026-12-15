skip_if_not_installed("jsonvalidate")

exemples_cl <- function(...) system.file("schema", "exemples-classement", ..., package = "ofceweb")

local_classement <- function(text, env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".yml", .local_envir = env)
  writeLines(enc2utf8(text), path, useBytes = TRUE)
  path
}

expect_classement_error <- function(res, field, message) {
  e <- res$errors
  hit <- (if (is.na(field)) is.na(e$field) else e$field %in% field) & grepl(message, e$message, fixed = TRUE)
  expect_true(
    any(hit),
    info = paste0("attendu : [", field, "] ", message, "\nreçu :\n", paste(classement_error_text(e), collapse = "\n"))
  )
}

expect_classement_valid <- function(res) {
  expect_true(res$valid, info = paste(classement_error_text(res$errors), collapse = "\n"))
}

# --- Schéma et exemples (CA1, S9) -------------------------------------------

test_that("le schéma se charge et porte une description pour chaque champ", {
  schema <- jsonlite::read_json(manifest_schema_path("classement-1.0.json"))
  expect_equal(schema[["$schema"]], "http://json-schema.org/draft-07/schema#")
  expect_match(schema[["$id"]], "^https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/classement-1.0.json$")
  expect_false(schema$additionalProperties)
  expect_setequal(unlist(schema$required), c("themes", "regions"))
  for (l in c("themes", "regions")) {
    expect_true(nzchar(schema$properties[[l]]$description %||% ""), info = l)
    expect_false(schema$properties[[l]]$items$additionalProperties)
    for (nm in names(schema$properties[[l]]$items$properties)) {
      expect_true(nzchar(schema$properties[[l]]$items$properties[[nm]]$description %||% ""), info = paste(l, nm))
    }
  }
})

test_that("chaque exemple valide est accepté", {
  files <- list.files(exemples_cl("valides"), full.names = TRUE)
  expect_gte(length(files), 2L)
  for (f in files) expect_classement_valid(check_classement(f))
})

cas_cl <- yaml::read_yaml(exemples_cl("invalides.yml"))

test_that("invalides.yml et le dossier des exemples invalides se correspondent", {
  expect_setequal(names(cas_cl), list.files(exemples_cl("invalides")))
  for (nm in names(cas_cl)) {
    expect_true(length(cas_cl[[nm]]$errors) >= 1L, info = nm)
    expect_true(nzchar(cas_cl[[nm]]$description %||% ""), info = nm)
  }
})

test_that("chaque exemple invalide est rejeté avec l'erreur attendue", {
  for (nm in names(cas_cl)) {
    res <- expect_no_error(check_classement(exemples_cl("invalides", nm)))
    expect_false(res$valid, label = nm)
    for (err in cas_cl[[nm]]$errors) expect_classement_error(res, err$field %||% NA_character_, err$message)
  }
})

test_that("une erreur nomme la liste et la position de l'entrée", {
  path <- local_classement(paste(
    "themes:", "  - fr: Emploi", "    en: Employment", "  - fr: Inflation", "regions: []",
    sep = "\n"
  ))
  res <- check_classement(path)
  expect_equal(res$errors$list, "themes")
  expect_equal(res$errors$entry, 2L)
  expect_match(classement_error_text(res$errors), "^thème 2, en : ")
})

test_that("les deux libellés d'un même thème peuvent être égaux", {
  path <- local_classement("themes:\n  - fr: Agriculture\n    en: agriculture\nregions: []\n")
  expect_classement_valid(check_classement(path))
})

test_that("la ponctuation compte : deux libellés qui ne diffèrent que par elle sont distincts", {
  path <- local_classement(paste(
    "themes:", "  - fr: Union européenne", "    en: European Union",
    "  - fr: Union-européenne", "    en: European-Union", "regions: []",
    sep = "\n"
  ))
  expect_classement_valid(check_classement(path))
})

test_that("un fichier absent est une erreur, pas une erreur R", {
  res <- expect_no_error(check_classement(file.path(tempdir(), "absent-classement.yml")))
  expect_false(res$valid)
  expect_classement_error(res, NA_character_, "introuvables")
})

test_that("un fichier vide est refusé", {
  path <- local_classement("")
  res <- check_classement(path)
  expect_false(res$valid)
  expect_classement_error(res, NA_character_, "fichier vide")
})

test_that("check_classement_ci() sort en 1 sur des listes invalides, et rend le résultat sinon", {
  status <- NULL
  local_mocked_bindings(classement_ci_exit = function(s) status <<- s)
  expect_message(check_classement_ci(exemples_cl("invalides", "theme-sans-en.yml")), "invalides")
  expect_equal(status, 1L)

  status <- NULL
  expect_message(res <- check_classement_ci(exemples_cl("valides", "complet.yml")), "3 thèmes, 3 zones")
  expect_null(status)
  expect_true(res$valid)
})

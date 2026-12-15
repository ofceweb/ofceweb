# Rapprochement avec les listes du classement, sans réseau.

classement_test <- list(
  themes = list(
    list(fr = "Politique budgétaire", en = "Fiscal policy"),
    list(fr = "Emploi", en = "Employment"),
    list(fr = "Agriculture", en = "Agriculture")
  ),
  regions = list(
    list(code = "fr", fr = "France", en = "France"),
    list(code = "world", fr = "Monde", en = "World")
  )
)

test_that("classement_key() ignore la casse, les accents et les espaces de bord, et rien d'autre", {
  expect_equal(classement_key(c("Politique budgétaire", " POLITIQUE BUDGÉTAIRE ", "politique budgetaire")),
               rep("politique budgetaire", 3))
  expect_false(classement_key("Politique-budgétaire") == classement_key("Politique budgétaire"))
  expect_false(classement_key("Politique  budgétaire") == classement_key("Politique budgétaire"))
})

test_that("classement_index() fait pointer chaque libellé vers lui-même, et chaque code vers le code", {
  idx <- classement_index(classement_test)
  expect_equal(unname(idx$themes[c("politique budgetaire", "fiscal policy", "agriculture")]),
               c("Politique budgétaire", "Fiscal policy", "Agriculture"))
  expect_equal(unname(idx$regions[c("fr", "world")]), c("fr", "world"))
  # Une zone ne se reconnaît pas à son libellé.
  expect_true(is.na(idx$regions["france"]))
})

test_that("classement_apply() remplace les valeurs reconnues, garde les autres et retire les doublons", {
  idx <- classement_index(classement_test)
  res <- classement_apply(list("politique budgetaire", "Budget de l'État", "Emploi", "emploi", "FISCAL POLICY"), idx$themes)
  expect_equal(res$values, c("Politique budgétaire", "Budget de l'État", "Emploi", "Fiscal policy"))
  expect_equal(res$unlisted, "Budget de l'État")

  expect_equal(classement_apply("FR", idx$regions), list(values = "fr", unlisted = character()))
  expect_equal(classement_apply("france", idx$regions), list(values = "france", unlisted = "france"))
  expect_equal(classement_apply(NULL, idx$regions), list(values = character(), unlisted = character()))
})

test_that("manifest_classement() remet les valeurs dans la forme de la liste (CA11)", {
  local_mocked_bindings(classement_fetch = function() classement_test)
  res <- manifest_classement(list("politique budgetaire", "Emploi", "emploi"), "FR")
  expect_equal(res$categories, list("Politique budgétaire", "Emploi"))
  expect_equal(res$region, "fr")
  expect_equal(nrow(res$unlisted), 0L)
  expect_true(res$checked)
})

test_that("manifest_classement() garde les valeurs telles quelles quand la liste est injoignable", {
  local_mocked_bindings(classement_fetch = function() NULL)
  res <- manifest_classement(list("politique budgetaire"), "FR")
  expect_equal(res$categories, list("politique budgetaire"))
  expect_equal(res$region, "FR")
  expect_false(res$checked)
})

test_that("classement_diag() avertit pour une valeur hors liste et ne bloque jamais (CA4)", {
  local_mocked_bindings(classement_fetch = function() classement_test)
  ok <- classement_diag(list("Fiscal policy"), "fr")
  expect_equal(ok$status, "ok")

  w <- classement_diag(list("Budget de l'État", "Emploi"), "france")
  expect_equal(w$status, "warning")
  expect_match(w$message, "categories : « Budget de l'État »", fixed = TRUE)
  expect_match(w$message, "region : « france »", fixed = TRUE)
  expect_match(w$message, classement_page, fixed = TRUE)

  local_mocked_bindings(classement_fetch = function() NULL)
  n <- classement_diag(list("Budget de l'État"), NULL)
  expect_equal(n$status, "warning")
  expect_match(n$message, "non contrôlé")
})

test_that("classement_fetch() rend NULL sans réseau et ne réessaie pas dans la session", {
  old <- as.list(.manifest_cache)[c("classement", "classement_fetched")]
  withr::defer({
    .manifest_cache$classement <- old$classement
    .manifest_cache$classement_fetched <- old$classement_fetched
  })
  .manifest_cache$classement_fetched <- NULL
  calls <- 0L
  local_mocked_bindings(
    req_perform = function(...) {
      calls <<- calls + 1L
      stop("pas de réseau")
    },
    .package = "httr2"
  )
  expect_null(classement_fetch())
  expect_null(classement_fetch())
  expect_equal(calls, 1L)
})

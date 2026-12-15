skip_if_not_installed("jsonvalidate")

# Étape 7 de la collecte : thèmes et zone comparés aux listes du classement
# (classement.yml). Listes des journaux d'essai : classement_yml
# (helper-collect_contents.R).

collect_cl <- function(m, classement = classement_yml, previous = NULL, env = parent.frame()) {
  root <- local_journal(list(declaration(m$id)), classement = classement, env = env)
  local_site(stats::setNames(list(m), murl(m$id)), env = env)
  collect_contents(root, previous = previous)
}

test_that("S11 : une valeur reconnue malgré la casse ou les accents prend la forme de la liste", {
  m <- manifest(categories = list("politique budgetaire", "EMPLOI", "Emploi"), region = "FR")
  res <- collect_cl(m)
  r <- rec(res, m$id)
  expect_equal(r$categories, list("Politique budgétaire", "Emploi"))
  expect_equal(r$region, "fr")
  expect_equal(nrow(res$anomalies), 0L)
  expect_equal(names(res$classement), c("themes", "regions"))
})

test_that("S2 : un libellé anglais est reconnu et gardé en anglais", {
  m <- manifest(categories = list("fiscal policy"))
  expect_equal(rec(collect_cl(m), m$id)$categories, list("Fiscal policy"))
})

test_that("S12 : manifeste de PDF seul écrit à la main, en majuscules", {
  m <- jsonlite::read_json(exemples("valides", "pdf.json"))
  m$categories <- list("POLITIQUE BUDGÉTAIRE")
  root <- local_journal(list(declaration(m$id)))
  local_site(stats::setNames(list(m), murl(m$id)))
  res <- collect_contents(root)
  expect_equal(rec(res, m$id)$categories, list("Politique budgétaire"))
  expect_equal(nrow(res$anomalies), 0L)
})

test_that("CA7 : une valeur hors liste est gardée telle qu'écrite, sans anomalie", {
  m <- manifest(categories = list("Budget de l'État", "emploi"), region = "france")
  res <- collect_cl(m)
  r <- rec(res, m$id)
  expect_equal(r$categories, list("Budget de l'État", "Emploi"))
  expect_equal(r$region, "france")
  expect_equal(nrow(res$anomalies), 0L)
})

test_that("une zone absente ou null reste absente ou null", {
  m <- manifest(categories = list("Emploi"), region = NULL)
  expect_null(rec(collect_cl(m), m$id)$region)
})

test_that("un enregistrement repris de la base précédente est remis dans la forme de la liste", {
  id <- "ofce-wp-2026-6-fr"
  root <- local_journal(list(declaration(id)))
  local_site(list())
  old <- c(manifest(id, categories = list("emploi"), region = "FR"), list(
    author_ids = list("xavier-timbeau"), children = list(), status = "published",
    manifest_url = murl(id), collected_at = "2026-10-01T08:00:00Z"
  ))
  res <- collect_contents(root, previous = list(old))
  expect_equal(rec(res, id)$categories, list("Emploi"))
  expect_equal(rec(res, id)$region, "fr")
  expect_anomaly(res, "manifest_unreachable", id)
})

test_that("listes invalides : rien n'est remplacé, une seule anomalie classement_invalid", {
  m <- manifest(categories = list("emploi"), region = "FR")
  res <- collect_cl(m, classement = "themes:\n  - fr: Emploi\nregions: []\n")
  expect_equal(rec(res, m$id)$categories, list("emploi"))
  expect_equal(rec(res, m$id)$region, "FR")
  expect_anomaly(res, "classement_invalid", message = "thème 1, en")
  expect_equal(nrow(res$anomalies), 1L)
  expect_true(is.na(res$anomalies$id))
  expect_equal(res$anomalies$file, "classement.yml")
  expect_null(res$classement)
})

test_that("listes absentes : une anomalie classement_invalid, et la collecte continue", {
  m <- manifest(categories = list("emploi"))
  res <- collect_cl(m, classement = NULL)
  expect_equal(rec(res, m$id)$categories, list("emploi"))
  expect_anomaly(res, "classement_invalid", message = "introuvables")
})

test_that("write_contents() écrit les thèmes remis en forme en tableau JSON", {
  m <- manifest(categories = list("emploi"))
  res <- collect_cl(m)
  path <- withr::local_tempfile(fileext = ".json")
  write_contents(res, path)
  expect_equal(jsonlite::read_json(path)[[1]]$categories, list("Emploi"))
})

skip_if_not_installed("jsonvalidate")

# Rapprochement des noms avec le référentiel des auteurs (authors.yml).

ref_yml <- paste0(
  "- id: guillaume-allegre\n  name: Guillaume Allègre\n",
  "- id: herve-peleraux\n  name: Hervé Péléraux\n  aliases: [Hervé Péléreaux]\n",
  "- id: muriel-pucci\n  name: Muriel Pucci-Porte\n  aliases: [Muriel Pucci]\n",
  "- id: xavier-timbeau\n  name: Xavier Timbeau\n",
  "- id: departement-analyse-prevision\n  name: Département Analyse et prévision\n"
)

# Collecte un seul WP signé `authors`, avec le référentiel `yml`.
collect_one <- function(authors, yml = ref_yml, previous = NULL, id = "ofce-wp-2026-6-fr", env = parent.frame()) {
  root <- local_journal(list(declaration(id)), authors = yml, env = env)
  local_site(stats::setNames(list(manifest(id, authors = as.list(authors))), murl(id)), env = env)
  collect_contents(root, previous = previous)
}

prev_record <- function(id, authors, author_ids) {
  c(manifest(id, authors = as.list(authors)), list(
    author_ids = author_ids, children = list(), status = "published",
    manifest_url = murl(id), collected_at = "2026-10-01T08:00:00Z"
  ))
}

# --- Rapprochement (S1-S4, S6, S7) ---------------------------------------------

test_that("S1 : chaque nom est rapproché de sa fiche, dans l'ordre de authors", {
  res <- collect_one(c("Guillaume Allègre", "Xavier Timbeau"))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("guillaume-allegre", "xavier-timbeau"))
  expect_equal(nrow(res$anomalies), 0L)
})

test_that("S2 : une variante d'accent, de tiret, de casse ou d'espaces est rapprochée sans alias", {
  res <- collect_one(c("Guillaume Allégre", "Muriel Pucci Porte", "XAVIER  timbeau "))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("guillaume-allegre", "muriel-pucci", "xavier-timbeau"))
  expect_equal(nrow(res$anomalies), 0L)
})

test_that("S3 : un alias est rapproché", {
  res <- collect_one("Hervé Péléreaux")
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("herve-peleraux"))
})

test_that("S4 : un nom inconnu donne null et une anomalie author_unknown", {
  res <- collect_one(c("Xavier Timbeau", "Jeanne Inconnue"))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("xavier-timbeau", NULL))
  expect_anomaly(res, "author_unknown", "ofce-wp-2026-6-fr", "Jeanne Inconnue")
  a <- res$anomalies[res$anomalies$type == "author_unknown", ]
  expect_equal(nrow(a), 1L)
  expect_equal(a$file, "registry/2026/ofce-wp-2026-6-fr.json")
})

test_that("S5 : un alias ajouté rapproche le nom à la collecte suivante, sans toucher au manifeste", {
  res <- collect_one("Jeanne Inconnue")
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list(NULL))
  res <- collect_one("Jeanne Inconnue", yml = paste0(ref_yml, "- id: jeanne-inconnue\n  name: Jeanne Inconnue\n"))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("jeanne-inconnue"))
  expect_equal(nrow(res$anomalies), 0L)
})

test_that("S6 : après un changement de nom, l'ancien et le nouveau nom donnent le même id", {
  res <- collect_one(c("Muriel Pucci", "Muriel Pucci-Porte"))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("muriel-pucci", "muriel-pucci"))
})

test_that("S7 : une signature collective est rapprochée comme un nom", {
  res <- collect_one("Département Analyse et prévision")
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("departement-analyse-prevision"))
})

test_that("les posts du blog et les contenus retirés sont rapprochés", {
  root <- local_journal(list(declaration("ofce-blog", status = "retired")), authors = ref_yml)
  local_site(list("https://www.ofce.fr/test/ofce-blog/v0/manifest.json" = list(
    blog(), post("ofce-post-2026-1-fr", "2026-05-01", authors = list("Guillaume Allégre"))
  )))
  res <- collect_contents(root)
  expect_equal(rec(res, "ofce-post-2026-1-fr")$author_ids, list("guillaume-allegre"))
  expect_equal(rec(res, "ofce-post-2026-1-fr")$status, "retired")
  expect_equal(rec(res, "ofce-blog")$author_ids, list())
})

test_that("un enregistrement repris de la base précédente est rapproché avec le référentiel courant", {
  id <- "ofce-wp-2026-6-fr"
  root <- local_journal(list(declaration(id)), authors = ref_yml)
  local_site(list())
  old <- prev_record(id, "Hervé Péléreaux", list(NULL))
  res <- collect_contents(root, previous = list(old))
  expect_equal(rec(res, id)$author_ids, list("herve-peleraux"))
  expect_anomaly(res, "manifest_unreachable", id)
})

test_that("cas limites : même nom deux fois, authors vide", {
  res <- collect_one(c("Xavier Timbeau", "Xavier Timbeau"))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("xavier-timbeau", "xavier-timbeau"))
  res <- collect_one(character())
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list())
})

test_that("les anomalies author_unknown suivent l'ordre des id", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr"), declaration("ofce-wp-2025-23-fr")), authors = ref_yml)
  local_site(list(
    "https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest("ofce-wp-2026-6-fr", authors = list("B")),
    "https://www.ofce.fr/test/ofce-wp-2025-23-fr/v0/manifest.json" = manifest("ofce-wp-2025-23-fr", authors = list("A"))
  ))
  a <- collect_contents(root)$anomalies
  expect_equal(a$id, c("ofce-wp-2025-23-fr", "ofce-wp-2026-6-fr"))
})

# --- Référentiel invalide ou absent (S10, D9, D10) ---------------------------------

test_that("S10 : référentiel invalide, les author_ids d'un contenu aux auteurs inchangés sont repris", {
  id <- "ofce-wp-2026-6-fr"
  old <- prev_record(id, c("Guillaume Allègre", "Xavier Timbeau"), list("guillaume-allegre", "xavier-timbeau"))
  res <- collect_one(c("Guillaume Allègre", "Xavier Timbeau"), yml = "- id: X\n  name: Xavier\n", previous = list(old))

  expect_equal(rec(res, id)$author_ids, list("guillaume-allegre", "xavier-timbeau"))
  expect_anomaly(res, "authors_invalid", message = "prenom-nom")
  expect_equal(sum(res$anomalies$type == "authors_invalid"), 1L)
  expect_false("author_unknown" %in% res$anomalies$type)
  expect_true(is.na(res$anomalies$id[res$anomalies$type == "authors_invalid"]))
  expect_equal(res$anomalies$file[res$anomalies$type == "authors_invalid"], "authors.yml")
})

test_that("S10 : référentiel invalide, un contenu aux auteurs modifiés ou nouveau reçoit des null", {
  old <- prev_record("ofce-wp-2026-6-fr", "Xavier Timbeau", list("xavier-timbeau"))
  res <- collect_one(c("Xavier Timbeau", "Paul Malliet"), yml = "- id: X\n  name: Xavier\n", previous = list(old))
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list(NULL, NULL))

  res <- collect_one("Xavier Timbeau", yml = "- id: X\n  name: Xavier\n", previous = list(old), id = "ofce-wp-2026-12-fr")
  expect_equal(rec(res, "ofce-wp-2026-12-fr")$author_ids, list(NULL))
  expect_false("author_unknown" %in% res$anomalies$type)
})

test_that("référentiel absent : une seule anomalie authors_invalid, et des null sans base précédente", {
  res <- collect_one("Xavier Timbeau", yml = NULL)
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list(NULL))
  expect_anomaly(res, "authors_invalid", message = "référentiel introuvable")
  expect_equal(nrow(res$anomalies), 1L)
})

test_that("référentiel ailleurs que dans root : argument authors", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")), authors = NULL)
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-6-fr", authors = list("Hervé Péléreaux"))))
  path <- withr::local_tempfile(fileext = ".yml")
  writeLines(enc2utf8(ref_yml), path, useBytes = TRUE)
  res <- collect_contents(root, authors = path)
  expect_equal(rec(res, "ofce-wp-2026-6-fr")$author_ids, list("herve-peleraux"))
})

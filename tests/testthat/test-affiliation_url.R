# patch_affiliation_url() : les anciennes adresses de l'OFCE sont remplacées
# dans le champ `affiliation-url`, sans toucher au reste du fichier.

test_that("patch_affiliation_url() replaces every former OFCE address", {
  bases <- c("ofce.fr", "www.ofce.fr", "ofce.sciences-po.fr", "www.ofce.sciences-po.fr")
  old <- as.vector(outer(c("http://", "https://"), bases, paste0))
  old <- c(old, paste0(old, "/"))
  expect_equal(
    patch_affiliation_url(paste0("    affiliation-url: ", old)),
    rep("    affiliation-url: https://ife.eco/ofce/", length(old))
  )
})

test_that("patch_affiliation_url() keeps quotes, comments and list dashes", {
  expect_equal(
    patch_affiliation_url(c(
      "  - affiliation-url: \"https://www.ofce.fr\"",
      "    affiliation-url: 'http://www.ofce.fr/'   # site",
      "    affiliation-url:   http://www.ofce.fr  "
    )),
    c(
      "  - affiliation-url: \"https://ife.eco/ofce/\"",
      "    affiliation-url: 'https://ife.eco/ofce/'   # site",
      "    affiliation-url:   https://ife.eco/ofce/  "
    )
  )
})

test_that("patch_affiliation_url() leaves any other value or field untouched", {
  lines <- c(
    "    affiliation-url: https://ife.eco",
    "    affiliation-url: https://ife.eco/ofce",
    "    affiliation-url: https://www.ofce.fr/equipe/",
    "    affiliation-url: https://www.ofce.fr?lang=en",
    "    affiliation-url: https://www.ofce.fr.example.org",
    "    affiliation-url: https://staging.ofce.fr/",
    "    affiliation-url: https://wwwXofce.fr",
    "    affiliation-url: \"https://www.ofce.fr'",
    "    # affiliation-url: https://www.ofce.fr",
    "    url: https://www.ofce.fr",
    "    my-affiliation-url: https://www.ofce.fr"
  )
  expect_identical(patch_affiliation_url(lines), lines)
})

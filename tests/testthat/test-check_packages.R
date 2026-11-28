make_repo <- function(env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir.create(file.path(root, "R"))
  dir.create(file.path(root, "_site"))
  dir.create(file.path(root, "renv"))

  writeLines(c(
    "library(zzpkga)",
    "suppressPackageStartupMessages(library('zzpkgb'))",
    "x <- zzpkgc::f(1) |> zzpkgd:::g()",
    "requireNamespace('zzpkge', quietly = TRUE)",
    "# library(zzcomment)",
    "msg <- 'library(zzstring)'",
    "library(stats)",
    "pkg <- 'zzdyn'; library(pkg, character.only = TRUE)",
    "m[1, ]"
  ), file.path(root, "R", "a.R"))

  writeLines(c(
    "---", "title: t", "---", "",
    "Texte avec `r zzinline::f()` en ligne.", "",
    "```{r}", "#| echo: false", "library(zzqmd)", "```", "",
    "```python", "import zzpython", "```"
  ), file.path(root, "doc.qmd"))

  writeLines("library(zzsite)", file.path(root, "_site", "x.R"))
  writeLines("library(zzrenv)", file.path(root, "renv", "x.R"))
  root
}

test_that("scan_packages relève library/require/:: et ignore le bruit", {
  root <- make_repo()
  res <- scan_packages(normalizePath(root), description = TRUE)

  expect_setequal(
    res$package,
    c("zzpkga", "zzpkgb", "zzpkgc", "zzpkgd", "zzpkge", "zzinline", "zzqmd")
  )
  expect_equal(res$files[[which(res$package == "zzqmd")]], "doc.qmd")
})

test_that("requireNamespace(symbole) n'est pas pris pour un package", {
  expect_equal(code_packages("requireNamespace(x)"), character())
  expect_equal(code_packages("library(x)"), "x")
  expect_equal(code_packages("library(package = x)"), "x")
})

test_that("le DESCRIPTION est lu, sans le package lui-même ni R", {
  root <- withr::local_tempdir()
  writeLines(c(
    "Package: monpkg", "Version: 1.0",
    "Depends: R (>= 4.0)", "Imports: zzimp (>= 1.0),", "    zzimp2",
    "Suggests: zzsug, monpkg"
  ), file.path(root, "DESCRIPTION"))

  res <- scan_packages(normalizePath(root), description = TRUE)
  expect_setequal(res$package, c("zzimp", "zzimp2", "zzsug"))
  expect_equal(nrow(scan_packages(normalizePath(root), description = FALSE)), 0)
})

test_that("un fichier non analysable est lu par expression régulière", {
  expect_setequal(
    code_packages(c("library(zzfallback", "x <- zzother::f(")),
    c("zzfallback", "zzother")
  )
})

test_that("check_packages signale les manquants sans installer", {
  root <- make_repo()
  expect_message(
    res <- check_packages(root, install = FALSE),
    "manquant"
  )
  expect_false(any(res$installed))
  expect_true(all(is.na(res$version)))
})

test_that("check_packages demande confirmation puis installe", {
  root <- withr::local_tempdir()
  writeLines("library(zzpkga)", file.path(root, "a.R"))

  installed <- character()
  local_mocked_bindings(
    package_installed = function(pkgs) pkgs %in% installed,
    install_packages = function(pkgs, quiet = FALSE) {
      installed <<- c(installed, pkgs)
      invisible(pkgs)
    }
  )
  res <- check_packages(root, install = TRUE, ask = FALSE, quiet = TRUE)
  expect_equal(installed, "zzpkga")
  expect_true(res$installed)
})

test_that("check_packages rend un tibble vide quand rien n'est utilisé", {
  root <- withr::local_tempdir()
  res <- check_packages(root, quiet = TRUE)
  expect_equal(nrow(res), 0)
})

test_that("check_packages échoue sur un dossier inexistant", {
  expect_error(check_packages(file.path(tempdir(), "nope-zz")), "n'existe pas")
})

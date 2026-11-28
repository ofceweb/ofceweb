#' Vérifie (et propose d'installer) les packages R utilisés par un dépôt
#'
#' Parcourt le dépôt, relève les packages R qu'il utilise, les compare aux
#' packages installés et, s'il en manque, propose de les installer.
#'
#' Les packages sont relevés dans :
#'
#' - les fichiers `.R`, `.Rmd`, `.qmd` et `.Rprofile` (pour les documents,
#'   seuls les chunks `{r}` et le code en ligne `` `r ...` `` sont lus) :
#'   appels `library()`, `require()`, `requireNamespace()`,
#'   `loadNamespace()`, `attachNamespace()` avec un nom littéral, et
#'   références `pkg::fn` / `pkg:::fn` ;
#' - le fichier `DESCRIPTION` de la racine, s'il existe (`Depends`,
#'   `Imports`, `Suggests`, `LinkingTo`), sauf si `description = FALSE`.
#'
#' Le code est analysé syntaxiquement (pas par expression régulière), donc
#' les mentions dans des commentaires ou des chaînes de texte sont ignorées.
#' Un fichier qui ne peut pas être analysé (code R invalide, shortcode
#' Quarto dans un chunk...) est lu par expression régulière, moins précise.
#' Les appels dynamiques (`library(pkg, character.only = TRUE)`, noms
#' construits) ne sont pas détectés.
#'
#' Sont ignorés : les packages livrés avec R, le package du dépôt lui-même
#' (champ `Package` de `DESCRIPTION`) et les dossiers `renv/`, `_site/`,
#' `_freeze/`, `_book/`, `.git/`, `.Rproj.user/`, `node_modules/`, `packrat/`.
#'
#' Seuls les packages de CRAN (ou du dépôt configuré dans `getOption("repos")`)
#' sont installables par [utils::install.packages()]. Si `pak` est installé,
#' il est utilisé à la place, package par package. Un package hors CRAN
#' (par exemple `ofce`, sur GitHub) doit être installé à la main, par exemple
#' avec `pak::pak("ofce/ofce")` : il est alors signalé comme toujours absent.
#'
#' @param root Racine du dépôt à parcourir. Défaut : le dossier courant.
#' @param install Si `TRUE`, propose d'installer les packages manquants.
#'   Défaut : `interactive()`. En session non interactive avec `ask = TRUE`,
#'   rien n'est installé.
#' @param ask Si `TRUE` (défaut), demande confirmation avant d'installer.
#'   Si `FALSE`, installe sans demander.
#' @param description Si `TRUE` (défaut), inclut aussi les packages déclarés
#'   dans le `DESCRIPTION` de la racine.
#' @param quiet Si `TRUE`, n'affiche aucun message.
#'
#' @returns Invisible, un tibble avec une ligne par package relevé : `package`,
#'   `installed` (`TRUE` s'il est installé **après** l'éventuelle
#'   installation), `version` (`NA` si absent) et `files` (liste des fichiers
#'   où il est utilisé, relatifs à `root`).
#' @examples
#' \dontrun{
#' check_packages()
#' check_packages("~/github/webblog", install = FALSE)
#' }
#' @export
check_packages <- function(root = ".",
                           install = interactive(),
                           ask = TRUE,
                           description = TRUE,
                           quiet = FALSE) {
  if (!dir.exists(root)) {
    cli::cli_abort("Le dossier {.path {root}} n'existe pas.")
  }
  root <- normalizePath(root, winslash = "/")

  used <- scan_packages(root, description = description)
  if (nrow(used) == 0) {
    if (!quiet) cli::cli_alert_info("Aucun package R trouvé dans {.path {root}}.")
    return(invisible(used))
  }

  used$installed <- package_installed(used$package)
  missing <- used$package[!used$installed]

  if (length(missing) == 0) {
    if (!quiet) {
      cli::cli_alert_success(
        "Les {nrow(used)} packages utilisés sont tous installés."
      )
    }
    return(invisible(finalize_packages(used)))
  }

  if (!quiet) {
    cli::cli_alert_warning(
      "{length(missing)} package{?s} manquant{?s} : {.pkg {missing}}"
    )
  }

  if (isTRUE(install)) {
    go <- if (!ask) {
      TRUE
    } else if (!interactive()) {
      if (!quiet) {
        cli::cli_alert_info(
          "Session non interactive : rien n'est installé (utiliser {.code ask = FALSE})."
        )
      }
      FALSE
    } else {
      isTRUE(utils::askYesNo(
        sprintf("Installer %d package(s) manquant(s) ?", length(missing)),
        default = TRUE
      ))
    }

    if (go) {
      install_packages(missing, quiet = quiet)
      used$installed <- package_installed(used$package)
      still <- used$package[!used$installed]
      if (!quiet) {
        if (length(still) == 0) {
          cli::cli_alert_success("Tous les packages manquants sont installés.")
        } else {
          cli::cli_alert_danger(
            "Toujours absent{?s} : {.pkg {still}}. Hors CRAN ? Essayer {.code pak::pak(\"owner/repo\")}."
          )
        }
      }
    }
  }

  invisible(finalize_packages(used))
}

# Mise en forme du résultat : ajoute la version, ordonne les colonnes.
finalize_packages <- function(used) {
  used$version <- vapply(
    used$package,
    function(p) {
      tryCatch(as.character(utils::packageVersion(p)), error = function(e) NA_character_)
    },
    character(1),
    USE.NAMES = FALSE
  )
  used[c("package", "installed", "version", "files")]
}

package_installed <- function(pkgs) {
  vapply(pkgs, function(p) length(find.package(p, quiet = TRUE)) > 0, logical(1),
         USE.NAMES = FALSE)
}

install_packages <- function(pkgs, quiet = FALSE) {
  if (requireNamespace("pak", quietly = TRUE)) {
    for (p in pkgs) {
      tryCatch(
        pak::pkg_install(p, ask = FALSE),
        error = function(e) {
          if (!quiet) {
            cli::cli_alert_danger("Échec de l'installation de {.pkg {p}} : {conditionMessage(e)}")
          }
        }
      )
    }
  } else {
    utils::install.packages(pkgs)
  }
  invisible(pkgs)
}

# Relevé des packages -----------------------------------------------------

scan_excluded_dirs <- function() {
  c("renv", "_site", "_freeze", "_book", ".git", ".Rproj.user",
    "node_modules", "packrat")
}

#' Liste les fichiers de code R à analyser
#' @noRd
scan_files <- function(root) {
  top <- list.files(root, all.files = TRUE, no.. = TRUE, full.names = TRUE)
  top <- top[!(basename(top) %in% scan_excluded_dirs() & dir.exists(top))]
  files <- unlist(lapply(top, function(p) {
    if (dir.exists(p)) {
      list.files(p, recursive = TRUE, all.files = TRUE, full.names = TRUE)
    } else {
      p
    }
  }))
  files <- files[!is.na(files)]
  # Dossiers exclus imbriqués (ex. sous-site/_site/)
  excl <- paste0("(^|/)(", paste(gsub(".", "\\.", scan_excluded_dirs(), fixed = TRUE),
                                  collapse = "|"), ")/")
  files <- files[!grepl(excl, substring(files, nchar(root) + 1))]
  files[grepl("(\\.(R|Rmd|qmd)|(^|/)\\.Rprofile)$", files, ignore.case = FALSE)]
}

#' Extrait le code R d'un document Quarto / R Markdown
#' @noRd
extract_r_code <- function(lines) {
  start <- grepl("^\\s*`{3,}\\s*\\{[rR][ ,}]", lines)
  fence <- grepl("^\\s*`{3,}\\s*$", lines)
  in_chunk <- logical(length(lines))
  inside <- FALSE
  for (i in seq_along(lines)) {
    if (!inside && start[i]) {
      inside <- TRUE
    } else if (inside && fence[i]) {
      inside <- FALSE
    } else {
      in_chunk[i] <- inside
    }
  }
  prose <- lines[!in_chunk & !start & !fence]
  inline <- unlist(regmatches(prose, gregexpr("`r [^`]+`", prose)))
  inline <- sub("^`r ", "", sub("`$", "", inline))
  c(lines[in_chunk], inline)
}

# Fonctions dont le premier argument est un nom de package
package_loaders <- function() {
  c("library", "require", "requireNamespace", "loadNamespace",
    "attachNamespace", "isNamespaceLoaded")
}

#' Noms de packages cités dans un morceau de code R
#' @noRd
code_packages <- function(code) {
  exprs <- tryCatch(parse(text = code, keep.source = FALSE), error = function(e) NULL)
  if (is.null(exprs)) return(code_packages_regex(code))

  found <- character()
  add <- function(x) {
    if (is.symbol(x)) x <- as.character(x)
    if (is.character(x) && length(x) == 1L) found <<- c(found, x)
  }
  walk <- function(e) {
    if (is.call(e)) {
      fn <- e[[1]]
      if (is.symbol(fn)) {
        nm <- as.character(fn)
        if (nm %in% c("::", ":::") && length(e) == 3L) {
          add(e[[2]])
        } else if (nm %in% package_loaders() && length(e) >= 2L) {
          args <- as.list(e)[-1]
          nms <- names(args)
          # character.only = TRUE : le premier argument est une variable
          if (!isTRUE(args[["character.only"]])) {
            pick <- if (is.null(nms)) {
              1L
            } else if ("package" %in% nms) {
              which(nms == "package")[1]
            } else {
              which(nms == "")[1]
            }
            if (!is.na(pick)) {
              arg <- args[[pick]]
              # un symbole nu n'est un nom de package que pour library()/require()
              if (is.character(arg) || (is.symbol(arg) && nm %in% c("library", "require"))) {
                add(arg)
              }
            }
          }
        }
      }
    }
    if (is.call(e) || is.pairlist(e) || is.expression(e)) {
      for (i in seq_along(e)) {
        # Les arguments vides (x[1, ], formals sans défaut) ne se lisent pas
        if (identical(e[[i]], quote(expr = ))) next
        walk(e[[i]])
      }
    }
  }
  walk(exprs)
  found
}

#' Repli par expression régulière quand le code ne se parse pas
#' @noRd
code_packages_regex <- function(code) {
  code <- sub("#.*$", "", code)
  txt <- paste(code, collapse = "\n")
  ns <- regmatches(txt, gregexpr("[A-Za-z][A-Za-z0-9.]*(?=:::?[A-Za-z.])", txt, perl = TRUE))[[1]]
  lib <- regmatches(
    txt,
    gregexpr(
      sprintf("(?:%s)\\(\\s*[\"']?[A-Za-z][A-Za-z0-9.]*",
              paste(package_loaders(), collapse = "|")),
      txt, perl = TRUE
    )
  )[[1]]
  lib <- sub("^.*\\(\\s*[\"']?", "", lib)
  c(ns, lib)
}

#' Packages déclarés dans le DESCRIPTION de la racine
#' @noRd
description_packages <- function(root) {
  path <- file.path(root, "DESCRIPTION")
  if (!file.exists(path)) return(list(packages = character(), self = NULL))
  dcf <- tryCatch(read.dcf(path), error = function(e) NULL)
  if (is.null(dcf)) return(list(packages = character(), self = NULL))
  fields <- intersect(c("Depends", "Imports", "Suggests", "LinkingTo"), colnames(dcf))
  pkgs <- unlist(lapply(fields, function(f) {
    x <- strsplit(dcf[1, f], ",")[[1]]
    trimws(sub("\\(.*\\)", "", x))
  }))
  self <- if ("Package" %in% colnames(dcf)) unname(dcf[1, "Package"]) else NULL
  list(packages = setdiff(pkgs[nzchar(pkgs)], "R"), self = self)
}

#' Tableau package / fichiers pour un dépôt
#' @noRd
scan_packages <- function(root, description = TRUE) {
  files <- scan_files(root)
  rel <- function(f) substring(f, nchar(root) + 2)

  rows <- lapply(files, function(f) {
    lines <- tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"),
                      error = function(e) character())
    code <- if (grepl("\\.(Rmd|qmd)$", f)) extract_r_code(lines) else lines
    pk <- unique(code_packages(code))
    if (length(pk)) data.frame(package = pk, file = rel(f)) else NULL
  })

  desc <- description_packages(root)
  if (description && length(desc$packages)) {
    rows <- c(rows, list(data.frame(package = desc$packages, file = "DESCRIPTION")))
  }

  all <- do.call(rbind, rows)
  if (is.null(all)) {
    return(tibble::tibble(package = character(), files = list()))
  }

  ignore <- c(rownames(utils::installed.packages(priority = "base")), desc$self)
  all <- all[grepl("^[A-Za-z][A-Za-z0-9.]*$", all$package) &
               !(all$package %in% ignore), , drop = FALSE]
  if (nrow(all) == 0) {
    return(tibble::tibble(package = character(), files = list()))
  }

  pkgs <- sort(unique(all$package), method = "radix")
  tibble::tibble(
    package = pkgs,
    files = lapply(pkgs, function(p) sort(unique(all$file[all$package == p]), method = "radix"))
  )
}

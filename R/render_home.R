#' Génère la homepage du site OFCE
#'
#' Orchestre le rendu complet de la homepage : sauvegarde de `_quarto.yml`,
#' exécution des scripts pre/post-render définis dans ce fichier, appel à
#' [quarto::quarto_render()], puis optionnellement déploiement du répertoire
#' `_site` vers une branche git et/ou prévisualisation locale via un serveur HTTP.
#'
#' @param path Chemin vers la racine du projet (dossier `webhome`). Par défaut
#'   `"."` (répertoire de travail courant).
#' @param check_repo Logique. Si `TRUE` (défaut), vérifie l'état du dépôt git
#'   avant le rendu via [check_repo_status()].
#' @param progress Logique. Si `TRUE` (défaut), affiche la progression lors du
#'   rendu Quarto et du déploiement.
#' @param render_site Logique. Si `TRUE` (défaut), lance un serveur HTTP local
#'   ([servr::httw()]) sur `_site` après le rendu pour prévisualiser le résultat.
#' @param site2branch Logique. Si `TRUE`, appelle [site2branch()] pour pousser
#'   `_site` vers la branche git `site-deploy`. Par défaut `FALSE`.
#' @param trigger Valeur passée à l'argument `trigger` de [site2branch()].
#'   Par défaut égale à `site2branch`.
#'
#' @returns Appelée pour ses effets de bord. Retourne invisiblement `NULL`.
#' @keywords internal
render_home <- function(
    path = ".",
    check_repo = TRUE,
    progress = TRUE,
    render_site = TRUE,
    site2branch = FALSE,
    trigger = site2branch) {

  root <- path |>
    fs::path_expand() |>
    fs::path_abs() |>
    fs::path_norm()

  project <- fs::path_file(root)
  cli::cli_h1("repo {project}")

  if(!dir.exists(fs::path_join(c(root, "ofce")))) {
    cli::cli_abort("Le projet ne contient pas de dossier ofce")
  }

  oldwd <- getwd()
  quarto_yml_path <- "_quarto.yml"
  quarto_yml_bak  <- "_quarto.yml.bak"

  on.exit({
    fs::file_copy(quarto_yml_bak, quarto_yml_path, overwrite = TRUE)
    fs::file_delete(quarto_yml_bak)
    setwd(oldwd)
  })
  setwd(root)

  if (check_repo)
    check_repo_status()

  cli::cli_h2("Génération de la homepage")

  # Backup _quarto.yml and strip pre/post-render hooks
  fs::file_copy(quarto_yml_path, quarto_yml_bak, overwrite = TRUE)

  qyaml <- get_yaml(quarto_yml_path)
  pre_render_scripts  <- qyaml$project[["pre-render"]]  %||% character(0)
  post_render_scripts <- qyaml$project[["post-render"]] %||% character(0)
  qyaml$project[["pre-render"]]  <- NULL
  qyaml$project[["post-render"]] <- NULL
  put_yaml(qyaml, quarto_yml_path)

  cli::cli_h3("Pre-render")
  run_render_scripts(pre_render_scripts)

  tictoc::tic()
  quarto::quarto_render(as_job = FALSE, quiet = !progress)
  tictoc::toc()

  cli::cli_h3("Post-render")
  run_render_scripts(post_render_scripts)

  if(site2branch) {
    deploy_home(path = root, progress = progress, trigger = trigger)
  } else {
    cli::cli_text(
      "Pour publier _site, lancer {.run ofceweb::site2branch()} dans le même répertoire"
    )
  }

  if(render_site) {
    cli::cli_h2("Render du site")
    servr::httw("_site", daemon = TRUE)
  }

}

#' Publie la homepage du site OFCE
#'
#' Wrapper de convenance autour de [render_home()] qui positionne
#' `site2branch = TRUE` pour déployer automatiquement `_site` vers la branche
#' git après le rendu.
#'
#' @inheritParams render_home
#' @returns Appelée pour ses effets de bord. Retourne invisiblement `NULL`.
#' @seealso [render_home()], [site2branch()]
#' @keywords internal
#'
#' @examples
#' \dontrun{
#' publish_home()
#' }
publish_home <- function(
    path = ".",
    check_repo = TRUE,
    progress = TRUE,
    render_site = FALSE,
    trigger = TRUE) {
  render_home(
    path = path,
    check_repo = check_repo,
    progress = progress,
    render_site = render_site,
    site2branch = TRUE,
    trigger = trigger
  )
}

#' Déploie la homepage du site OFCE
#'
#' Pousse le répertoire `_site` déjà rendu (via [render_home()]) vers la
#' branche git `site-deploy`, en déclenchant en option le workflow GitHub
#' Actions de déploiement FTP.
#'
#' @param path Chemin vers la racine du projet (dossier `webhome`). Défaut `"."`.
#' @param progress Logique. Affichage de la progression. Défaut `TRUE`.
#' @param trigger Passé à [site2branch()]. Défaut `TRUE`.
#' @param ... Arguments supplémentaires passés à [site2branch()].
#'
#' @returns Invisible : valeur de retour de [site2branch()].
#' @seealso [render_home()], [site2branch()]
#' @keywords internal
deploy_home <- function(path = ".", progress = TRUE, trigger = TRUE, ...) {
  root <- path |>
    fs::path_expand() |>
    fs::path_abs() |>
    fs::path_norm()

  res <- site2branch(
    path     = root,
    branch   = "site-deploy",
    source   = "_site",
    progress = progress,
    trigger  = trigger,
    ...
  )

  invisible(res)
}

# Exécute les scripts pre/post-render retirés de `_quarto.yml`. Trois formes :
# `Rscript -e "expr"` (expression évaluée dans la session), `Rscript fichier.R`
# (fichier sourcé) et toute autre commande (shell). Le dossier courant est la
# racine du projet, comme pour Quarto.
run_render_scripts <- function(scripts) {
  for (cmd in scripts) {
    expr <- rscript_expr(cmd)
    if (!is.null(expr)) {
      cli::cli_alert_info("Evaluating: {expr}")
      eval(parse(text = expr), envir = globalenv())
    } else if (grepl("^Rscript\\s+[^-]", cmd)) {
      script_path <- sub("^Rscript\\s+", "", cmd)
      cli::cli_alert_info("Sourcing {script_path}")
      source(script_path, local = FALSE)
    } else {
      cli::cli_alert_info("Running: {cmd}")
      system(cmd)
    }
  }
}

# Expression d'une commande `Rscript -e "expr"` (ou `'expr'`), NULL si la
# commande n'a pas cette forme simple (autres options, plusieurs `-e`...).
rscript_expr <- function(cmd) {
  m <- regmatches(
    cmd,
    regexec("^Rscript\\s+-e\\s+(?:\"((?:[^\"\\\\]|\\\\.)*)\"|'([^']*)')\\s*$", cmd))[[1]]
  if (length(m) == 0L) return(NULL)
  if (nzchar(m[[2]])) gsub("\\\\(.)", "\\1", m[[2]]) else m[[3]]
}

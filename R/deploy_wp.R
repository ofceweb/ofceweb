#' Déploie un document de travail (WP) OFCE
#'
#' Route le déploiement selon l'\u00e9tat du registre (`stage` dans
#' `manifest.json`) et, avant publication, selon `stage-target` dans
#' `_quarto.yml` (positionn\u00e9 par [setup_wp()]) :
#' \itemize{
#'   \item **Publi\u00e9** (`stage: FALSE`) : toujours vers FTP production
#'     (`ftp_deploy.yml`), quelle que soit la valeur de `stage-target`.
#'   \item **Non encore publi\u00e9** (`stage: TRUE` ou `stage` absent) :
#'     destination lue depuis `stage-target` :
#'     \itemize{
#'       \item `"auto"` : r\u00e9\u00e9valu\u00e9 \u00e0 **chaque appel** de
#'         `deploy_wp()`, selon le propri\u00e9taire GitHub *actuel* du
#'         d\u00e9p\u00f4t -- `"ftp"` (staging OFCE, `ftp_stage.yml`, branche
#'         `site-staging`) pour l'organisation `ofce`, `"gh-pages"`
#'         (`quarto publish gh-pages`) sinon. `"auto"` est conserv\u00e9
#'         litt\u00e9ralement dans `_quarto.yml` par [setup_wp()] -- un
#'         transfert de propri\u00e9t\u00e9 du d\u00e9p\u00f4t vers (ou hors de)
#'         `ofce` change donc la destination d\u00e8s le prochain
#'         `deploy_wp()`, sans repasser par [setup_wp()].
#'       \item `"ftp"` : FTP staging (`ftp_stage.yml`, branche `site-staging`)
#'         ind\u00e9pendamment du propri\u00e9taire actuel du d\u00e9p\u00f4t.
#'       \item `"gh-pages"` : GitHub Pages (`quarto publish gh-pages`)
#'         ind\u00e9pendamment du propri\u00e9taire actuel du d\u00e9p\u00f4t.
#'     }
#' }
#'
#' Dans les deux cas, la variable GitHub Actions FTP correspondante
#' (`FTP_SERVER_DIR` ou `FTP_STAGING_DIR`) est resynchronis\u00e9e depuis
#' `_quarto.yml` juste avant de d\u00e9clencher le workflow (voir
#' [sync_ftp_dir_var()]), pour rester correcte m\u00eame si `version`/
#' `website.site-path` a \u00e9t\u00e9 modifi\u00e9 en dehors de [wp_version_up()]/
#' [setup_wp()] depuis le dernier d\u00e9ploiement.
#'
#' En production, cette resynchronisation est **bloquante** et porte sur
#' `FTP_SERVER_DIR` et `FTP_REDIRECT_DIR` : sans `website.site-path`, ou si
#' l'une des deux variables ne peut pas \u00eatre pos\u00e9e, le d\u00e9ploiement
#' est annul\u00e9 avant tout push. Les workflows `ftp_deploy.yml`,
#' `ftp_redirect.yml` et `render_and_deploy.yml` refusent eux aussi de
#' tourner sans ces variables.
#'
#' En production, avec `trigger = TRUE`, `deploy_wp()` attend ensuite la fin
#' du workflow FTP (15 minutes au plus) et déclare le WP dans le journal de
#' la base des contenus (`ofceweb/contentdb`), au nom de la personne qui
#' déploie : un commit sur le fichier du WP dans `registry/`, avec l'adresse
#' du manifeste de la version déployée. Rien n'est déclaré si le FTP échoue
#' ou si le manifeste publié est invalide ; un WP déjà déclaré avec la même
#' adresse ne fait aucun commit ; un WP retiré (`status: retired`) n'est pas
#' republié. Si la déclaration est impossible (pas de droit d'écriture sur
#' `contentdb`, réseau), le déploiement reste fait et un avertissement
#' affiche le fichier à committer par un admin. Avec `trigger = FALSE`, rien
#' n'est déclaré. Le staging et GitHub Pages ne sont jamais déclarés.
#'
#' @param path Chemin vers la racine du d\u00e9p\u00f4t. D\u00e9faut `"."`.
#' @param progress Logique. Affichage de la progression. D\u00e9faut `TRUE`.
#' @param trigger Pass\u00e9 \u00e0 [site2branch()] (WP staged ou publi\u00e9 uniquement).
#'   D\u00e9clenche le workflow GitHub Actions FTP. D\u00e9faut `TRUE`.
#' @param full_deploy Pass\u00e9 \u00e0 [site2branch()]. D\u00e9faut `FALSE`.
#' @param ... Arguments suppl\u00e9mentaires pass\u00e9s \u00e0 [site2branch()].
#'
#' @returns En production ou en staging FTP, invisiblement la valeur de
#'   [site2branch()] (référence au run FTP déclenché, ou `NULL`) ; sinon
#'   invisiblement `NULL`.
#' @seealso [render_wp()], [site2branch()], [wp_version_up()], [wp_registry_request()]
#' @importFrom fs path_expand path_abs path_norm path file_exists dir_exists path_file
#' @importFrom cli cli_h2 cli_abort cli_alert_success cli_alert_warning cli_text cli_alert_info
#' @importFrom yaml read_yaml
#' @importFrom jsonlite read_json
#' @section Working Paper (WP) Users:
#'
#' @keywords internal
deploy_wp <- function(
    path        = ".",
    progress    = TRUE,
    trigger     = TRUE,
    full_deploy = FALSE,
    ...) {

  root <- path |>
    fs::path_expand() |>
    fs::path_abs() |>
    fs::path_norm()

  yml_path <- fs::path(root, "_quarto.yml")
  if (!fs::file_exists(yml_path))
    cli::cli_abort(
      "Pas de {.file _quarto.yml} dans {.path {root}}. Lancer {.run ofceweb::setup_wp()}.")

  yml <- yaml::read_yaml(yml_path)

  # Manifeste \u00e9crit par render_wp() \u2014 source de v\u00e9rit\u00e9 pour l'\u00e9tat registry
  manifest_path <- fs::path(root, "manifest.json")
  manifest <- if (fs::file_exists(manifest_path)) {
    tryCatch(
      jsonlite::read_json(manifest_path),
      error = function(e) {
        cli::cli_abort("Erreur lors de la lecture de {.file manifest.json} : {e$message}")
      }
    )
  } else {
    NULL
  }

  stage   <- manifest$stage
  annee   <- manifest$annee %||% yml$annee
  wp      <- manifest$wp    %||% yml$wp
  version <- if (!is.null(yml$version)) as.character(yml$version) else NULL

  if (!fs::dir_exists(fs::path(root, "_site")))
    cli::cli_alert_warning(
      "Pas de dossier {.path _site} \u2014 lancer {.run ofceweb::render_wp()} d'abord.")

  # ---- Publi\u00e9 : FTP production (tou jours, target ignor\u00e9) -------------------
  if (isFALSE(stage)) {
    ver_seg    <- if (!is.null(version)) paste0(version, "/") else ""
    stable_url <- sprintf("https://www.ofce.fr/wp/%d/%d/", annee, wp)
    final_url  <- paste0(stable_url, ver_seg)

    # Resynchronise FTP_SERVER_DIR et FTP_REDIRECT_DIR depuis le site-path
    # *actuel* -- au cas o\u00f9 _quarto.yml aurait \u00e9t\u00e9 modifi\u00e9 (\u00e9dition
    # manuelle, merge, publish_wp() sans setup_wp(), ...) depuis le dernier
    # d\u00e9ploiement. Bloquant : un WP enregistr\u00e9 ne part jamais sans ces
    # deux variables (sinon le FTP \u00e9crit \u00e0 la racine du serveur).
    require_wp_ftp_vars(root, yml)

    res <- site2branch(
      path        = root,
      progress    = progress,
      trigger     = trigger,
      full_deploy = full_deploy,
      workflow    = "ftp_deploy.yml",
      ...
    )

    tryCatch(
      push_wp_redirect(root, progress = progress, trigger = trigger),
      error = function(e)
        cli::cli_alert_warning("Redirection stable non mise \u00e0 jour : {e$message}")
    )

    # Déclaration dans la base des contenus, après la fin du FTP
    # (voir R/declare_content.R). Ne fait jamais échouer le déploiement.
    declaration <- if (isTRUE(trigger)) {
      declare_after_deploy(root, "wp", res, progress = progress)
    } else {
      cli::cli_alert_info(
        "FTP non déclenché : contenu non déclaré dans la base.")
      NULL
    }

    # L'adresse n'est annoncée qu'une fois le résultat du FTP connu.
    if (!identical(declaration, "ftp_failed")) {
      cli::cli_alert_success(
        "WP disponible apr\u00e8s d\u00e9ploiement FTP : {.url {final_url}}")
      if (!identical(final_url, stable_url))
        cli::cli_alert_info("URL stable (redirection vers cette version) : {.url {stable_url}}")
    }
    return(invisible(res))
  }

  # ---- D\u00e9termination de la cible effective (non-publi\u00e9) ---------------------
  # Source de v\u00e9rit\u00e9 : stage-target dans _quarto.yml. Peut valoir "auto"
  # (pr\u00e9serv\u00e9 litt\u00e9ralement par setup_wp()) -- il est alors r\u00e9\u00e9valu\u00e9 ici,
  # \u00e0 chaque d\u00e9ploiement, selon le propri\u00e9taire GitHub *actuel* du d\u00e9p\u00f4t
  # (detect_gh_owner(), partag\u00e9 avec setup_wp()) : "ftp" pour l'organisation
  # ofce, "gh-pages" sinon. Cela permet \u00e0 un transfert de propri\u00e9t\u00e9 vers
  # ofce de changer la destination sans repasser par setup_wp().
  # Ignor\u00e9 si le WP est confirm\u00e9 dans le registre (stage = FALSE, ci-dessus).
  raw_target <- yml[["stage-target"]] %||% "auto"
  effective_target <- resolve_stage_target(raw_target, org = detect_gh_owner(root)$org)

  # ---- FTP staging ----------------------------------------------------------
  if (effective_target == "ftp") {
    source_repo <- manifest[["source-repo"]]
    repo_slug <- if (!is.null(source_repo) && nzchar(source_repo)) {
      basename(source_repo)
    } else {
      fs::path_file(root)
    }
    ver_seg   <- if (!is.null(version)) paste0(version, "/") else ""
    final_url <- sprintf("https://staging.ofce.fr/%s/%s", repo_slug, ver_seg)

    cli::cli_h2("D\u00e9ploiement WP staging (site2branch \u2192 FTP staging)")
    cli::cli_text(
      "{if (isTRUE(stage)) 'En attente d\u2019enregistrement' else 'Brouillon'} \\
       {if (!is.null(version)) paste0('/ ', version, ' ') else ''}\u2192 {.url {final_url}}")

    # Resynchronise FTP_STAGING_DIR \u00e0 partir des m\u00eames repo_slug/ver_seg que
    # final_url ci-dessus -- garantit que la variable GitHub et l'URL affich\u00e9e
    # ne peuvent jamais diverger, m\u00eame si la version a \u00e9t\u00e9 chang\u00e9e \u00e0 la main.
    sync_ftp_dir_var(root, "FTP_STAGING_DIR", paste0(repo_slug, "/", ver_seg))

    res <- site2branch(
      path        = root,
      branch      = "site-staging",
      progress    = progress,
      trigger     = trigger,
      full_deploy = full_deploy,
      workflow    = "ftp_stage.yml",
      ...
    )

    tryCatch(
      push_wp_staging_redirect(root, progress = progress, trigger = trigger),
      error = function(e)
        cli::cli_alert_warning("Redirection staging non mise \u00e0 jour : {e$message}")
    )

    cli::cli_alert_success(
      "WP staging disponible apr\u00e8s d\u00e9ploiement FTP : {.url {final_url}}")
    return(invisible(res))
  }

  # ---- GitHub Pages ---------------------------------------------------------
  cli::cli_h2("D\u00e9ploiement WP (quarto publish gh-pages)")

  if (isTRUE(stage))
    cli::cli_alert_info(
      "D\u00e9p\u00f4t en attente d\u2019enregistrement \u2014 GitHub Pages forc\u00e9 par {.code target = \"gh-pages\"}. \\
       Utiliser {.code target = \"ftp\"} pour d\u00e9poser sur le staging FTP.")

  oldwd <- getwd()
  on.exit(setwd(oldwd))
  setwd(root)

  status <- system2(
    "quarto",
    args = c("publish", "gh-pages", "--no-prompt", "--no-browser")
  )

  if (!identical(status, 0L))
    cli::cli_abort("\u00c9chec de {.code quarto publish gh-pages} (code {status}).")

  cli::cli_alert_success("WP publi\u00e9 sur gh-pages.")

  # `website.site-url` dans _quarto.yml n'est pas fiable ici : d\u00e8s que `wp`
  # est assign\u00e9 (m\u00eame provisoirement, tant que `stage: TRUE`), setup_wp()
  # y \u00e9crit toujours l'URL de production finale ("https://www.ofce.fr/"),
  # pas l'URL GitHub Pages r\u00e9ellement servie par la commande
  # `quarto publish gh-pages` qu'on vient d'ex\u00e9cuter. On la recalcule donc
  # depuis le propri\u00e9taire GitHub *actuel* du d\u00e9p\u00f4t (m\u00eame logique que
  # setup_wp(), via detect_gh_owner()) plut\u00f4t que de faire confiance \u00e0 la
  # valeur (potentiellement p\u00e9rim\u00e9e) du fichier.
  gh        <- detect_gh_owner(root)
  repo_name <- if (is.na(gh$repo)) fs::path_file(root) else gh$repo
  gh_url <- if (!is.na(gh$org)) {
    sprintf("https://%s.github.io/%s/", gh$org, repo_name)
  } else {
    NULL
  }
  if (!is.null(gh_url) && nzchar(gh_url))
    cli::cli_alert_success(
      "Disponible : {.url {sub('/$', '', gh_url)}}")

  invisible(NULL)
}

#' Répertoires FTP d'un WP enregistré
#'
#' Calcule `FTP_SERVER_DIR` (le `site-path`, avec slash final) et
#' `FTP_REDIRECT_DIR` (le `site-path` sans le segment de version, pour l'URL
#' stable). Source unique partagée par [setup_wp()] et [deploy_wp()].
#'
#' Le dernier segment du `site-path` est censé être `version` : on le retire
#' par sa valeur connue (comparaison de chaîne) plutôt que par une regex
#' numérique, qui échouerait sur une version personnalisée (ex. `"v2_corr"`).
#'
#' @param site_path `website.site-path` du `_quarto.yml` (ex. `"2026/16/v0"`).
#' @param version Champ `version` du `_quarto.yml`, ou `NULL`.
#' @returns `list(server_dir, redirect_dir)`, ou `NULL` si `site_path` est
#'   absent ou vide.
#' @keywords internal
#' @noRd
wp_ftp_dirs <- function(site_path, version) {
  if (is.null(site_path) || !nzchar(site_path)) return(NULL)
  server_clean   <- sub("/$", "", as.character(site_path))
  version        <- as.character(version %||% "")
  version_suffix <- paste0("/", version)
  redirect_clean <- if (nzchar(version) && endsWith(server_clean, version_suffix)) {
    substr(server_clean, 1L, nchar(server_clean) - nchar(version_suffix))
  } else {
    server_clean
  }
  list(
    server_dir   = paste0(server_clean, "/"),
    redirect_dir = paste0(redirect_clean, "/")
  )
}

#' Garantit FTP_SERVER_DIR et FTP_REDIRECT_DIR avant un déploiement production
#'
#' Pose les deux variables GitHub Actions à partir du `site-path` actuel et
#' interrompt le déploiement si l'une d'elles ne peut pas l'être. Les
#' workflows `ftp_deploy.yml` / `ftp_redirect.yml` refusent de toute façon
#' de tourner sans elles ; cet arrêt côté R évite de pousser `site-deploy`
#' pour rien et donne un message clair.
#'
#' @param root Racine du dépôt.
#' @param yml `_quarto.yml` lu.
#' @returns Invisiblement la liste renvoyée par `wp_ftp_dirs()`.
#' @keywords internal
#' @noRd
require_wp_ftp_vars <- function(root, yml) {
  dirs <- wp_ftp_dirs(yml$website$`site-path`, yml$version)
  if (is.null(dirs))
    cli::cli_abort(c(
      "{.field website.site-path} absent du {.file _quarto.yml} — \\
       déploiement annulé.",
      "i" = "Un WP enregistré ne peut pas être déployé sans \\
             {.envvar FTP_SERVER_DIR} ni {.envvar FTP_REDIRECT_DIR}.",
      "i" = "Lancer {.run ofceweb::setup_wp()} pour les recalculer."
    ))

  for (name in c("FTP_SERVER_DIR", "FTP_REDIRECT_DIR")) {
    value <- if (name == "FTP_SERVER_DIR") dirs$server_dir else dirs$redirect_dir
    res <- set_gh_var(root, name, value, verbose = FALSE)
    if (!isTRUE(res$ok))
      cli::cli_abort(c(
        "Variable GitHub {.envvar {name}} non définie — déploiement annulé.",
        "x" = res$message,
        "i" = "Valeur attendue : {.val {value}}."
      ))
  }
  cli::cli_alert_success(
    "Variables GitHub : {.envvar FTP_SERVER_DIR} = {.val {dirs$server_dir}}, \\
     {.envvar FTP_REDIRECT_DIR} = {.val {dirs$redirect_dir}}")
  invisible(dirs)
}

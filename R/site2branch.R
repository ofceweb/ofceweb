#' Pousse un dossier de site rendu vers une branche Git
#'
#' Commite le contenu de `_site/` (ou un autre dossier produit par un
#' générateur de site statique) dans un commit de type orphelin et le
#' force-pousse vers la branche `site-deploy` (ou celle indiquée dans
#' `branch`) du remote `origin`. Déclenche en option un workflow GitHub
#' Actions en aval (ex. un déploiement FTP) via l'API `workflow_dispatch` (la
#' branche par défaut est détectée automatiquement).
#'
#' Les identifiants sont résolus dans l'ordre suivant :
#' 1. La variable d'environnement `DEPLOY_PAT` (recommandé en CI).
#' 2. Le gestionnaire d'identifiants du système (Keychain macOS, GCM Windows,
#'    libsecret Linux) via le paquet \pkg{credentials} — adapté à un usage
#'    interactif local.
#'
#' Les URL de remote en SSH sont automatiquement converties en HTTPS avant le
#' push car libgit2 ne peut pas utiliser l'agent SSH du système.
#'
#' @param path `[character(1)]`\cr
#'   Chemin vers la racine du dépôt Git local.
#'   Défaut ".".
#' @param branch `[character(1)]`\cr
#'   nom de la branche ciblée ("site-deploy")
#' @param source `[character(1)]`\cr
#'   chemin du dossier à déployer ("_site")
#' @param progress `[logical(1)]`\cr
#'   Si `TRUE` (défaut), la sortie git est transmise à la console.
#' @param trigger `[logical(1)]`\cr
#'   Si `TRUE` (défaut `TRUE`), appelle [trigger_ftp_deploy()] après un push
#'   réussi pour déclencher le workflow de déploiement FTP. Les échecs sont
#'   capturés et signalés comme des avertissements sans annuler le push.
#'   Généralement, un push sur site-deploy va déclencher le déploiement.
#' @param workflow `[character(1)]`\cr
#'   nom du workflow à déclencher
#' @param full_deploy `[logical(1)]`\cr
#'   Conservé pour compatibilité, sans effet : la publication compare
#'   chaque fichier à celui du serveur.
#' @param inputs `[list()]`\cr
#'   Liste nommée d'entrées de workflow transmises à [trigger_action()] en
#'   tant qu'entrées `workflow_dispatch` (ex. `list(profile = "review")`).
#'   Défaut une liste vide.
#'
#' @return Renvoie invisiblement la référence au run déclenché, telle que
#'   renvoyée par [trigger_action()] (classe `ofceweb_workflow_run`), ou
#'   `NULL` quand aucun workflow n'est déclenché (`trigger = FALSE`, pas de
#'   dossier `source`, pas de remote `origin`). Appelée pour ses effets de bord.
#' @export
#' @examples
#' \dontrun{
#' # Pousser _site/ et déclencher le workflow FTP
#' site2branch()
#'
#' # Pousser seulement, sans déclencher le workflow en aval
#' site2branch(trigger = FALSE)
#' }
#'
site2branch <- function(
    path = ".",
    branch = "site-deploy",
    source = "_site",
    progress = TRUE,
    trigger = TRUE,
    workflow = "ftp_deploy.yml",
    full_deploy = FALSE,
    inputs = list()) {
  root <- path
  site_dir   <- fs::path(root, source)

  if (!fs::dir_exists(site_dir)) {
    cli::cli_warn("{source} introuvable — push vers {branch} ignoré.")
    return(invisible(NULL))
  }
  remotes    <- gert::git_remote_list(repo = root)
  origin_url <- remotes$url[remotes$name == "origin"]
  if (length(origin_url) == 0) {
    cli::cli_warn("Pas de remote 'origin' — push vers {branch} ignoré.")
    return(invisible(NULL))
  }

  cli::cli_h1("Push de {source} vers la branche {.emph {branch}}")

  maintenant <- ofce::date_jour_heure(lubridate::now(), short=TRUE)
  # Copy _site/ contents into a fresh temp directory.
  tmp <- fs::path(tempdir(), glue::glue("{branch}-{maintenant}"))
  fs::dir_copy(site_dir, tmp)
  if (dir.exists(fs::path(tmp, ".git")))
    fs::dir_delete(fs::path(tmp, ".git"))

  # Init a fresh repo, make a single orphan-style commit, force-push
  gert::git_init(path = tmp)
  gert::git_add(".", repo = tmp)
  gert::git_commit(
    message = glue::glue("render {maintenant}"),
    repo    = tmp,
    author  = gert::git_signature_default(repo = root)
  )
  # Embed credentials in the remote URL so libgit2 doesn't need to look them
  # up via a credential helper (which fails in a fresh repo on Windows).
  # On CI: DEPLOY_PAT env var (PAT triggers ftp_deploy.yml workflow).
  # Locally: OS keystore via credentials package (GCM / Keychain / libsecret).
  #
  # libgit2 cannot use the system SSH agent, so convert SSH URLs to HTTPS first.
  https_url <- if (grepl("^git@", origin_url)) {
    sub("^git@([^:]+):(.+)$", "https://\\1/\\2", origin_url)
  } else {
    origin_url
  }
  push_url <- tryCatch({
    pat <- Sys.getenv("DEPLOY_PAT", "")
    if (nchar(pat) > 0) {
      sub("https://", paste0("https://x-access-token:", pat, "@"), https_url)
    } else {
      cred <- credentials::git_credential_ask(https_url)
      sub("https://", paste0("https://", cred$username, ":", cred$password, "@"),
          https_url)
    }
  }, error = function(e) {
    cli::cli_warn("Impossible de récupérer les credentials — tentative sans authentification.")
    https_url
  })
  existing_remotes <- gert::git_remote_list(repo = tmp)
  if ("origin" %in% existing_remotes$name) {
    gert::git_remote_set_url(name = "origin", url = push_url, repo = tmp)
  } else {
    gert::git_remote_add(url = push_url, name = "origin", repo = tmp)
  }
  # Use system git for the push:
  #   - gert::git_push() tries to set a local tracking branch afterwards,
  #     which fails on a fresh repo with no origin/main
  #   - credential.helper= (empty) prevents git from calling the macOS Keychain
  #     to store the embedded token, which fails non-interactively.
  ret <- system2(
    "git",
    c("-C", shQuote(tmp),
      "-c", "credential.helper=",
      "-c", "push.useForceWithLease=false",
      "push", "--force", push_url,
      glue::glue("HEAD:refs/heads/{branch}")),
    stdout = if (progress) "" else FALSE,
    stderr = if (progress) "" else FALSE
  )
  if (ret != 0L)
    cli::cli_abort("git push a échoué (code {ret}).")

  fs::dir_delete(tmp)
  cli::cli_alert_success("{source} poussé vers la branche {branch}.")

  if (trigger) {
    # GitHub's workflow_dispatch input validation uses a cached copy of the workflow
    # file. When the workflow was just installed or updated, the cache can lag behind.
    # Wait a moment before attempting to trigger to increase the chance the cache
    # has been refreshed by then.
    if (progress)
      cli::cli_alert_info("Attente avant déclenchement du workflow (cache GitHub)...")
    Sys.sleep(3)

    run <- tryCatch(
      trigger_action(root = root, workflow = workflow, inputs = inputs),
      error = function(e) {
        cli::cli_abort(
          c(
            "x" = "Déclenchement du workflow {.val {workflow}} échoué.",
            "i" = "Message d'erreur : {e$message}",
            "i" = "Relancer manuellement avec {.code trigger_action(workflow = {.val {workflow}})}"
          ),
          call = NULL
        )
      }
    )
    return(invisible(run))
  }
  invisible(NULL)
}

#' Pousse un dossier de site rendu vers une branche Git, pour publication
#'
#' Commite le contenu de `_site_publish/` dans un commit de type orphelin et
#' le force-pousse vers la branche `site-publish` du remote `origin`.
#' Déclenche un workflow GitHub Actions en aval (ex. un déploiement FTP) via
#' l'API `workflow_dispatch` (la branche par défaut est détectée
#' automatiquement).
#'
#' Les identifiants sont résolus dans l'ordre suivant :
#' 1. La variable d'environnement `DEPLOY_PAT` (recommandé en CI).
#' 2. Le gestionnaire d'identifiants du système (Keychain macOS, GCM Windows,
#'    libsecret Linux) via le paquet \pkg{credentials} — adapté à un usage
#'    interactif local.
#'
#' Les URL de remote en SSH sont automatiquement converties en HTTPS avant le
#' push car libgit2 ne peut pas utiliser l'agent SSH du système.
#'
#' @param path `[character(1)]`\cr
#'   Chemin vers la racine du dépôt Git local.
#'   Défaut ".".
#' @param progress `[logical(1)]`\cr
#'   Si `TRUE` (défaut), la sortie git est transmise à la console.
#' @param trigger `[logical(1)]`\cr
#'   Si `TRUE` (défaut `FALSE`), appelle [trigger_ftp_deploy()] après un push
#'   réussi pour déclencher le workflow de déploiement FTP. Les échecs sont
#'   capturés et signalés comme des avertissements sans annuler le push.
#'   Généralement, un push sur site-deploy va déclencher le déploiement.
#' @param full_deploy `[logical(1)]`\cr
#'   Transmis à [site2branch()], où il est sans effet.
#'
#' @return Renvoie invisiblement `NULL`. Appelée pour ses effets de bord.
#' @keywords internal
#'
#' @examples
#' \dontrun{
#' # Pousser _site/ et déclencher le workflow FTP
#' site2branch()
#'
#' # Pousser seulement, sans déclencher le workflow en aval
#' site2branch(trigger = FALSE)
#' }
#'
site2publish <- function(
    path = ".",
    progress = TRUE,
    trigger = TRUE,
    full_deploy = FALSE) {
site2branch(
  path=path,
  branch="site-publish",
  source="_site_publish",
  progress = progress,
  trigger=trigger,
  workflow="ftp_deploy_publish.yml",
  full_deploy = full_deploy)
}

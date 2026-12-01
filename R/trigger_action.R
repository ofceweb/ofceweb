#' Déclenche un workflow GitHub Actions via `workflow_dispatch`
#'
#' Envoie un événement `workflow_dispatch` à l'API GitHub Actions pour
#' démarrer manuellement un workflow (typiquement un job de déploiement
#' FTP). Ceci est appelé automatiquement par [site2branch()] sauf si
#' `trigger = FALSE`.
#'
#' Le token GitHub est résolu dans l'ordre suivant :
#' 1. La variable d'environnement `DEPLOY_PAT` — **requise en CI** car le
#'    `GITHUB_TOKEN` intégré ne peut pas déclencher d'autres workflows
#'    (GitHub le bloque pour empêcher les exécutions récursives).
#' 2. Le gestionnaire d'identifiants du système via \pkg{gitcreds} — adapté à
#'    un usage interactif local.
#'
#' @param root `[character(1)]`\cr
#'   Chemin vers le dépôt Git local utilisé pour résoudre le propriétaire et
#'   le nom du dépôt GitHub depuis l'URL du remote `origin`.
#'   Défaut [here::here()].
#' @param workflow `[character(1)]`\cr
#'   Nom du fichier de workflow à déclencher (ex. `"ftp_deploy.yml"`).
#' @param branch `[character(1)]`\cr
#'   Branche sur laquelle le workflow sera exécuté. Défaut `NULL`, ce qui
#'   détecte automatiquement la branche par défaut du dépôt via l'API
#'   GitHub.
#' @param inputs `[list()]`\cr
#'   Liste nommée d'entrées de workflow transmises à l'événement
#'   `workflow_dispatch` (ex. `list(profile = "review")`). Défaut une liste
#'   vide (pas d'entrée).
#'
#' @return Renvoie invisiblement une référence au run déclenché, une liste de
#'   classe `ofceweb_workflow_run` : `id` (identifiant du run, `NULL` quand
#'   GitHub ne le renvoie pas), `owner`, `repo`, `workflow` et `dispatched_at`
#'   (heure du déclenchement). [deploy_wp()] et [deploy_pb()] s'en servent pour
#'   attendre la fin du déploiement FTP avant de déclarer le contenu.
#' @keywords internal
#'
#' @examples
#' \dontrun{
#' trigger_action()
#' trigger_action(workflow = "deploy.yml")
#' }
trigger_action <- function(root     = ".",
                           workflow = "ftp_deploy.yml",
                           branch   = NULL,
                           inputs   = list()) {
  # Resolve owner/repo from git remote
  remotes    <- gert::git_remote_list(repo = root)
  origin_url <- remotes$url[remotes$name == "origin"]
  if (length(origin_url) == 0)
    cli::cli_abort("Pas de remote 'origin' trouv\u00e9.")
  slug  <- origin_url |> sub(pattern = "\\.git$", replacement = "") |>
    sub(pattern = "^git@[^:]+:", replacement = "") |>
    sub(pattern = "^https://[^/]+/", replacement = "")
  parts <- strsplit(slug, "/")[[1]]
  owner <- parts[1]; repo <- parts[2]

  token <- github_token()
  if (!nchar(token))
    cli::cli_abort(c(
      "Aucun token GitHub trouv\u00e9.",
      "i" = "D\u00e9finissez {.envvar DEPLOY_PAT} dans {.file ~/.Renviron} ou connectez-vous avec {.code usethis::create_github_token()}."
    ))

  # If branch not specified, detect default branch from GitHub API
  if (is.null(branch)) {
    repo_url <- sprintf(
      "https://api.github.com/repos/%s/%s", owner, repo
    )
    repo_resp <- httr2::request(repo_url) |>
      httr2::req_auth_bearer_token(token) |>
      httr2::req_headers(
        "Accept"               = "application/vnd.github+json",
        "X-GitHub-Api-Version" = "2022-11-28"
      ) |>
      httr2::req_error(is_error = \(r) FALSE) |>
      httr2::req_perform()
    branch <- tryCatch(
      httr2::resp_body_json(repo_resp)$default_branch,
      error = \(e) "main"
    )
  }

  url <- sprintf(
    "https://api.github.com/repos/%s/%s/actions/workflows/%s/dispatches",
    owner, repo, workflow
  )
  req_body <- list(ref = branch)
  if (length(inputs) > 0) req_body$inputs <- inputs

  # GitHub's workflow_dispatch input validation runs against a cached copy of
  # the workflow file. When the workflow was just installed/updated (e.g. by
  # ensure_adhoc_workflow() moments earlier in the same call chain), that
  # cache can briefly lag behind, causing a spurious
  # "422 Invalid value for input" even though the file on the default branch
  # is correct. Retry multiple times with exponential backoff before giving up.
  # GitHub's cache invalidation can take up to 30-60 seconds.
  max_attempts <- 8
  wait_s       <- c(5, 8, 12, 15, 20, 25, 30)
  # Heure du déclenchement, pour retrouver le run quand GitHub ne renvoie pas
  # son identifiant (voir wait_workflow_run()).
  dispatched_at <- Sys.time()
  for (attempt in seq_len(max_attempts)) {
    resp <- httr2::request(url) |>
      httr2::req_auth_bearer_token(token) |>
      httr2::req_headers(
        "Accept"               = "application/vnd.github+json",
        "X-GitHub-Api-Version" = "2022-11-28"
      ) |>
      httr2::req_body_json(req_body) |>
      httr2::req_error(is_error = \(r) FALSE) |>
      httr2::req_perform()

    code <- httr2::resp_status(resp)
    if (code %in% c(200L, 204L)) {
      cli::cli_alert_success("Workflow {.val {workflow}} d\u00e9clench\u00e9 sur {.val {branch}}.")
      return(invisible(workflow_run_ref(
        owner, repo, workflow, dispatched_at,
        id = if (code == 200L) dispatch_run_id(resp) else NULL
      )))
    }

    # Only retry on 422 if we haven't exhausted retries yet. Otherwise, fail.
    if (code != 422L || attempt == max_attempts) {
      msg <- tryCatch(httr2::resp_body_json(resp)$message, error = \(e) "?")
      cli::cli_abort("GitHub API a retourn\u00e9 HTTP {code}: {msg}")
    }

    # Sleep before retrying (only sleep if not the last attempt)
    if (attempt < max_attempts) {
      cli::cli_alert_info(
        "D\u00e9clenchement refus\u00e9 (HTTP 422, probablement un d\u00e9lai de propagation \\
         c\u00f4t\u00e9 GitHub apr\u00e8s l'installation du workflow) \u2014 nouvelle tentative dans {wait_s[attempt]}s..."
      )
      Sys.sleep(wait_s[attempt])
    }
  }
}

# Jeton GitHub de l'utilisateur, "" si aucun.
#   1. DEPLOY_PAT -- requis en CI : GITHUB_TOKEN ne peut pas déclencher
#      d'autres workflows (GitHub le bloque pour éviter les runs récursifs).
#   2. Gestionnaire d'identifiants du système (Keychain macOS, GCM Windows),
#      pour un usage local.
# Partagé par trigger_action() et la déclaration au déploiement
# (declare_after_deploy()).
github_token <- function() {
  token <- Sys.getenv("DEPLOY_PAT", "")
  if (!nchar(token))
    token <- tryCatch(
      gitcreds::gitcreds_get("https://github.com")$password,
      error = \(e) ""
    )
  token
}

# Référence à un run déclenché par trigger_action(). `id` est NULL quand
# GitHub répond 204 sans identifiant : wait_workflow_run() retrouve alors le
# run par la liste des runs créés après `dispatched_at`.
workflow_run_ref <- function(owner, repo, workflow, dispatched_at, id = NULL) {
  structure(
    list(
      id            = id,
      owner         = owner,
      repo          = repo,
      workflow      = workflow,
      dispatched_at = dispatched_at
    ),
    class = "ofceweb_workflow_run"
  )
}

# Identifiant du run dans une réponse 200 de l'API dispatches
# (`workflow_run_id`), NULL s'il manque ou si le corps est illisible.
dispatch_run_id <- function(resp) {
  body <- tryCatch(httr2::resp_body_json(resp), error = \(e) NULL)
  id <- body$workflow_run_id
  if (is.null(id)) NULL else format(id, scientific = FALSE)
}

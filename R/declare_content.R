# Déclaration d'un contenu dans le journal ofceweb/contentdb, au moment de son
# déploiement en production par deploy_wp() ou deploy_pb().
#
# Déroulé (declare_after_deploy()) :
#   1. attendre la fin du workflow FTP déclenché par site2branch() ; ne rien
#      déclarer s'il a échoué ou s'il n'est pas terminé ;
#   2. lire le manifeste publié et le valider ; ne rien déclarer s'il est
#      invalide ;
#   3. chercher la déclaration existante du contenu dans contentdb ; ne rien
#      faire si le contenu est retiré, ou s'il est déjà déclaré avec les mêmes
#      manifest_url et pdf_url ;
#   4. écrire la déclaration par l'API GitHub, en un commit sur main.
# Rien ici ne fait échouer le déploiement : toute erreur devient un
# avertissement, qui affiche la déclaration à committer quand elle est connue.

contentdb_repo <- "ofceweb/contentdb"

# ---- Point d'entrée ---------------------------------------------------------

# Déclare le contenu déployé depuis `root`. `kind` : "wp" ou "pb". `run` :
# valeur renvoyée par site2branch() (référence au run FTP, ou NULL).
# Renvoie invisiblement le statut : "declared", "unchanged", "retired",
# "ftp_failed", "ftp_unfinished", "manifest_invalid" ou "not_declared".
declare_after_deploy <- function(root, kind = c("wp", "pb"), run, progress = TRUE) {
  kind <- match.arg(kind)
  cli::cli_h2("Déclaration dans la base des contenus")

  status <- tryCatch({
    ftp <- wait_workflow_run(run, progress = progress)
    if (!identical(ftp$status, "success")) {
      declaration_ftp_message(ftp)
    } else {
      published <- declaration_read_manifest(root, kind)
      if (is.null(published$manifest)) {
        published$status
      } else {
        declaration_commit(published$manifest, published$url)
      }
    }
  }, error = function(e) {
    declaration_warn(reason = conditionMessage(e))
    "not_declared"
  })
  invisible(status)
}

# Message d'un déploiement FTP en échec, non terminé ou introuvable.
declaration_ftp_message <- function(ftp) {
  if (identical(ftp$status, "failure")) {
    cli::cli_alert_danger(
      "Déploiement FTP en échec : contenu non déclaré dans la base.")
    status <- "ftp_failed"
  } else {
    cli::cli_alert_warning(paste(
      "Déploiement FTP non terminé ou introuvable : contenu non déclaré",
      "dans la base. Redéployer une fois le FTP terminé."
    ))
    status <- "ftp_unfinished"
  }
  if (!is.null(ftp$url)) cli::cli_text("Run : {.url {ftp$url}}")
  status
}

# Lit et valide le manifeste publié. Renvoie list(manifest, url) quand il est
# valide, sinon list(status) après avoir affiché la raison.
declaration_read_manifest <- function(root, kind) {
  url <- declaration_manifest_url(root, kind)
  text <- tryCatch(manifest_read_url(url), error = function(e) e)
  if (inherits(text, "error")) {
    declaration_warn(reason = paste0(
      "manifeste injoignable (", url, ") : ", conditionMessage(text)))
    return(list(status = "not_declared"))
  }
  if (!declaration_can_validate()) {
    declaration_warn(reason = paste(
      "le package jsonvalidate, nécessaire pour contrôler le manifeste,",
      "n'est pas installé. L'installer, puis redéployer."
    ))
    return(list(status = "not_declared"))
  }
  validation <- manifest_validate_text(text)
  if (!isTRUE(validation$valid)) {
    cli::cli_alert_danger(
      "Manifeste publié invalide : contenu non déclaré dans la base.")
    print(validation)
    return(list(status = "manifest_invalid"))
  }
  list(manifest = jsonlite::parse_json(text, simplifyVector = TRUE), url = url)
}

# Écrit la déclaration de `manifest` dans contentdb, selon les règles du
# journal : contenu retiré laissé tel quel, déclaration inchangée sans commit,
# fichier existant modifié à son emplacement, sinon créé sous l'année de
# date_published. Tout échec affiche le JSON à committer.
declaration_commit <- function(manifest, manifest_url) {
  # Login provisoire, remplacé dès qu'il est connu : un échec avant affiche
  # quand même une déclaration complète.
  declaration <- declaration_build(manifest, manifest_url, login = "<votre-login-github>")
  path <- declaration_path(manifest)

  tryCatch({
    token <- github_token()
    if (!nchar(token)) {
      declaration_warn(path, declaration, reason = "aucun jeton GitHub trouvé.")
      return("not_declared")
    }
    me <- contentdb_api("GET", "/user", token = token)
    if (me$status != 200L || is.null(me$body$login)) {
      declaration_warn(path, declaration, reason = paste0(
        "login GitHub introuvable (HTTP ", me$status, ")."))
      return("not_declared")
    }
    declaration$declared_by <- me$body$login

    # Deux essais : un 409/422 signale un fichier modifié entre la lecture et
    # l'écriture ; on relit alors le journal.
    for (attempt in 1:2) {
      existing <- contentdb_find(declaration$id, token)
      path <- existing$path %||% path
      if (identical(existing$declaration$status, "retired")) {
        cli::cli_alert_warning(paste(
          "{.val {declaration$id}} est retiré de la base ({.file {path}}) :",
          "le déploiement ne le republie pas. Pour le republier, passer",
          "{.field status} à {.val published} dans ce fichier de",
          "{.val {contentdb_repo}}."
        ))
        return("retired")
      }
      if (!is.null(existing) &&
          identical(existing$declaration$manifest_url, declaration$manifest_url) &&
          identical(existing$declaration$pdf_url, declaration$pdf_url)) {
        cli::cli_alert_info("{.val {declaration$id}} déjà déclaré ({.file {path}}).")
        return("unchanged")
      }
      res <- contentdb_put(path, declaration, sha = existing$sha, token = token)
      if (res$status %in% c(200L, 201L)) {
        cli::cli_alert_success("Déclaré dans la base : {.file {path}}")
        commit_url <- res$body$commit$html_url
        if (!is.null(commit_url)) cli::cli_text("Commit : {.url {commit_url}}")
        return("declared")
      }
      if (!(res$status %in% c(409L, 422L))) break
    }
    reason <- if (res$status %in% c(403L, 404L)) {
      paste0("pas de droit d'écriture sur ", contentdb_repo, ".")
    } else {
      paste0("écriture refusée par GitHub (HTTP ", res$status, ").")
    }
    declaration_warn(path, declaration, reason = reason)
    "not_declared"
  }, error = function(e) {
    declaration_warn(path, declaration, reason = conditionMessage(e))
    "not_declared"
  })
}

# ---- Attente du workflow FTP ---------------------------------------------------

# Attend la fin du run référencé par `run` (voir workflow_run_ref()). Quand
# l'identifiant manque, prend le plus ancien run `workflow_dispatch` du
# workflow créé après le déclenchement (avec 60 s de marge pour l'écart
# d'horloge). Renvoie list(status = "success" | "failure" | "timeout" |
# "unknown", url).
wait_workflow_run <- function(run, timeout = 15 * 60, interval = 10, progress = TRUE) {
  if (!inherits(run, "ofceweb_workflow_run"))
    return(list(status = "unknown", url = NULL))

  token <- github_token()
  if (!nchar(token)) return(list(status = "unknown", url = NULL))

  repo_api <- paste0("/repos/", run$owner, "/", run$repo)
  deadline <- Sys.time() + timeout
  id <- run$id
  url <- NULL
  announced <- FALSE

  repeat {
    if (is.null(id)) id <- find_dispatched_run(run, token)
    if (!is.null(id)) {
      res <- contentdb_api("GET", paste0(repo_api, "/actions/runs/", id), token = token)
      if (res$status == 200L) {
        url <- res$body$html_url
        if (!announced && progress) {
          cli::cli_alert_info("Attente de la fin du déploiement FTP : {.url {url}}")
          announced <- TRUE
        }
        if (identical(res$body$status, "completed")) {
          status <- if (identical(res$body$conclusion, "success")) "success" else "failure"
          return(list(status = status, url = url))
        }
      }
    }
    if (Sys.time() >= deadline)
      return(list(status = if (is.null(id)) "unknown" else "timeout", url = url))
    Sys.sleep(interval)
  }
}

# Identifiant du plus ancien run `workflow_dispatch` de `run$workflow` créé
# après le déclenchement, NULL si aucun (encore).
find_dispatched_run <- function(run, token) {
  since <- format(run$dispatched_at - 60, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  res <- contentdb_api(
    "GET",
    paste0(
      "/repos/", run$owner, "/", run$repo, "/actions/workflows/", run$workflow,
      "/runs?event=workflow_dispatch&per_page=20&created=%3E%3D", since
    ),
    token = token
  )
  runs <- res$body$workflow_runs
  if (res$status != 200L || length(runs) == 0L) return(NULL)
  created <- vapply(runs, function(r) r$created_at, character(1))
  format(runs[[order(created)[1]]]$id, scientific = FALSE)
}

# ---- Journal contentdb --------------------------------------------------------

# Aussi utilisé par collect_report_ci() pour l'issue du rapport de collecte.
# Seul point d'appel HTTP vers api.github.com de la déclaration (remplacé par
# un faux dans les tests). Renvoie list(status, body) ; body vaut NULL si le
# corps n'est pas du JSON. Une erreur réseau remonte comme une erreur R.
contentdb_api <- function(method, endpoint, body = NULL, token) {
  req <- httr2::request(paste0("https://api.github.com", endpoint)) |>
    httr2::req_method(method) |>
    httr2::req_auth_bearer_token(token) |>
    httr2::req_headers(
      "Accept"               = "application/vnd.github+json",
      "X-GitHub-Api-Version" = "2022-11-28"
    ) |>
    httr2::req_timeout(30) |>
    httr2::req_error(is_error = \(r) FALSE)
  if (!is.null(body)) req <- httr2::req_body_json(req, body, auto_unbox = TRUE, null = "null")
  resp <- httr2::req_perform(req)
  list(
    status = httr2::resp_status(resp),
    body   = tryCatch(httr2::resp_body_json(resp), error = \(e) NULL)
  )
}

# Écrit `declaration` dans `path` sur main de contentdb, en un commit. `sha` :
# celui du fichier existant, NULL pour une création.
contentdb_put <- function(path, declaration, sha = NULL, token) {
  content <- jsonlite::base64_enc(charToRaw(enc2utf8(declaration_json(declaration))))
  contentdb_api(
    "PUT",
    paste0("/repos/", contentdb_repo, "/contents/", path),
    body = c(
      list(message = paste("Declare", declaration$id), content = content, branch = "main"),
      if (!is.null(sha)) list(sha = sha)
    ),
    token = token
  )
}

# Déclaration existante de `id`, quel que soit son dossier d'année :
# list(path, sha, declaration), ou NULL si le contenu n'est pas déclaré.
contentdb_find <- function(id, token) {
  tree <- contentdb_api(
    "GET", paste0("/repos/", contentdb_repo, "/git/trees/main?recursive=1"), token = token)
  if (tree$status != 200L)
    cli::cli_abort("Lecture du journal {contentdb_repo} impossible (HTTP {tree$status}).")
  paths <- vapply(tree$body$tree, function(x) x$path, character(1))
  path <- paths[grepl("^registry/[0-9]{4}/[^/]+$", paths) & basename(paths) == paste0(id, ".json")]
  if (length(path) == 0L) return(NULL)
  path <- path[1]

  file <- contentdb_api("GET", paste0("/repos/", contentdb_repo, "/contents/", path), token = token)
  if (file$status != 200L)
    cli::cli_abort("Lecture de {path} impossible (HTTP {file$status}).")
  text <- rawToChar(jsonlite::base64_dec(gsub("\\s", "", file$body$content)))
  Encoding(text) <- "UTF-8"
  list(
    path        = path,
    sha         = file$body$sha,
    declaration = jsonlite::parse_json(text, simplifyVector = TRUE)
  )
}

# ---- Déclaration --------------------------------------------------------------

# Adresse du manifeste publié : même dossier que l'envoi FTP (site-path).
declaration_manifest_url <- function(root, kind) {
  yml <- yaml::read_yaml(fs::path(root, "_quarto.yml"))
  site_path <- yml$website$`site-path`
  if (kind == "pb") {
    return(paste0(pb_public_url(site_path %||% as.character(yml[["pb"]])), "manifest.json"))
  }
  if (is.null(site_path) || !nzchar(site_path)) {
    ver_seg <- if (!is.null(yml$version)) paste0("/", yml$version) else ""
    site_path <- paste0(yml$annee, "/", yml$wp, ver_seg)
  }
  site_path <- gsub("^/+|/+$", "", as.character(site_path))
  sprintf("https://www.ofce.fr/wp/%s/manifest.json", site_path)
}

# Les six champs, dans l'ordre du schéma declaration-1.0.json.
declaration_build <- function(manifest, manifest_url, login, now = Sys.time()) {
  # [[ ]] et non $ : `$` apparie partiellement `pdf` avec `pdf-path` quand
  # le manifeste n'a pas de champ `pdf`.
  pdf <- manifest[["pdf"]]
  list(
    id           = manifest[["id"]],
    manifest_url = manifest_url,
    pdf_url      = if (is.null(pdf) || (length(pdf) == 1L && is.na(pdf))) NULL else pdf,
    declared_at  = format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    declared_by  = login,
    status       = "published"
  )
}

# Chemin d'une première déclaration : année de date_published.
declaration_path <- function(manifest) {
  sprintf("registry/%s/%s.json", substr(manifest[["date_published"]], 1, 4), manifest[["id"]])
}

# Texte du fichier, au format des déclarations existantes : indentation de
# deux espaces, `null` explicite, retour à la ligne final.
declaration_json <- function(declaration) {
  json <- jsonlite::toJSON(declaration, auto_unbox = TRUE, null = "null", pretty = 2)
  paste0(sub("\\s+$", "", as.character(json)), "\n")
}

# Point de remplacement pour les tests : la validation demande jsonvalidate.
declaration_can_validate <- function() {
  rlang::is_installed("jsonvalidate")
}

# Avertissement d'une déclaration impossible (D7). Avec `declaration`, affiche
# le chemin et le JSON à committer par un admin. Les valeurs passent comme
# variables du gabarit cli : un JSON contient des accolades.
declaration_warn <- function(path = NULL, declaration = NULL, reason) {
  cli::cli_alert_warning("Contenu non déclaré dans la base : {reason}")
  cli::cli_text("Le déploiement, lui, est fait.")
  if (is.null(declaration) || is.null(path)) {
    cli::cli_text("Redéployer une fois le problème réglé.")
    return(invisible(NULL))
  }
  cli::cli_text(
    "À committer sur {.val main} de {.val {contentdb_repo}} par un admin, ",
    "dans {.file {path}} (ou redéployer une fois le problème réglé) :"
  )
  cli::cli_verbatim(sub("\n$", "", declaration_json(declaration)))
  invisible(NULL)
}

#' Tient à jour le rapport de collecte de `contentdb`
#'
#' Dernière étape du workflow de collecte de `ofceweb/contentdb`
#' (`.github/workflows/collect.yml`) : lit le rapport écrit par
#' [collect_contents_ci()], l'affiche en résumé sur la page du passage et
#' tient à jour l'issue « Rapport de collecte » du dépôt. Le dépôt ne contient
#' aucune logique.
#'
#' Le rapport regroupe, par section : la base non publiée, les manifestes et
#' déclarations en erreur, les auteurs non reconnus (ou le référentiel
#' invalide), le classement, et les autres anomalies de [collect_contents()].
#' La section du classement signale les contenus publiés sans thème, les
#' thèmes et les zones hors des listes du classement (`classement.yml`, casse
#' et accents ignorés), ou les listes invalides. Un contenu publié depuis 30
#' jours au plus est listé ; les plus anciens sont seulement comptés, par
#' type, et ce décompte ne garde pas l'issue ouverte. Une zone absente n'est
#' pas signalée.
#'
#' L'issue est celle qui porte l'étiquette `rapport-de-collecte` (la plus
#' ancienne). Son état d'un passage à l'autre est gardé dans un commentaire
#' HTML de sa description : les clés des problèmes et une empreinte des
#' sections. Un problème se reconnaît à son type et à son contenu (et au nom,
#' pour un auteur non reconnu, ou à la valeur, pour un thème ou une zone hors
#' liste), pas à son message.
#'
#' * Aucun problème et pas d'issue : rien.
#' * Des problèmes et pas d'issue : l'étiquette et l'issue sont créées, et un
#'   commentaire liste les problèmes en mentionnant `mentions`.
#' * Rapport inchangé : l'issue n'est pas modifiée.
#' * Rapport changé : la description est mise à jour. Un commentaire, avec
#'   les mentions, ne liste que les problèmes nouveaux ; un problème résolu ne
#'   donne pas de commentaire.
#' * Plus aucun problème : un commentaire le dit et l'issue est fermée ; un
#'   problème qui revient la rouvre.
#' * Issue fermée à la main alors qu'il reste des problèmes : elle reste
#'   fermée tant que le rapport ne change pas, puis est rouverte et mise à
#'   jour, avec un commentaire seulement s'il y a des problèmes nouveaux.
#' * Base non publiée (`published = FALSE`) : signalée comme un problème, une
#'   seule fois tant que l'échec dure ; la description garde le lien du
#'   dernier passage. Sans fichier `report` (collecte qui n'a pas abouti), les
#'   problèmes du passage précédent sont repris tels quels.
#' * Base publiée mais sauvegarde en échec (`backed_up = FALSE`, étape de
#'   [backup_contents_ci()]) : signalée comme un problème, une seule fois tant
#'   que l'échec dure, puis retirée au premier passage dont la sauvegarde
#'   réussit. Ignorée quand la base n'est pas publiée : rien n'a été sauvegardé.
#' * Base publiée mais sitemap non mis à jour (`sitemap_ok = FALSE`, étape de
#'   [sitemap_contents_ci()]), ou sitemap d'un site de la liste en erreur
#'   (`sitemap_report`) : signalés de la même façon, une seule fois tant que
#'   l'échec dure, chaque site à part, puis retirés au premier passage où
#'   l'étape réussit ou le site répond. Ignorés quand la base n'est pas
#'   publiée.
#' * Description marquée par l'étape de secours du workflow
#'   (`<!-- ofceweb-collect-fallback -->`, passage échoué avant R) : traitée
#'   comme un rapport changé. La description est réécrite sans le marqueur,
#'   ce qui réarme l'étape de secours, et l'issue rouverte par elle est
#'   fermée s'il ne reste aucun problème.
#'
#' Le commentaire est envoyé avant que les clés ne soient écrites dans la
#' description : s'il échoue, ses problèmes restent nouveaux et le passage
#' suivant le renvoie. Il est tronqué, comme la description, sous la limite
#' de GitHub.
#'
#' Une erreur de l'API GitHub termine la session R avec le code de sortie 1 :
#' seul le rapport est en cause, la base a été traitée par les étapes
#' précédentes du workflow.
#'
#' @param report Fichier de rapport écrit par [collect_contents_ci()].
#' @param published `TRUE` si le passage a publié la base.
#' @param run_url Adresse du passage, par défaut construite avec les
#'   variables d'environnement de GitHub Actions.
#' @param repo Dépôt GitHub, `propriétaire/nom`.
#' @param mentions Logins GitHub des personnes à prévenir, séparés par des
#'   espaces ou des virgules (variable `REPORT_MENTIONS` du dépôt).
#' @param token Jeton GitHub qui peut écrire les issues du dépôt.
#' @param summary Fichier du résumé de la page du passage
#'   (`GITHUB_STEP_SUMMARY`) ; `""` : pas de résumé.
#' @param backed_up `TRUE` si la sauvegarde de la base publiée a réussi.
#' @param sitemap_ok `TRUE` si l'étape du sitemap a réussi.
#' @param sitemap_report Fichier écrit par [sitemap_contents_ci()] (sites en
#'   erreur, cause d'un échec), ou `NULL`.
#'
#' @returns `NULL`, invisible.
#'
#' @seealso [collect_contents_ci()], [collect_contents()].
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de collecte de contentdb
#' ofceweb::collect_report_ci("collect-report.json", published = TRUE)
#' }
#' @export
collect_report_ci <- function(report = "collect-report.json",
                              published = TRUE,
                              run_url = paste0(
                                Sys.getenv("GITHUB_SERVER_URL", "https://github.com"), "/",
                                Sys.getenv("GITHUB_REPOSITORY"), "/actions/runs/", Sys.getenv("GITHUB_RUN_ID")
                              ),
                              repo = Sys.getenv("GITHUB_REPOSITORY"),
                              mentions = Sys.getenv("REPORT_MENTIONS"),
                              token = Sys.getenv("GITHUB_TOKEN"),
                              summary = Sys.getenv("GITHUB_STEP_SUMMARY"),
                              backed_up = TRUE,
                              sitemap_ok = TRUE,
                              sitemap_report = NULL) {
  logins <- collect_report_logins(mentions)
  backup_failed <- isTRUE(published) && !isTRUE(backed_up)
  sitemap <- collect_report_sitemap(published, sitemap_ok, sitemap_report, run_url)
  rep <- if (file.exists(report)) collect_report_read(report)
  base <- paste0("/repos/", repo)

  api <- function(method, endpoint, body = NULL) {
    tryCatch(
      contentdb_api(method, paste0(base, endpoint), body, token),
      error = function(e) list(status = NA_integer_, body = list(message = conditionMessage(e)))
    )
  }
  ok <- function(out, accept = integer()) !is.na(out$status) && (out$status < 300L || out$status %in% accept)
  fail <- function(what, out) {
    cause <- if (!is.null(out$body$message)) out$body$message else paste("HTTP", out$status)
    cli::cli_alert_danger(
      "Rapport de collecte non mis à jour ({what} : {cause}). La base n'est pas en cause : elle a été traitée par les étapes précédentes."
    )
    collect_ci_exit(1L)
  }

  # L'issue du rapport et son état.
  found <- api("GET", "/issues?labels=rapport-de-collecte&state=all&per_page=100&sort=created&direction=asc")
  if (!ok(found)) {
    md <- collect_report_markdown(rep %||% list(problems = list(), stock = list()), published, run_url,
      backup_failed = backup_failed, sitemap = sitemap$md
    )
    collect_report_summary(summary, md, logins)
    return(fail("recherche de l'issue", found))
  }
  issues <- Filter(function(i) is.null(i$pull_request), found$body %||% list())
  issue <- if (length(issues)) issues[[which.min(vapply(issues, function(i) as.numeric(i$number), 1))]]
  state <- collect_report_state(issue$body)

  # Problèmes du passage.
  keys <- if (!is.null(rep)) {
    unique(vapply(rep$problems, function(p) p$key, ""))
  } else {
    carried <- setdiff(state$keys, c("unpublished", "backup_failed"))
    carried[!startsWith(carried, "sitemap_")]
  }
  if (!published) keys <- c(keys, "unpublished")
  if (backup_failed) keys <- c(keys, "backup_failed")
  keys <- c(keys, names(sitemap$lines))
  report_md <- function(reserve = 0) {
    if (!is.null(rep)) {
      return(collect_report_markdown(rep, published, run_url,
        reserve = reserve, backup_failed = backup_failed, sitemap = sitemap$md
      ))
    }
    collect_report_markdown(list(problems = list(), stock = list()), published, run_url,
      carried = state$sections, sitemap = sitemap$md
    )
  }
  collect_report_summary(summary, report_md(), logins)
  # Description de l'issue : sections raccourcies pour que l'état caché y
  # tienne aussi, sous la limite de GitHub.
  md <- report_md(reserve = nchar(collect_report_state_text(keys, strrep("0", 32))))
  hash <- digest::digest(md$sections, algo = "md5")

  # Toujours comparé à l'état enregistré, issue ouverte ou fermée : une issue
  # fermée par le rapport a un état sans clés, une issue fermée à la main garde
  # les siennes et reste fermée tant que le rapport ne change pas.
  open <- !is.null(issue) && identical(issue$state, "open")
  new <- setdiff(keys, state$keys)
  changed <- !setequal(keys, state$keys) || !identical(hash, state$hash) || "unpublished" %in% keys ||
    state$fallback
  body <- collect_report_issue_body(md, keys, hash)
  at <- paste0("[passage](", run_url, ")")
  mention <- if (length(logins)) paste0(paste0("@", logins, collapse = " "), "\n\n") else ""
  # Texte calculé avant tout appel : une erreur ici n'est pas une panne de GitHub.
  text <- if (length(keys)) {
    collect_report_new_text(new, rep$problems, at, extra = sitemap$lines)
  } else {
    paste0("Plus aucun problème au ", at, " : l'issue est fermée.")
  }

  # Le commentaire part avant que l'état ne soit écrit dans la description :
  # s'il échoue, ses problèmes restent nouveaux au passage suivant.
  comment <- function(number) {
    out <- api("POST", paste0("/issues/", number, "/comments"), list(body = paste0(mention, text)))
    if (!ok(out)) fail("commentaire de l'issue", out)
    ok(out)
  }
  update <- function(number, state, what) {
    out <- api("PATCH", paste0("/issues/", number), list(body = body, state = state))
    if (!ok(out)) fail(what, out)
    invisible(NULL)
  }

  if (is.null(issue)) {
    if (!length(keys)) return(invisible(NULL))
    label <- api("POST", "/labels", list(
      name = "rapport-de-collecte", color = "d93f0b",
      description = "Rapport de la collecte de la base des contenus"
    ))
    if (!ok(label, accept = 422L)) return(fail("création de l'étiquette", label))
    # Créée avec un état sans clés, remplacé une fois le commentaire envoyé.
    created <- api("POST", "/issues", list(
      title = "Rapport de collecte", body = collect_report_issue_body(md, character(), ""),
      labels = list("rapport-de-collecte")
    ))
    if (!ok(created)) return(fail("création de l'issue", created))
    if (!comment(created$body$number)) return(invisible(NULL))
    return(update(created$body$number, "open", "mise à jour de l'issue"))
  }

  if (!length(keys)) {
    if (!changed) return(invisible(NULL))
    # Fermée à la main, et ses problèmes ont disparu : l'état est remis à zéro.
    if (!open) return(update(issue$number, "closed", "mise à jour de l'issue"))
    if (!comment(issue$number)) return(invisible(NULL))
    return(update(issue$number, "closed", "fermeture de l'issue"))
  }

  if (!changed) return(invisible(NULL))
  if (length(new) && !comment(issue$number)) return(invisible(NULL))
  update(issue$number, "open", "mise à jour de l'issue")
}

# Commentaire des problèmes nouveaux, tronqué sous la limite de GitHub
# (65 536 caractères) comme la description.
collect_report_new_text <- function(new, problems, at, max_chars = 60000, extra = character()) {
  problem_keys <- vapply(problems, function(p) p$key, "")
  lines <- vapply(new, function(k) {
    if (k == "unpublished") return(paste0("- **Base non publiée** : voir le ", at, "."))
    if (k == "backup_failed") return(paste0("- **Sauvegarde en échec** : voir le ", at, "."))
    if (k %in% names(extra)) return(paste0(extra[[k]], " Voir le ", at, "."))
    p <- problems[[match(k, problem_keys)]]
    paste0("- **", collect_report_titles[[p$section]], "** : ", sub("^- ", "", collect_report_line(p)))
  }, "", USE.NAMES = FALSE)
  keep <- sum(cumsum(nchar(lines) + 1L) <= max_chars)
  if (keep < length(lines)) {
    lines <- c(
      lines[seq_len(keep)],
      sprintf("- … et %d autres, voir la description de l'issue et la page du passage.", length(lines) - keep)
    )
  }
  paste0(
    "Nouveaux problèmes au ", at, " :\n\n", paste(lines, collapse = "\n"),
    "\n\nLe rapport complet est dans la description de cette issue."
  )
}

# --- Rapport -------------------------------------------------------------------

# Date du jour en UTC, remplacée dans les tests.
collect_today <- function() as.Date(format(Sys.time(), "%Y-%m-%d", tz = "UTC"))

collect_report_titles <- list(
  manifestes = "Manifestes et déclarations en erreur",
  auteurs = "Auteurs non reconnus",
  classement = "Classement",
  autres = "Autres anomalies"
)

collect_report_fixes <- list(
  manifestes = paste(
    "un manifeste injoignable ou invalide se corrige sur le site qui le publie, en général en redéployant le document ;",
    "une déclaration refusée se corrige par un nouveau commit dans `registry/`.",
    "En attendant, le contenu garde son enregistrement précédent, ou est absent de la base s'il n'en avait pas."
  ),
  auteurs = paste(
    "ajoutez le nom en alias de la fiche de l'auteur dans `authors.yml`, ou créez sa fiche ;",
    "si c'est une erreur de saisie, corrigez le manifeste source.",
    "Un référentiel invalide se corrige dans `authors.yml` : le contrôle du référentiel des auteurs donne ses erreurs."
  ),
  classement = paste(
    "ajoutez les thèmes (`categories`) dans l'en-tête du document ou du billet, puis redéployez-le ;",
    "pour une publication en PDF seul, dans son manifeste.",
    "Une valeur hors liste se corrige dans l'en-tête avec un thème ou une zone de `classement.yml`",
    "(la casse et les accents n'ont pas d'importance), ou en ajoutant la valeur à la liste ;",
    "des listes invalides se corrigent dans `classement.yml` : leur contrôle donne leurs erreurs."
  ),
  autres = paste(
    "un `parent` qui ne désigne aucun contenu se corrige en déclarant le contenu parent, ou dans le manifeste ;",
    "une base précédente illisible est expliquée dans le README de `contentdb`."
  )
)

collect_report_fix_unpublished <- paste(
  "Ouvrez le passage pour voir l'étape en échec. Si la base en ligne est illisible, remettez la dernière sauvegarde",
  "de `data/backups/` à la place de `contents.json`, puis relancez le workflow (voir le README de `contentdb`).",
  "Le passage réussi suivant rattrape tout."
)

collect_report_fix_backup <- paste(
  "ouvrez l'étape « Sauvegarder la base » du passage pour voir l'erreur. Le passage suivant refait une copie :",
  "le problème disparaît dès qu'une sauvegarde réussit (voir le README de `contentdb`)."
)

collect_report_fix_sitemap <- paste(
  "ouvrez l'étape « Publier le sitemap » du passage pour voir l'erreur. Le passage suivant recalcule le sitemap :",
  "le problème disparaît dès qu'il est publié (voir le README de `contentdb`)."
)

collect_report_fix_sitemap_site <- paste(
  "vérifiez que le sitemap du site répond à son adresse ; s'il a changé d'adresse, corrigez-la dans",
  "`sitemaps.yml` (voir le README de `contentdb`). Le problème disparaît dès que le site répond."
)

# Libellés des types de contenus du schéma du manifeste (singulier, pluriel).
# Un type absent de la liste s'affiche par son code.
collect_type_labels <- list(
  post = c("billet", "billets"),
  blog = c("blog", "blogs"),
  `working-paper` = c("document de travail", "documents de travail"),
  `policy-brief` = c("policy brief", "policy briefs"),
  forecast = c("prévision", "prévisions"),
  nowcast = c("nowcast", "nowcasts"),
  gow = c("Écographe", "Écographes"),
  report = c("rapport", "rapports"),
  revue = c("revue", "revues"),
  `revue-article` = c("article de revue", "articles de revue"),
  page = c("page", "pages")
)

collect_type_label <- function(type, n = 1L) {
  labels <- collect_type_labels[[type]]
  if (is.null(labels)) type else labels[[if (n > 1L) 2L else 1L]]
}

collect_problem_section <- function(type) {
  switch(type,
    declaration_invalid = , manifest_unreachable = , manifest_invalid = , id_mismatch = , duplicate_id = "manifestes",
    author_unknown = , authors_invalid = "auteurs",
    categories_missing = , category_unlisted = , region_unlisted = , classement_invalid = "classement",
    "autres"
  )
}

# Clé d'un problème : son type et son contenu, jamais son message, sauf pour un
# auteur non reconnu, dont le message ne contient que le nom et un texte fixe.
# Une valeur hors liste se reconnaît à sa valeur. Gardée en empreinte courte :
# l'état de l'issue contient une clé par problème et doit tenir dans sa
# description, même avec des milliers de problèmes.
collect_problem_key <- function(type, id, file, message, value = NULL) {
  key <- switch(type,
    author_unknown = paste(type, id, message, sep = "|"),
    category_unlisted = , region_unlisted = paste(type, id, value, sep = "|"),
    authors_invalid = , previous_invalid = , classement_invalid = type,
    categories_missing = paste(type, id, sep = "|"),
    paste(type, id, file, sep = "|")
  )
  substr(digest::digest(key, algo = "md5", serialize = FALSE), 1, 10)
}

collect_problem <- function(type, id, file, detail, value = NULL) {
  na_null <- function(x) if (is.null(x) || is.na(x)) NULL else x
  list(
    key = collect_problem_key(type, id, file, detail, value),
    section = collect_problem_section(type),
    type = type, id = na_null(id), file = na_null(file), detail = detail
  )
}

# Problèmes d'une collecte : ses anomalies, puis les contenus publiés depuis 30
# jours au plus sans thème, ou avec un thème ou une zone hors liste (si les
# listes du classement sont valides, `res$classement`) ; `stock` et
# `stock_unlisted` comptent, par type, les plus anciens.
collect_report <- function(res, root = ".", today = collect_today()) {
  a <- res$anomalies
  problems <- lapply(seq_len(nrow(a)), function(i) {
    # La base précédente est un fichier temporaire de la CI : pas de chemin.
    file <- if (a$type[i] == "previous_invalid") NA_character_ else a$file[i]
    collect_problem(a$type[i], a$id[i], file, a$message[i])
  })

  decl_files <- collect_registry_files(root)
  by_id <- stats::setNames(decl_files, sub("\\.json$", "", basename(decl_files)))
  index <- if (!is.null(res$classement)) classement_index(res$classement)
  old_types <- character()
  old_unlisted <- character()
  for (r in res$contents) {
    if (!identical(r$status, "published")) next
    missing <- length(r$categories) == 0L
    unlisted <- if (!is.null(index)) {
      list(
        category_unlisted = classement_apply(r$categories, index$themes)$unlisted,
        region_unlisted = classement_apply(r$region, index$regions)$unlisted
      )
    }
    if (!missing && !length(unlist(unlisted))) next
    date <- tryCatch(as.Date(substr(as.character(r$date_published %||% ""), 1, 10)), error = function(e) NA)
    if (!is.na(date) && date < today - 30) {
      if (missing) old_types <- c(old_types, r$type)
      if (length(unlist(unlisted))) old_unlisted <- c(old_unlisted, r$type)
      next
    }
    file <- unname(by_id[r$id])
    if (is.na(file) && is.character(r$parent) && length(r$parent) == 1L) file <- unname(by_id[r$parent])
    what <- sprintf(
      "%s du %s", collect_type_label(r$type), if (is.na(date)) r$date_published else format(date, "%d/%m/%Y")
    )
    if (missing) {
      problems[[length(problems) + 1L]] <- collect_problem("categories_missing", r$id, file, paste0(what, ", sans thème."))
    }
    for (type in names(unlisted)) {
      label <- if (type == "category_unlisted") "thème" else "zone"
      for (v in unlisted[[type]]) {
        problems[[length(problems) + 1L]] <- collect_problem(
          type, r$id, file, sprintf("%s, %s hors liste : « %s ».", what, label, v), value = v
        )
      }
    }
  }
  count <- function(x) {
    types <- sort(unique(x), method = "radix")
    stats::setNames(lapply(types, function(t) sum(x == t)), types)
  }
  list(
    n_records = length(res$contents),
    problems = problems,
    stock = count(old_types),
    stock_unlisted = count(old_unlisted)
  )
}

collect_report_write <- function(report, path) {
  json <- jsonlite::toJSON(report, auto_unbox = TRUE, null = "null", na = "null", digits = NA, pretty = TRUE)
  con <- file(path, open = "wb")
  on.exit(close(con))
  writeLines(enc2utf8(as.character(json)), con, useBytes = TRUE)
  invisible(path)
}

collect_report_read <- function(path) {
  rep <- jsonlite::read_json(path, simplifyVector = FALSE)
  rep$problems <- rep$problems %||% list()
  rep$stock <- rep$stock %||% list()
  rep$stock_unlisted <- rep$stock_unlisted %||% list()
  rep
}

# Une ligne de rapport. Les marques de commentaire HTML sont retirées : elles
# casseraient l'état gardé dans la description de l'issue.
collect_report_line <- function(p) {
  detail <- gsub("<!--|-->", "", gsub("\\s*\n\\s*", " ", p$detail %||% ""))
  where <- if (is.null(p$id)) {
    if (!is.null(p$file)) paste0("`", p$file, "`")
  } else {
    c(paste0("`", p$id, "`"), if (!is.null(p$file)) paste0("(", p$file, ")"))
  }
  paste0("- ", if (length(where)) paste0(paste(where, collapse = " "), " : "), detail)
}

collect_report_sections <- function(problems, stock, max_lines = Inf, stock_unlisted = list()) {
  out <- character()
  for (s in names(collect_report_titles)) {
    ps <- Filter(function(p) identical(p$section, s), problems)
    lines <- vapply(ps, collect_report_line, "")
    if (length(lines) > max_lines) {
      lines <- c(lines[seq_len(max_lines)], sprintf("- … et %d autres, voir la page du passage.", length(lines) - max_lines))
    }
    # Décomptes du stock : affichés, mais sans clé, ils ne gardent pas l'issue
    # ouverte.
    count_text <- function(x) paste(unlist(x), mapply(collect_type_label, names(x), unlist(x)), collapse = ", ")
    if (s == "classement" && length(stock)) {
      lines <- c(lines, paste0("\nContenus plus anciens sans thème, non listés : ", count_text(stock), "."))
    }
    if (s == "classement" && length(stock_unlisted)) {
      lines <- c(lines, paste0(
        "\nContenus plus anciens avec un thème ou une zone hors liste, non listés : ", count_text(stock_unlisted), "."
      ))
    }
    if (!length(lines)) next
    out <- c(out, paste0(
      "### ", collect_report_titles[[s]], "\n\n", paste(lines, collapse = "\n"),
      "\n\n**Pour corriger** : ", collect_report_fixes[[s]]
    ))
  }
  paste(out, collapse = "\n\n")
}

# Problèmes de l'étape du sitemap, quand la base est publiée : rend
# list(lines, md). `lines` : une ligne de commentaire par clé (`sitemap_failed`,
# `sitemap_site:<nom>`), clés gardées en clair dans l'état de l'issue ; `md` :
# blocs hors des sections, ou NULL. Hors de l'empreinte des sections, comme la
# sauvegarde : les clés suffisent à signaler chaque problème une seule fois.
collect_report_sitemap <- function(published, sitemap_ok, sitemap_report, run_url) {
  none <- list(lines = character(), md = NULL)
  if (!isTRUE(published)) return(none)
  sm <- if (!is.null(sitemap_report) && file.exists(sitemap_report)) {
    tryCatch(jsonlite::read_json(sitemap_report, simplifyVector = FALSE), error = function(e) NULL)
  }
  clean <- function(x) gsub("<!--|-->", "", gsub("\\s*\n\\s*", " ", x %||% ""))
  lines <- character()
  blocks <- character()
  if (!isTRUE(sitemap_ok)) {
    cause <- if (is.character(sm$error)) paste0(" (", clean(sm$error), ")") else ""
    lines[["sitemap_failed"]] <- paste0("- **Sitemap non mis à jour**", cause, ".")
    blocks <- c(blocks, paste0(
      "### Sitemap non mis à jour\n\nLe [passage](", run_url, ") a bien publié la base, mais le sitemap ",
      "n'a pas été mis à jour", cause, " : le sitemap en ligne reste celui du passage précédent.",
      "\n\n**Pour corriger** : ", collect_report_fix_sitemap
    ))
  }
  failed <- Filter(function(s) is.character(s$name) && length(s$name) == 1L, sm$failed %||% list())
  if (length(failed)) {
    site_lines <- vapply(failed, function(s) {
      paste0("- `", s$name, "` (", clean(s$url), ") : ", clean(s$cause))
    }, "")
    lines[paste0("sitemap_site:", vapply(failed, function(s) s$name, ""))] <-
      paste0("- **Sitemap d'un site en erreur** : ", sub("^- ", "", site_lines))
    blocks <- c(blocks, paste0(
      "### Sitemap d'un site en erreur\n\n", paste(site_lines, collapse = "\n"),
      "\n\nLe sitemap unique garde les adresses de ces sites du passage précédent.",
      "\n\n**Pour corriger** : ", collect_report_fix_sitemap_site
    ))
  }
  list(lines = lines, md = if (length(blocks)) paste(blocks, collapse = "\n\n"))
}

# Rend list(header, unpublished, backup, sitemap, sections). `carried` :
# sections reprises telles quelles, quand la collecte n'a pas produit de
# rapport. `reserve` : caractères à laisser, en plus des sections, à l'état
# caché de l'issue. `backup_failed` : base publiée, sauvegarde en échec.
# `sitemap` : blocs du sitemap (collect_report_sitemap()).
collect_report_markdown <- function(report, published, run_url, carried = NULL, reserve = 0, backup_failed = FALSE,
                                    sitemap = NULL) {
  when <- sub("^(\\d{4}-\\d{2}-\\d{2})T(\\d{2}:\\d{2}).*$", "\\1 à \\2 UTC", collect_now())
  n <- report$n_records
  header <- paste0(
    "Rapport du passage du ", when, " ([voir le passage](", run_url, ")) : ",
    if (is.null(n)) "nombre d'enregistrements inconnu" else paste0(n, " enregistrement", if (n > 1) "s"),
    ", base ", if (published) "publiée" else "non publiée", "."
  )
  unpublished <- if (!published) {
    paste0(
      "### Base non publiée\n\nLe [passage](", run_url, ") n'a pas publié la base : la base en ligne est restée ",
      "la précédente.\n\n**Pour corriger** : ", collect_report_fix_unpublished
    )
  }
  # Hors des sections et de leur empreinte : la clé backup_failed suffit à
  # signaler le problème une seule fois tant qu'il dure.
  backup <- if (backup_failed) {
    paste0(
      "### Sauvegarde en échec\n\nLe [passage](", run_url, ") a bien publié la base, mais sa copie dans ",
      "`data/backups/` ou le nettoyage des anciennes copies a échoué : la base publiée n'est pas en cause.",
      "\n\n**Pour corriger** : ", collect_report_fix_backup
    )
  }
  sections <- if (!is.null(carried)) {
    carried
  } else {
    max_lines <- Inf
    repeat {
      sections <- collect_report_sections(report$problems, report$stock, max_lines, report$stock_unlisted %||% list())
      if (nchar(sections) + reserve < 55000 || max_lines < 1) break
      max_lines <- if (is.infinite(max_lines)) 200 else floor(max_lines / 2)
    }
    sections
  }
  list(header = header, unpublished = unpublished, backup = backup, sitemap = sitemap, sections = sections)
}

collect_report_display <- function(md) {
  paste(
    c(md$header, md$unpublished, md$backup, md$sitemap, if (nzchar(md$sections)) md$sections else "Aucune anomalie."),
    collapse = "\n\n"
  )
}

collect_report_state_text <- function(keys, hash) {
  paste0("<!-- ofceweb-collect-report ", jsonlite::toJSON(list(keys = I(keys), hash = hash), auto_unbox = TRUE), " -->")
}

collect_report_issue_body <- function(md, keys, hash) {
  paste0(
    md$header, "\n\n",
    if (!is.null(md$unpublished)) paste0(md$unpublished, "\n\n"),
    if (!is.null(md$backup)) paste0(md$backup, "\n\n"),
    if (!is.null(md$sitemap)) paste0(md$sitemap, "\n\n"),
    if (!nzchar(md$sections)) "Aucune anomalie.\n\n",
    "<!-- sections -->\n", md$sections, "\n<!-- /sections -->\n\n",
    collect_report_state_text(keys, hash)
  )
}

# État gardé dans la description de l'issue : clés, empreinte et sections ;
# `fallback` : marqueur posé par l'étape de secours de collect.yml.
collect_report_state <- function(body) {
  body <- body %||% ""
  m <- regmatches(body, regexec("<!-- ofceweb-collect-report (.*?) -->", body, perl = TRUE))[[1]]
  st <- if (length(m)) tryCatch(jsonlite::fromJSON(m[2], simplifyVector = FALSE), error = function(e) NULL)
  sec <- regmatches(body, regexec("(?s)<!-- sections -->\n(.*?)\n<!-- /sections -->", body, perl = TRUE))[[1]]
  list(
    keys = as.character(unlist(st$keys)),
    hash = st$hash %||% "",
    sections = if (length(sec)) sec[2] else "",
    fallback = grepl("<!-- ofceweb-collect-fallback -->", body, fixed = TRUE)
  )
}

collect_report_logins <- function(mentions) {
  x <- unlist(strsplit(mentions %||% "", "[[:space:],]+"))
  x <- sub("^@", "", x)
  x[nzchar(x)]
}

collect_report_summary <- function(summary, md, logins) {
  if (!nzchar(summary %||% "")) return(invisible(NULL))
  text <- paste0("## Rapport de collecte\n\n", collect_report_display(md))
  if (!length(logins)) {
    text <- paste0(text, "\n\nPersonne n'est prévenu : la variable REPORT_MENTIONS du dépôt est vide.")
  }
  con <- file(summary, open = "ab")
  on.exit(close(con))
  writeLines(enc2utf8(text), con, useBytes = TRUE)
  invisible(NULL)
}

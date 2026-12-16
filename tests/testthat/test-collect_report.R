skip_if_not_installed("jsonvalidate")

# Journaux et manifestes d'essai : helper-collect_contents.R.

repo <- "ofceweb/contentdb"
run_url <- function(n = 1) paste0("https://github.com/ofceweb/contentdb/actions/runs/", n)

# Faux GitHub en mémoire : issues, commentaires et étiquettes du dépôt.
# `gh$down` à TRUE : chaque appel répond 503 ; `gh$comments_down` : seuls les
# commentaires répondent 503.
local_github <- function(env = parent.frame()) {
  gh <- new.env()
  gh$issues <- list()
  gh$comments <- list()
  gh$labels <- character()
  gh$down <- FALSE
  gh$comments_down <- FALSE
  gh$calls <- 0L
  issue_out <- function(i) i[c("number", "state", "title", "body", "labels")]
  local_mocked_bindings(
    contentdb_api = function(method, endpoint, body = NULL, token) {
      gh$calls <- gh$calls + 1L
      if (gh$down) return(list(status = 503L, body = NULL))
      # Limite de GitHub sur le texte d'une issue ou d'un commentaire.
      if (nchar(body$body %||% "") > 65536L) return(list(status = 422L, body = list(message = "body is too long")))
      path <- sub("\\?.*$", "", endpoint)
      base <- paste0("/repos/", repo)
      if (method == "GET" && path == paste0(base, "/issues")) {
        label <- sub(".*labels=([^&]+).*", "\\1", endpoint)
        hits <- Filter(function(i) label %in% vapply(i$labels, function(l) l$name, ""), gh$issues)
        return(list(status = 200L, body = lapply(hits, issue_out)))
      }
      if (method == "POST" && path == paste0(base, "/labels")) {
        if (body$name %in% gh$labels) return(list(status = 422L, body = list(message = "Validation Failed")))
        gh$labels <- c(gh$labels, body$name)
        return(list(status = 201L, body = body))
      }
      if (method == "POST" && path == paste0(base, "/issues")) {
        n <- length(gh$issues) + 1L
        gh$issues[[n]] <- list(
          number = n, state = "open", title = body$title, body = body$body,
          labels = lapply(unlist(body$labels), function(l) list(name = l))
        )
        gh$comments[[n]] <- character()
        return(list(status = 201L, body = issue_out(gh$issues[[n]])))
      }
      m <- regmatches(path, regexec(paste0("^", base, "/issues/([0-9]+)(/comments)?$"), path))[[1]]
      if (length(m)) {
        n <- as.integer(m[2])
        if (method == "PATCH" && m[3] == "") {
          for (k in names(body)) gh$issues[[n]][[k]] <- body[[k]]
          return(list(status = 200L, body = issue_out(gh$issues[[n]])))
        }
        if (method == "POST" && m[3] == "/comments") {
          if (gh$comments_down) return(list(status = 503L, body = NULL))
          gh$comments[[n]] <- c(gh$comments[[n]], body$body)
          return(list(status = 201L, body = list(id = 1L)))
        }
      }
      stop("appel GitHub inattendu : ", method, " ", endpoint)
    },
    .env = env
  )
  gh
}

# Remplace la date du jour et la sortie de la CI.
local_report_env <- function(today = "2026-12-01", env = parent.frame()) {
  exit <- new.env()
  local_mocked_bindings(
    collect_today = function() as.Date(today),
    collect_now = function() paste0(today, "T06:00:00Z"),
    collect_ci_exit = function(status) {
      exit$status <- status
      rlang::abort("sortie de la CI", class = "test_ci_exit")
    },
    .env = env
  )
  exit
}

# Collecte le journal `root` puis écrit son rapport dans un fichier.
write_report <- function(root, today = "2026-12-01") {
  res <- suppressMessages(collect_contents(root))
  path <- file.path(root, "collect-report.json")
  collect_report_write(collect_report(res, root, today = as.Date(today)), path)
  path
}

run_report <- function(report, published = TRUE, n = 1, mentions = "xtimbeau anissa", summary = tempfile(),
                       backed_up = TRUE, sitemap_ok = TRUE, sitemap_report = NULL) {
  tryCatch(
    suppressMessages(collect_report_ci(
      report, published = published, run_url = run_url(n), repo = repo,
      mentions = mentions, token = "jeton", summary = summary, backed_up = backed_up,
      sitemap_ok = sitemap_ok, sitemap_report = sitemap_report
    )),
    test_ci_exit = function(e) NULL
  )
  summary
}

# Journal d'essai : un WP dont le manifeste répond 404, un WP signé d'un nom
# inconnu, avec un thème.
journal_two <- function(env = parent.frame()) {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr"), declaration("ofce-wp-2026-7-fr")), env = env)
  local_site(list(
    "https://www.ofce.fr/test/ofce-wp-2026-7-fr/v0/manifest.json" =
      manifest("ofce-wp-2026-7-fr", authors = list("Jeanne Inconnue"), categories = list("Emploi"))
  ), env = env)
  root
}

the_issue <- function(gh) {
  expect_length(gh$issues, 1L)
  gh$issues[[1]]
}

test_that("CA1, S1, S7, S8 : un premier problème crée l'issue, avec les sections et un commentaire", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  summary <- run_report(write_report(root))

  issue <- the_issue(gh)
  expect_equal(issue$title, "Rapport de collecte")
  expect_equal(vapply(issue$labels, function(l) l$name, ""), "rapport-de-collecte")
  expect_equal(issue$state, "open")
  body <- issue$body
  # Sections dans l'ordre de la spécification, une ligne par problème.
  pos <- vapply(c("Manifestes et déclarations", "Auteurs"), function(s) regexpr(s, body, fixed = TRUE), 1L)
  expect_true(all(pos > 0) && !is.unsorted(pos))
  expect_match(body, "`ofce-wp-2026-6-fr` (registry/2026/ofce-wp-2026-6-fr.json)", fixed = TRUE)
  expect_match(body, "manifeste injoignable", fixed = TRUE)
  expect_match(body, "« Jeanne Inconnue »", fixed = TRUE)
  expect_match(body, "Pour corriger", fixed = TRUE)
  expect_match(body, run_url(1), fixed = TRUE)
  # Un seul commentaire, avec les mentions et les deux problèmes.
  com <- gh$comments[[1]]
  expect_length(com, 1L)
  expect_match(com, "@xtimbeau @anissa", fixed = TRUE)
  expect_match(com, "ofce-wp-2026-6-fr", fixed = TRUE)
  expect_match(com, "Jeanne Inconnue", fixed = TRUE)
  # CA5 : le résumé de la page du passage.
  expect_match(paste(readLines(summary, encoding = "UTF-8"), collapse = "\n"), "Jeanne Inconnue", fixed = TRUE)
})

test_that("CA2, S2 : un passage au rapport identique ne touche pas l'issue", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)
  body <- the_issue(gh)$body
  calls <- gh$calls

  local_report_env("2026-12-02")
  run_report(write_report(root, "2026-12-02"), n = 2)

  expect_equal(the_issue(gh)$body, body)
  expect_length(gh$comments[[1]], 1L)
  expect_equal(gh$calls, calls + 1L) # seulement la recherche de l'issue
})

test_that("CA2, S3 : un nouveau problème met à jour l'issue et commente seulement le nouveau", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)

  writeLines(as_json(declaration("ofce-wp-2026-13-fr")), file.path(root, "registry", "2026", "ofce-wp-2026-13-fr.json"))
  run_report(write_report(root), n = 2)

  expect_match(the_issue(gh)$body, "ofce-wp-2026-13-fr", fixed = TRUE)
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_match(com[2], "ofce-wp-2026-13-fr", fixed = TRUE)
  expect_match(com[2], "@xtimbeau", fixed = TRUE)
  expect_no_match(com[2], "Jeanne Inconnue", fixed = TRUE)
})

test_that("CA2, S4 : un problème résolu met à jour la description sans commentaire", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)

  writeLines(paste0(authors_yml, "- id: jeanne-inconnue\n  name: Jeanne Inconnue\n"), file.path(root, "authors.yml"))
  run_report(write_report(root), n = 2)

  expect_no_match(the_issue(gh)$body, "Jeanne Inconnue", fixed = TRUE)
  expect_match(the_issue(gh)$body, "ofce-wp-2026-6-fr", fixed = TRUE)
  expect_length(gh$comments[[1]], 1L)
})

test_that("CA2, S5, S6 : un rapport vide ferme l'issue, un problème revenu la rouvre", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  ok <- list("https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi")))
  local_site(list())
  run_report(write_report(root), n = 1)
  expect_equal(the_issue(gh)$state, "open")

  local_site(ok)
  run_report(write_report(root), n = 2)
  expect_equal(the_issue(gh)$state, "closed")
  expect_length(gh$comments[[1]], 2L)
  expect_match(gh$comments[[1]][2], "Plus aucun problème", fixed = TRUE)

  # Fermée et toujours sans problème : rien.
  run_report(write_report(root), n = 3)
  expect_length(gh$comments[[1]], 2L)

  local_site(list())
  run_report(write_report(root), n = 4)
  expect_equal(the_issue(gh)$state, "open")
  expect_length(gh$comments[[1]], 3L)
  expect_match(gh$comments[[1]][3], "ofce-wp-2026-6-fr", fixed = TRUE)
})

test_that("cas limite : un problème dont seul le message change ne relance personne", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  url <- "https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json"
  local_site(setNames(list(simpleError("HTTP 503 Service Unavailable.")), url))
  run_report(write_report(root), n = 1)
  local_site(setNames(list(simpleError("Timeout was reached")), url))
  run_report(write_report(root), n = 2)

  expect_length(gh$comments[[1]], 1L)
  expect_match(the_issue(gh)$body, "Timeout", fixed = TRUE)
})

test_that("CA3, S9, S10, S12 : thèmes manquants récents listés, anciens comptés, zone ignorée", {
  local_report_env()
  root <- local_journal(list(
    declaration("ofce-wp-2026-20-fr"), declaration("ofce-wp-2026-21-fr"), declaration("ofce-wp-2026-22-fr"),
    declaration("ofce-wp-2026-23-fr", status = "retired"), declaration("ofce-wp-2026-24-fr"),
    declaration("ofce-blog")
  ))
  local_site(list(
    # récent sans thème
    "https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" = manifest("ofce-wp-2026-20-fr", date_published = "2026-11-21"),
    # ancien sans thème
    "https://www.ofce.fr/test/ofce-wp-2026-21-fr/v0/manifest.json" = manifest("ofce-wp-2026-21-fr", date_published = "2026-06-01"),
    # date future : récent
    "https://www.ofce.fr/test/ofce-wp-2026-22-fr/v0/manifest.json" = manifest("ofce-wp-2026-22-fr", date_published = "2026-12-20"),
    # retiré sans thème : ignoré
    "https://www.ofce.fr/test/ofce-wp-2026-23-fr/v0/manifest.json" = manifest("ofce-wp-2026-23-fr", date_published = "2026-11-30"),
    # thème présent, zone absente : ignoré
    "https://www.ofce.fr/test/ofce-wp-2026-24-fr/v0/manifest.json" = manifest("ofce-wp-2026-24-fr", date_published = "2026-11-30", categories = list("Emploi")),
    # blog sans thème (ancien) et un billet récent sans thème
    "https://www.ofce.fr/test/ofce-blog/v0/manifest.json" = list(blog(), post("ofce-post-2026-1-fr", "2026-11-25"))
  ))
  res <- suppressMessages(collect_contents(root))
  rep <- collect_report(res, root, today = as.Date("2026-12-01"))

  cls <- Filter(function(p) p$type == "categories_missing", rep$problems)
  ids <- vapply(cls, function(p) p$id, "")
  expect_setequal(ids, c("ofce-wp-2026-20-fr", "ofce-wp-2026-22-fr", "ofce-post-2026-1-fr"))
  post <- cls[[match("ofce-post-2026-1-fr", ids)]]
  expect_equal(post$file, "registry/2026/ofce-blog.json")
  expect_equal(rep$stock, list(blog = 1L, `working-paper` = 1L))

  md <- collect_report_markdown(rep, published = TRUE, run_url = run_url())
  expect_match(md$sections, "### Classement", fixed = TRUE)
  expect_match(md$sections, "Contenus plus anciens sans thème, non listés : 1 blog, 1 document de travail", fixed = TRUE)
  expect_match(md$sections, "`ofce-wp-2026-20-fr` (registry/2026/ofce-wp-2026-20-fr.json) : document de travail du 21/11/2026, sans thème.", fixed = TRUE)
  expect_match(md$sections, "billet du 25/11/2026, sans thème.", fixed = TRUE)
  expect_no_match(md$sections, "ofce-wp-2026-21-fr", fixed = TRUE)
  expect_no_match(md$sections, "ofce-wp-2026-24-fr", fixed = TRUE)
})

test_that("CA2, S11 : un contenu qui dépasse 30 jours passe au décompte sans commentaire", {
  gh <- local_github()
  local_report_env()
  # ofce-wp-2026-6-fr reste injoignable : un autre problème listé.
  root <- local_journal(list(declaration("ofce-wp-2026-20-fr"), declaration("ofce-wp-2026-6-fr")))
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-20-fr", date_published = "2026-11-21")))
  run_report(write_report(root), n = 1)
  expect_length(gh$comments[[1]], 1L)

  local_report_env("2026-12-26")
  run_report(write_report(root, "2026-12-26"), n = 2)

  body <- the_issue(gh)$body
  expect_no_match(body, "`ofce-wp-2026-20-fr`", fixed = TRUE)
  expect_match(body, "1 document de travail", fixed = TRUE)
  expect_equal(the_issue(gh)$state, "open")
  expect_length(gh$comments[[1]], 1L)
})

test_that("D13 : le stock ancien seul ne garde pas l'issue ouverte", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-20-fr")))
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-20-fr", date_published = "2026-11-21")))
  run_report(write_report(root), n = 1)

  local_report_env("2026-12-26")
  run_report(write_report(root, "2026-12-26"), n = 2)

  issue <- the_issue(gh)
  expect_equal(issue$state, "closed")
  expect_match(issue$body, "1 document de travail", fixed = TRUE)
  expect_length(gh$comments[[1]], 2L)
  expect_match(gh$comments[[1]][2], "Plus aucun problème", fixed = TRUE)
})

# --- Valeurs hors liste (D6, S5 à S7) ---------------------------------------

test_that("CA6, S5, S7 : thèmes et zones hors liste récents listés, anciens comptés à part", {
  local_report_env()
  root <- local_journal(list(
    declaration("ofce-wp-2026-20-fr"), declaration("ofce-wp-2026-21-fr"), declaration("ofce-wp-2026-22-fr"),
    declaration("ofce-wp-2026-23-fr", status = "retired"), declaration("ofce-wp-2026-24-fr"),
    declaration("ofce-blog")
  ))
  wp <- function(id, date, ...) manifest(id, date_published = date, ...)
  local_site(list(
    # récent : un thème hors liste, un thème de la liste, une zone hors liste
    "https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" =
      wp("ofce-wp-2026-20-fr", "2026-11-21", categories = list("Budget de l'État", "Emploi"), region = "france"),
    # récent, tous les thèmes hors liste : pas « sans thème »
    "https://www.ofce.fr/test/ofce-wp-2026-21-fr/v0/manifest.json" =
      wp("ofce-wp-2026-21-fr", "2026-11-22", categories = list("Croissance")),
    # récent, valeurs reconnues malgré la casse et les accents ; zone absente
    "https://www.ofce.fr/test/ofce-wp-2026-22-fr/v0/manifest.json" =
      wp("ofce-wp-2026-22-fr", "2026-11-23", categories = list("politique budgetaire"), region = "FR"),
    # retiré : ignoré
    "https://www.ofce.fr/test/ofce-wp-2026-23-fr/v0/manifest.json" =
      wp("ofce-wp-2026-23-fr", "2026-11-24", categories = list("Croissance")),
    # ancien, hors liste : compté
    "https://www.ofce.fr/test/ofce-wp-2026-24-fr/v0/manifest.json" =
      wp("ofce-wp-2026-24-fr", "2026-06-01", categories = list("Croissance"), region = "monde"),
    # deux billets anciens hors liste, dont un sans thème mais avec une zone hors liste
    "https://www.ofce.fr/test/ofce-blog/v0/manifest.json" = list(
      blog(categories = list("Emploi")),
      post("ofce-post-2026-1-fr", "2026-05-25", categories = list("France")),
      post("ofce-post-2026-2-fr", "2026-05-26", region = "usa")
    )
  ))
  res <- suppressMessages(collect_contents(root))
  rep <- collect_report(res, root, today = as.Date("2026-12-01"))

  types <- vapply(rep$problems, function(p) p$type, "")
  ids <- vapply(rep$problems, function(p) p$id %||% "", "")
  expect_equal(sort(paste(types, ids)), sort(c(
    "category_unlisted ofce-wp-2026-20-fr", "region_unlisted ofce-wp-2026-20-fr",
    "category_unlisted ofce-wp-2026-21-fr"
  )))
  expect_equal(rep$stock_unlisted, list(post = 2L, `working-paper` = 1L))
  expect_equal(rep$stock, list(post = 1L))

  md <- collect_report_markdown(rep, published = TRUE, run_url = run_url())
  expect_match(md$sections, "document de travail du 21/11/2026, thème hors liste : « Budget de l'État ».", fixed = TRUE)
  expect_match(md$sections, "document de travail du 21/11/2026, zone hors liste : « france ».", fixed = TRUE)
  expect_match(md$sections, "Contenus plus anciens avec un thème ou une zone hors liste, non listés : 2 billets, 1 document de travail.", fixed = TRUE)
  expect_match(md$sections, "classement.yml", fixed = TRUE)
  expect_no_match(md$sections, "ofce-wp-2026-22-fr", fixed = TRUE)
  expect_no_match(md$sections, "ofce-wp-2026-23-fr", fixed = TRUE)
})

test_that("la clé d'une valeur hors liste dépend de la valeur, pas du message", {
  k <- function(v, msg) collect_problem("category_unlisted", "ofce-wp-2026-6-fr", "f", msg, value = v)$key
  expect_equal(k("X", "message 1"), k("X", "message 2"))
  expect_false(k("X", "m") == k("Y", "m"))
  expect_false(
    collect_problem("region_unlisted", "a", "f", "m", value = "X")$key ==
      collect_problem("category_unlisted", "a", "f", "m", value = "X")$key
  )
})

test_that("listes invalides : une seule ligne dans la section du classement, aucune valeur hors liste", {
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-20-fr")), classement = "themes: []\n")
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-20-fr", date_published = "2026-11-21", categories = list("Croissance"))))
  res <- suppressMessages(collect_contents(root))
  rep <- collect_report(res, root, today = as.Date("2026-12-01"))
  expect_equal(vapply(rep$problems, function(p) p$type, ""), "classement_invalid")
  expect_equal(rep$problems[[1]]$section, "classement")
  expect_equal(rep$stock_unlisted, setNames(list(), character()))
})

test_that("D6 : le stock hors liste seul ne garde pas l'issue ouverte", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-20-fr")))
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-20-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-20-fr", date_published = "2026-11-21", categories = list("Croissance"))))
  run_report(write_report(root), n = 1)
  expect_match(gh$comments[[1]][1], "thème hors liste : « Croissance »", fixed = TRUE)

  local_report_env("2026-12-26")
  run_report(write_report(root, "2026-12-26"), n = 2)
  issue <- the_issue(gh)
  expect_equal(issue$state, "closed")
  expect_match(issue$body, "hors liste, non listés : 1 document de travail", fixed = TRUE)
})

test_that("un rapport écrit avant les valeurs hors liste se relit sans stock_unlisted", {
  path <- withr::local_tempfile(fileext = ".json")
  writeLines('{"n_records": 1, "problems": [], "stock": {}}', path)
  rep <- collect_report_read(path)
  expect_equal(rep$stock_unlisted, list())
  expect_no_error(collect_report_markdown(rep, published = TRUE, run_url = run_url()))
})

test_that("CA4, S13, D12 : base non publiée signalée une fois, lien mis à jour, puis retirée", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)

  run_report(write_report(root), published = FALSE, n = 2)
  body <- the_issue(gh)$body
  expect_match(body, "Base non publiée", fixed = TRUE)
  expect_match(body, run_url(2), fixed = TRUE)
  expect_length(gh$comments[[1]], 2L)
  expect_match(gh$comments[[1]][2], "Base non publiée", fixed = TRUE)
  expect_match(gh$comments[[1]][2], "@xtimbeau", fixed = TRUE)

  run_report(write_report(root), published = FALSE, n = 3)
  expect_match(the_issue(gh)$body, run_url(3), fixed = TRUE)
  expect_length(gh$comments[[1]], 2L)

  run_report(write_report(root), published = TRUE, n = 4)
  expect_no_match(the_issue(gh)$body, "Base non publiée", fixed = TRUE)
  expect_length(gh$comments[[1]], 2L)
})

test_that("CA4 : sans fichier de rapport, les problèmes précédents sont repris tels quels", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)

  run_report(file.path(root, "absent.json"), published = FALSE, n = 2)

  body <- the_issue(gh)$body
  expect_match(body, "Base non publiée", fixed = TRUE)
  expect_match(body, "Jeanne Inconnue", fixed = TRUE)
  expect_match(body, "ofce-wp-2026-6-fr", fixed = TRUE)
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_no_match(com[2], "Jeanne Inconnue", fixed = TRUE)

  # Le passage suivant, publié, retrouve les mêmes problèmes : rien de nouveau.
  run_report(write_report(root), n = 3)
  expect_length(gh$comments[[1]], 2L)
  expect_no_match(the_issue(gh)$body, "Base non publiée", fixed = TRUE)
})

test_that("sauvegarde en échec : signalée une fois, puis retirée, l'issue fermée s'il ne reste rien", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list(
    "https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))
  ))

  summary <- run_report(write_report(root), backed_up = FALSE, n = 1)
  issue <- the_issue(gh)
  expect_equal(issue$state, "open")
  expect_match(issue$body, "Sauvegarde en échec", fixed = TRUE)
  expect_match(issue$body, "base publiée", fixed = TRUE)
  expect_match(issue$body, "Sauvegarder la base", fixed = TRUE)
  expect_length(gh$comments[[1]], 1L)
  expect_match(gh$comments[[1]][1], "@xtimbeau @anissa", fixed = TRUE)
  expect_match(gh$comments[[1]][1], "Sauvegarde en échec", fixed = TRUE)
  expect_match(gh$comments[[1]][1], run_url(1), fixed = TRUE)
  expect_match(paste(readLines(summary, encoding = "UTF-8"), collapse = "\n"), "Sauvegarde en échec", fixed = TRUE)

  # Toujours en échec : pas de nouveau commentaire.
  run_report(write_report(root), backed_up = FALSE, n = 2)
  expect_length(gh$comments[[1]], 1L)

  # Sauvegarde réussie : le problème disparaît et l'issue se ferme.
  run_report(write_report(root), backed_up = TRUE, n = 3)
  issue <- the_issue(gh)
  expect_no_match(issue$body, "Sauvegarde en échec", fixed = TRUE)
  expect_equal(issue$state, "closed")
  expect_length(gh$comments[[1]], 2L)
  expect_match(gh$comments[[1]][2], "Plus aucun problème", fixed = TRUE)
})

test_that("sauvegarde en échec à côté d'autres problèmes : seul le nouveau est commenté", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)

  run_report(write_report(root), backed_up = FALSE, n = 2)
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_match(com[2], "Sauvegarde en échec", fixed = TRUE)
  expect_no_match(com[2], "Jeanne Inconnue", fixed = TRUE)

  run_report(write_report(root), n = 3)
  expect_no_match(the_issue(gh)$body, "Sauvegarde en échec", fixed = TRUE)
  expect_equal(the_issue(gh)$state, "open")
  expect_length(gh$comments[[1]], 2L)
})

test_that("base non publiée : la sauvegarde n'est pas signalée", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), published = FALSE, backed_up = FALSE, n = 1)
  expect_no_match(the_issue(gh)$body, "Sauvegarde en échec", fixed = TRUE)
  expect_no_match(paste(gh$comments[[1]], collapse = "\n"), "Sauvegarde en échec", fixed = TRUE)

  # Collecte sans rapport après une sauvegarde en échec : le problème n'est
  # pas repris.
  run_report(write_report(root), backed_up = FALSE, n = 2)
  run_report(file.path(root, "absent.json"), published = FALSE, n = 3)
  expect_no_match(the_issue(gh)$body, "Sauvegarde en échec", fixed = TRUE)
})

# Rapport de l'étape du sitemap, comme l'écrit sitemap_contents_ci().
sitemap_report_file <- function(root, failed = list(), error = NULL) {
  path <- file.path(root, "sitemap-report.json")
  collect_report_write(list(error = error, failed = failed, excluded = list()), path)
  path
}

test_that("sitemap non mis à jour : signalé une fois avec sa cause, puis retiré", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list(
    "https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))
  ))
  sm <- sitemap_report_file(root, error = "envoi de base : Permission denied code 1")

  summary <- run_report(write_report(root), sitemap_ok = FALSE, sitemap_report = sm, n = 1)
  issue <- the_issue(gh)
  expect_equal(issue$state, "open")
  expect_match(issue$body, "Sitemap non mis à jour", fixed = TRUE)
  expect_match(issue$body, "Permission denied", fixed = TRUE)
  expect_match(issue$body, "Publier le sitemap", fixed = TRUE)
  expect_length(gh$comments[[1]], 1L)
  expect_match(gh$comments[[1]][1], "Sitemap non mis à jour", fixed = TRUE)
  expect_match(paste(readLines(summary, encoding = "UTF-8"), collapse = "\n"), "Sitemap non mis à jour", fixed = TRUE)

  # Toujours en échec, sans rapport de l'étape : pas de nouveau commentaire.
  run_report(write_report(root), sitemap_ok = FALSE, n = 2)
  expect_length(gh$comments[[1]], 1L)

  run_report(write_report(root), n = 3)
  issue <- the_issue(gh)
  expect_no_match(issue$body, "Sitemap non mis à jour", fixed = TRUE)
  expect_equal(issue$state, "closed")
  expect_length(gh$comments[[1]], 2L)
})

test_that("sitemap d'un site en erreur : chaque site signalé une fois, retiré quand il répond", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list(
    "https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))
  ))
  blog <- list(name = "blog", url = "https://ife.eco/ofce/blog2024/sitemap.xml", cause = "HTTP 404 Not Found")
  prev <- list(name = "prev", url = "https://ife.eco/ofce/prev/prev2609/sitemap.xml", cause = "Timeout was reached")

  run_report(write_report(root), sitemap_report = sitemap_report_file(root, list(blog)), n = 1)
  issue <- the_issue(gh)
  expect_match(issue$body, "Sitemap d'un site en erreur", fixed = TRUE)
  expect_match(issue$body, "`blog` (https://ife.eco/ofce/blog2024/sitemap.xml) : HTTP 404 Not Found", fixed = TRUE)
  expect_match(issue$body, "sitemaps.yml", fixed = TRUE)
  expect_match(gh$comments[[1]][1], "blog", fixed = TRUE)

  # Un second site en erreur : seul lui est commenté.
  run_report(write_report(root), sitemap_report = sitemap_report_file(root, list(blog, prev)), n = 2)
  expect_length(gh$comments[[1]], 2L)
  expect_match(gh$comments[[1]][2], "prev", fixed = TRUE)
  expect_no_match(gh$comments[[1]][2], "blog2024", fixed = TRUE)

  # Les deux répondent : l'issue se ferme.
  run_report(write_report(root), sitemap_report = sitemap_report_file(root), n = 3)
  issue <- the_issue(gh)
  expect_no_match(issue$body, "Sitemap d'un site en erreur", fixed = TRUE)
  expect_equal(issue$state, "closed")
})

test_that("base non publiée : le sitemap n'est pas signalé, ni repris sans rapport de collecte", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  sm <- sitemap_report_file(root, list(list(name = "blog", url = "https://ife.eco/x.xml", cause = "x")), "x")
  run_report(write_report(root), published = FALSE, sitemap_ok = FALSE, sitemap_report = sm, n = 1)
  expect_no_match(the_issue(gh)$body, "Sitemap", fixed = TRUE)

  run_report(write_report(root), sitemap_ok = FALSE, sitemap_report = sm, n = 2)
  expect_match(the_issue(gh)$body, "Sitemap non mis à jour", fixed = TRUE)
  run_report(file.path(root, "absent.json"), published = FALSE, n = 3)
  expect_no_match(the_issue(gh)$body, "Sitemap", fixed = TRUE)
})

test_that("base non publiée : le texte « Pour corriger » renvoie à la dernière sauvegarde", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), published = FALSE, n = 1)
  expect_match(the_issue(gh)$body, "remettez la dernière sauvegarde", fixed = TRUE)
})

test_that("CA4 : collect_contents_ci() écrit le rapport même quand la base n'est pas publiée", {
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())
  exit <- local_report_env()
  local_mocked_bindings(collect_fetch_previous = function(url, dest) {
    writeLines("pas du JSON", dest)
    list(path = dest)
  })
  out <- file.path(root, "contents.json")
  report <- file.path(root, "collect-report.json")
  tryCatch(
    suppressMessages(collect_contents_ci(root, "https://exemple.fr/contents.json", out, report = report)),
    test_ci_exit = function(e) NULL
  )
  expect_equal(exit$status, 1L)
  expect_false(file.exists(out))
  rep <- collect_report_read(report)
  expect_true("previous_invalid" %in% vapply(rep$problems, function(p) p$type, ""))
})

test_that("S14 : un référentiel invalide donne une seule ligne, sans nom non reconnu", {
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-7-fr")), authors = "- id: X\n")
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-7-fr/v0/manifest.json" =
                    manifest("ofce-wp-2026-7-fr", authors = list("Jeanne Inconnue"), categories = list("Emploi"))))
  rep <- collect_report(suppressMessages(collect_contents(root)), root, today = as.Date("2026-12-01"))
  types <- vapply(rep$problems, function(p) p$type, "")
  expect_equal(types, "authors_invalid")
  md <- collect_report_markdown(rep, published = TRUE, run_url = run_url())
  expect_match(md$sections, "\n- `authors.yml` : référentiel des auteurs invalide, auteurs non rapprochés", fixed = TRUE)
})

test_that("CA5 : le résumé est écrit à chaque passage, même sans problème ni issue", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))))
  summary <- run_report(write_report(root))
  text <- paste(readLines(summary, encoding = "UTF-8"), collapse = "\n")
  expect_match(text, "Aucune anomalie", fixed = TRUE)
  expect_match(text, run_url(1), fixed = TRUE)
  expect_length(gh$issues, 0L)
})

test_that("CA6, S15 : les mentions viennent du réglage ; un réglage vide ne mentionne personne", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), mentions = "@xtimbeau, autre-personne")
  expect_match(gh$comments[[1]][1], "@xtimbeau @autre-personne", fixed = TRUE)

  gh2 <- local_github()
  root2 <- journal_two()
  summary <- run_report(write_report(root2), mentions = "")
  expect_no_match(gh2$comments[[1]][1], "@", fixed = TRUE)
  expect_match(paste(readLines(summary, encoding = "UTF-8"), collapse = "\n"), "REPORT_MENTIONS", fixed = TRUE)
})

test_that("CA7 : GitHub en panne fait sortir en 1 en disant que la base n'est pas en cause", {
  gh <- local_github()
  exit <- local_report_env()
  root <- journal_two()
  gh$down <- TRUE
  msgs <- capture_messages(tryCatch(
    collect_report_ci(write_report(root), published = TRUE, run_url = run_url(), repo = repo,
                      mentions = "", token = "jeton", summary = tempfile()),
    test_ci_exit = function(e) NULL
  ))
  expect_equal(exit$status, 1L)
  expect_match(paste(msgs, collapse = "\n"), "base n'est pas en cause", fixed = TRUE)
})

test_that("cas limite : un commentaire en échec est renvoyé au passage suivant", {
  gh <- local_github()
  exit <- local_report_env()
  root <- journal_two()
  gh$comments_down <- TRUE
  run_report(write_report(root), n = 1)
  expect_equal(exit$status, 1L)
  expect_length(gh$comments[[1]], 0L)

  exit$status <- NULL
  gh$comments_down <- FALSE
  run_report(write_report(root), n = 2)
  expect_null(exit$status)
  com <- gh$comments[[1]]
  expect_length(com, 1L)
  expect_match(com[1], "Jeanne Inconnue", fixed = TRUE)
  expect_match(com[1], "ofce-wp-2026-6-fr", fixed = TRUE)
  expect_match(the_issue(gh)$body, "Jeanne Inconnue", fixed = TRUE)

  # Une fois l'état écrit, rien n'est plus nouveau.
  run_report(write_report(root), n = 3)
  expect_length(gh$comments[[1]], 1L)
})

test_that("cas limite : un commentaire en échec avant une mise à jour est renvoyé", {
  gh <- local_github()
  exit <- local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)
  body <- the_issue(gh)$body

  writeLines(as_json(declaration("ofce-wp-2026-13-fr")), file.path(root, "registry", "2026", "ofce-wp-2026-13-fr.json"))
  gh$comments_down <- TRUE
  run_report(write_report(root), n = 2)
  expect_equal(exit$status, 1L)
  expect_equal(the_issue(gh)$body, body)

  gh$comments_down <- FALSE
  run_report(write_report(root), n = 3)
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_match(com[2], "ofce-wp-2026-13-fr", fixed = TRUE)
})

test_that("cas limite : un commentaire trop long est tronqué", {
  new <- paste0("manifest_unreachable|ofce-wp-2026-", 1:600, "-fr|f")
  problems <- lapply(seq_along(new), function(i) list(
    key = new[i], section = "manifestes", type = "manifest_unreachable",
    id = paste0("ofce-wp-2026-", i, "-fr"), file = paste0("registry/2026/ofce-wp-2026-", i, "-fr.json"),
    detail = paste0(strrep("x", 150), " : Timeout was reached")
  ))
  text <- collect_report_new_text(new, problems, "[passage](https://exemple.fr)")
  expect_lt(nchar(text), 65536)
  expect_match(text, "et [0-9]+ autres, voir la description de l'issue")
})

test_that("cas limite : une issue fermée à la main reste fermée tant que le rapport ne change pas", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)
  gh$issues[[1]]$state <- "closed"
  body <- the_issue(gh)$body

  # Rapport inchangé : rien.
  run_report(write_report(root), n = 2)
  expect_equal(the_issue(gh)$state, "closed")
  expect_equal(the_issue(gh)$body, body)
  expect_length(gh$comments[[1]], 1L)

  # Un problème résolu : rouverte et mise à jour, sans commentaire.
  writeLines(paste0(authors_yml, "- id: jeanne-inconnue\n  name: Jeanne Inconnue\n"), file.path(root, "authors.yml"))
  run_report(write_report(root), n = 3)
  expect_equal(the_issue(gh)$state, "open")
  expect_no_match(the_issue(gh)$body, "Jeanne Inconnue", fixed = TRUE)
  expect_length(gh$comments[[1]], 1L)

  # Fermée à la main de nouveau, puis un problème nouveau : rouverte et commentée.
  gh$issues[[1]]$state <- "closed"
  writeLines(as_json(declaration("ofce-wp-2026-13-fr")), file.path(root, "registry", "2026", "ofce-wp-2026-13-fr.json"))
  run_report(write_report(root), n = 4)
  expect_equal(the_issue(gh)$state, "open")
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_match(com[2], "ofce-wp-2026-13-fr", fixed = TRUE)
  expect_no_match(com[2], "ofce-wp-2026-6-fr", fixed = TRUE)
})

test_that("cas limite : issue fermée à la main, collecte sans rapport : seule la base non publiée est nouvelle", {
  gh <- local_github()
  exit <- local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)
  gh$issues[[1]]$state <- "closed"

  run_report(file.path(root, "absent.json"), published = FALSE, n = 2)
  expect_null(exit$status)
  expect_equal(the_issue(gh)$state, "open")
  com <- gh$comments[[1]]
  expect_length(com, 2L)
  expect_match(com[2], "Base non publiée", fixed = TRUE)
  expect_no_match(com[2], "Jeanne Inconnue", fixed = TRUE)
})

test_that("cas limite : issue fermée à la main dont les problèmes ont disparu reste fermée, sans commentaire", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())
  run_report(write_report(root), n = 1)
  gh$issues[[1]]$state <- "closed"

  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))))
  run_report(write_report(root), n = 2)
  expect_equal(the_issue(gh)$state, "closed")
  expect_length(gh$comments[[1]], 1L)

  # Un problème qui revient ensuite est nouveau.
  local_site(list())
  run_report(write_report(root), n = 3)
  expect_equal(the_issue(gh)$state, "open")
  expect_length(gh$comments[[1]], 2L)
})

# Ce que fait l'étape de secours de collect.yml : rouvre, commente, puis pose
# son marqueur à la fin de la description.
fallback_step <- function(gh, n = 1L) {
  gh$issues[[n]]$state <- "open"
  gh$comments[[n]] <- c(gh$comments[[n]], "Passage échoué avant le rapport")
  gh$issues[[n]]$body <- paste0(gh$issues[[n]]$body, "\n\n<!-- ofceweb-collect-fallback -->\n")
}

test_that("CA4, D11 : après le secours, un passage sans problème commente, ferme et retire le marqueur", {
  gh <- local_github()
  local_report_env()
  root <- local_journal(list(declaration("ofce-wp-2026-6-fr")))
  local_site(list())
  run_report(write_report(root), n = 1)
  local_site(list("https://www.ofce.fr/test/ofce-wp-2026-6-fr/v0/manifest.json" = manifest(categories = list("Emploi"))))
  run_report(write_report(root), n = 2)
  expect_equal(the_issue(gh)$state, "closed")

  fallback_step(gh)
  run_report(write_report(root), n = 3)

  issue <- the_issue(gh)
  expect_equal(issue$state, "closed")
  expect_no_match(issue$body, "ofceweb-collect-fallback", fixed = TRUE)
  com <- gh$comments[[1]]
  expect_length(com, 4L)
  expect_match(com[4], "Plus aucun problème", fixed = TRUE)
})

test_that("CA4, D11 : après le secours, les mêmes problèmes réécrivent la description sans commentaire", {
  gh <- local_github()
  local_report_env()
  root <- journal_two()
  run_report(write_report(root), n = 1)
  before <- the_issue(gh)$body

  fallback_step(gh)
  run_report(write_report(root), n = 2)

  issue <- the_issue(gh)
  expect_equal(issue$state, "open")
  expect_no_match(issue$body, "ofceweb-collect-fallback", fixed = TRUE)
  expect_equal(collect_report_state(issue$body)$keys, collect_report_state(before)$keys)
  expect_length(gh$comments[[1]], 2L)
})

test_that("CA7 : le rapport ne change pas la base écrite", {
  root <- journal_two()
  local_report_env()
  local_mocked_bindings(collect_fetch_previous = function(url, dest) list(absent = TRUE))
  a <- file.path(root, "a.json")
  b <- file.path(root, "b.json")
  suppressMessages(collect_contents_ci(root, "https://exemple.fr/contents.json", a))
  suppressMessages(collect_contents_ci(root, "https://exemple.fr/contents.json", b, report = file.path(root, "r.json")))
  expect_identical(readLines(a), readLines(b))
})

test_that("cas limite : une description trop longue est tronquée", {
  rep <- list(
    n_records = 600L,
    problems = lapply(1:600, function(i) list(
      key = paste0("categories_missing|ofce-wp-2026-", i, "-fr"), section = "classement",
      type = "categories_missing", id = paste0("ofce-wp-2026-", i, "-fr"),
      file = paste0("registry/2026/ofce-wp-2026-", i, "-fr.json"), detail = strrep("x", 150)
    )),
    stock = list()
  )
  md <- collect_report_markdown(rep, published = TRUE, run_url = run_url())
  expect_lt(nchar(md$sections), 60000)
  expect_match(md$sections, "et [0-9]+ autres, voir la page du passage")
})

test_that("cas limite : 2 400 problèmes tiennent dans la description, état compris", {
  gh <- local_github()
  exit <- local_report_env()
  problems <- lapply(1:2400, function(i) {
    id <- paste0("ofce-wp-2026-", i, "-fr")
    collect_problem("manifest_unreachable", id, paste0("registry/2026/", id, ".json"), paste0(
      "manifeste injoignable (https://www.ofce.fr/wp/2026/", id, "/v0/manifest.json) : Timeout was reached ; ",
      "contenu absent de la base : aucun enregistrement précédent."
    ))
  })
  report <- tempfile(fileext = ".json")
  collect_report_write(list(n_records = 2400L, problems = problems, stock = list()), report)

  run_report(report, n = 1)
  expect_null(exit$status)
  body <- the_issue(gh)$body
  expect_lt(nchar(body), 65536)
  expect_length(collect_report_state(body)$keys, 2400L)
  expect_match(body, "et [0-9]+ autres, voir la page du passage")
  expect_length(gh$comments[[1]], 1L)

  # Passage suivant identique : ni commentaire ni modification.
  run_report(report, n = 2)
  expect_null(exit$status)
  expect_equal(the_issue(gh)$body, body)
  expect_length(gh$comments[[1]], 1L)
})

test_that("cas limite : une issue au même titre sans l'étiquette est ignorée", {
  gh <- local_github()
  local_report_env()
  gh$issues[[1]] <- list(number = 1L, state = "open", title = "Rapport de collecte", body = "à la main", labels = list())
  gh$comments[[1]] <- character()
  root <- journal_two()
  run_report(write_report(root))
  expect_length(gh$issues, 2L)
  expect_equal(gh$issues[[1]]$body, "à la main")
  expect_match(gh$issues[[2]]$body, "Jeanne Inconnue", fixed = TRUE)
})

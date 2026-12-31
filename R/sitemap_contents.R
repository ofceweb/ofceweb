#' Publie le sitemap unique du site de l'IFE depuis la CI de `contentdb`
#'
#' Étape du workflow de collecte de `ofceweb/contentdb`
#' (`.github/workflows/collect.yml`) qui suit la publication de la base : elle
#' ne tourne que si la base en ligne vient d'être publiée et vérifiée. Le
#' dépôt ne contient aucune logique.
#'
#' Le sitemap unique est un index, `sitemap.xml`, écrit dans le dossier de la
#' base (`https://ife.eco/data/sitemap.xml`), qui renvoie vers une partie par
#' source, dans `sitemaps/` à côté :
#'
#' * `base.xml` : une adresse par contenu publié de la base, celle de sa page
#'   (son PDF pour une publication en PDF seul, dont l'adresse est le PDF),
#'   datée de sa modification, sinon de sa publication ;
#' * `<nom>.xml` : pour chaque site de la liste des sites hors base (`sites`,
#'   `sitemaps.yml` de `contentdb`), les adresses de son propre sitemap, ou
#'   seulement celles de sa liste `pages` quand il en a une (par exemple les
#'   pages du blog qui ne sont pas des billets : un billet retiré de la base
#'   ne revient pas par le sitemap du blog).
#'
#' Les adresses de `ofce.fr`, `www.ofce.fr`, `ofce.sciences-po.fr` et
#' `www.ofce.sciences-po.fr` sont réécrites sous `https://ife.eco/ofce/`, et
#' une page écrite `…/index.html` devient `…/`. Une adresse d'un site qui
#' n'est pas sous `https://ife.eco/`, ou pas sous le dossier de son sitemap,
#' est écartée. Une adresse n'apparaît qu'une fois : la base d'abord, puis
#' les sites dans l'ordre de la liste. Une partie sans adresse n'est pas
#' publiée : le protocole n'admet pas un sitemap vide.
#'
#' Un site dont le sitemap ne répond pas, ou est illisible, garde sa partie du
#' passage précédent, relue à son adresse publique et filtrée de nouveau ; il
#' est signalé dans le fichier `report`, que lit [collect_report_ci()], mais
#' ne fait pas échouer l'étape. Sans partie précédente (404), le site n'a pas
#' de partie ; si la partie précédente ne peut pas être relue pour une autre
#' raison, l'étape échoue avant tout envoi, comme pour toute autre erreur.
#'
#' Chaque fichier est envoyé par SSH sous un nom temporaire puis renommé, les
#' parties d'abord et l'index en dernier. L'index est relu à son adresse
#' publique et comparé octet par octet, puis les parties d'un site retiré de
#' la liste, ou devenues vides, sont supprimées. Toute autre erreur arrête
#' l'étape là où elle en est (rien n'est supprimé), l'écrit dans `report` et
#' termine la session R avec le code de sortie 1. La base en ligne n'est pas
#' en cause : le workflow laisse le passage réussir, et le sitemap en ligne
#' reste celui du passage précédent.
#'
#' @param path Fichier de la base publiée par le passage.
#' @param sites Liste des sites hors base : un YAML, liste d'éléments `name`
#'   (minuscules, chiffres et tirets, ni `base` ni doublon), `url` (adresse
#'   d'un sitemap sous `https://ife.eco/`) et, facultatif, `pages` (liste des
#'   seules adresses à garder de ce sitemap, sous `https://ife.eco/`, écrites
#'   comme dans le sitemap unique).
#' @param contents_url Adresse publique de la base (variable `CONTENTS_URL`
#'   du dépôt) ; le sitemap est dans le même dossier.
#' @param user Compte SSH de la base (secret `SSH_USER`).
#' @param key Clé privée SSH de ce compte (secret `SSH_KEY`).
#' @param report Fichier où écrire le résultat pour [collect_report_ci()] :
#'   sites en échec, adresses écartées par site, erreur de l'étape.
#'
#' @returns Le nombre d'adresses de chaque partie, invisible.
#'
#' @seealso [collect_contents_ci()], [backup_contents_ci()],
#'   [collect_report_ci()].
#'
#' @examples
#' \dontrun{
#' # Dans le workflow de collecte de contentdb
#' ofceweb::sitemap_contents_ci("publish/contents.json", "sitemaps.yml")
#' }
#' @export
sitemap_contents_ci <- function(path = "publish/contents.json",
                                sites = "sitemaps.yml",
                                contents_url = Sys.getenv("CONTENTS_URL"),
                                user = Sys.getenv("SSH_USER"),
                                key = Sys.getenv("SSH_KEY"),
                                report = "sitemap-report.json") {
  failed <- list()
  excluded <- list()
  write_report <- function(error = NULL) {
    if (!nzchar(report %||% "")) return(invisible(NULL))
    collect_report_write(list(error = error, failed = failed, excluded = excluded), report)
  }
  fail <- function(step, cause) {
    cli::cli_alert_danger(paste(
      "Sitemap non mis à jour ({step} : {cause}). La base en ligne n'est pas en cause : elle est publiée ;",
      "le sitemap en ligne reste celui du passage précédent."
    ))
    try(write_report(paste0(step, " : ", cause)), silent = TRUE)
    collect_ci_exit(1L)
  }
  empty <- hosting_missing_setting(contents_url = contents_url, user = user, key = key)
  if (!is.null(empty)) return(fail("réglages", paste(empty, "est vide")))
  records <- tryCatch(jsonlite::read_json(path, simplifyVector = FALSE), error = function(e) e)
  if (inherits(records, "error")) return(fail("base du passage", conditionMessage(records)))
  site_list <- tryCatch(sitemap_sites_read(sites), error = function(e) e)
  if (inherits(site_list, "error")) return(fail("liste des sites", conditionMessage(site_list)))

  data_url <- sub("[^/]*$", "", contents_url)
  run_id <- Sys.getenv("GITHUB_RUN_ID")
  run <- hosting_runner(user, key, fail)
  # Adresses du sitemap à `url` ; NULL si l'adresse répond 404.
  read_url <- function(url) {
    dest <- tempfile(fileext = ".xml")
    on.exit(unlink(dest), add = TRUE)
    got <- hosting_fetch(url, dest)
    if (isTRUE(got$absent)) return(NULL)
    if (!is.null(got$error)) stop(got$error, call. = FALSE)
    sitemap_parse(dest)
  }
  # Réécrit, normalise et écarte ce qui sort du dossier `scope` ; avec
  # `pages`, ne garde que ces adresses (les autres ne sont pas « écartées »).
  clean <- function(name, entries, scope, pages = NULL) {
    entries$loc <- sitemap_normalize(sitemap_rewrite(entries$loc))
    keep <- sitemap_in_scope(entries$loc, scope)
    if (any(!keep)) excluded[[name]] <<- sum(!keep)
    if (!is.null(pages)) keep <- keep & entries$loc %in% pages
    entries[keep, , drop = FALSE]
  }

  # 1. Partie de la base, puis une partie par site.
  parts <- list(base = clean("base", sitemap_base_entries(records), "https://ife.eco/"))
  for (i in seq_len(nrow(site_list))) {
    name <- site_list$name[i]
    url <- site_list$url[i]
    entries <- tryCatch(read_url(url) %||% stop("HTTP 404 Not Found", call. = FALSE), error = function(e) e)
    if (inherits(entries, "error")) {
      cause <- conditionMessage(entries)
      failed[[length(failed) + 1L]] <- list(name = name, url = url, cause = cause)
      # Seul un 404 veut dire « pas de copie précédente » : une autre erreur
      # arrête l'étape avant tout envoi, pour ne pas supprimer cette copie.
      entries <- tryCatch(
        read_url(paste0(data_url, sitemap_dir, "/", name, ".xml?run=", run_id)),
        error = function(e) e
      )
      if (inherits(entries, "error")) {
        return(fail(
          paste("copie précédente de", name),
          paste0(conditionMessage(entries), " (sitemap du site en échec : ", cause, ")")
        ))
      }
      if (is.null(entries)) {
        entries <- sitemap_entries(character(), character())
        cli::cli_alert_warning("Sitemap de {name} ({url}) en échec : {cause}. Pas de copie précédente : aucune adresse gardée.")
      } else {
        cli::cli_alert_warning("Sitemap de {name} ({url}) en échec : {cause}. Ses adresses du passage précédent sont gardées.")
      }
    }
    parts[[name]] <- clean(name, entries, url, site_list$pages[[i]])
  }
  parts <- sitemap_merge(parts)
  # Le protocole n'admet pas un sitemap sans adresse : une partie vide n'est
  # ni publiée ni listée dans l'index, et son fichier précédent est supprimé.
  published <- names(parts)[vapply(parts, nrow, 1L) > 0L]
  if (!length(published)) return(fail("calcul du sitemap", "aucune adresse à publier"))

  # 2. Fichiers, dans les limites du protocole (50 000 adresses, 50 Mo).
  files <- lapply(published, function(name) {
    text <- sitemap_xml_urlset(parts[[name]])
    if (nrow(parts[[name]]) > 50000L || nchar(text, type = "bytes") > 50 * 1024^2) {
      fail("limites du protocole", paste("la partie", name, "dépasse 50 000 adresses ou 50 Mo"))
    }
    sitemap_write_file(text)
  })
  names(files) <- published
  index <- sitemap_write_file(sitemap_xml_index(published, data_url, collect_now()))
  on.exit(unlink(c(unlist(files), index)), add = TRUE)

  # 3. Envoi : les parties, puis l'index.
  for (name in names(files)) {
    hosting_put(run, paste("envoi de", name), sitemap_dir, paste0(name, ".xml"), files[[name]])
  }
  hosting_put(run, "envoi de l'index", "", "sitemap.xml", index)

  # 4. Relecture de l'index à son adresse publique, sans cache.
  cause <- hosting_verify(
    paste0(data_url, "sitemap.xml?run=", run_id), index,
    paste0(data_url, "sitemap.xml ne sert pas l'index envoyé")
  )
  if (!is.null(cause)) return(fail("relecture de l'index", cause))

  # 5. Suppression des parties d'un site retiré de la liste, ou vides.
  hosting_prune(
    run, sitemap_dir,
    function(online) setdiff(online[grepl("^[a-z0-9-]+\\.xml$", online)], paste0(published, ".xml")),
    c("liste des parties", "suppression des anciennes parties")
  )

  write_report()
  counts <- vapply(parts, nrow, 1L)
  for (name in names(counts)) {
    n_out <- excluded[[name]] %||% 0L
    cli::cli_alert_info("{name} : {counts[[name]]} adresse{?s}, {n_out} écartée{?s} (hors ife.eco ou hors du dossier du sitemap).")
  }
  cli::cli_alert_success(
    "Sitemap publié : {sum(counts)} adresse{?s} en {length(counts)} partie{?s} ; {length(failed)} site{?s} en échec."
  )
  invisible(counts)
}

# Dossier des parties, dans le dossier du compte SSH de la base.
sitemap_dir <- "sitemaps"

sitemap_name_pattern <- "^[a-z0-9-]+$"

# Tableau d'adresses `loc` et de dates `lastmod` (NA : pas de date).
sitemap_entries <- function(loc, lastmod) {
  data.frame(loc = as.character(loc), lastmod = as.character(lastmod))
}

# Liste des sites hors base : data.frame name, url, pages (liste : NULL, ou
# les seules adresses à garder du sitemap du site). Erreur si elle est absente
# ou invalide.
sitemap_sites_read <- function(path) {
  if (!file.exists(path)) stop(path, " n'existe pas.", call. = FALSE)
  x <- yaml::read_yaml(path)
  if (!is.list(x) || !is.null(names(x))) stop("le fichier doit être une liste de sites (name, url).", call. = FALSE)
  field <- function(s, f) {
    v <- s[[f]]
    if (!is.character(v) || length(v) != 1L || !nzchar(v)) stop("un site n'a pas de champ ", f, ".", call. = FALSE)
    v
  }
  name <- vapply(x, field, "", "name")
  url <- vapply(x, field, "", "url")
  bad <- name[!grepl(sitemap_name_pattern, name) | name == "base"]
  if (length(bad)) stop("nom invalide : ", bad[1], " (minuscules, chiffres et tirets ; pas « base »).", call. = FALSE)
  if (anyDuplicated(name)) stop("nom en double : ", name[anyDuplicated(name)], ".", call. = FALSE)
  bad <- url[!startsWith(url, "https://ife.eco/") | !grepl("\\.xml$", url)]
  if (length(bad)) stop("adresse invalide : ", bad[1], " (sitemap .xml sous https://ife.eco/).", call. = FALSE)
  pages <- lapply(x, function(s) {
    p <- s$pages
    if (is.null(p)) return(NULL)
    if (!is.character(p) || !length(p)) stop("pages de ", s$name, " : une liste d'adresses.", call. = FALSE)
    bad <- p[!startsWith(p, "https://ife.eco/")]
    if (length(bad)) stop("page invalide : ", bad[1], " (adresse sous https://ife.eco/).", call. = FALSE)
    p
  })
  sites <- data.frame(name = name, url = url)
  sites$pages <- pages
  sites
}

# Adresses des contenus publiés de la base : `url` (la page, ou le PDF d'une
# publication en PDF seul), datée de `date_modified`, sinon `date_published`.
sitemap_base_entries <- function(records) {
  one <- function(x) if (is.character(x) && length(x) == 1L && nzchar(x)) x else NA_character_
  pub <- Filter(function(r) identical(r$status, "published") && !is.na(one(r$url)), records)
  sitemap_entries(
    vapply(pub, function(r) r$url, ""),
    vapply(pub, function(r) {
      modified <- one(r$date_modified)
      if (is.na(modified)) one(r$date_published) else modified
    }, "")
  )
}

# Règle de la bascule de ofce.fr sous ife.eco/ofce : les quatre
# domaines de l'OFCE, en HTTP ou HTTPS, passent sous https://ife.eco/ofce/ ;
# www.ife.eco et http://ife.eco passent sous https://ife.eco/.
# collect_contents() l'applique aussi aux adresses de la base.
sitemap_rewrite <- function(loc) {
  loc <- sub(
    "^https?://(www\\.)?(ofce\\.fr|ofce\\.sciences-po\\.fr)(/|$)", "https://ife.eco/ofce/", loc,
    ignore.case = TRUE, perl = TRUE
  )
  sub("^https?://(www\\.)?ife\\.eco(/|$)", "https://ife.eco/", loc, ignore.case = TRUE, perl = TRUE)
}

# Une page écrite …/index.html est la même que …/, la forme de la base.
sitemap_normalize <- function(loc) sub("/index\\.html$", "/", loc)

# Une adresse est gardée si elle est sous https://ife.eco/ et sous le dossier
# de son sitemap (protocole sitemaps.org).
sitemap_in_scope <- function(loc, sitemap_url) {
  startsWith(loc, "https://ife.eco/") & startsWith(loc, sub("[^/]*$", "", sitemap_url))
}

# Retire les doublons : une adresse reste dans la première partie qui la
# donne. Adresses triées dans chaque partie.
sitemap_merge <- function(parts) {
  seen <- character()
  for (name in names(parts)) {
    p <- parts[[name]]
    p <- p[!duplicated(p$loc) & !(p$loc %in% seen), , drop = FALSE]
    p <- p[order(p$loc, method = "radix"), , drop = FALSE]
    rownames(p) <- NULL
    seen <- c(seen, p$loc)
    parts[[name]] <- p
  }
  parts
}

# Adresses et dates d'un sitemap (`urlset`). Erreur si le fichier n'est pas
# un sitemap.
sitemap_parse <- function(file) {
  doc <- xml2::read_xml(file)
  if (!identical(xml2::xml_name(doc), "urlset")) {
    stop("le fichier n'est pas un sitemap (racine ", xml2::xml_name(doc), " au lieu de urlset).", call. = FALSE)
  }
  xml2::xml_ns_strip(doc)
  urls <- xml2::xml_find_all(doc, "/urlset/url")
  loc <- trimws(xml2::xml_text(xml2::xml_find_first(urls, "loc")))
  lastmod <- trimws(xml2::xml_text(xml2::xml_find_first(urls, "lastmod")))
  keep <- !is.na(loc) & nzchar(loc)
  sitemap_entries(loc[keep], lastmod[keep])
}

sitemap_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub("'", "&apos;", x, fixed = TRUE)
  gsub('"', "&quot;", x, fixed = TRUE)
}

# Date au format W3C du protocole ; une autre forme est retirée.
sitemap_date_pattern <- "^\\d{4}-\\d{2}-\\d{2}(T\\d{2}:\\d{2}(:\\d{2}(\\.\\d+)?)?(Z|[+-]\\d{2}:\\d{2}))?$"

sitemap_xml_urlset <- function(entries) {
  ok <- !is.na(entries$lastmod) & grepl(sitemap_date_pattern, entries$lastmod, perl = TRUE)
  urls <- paste0(
    "  <url>\n    <loc>", sitemap_escape(entries$loc), "</loc>\n",
    ifelse(ok, paste0("    <lastmod>", entries$lastmod, "</lastmod>\n"), ""),
    "  </url>\n"
  )
  paste0(
    '<?xml version="1.0" encoding="UTF-8"?>\n',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n',
    paste(urls[seq_len(nrow(entries))], collapse = ""),
    "</urlset>\n"
  )
}

sitemap_xml_index <- function(names, data_url, lastmod) {
  maps <- paste0(
    "  <sitemap>\n    <loc>", sitemap_escape(paste0(data_url, sitemap_dir, "/", names, ".xml")), "</loc>\n",
    "    <lastmod>", lastmod, "</lastmod>\n  </sitemap>\n"
  )
  paste0(
    '<?xml version="1.0" encoding="UTF-8"?>\n',
    '<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n',
    paste(maps, collapse = ""),
    "</sitemapindex>\n"
  )
}

# Écrit `text` en UTF-8, fins de ligne LF, dans un fichier temporaire.
sitemap_write_file <- function(text) {
  path <- tempfile(fileext = ".xml")
  writeBin(charToRaw(enc2utf8(text)), path)
  path
}

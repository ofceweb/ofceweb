#' Initialise un dépôt de policy brief (PB) OFCE
#'
#' Équivalent PB de [setup_wp()]. Copie les gabarits embarqués dans le package
#' (`inst/setup_pb/`) à la racine du dépôt, initialise la branche `gh-pages`
#' pour la pré-publication, et adapte le `_quarto.yml` avec les métadonnées du
#' PB (titre, numéro, année, langue, URLs).
#'
#' Précondition bloquante : `path` doit déjà être un dépôt git (`git init`,
#' ou un clone d'un dépôt GitHub existant) — sinon la fonction s'arrête
#' immédiatement avec [cli::cli_abort()]. `_quarto.yml`, lui, n'a pas besoin
#' d'exister au préalable : `setup_pb()` le crée depuis le gabarit du package
#' si absent.
#'
#' La fonction est **non-destructive** pour les fichiers utilisateur : sur un
#' dépôt existant, les fichiers gabarits `.qmd` et scripts (dont `_quarto.yml`)
#' ne sont pas écrasés, et les champs YAML ne sont mis à jour que si l'argument
#' correspondant a été fourni explicitement. `repo-url`, `favicon` et
#' `ofce_pb: true` sont toujours positionnés. `website.site-url`/`site-path`
#' sont toujours (re)calculés dès que `pb` est non nul.
#'
#' La zone du PB se saisit dans la clé `zone` de `_quarto.yml` : Quarto passe
#' `region` à Typst, qui l'utilise comme réglage régional. Sur un
#' `_quarto.yml` créé avec ofceweb 1.2.0, une clé `region:` vide et son
#' commentaire sont remplacés par `zone:` et le commentaire à jour ; une clé
#' `region` remplie est laissée en place, avec un message si `zone` est vide.
#'
#' En revanche, les **workflows GitHub Actions** (`.github/workflows/`) sont
#' **toujours mis à jour** depuis la version de référence du package.
#'
#' `pb` n'est **pas** un argument : il est soit lu depuis un `_quarto.yml`
#' déjà existant, soit écrasé par une entrée confirmée du registre central
#' (`ofce/wp-registry`, sous-dossier `pb/`), jamais choisi librement par
#' l'appelant. Un dépôt sans `_quarto.yml` et sans entrée de registre reste un
#' brouillon (`pb` absent) ; pour obtenir un numéro, utiliser
#' [pb_registry_request()] puis relancer `setup_pb()` une fois la PR
#' fusionnée. Le champ `annee` n'est pas utilisé pour les PB : chaque série
#' (clé `pb_series` de `_quarto.yml`, `"ofce"` si absente) est numérotée à
#' partir de 1, indépendamment de l'année de publication. Les paramètres de
#' la série (préfixe d'URL, préfixes des PDF, `container-title`) sont lus
#' dans `pb/index.json` du registre central ; si l'index est inaccessible,
#' les champs qui en dépendent ne sont pas recalculés.
#'
#' **Versions** : seul un brouillon est versionné (clé `version`, URL de
#' staging `staging.ofce.fr/{repo}/{version}/`). À la publication (`pb`
#' attribué), la clé `version` est supprimée de `_quarto.yml` et le PB est
#' déployé sans segment de version à `www.ofce.fr/pb/{path-prefix}{pb}/` ;
#' une correction ultérieure se fait en redéployant à la même adresse.
#' `nb` (numéro lu par l'extension `pb` pour distinguer brouillon et
#' publié) est écrit à la publication et retiré pour un brouillon.
#'
#' `institut` (logo du PB) vaut `"ife"` par défaut : il est ajouté à
#' `_quarto.yml` s'il n'est déclaré ni là ni dans `index.qmd`. Il ne dépend
#' pas de `pb_series`, et une valeur existante n'est jamais modifiée.
#'
#' `institution` (propriétaire du contenu, préfixe de l'`id` du manifeste)
#' vaut toujours la série (`pb_series`) : l'`id` d'un PB ne porte pas la
#' série, et la numérotation repart de 1 dans chaque série. Elle est écrite
#' dans `_quarto.yml` si elle est absente, et corrigée, avec un
#' avertissement, si elle diffère.
#'
#' `author` est destiné à ne vivre que dans `_quarto.yml` : si `index.qmd`
#' en porte une (héritage d'un ancien gabarit, ou ajout manuel), elle est
#' déplacée vers `_quarto.yml` -- remplaçant la valeur qui y était déjà,
#' généralement le placeholder du gabarit -- puis commentée dans
#' `index.qmd`, avec un avertissement décrivant le déplacement. Un
#' `index.qmd` sans clé `author` ne déclenche aucune modification.
#'
#' Les extensions Quarto OFCE (`_extensions/`) sont installées/mises à jour via
#' [ofce::setup_quarto()], qui les récupère depuis le dépôt GitHub
#' `OFCE/ofce-quarto-extensions` — la fonction nécessite donc un accès réseau.
#' Juste avant cet appel, `setup_pb()` vérifie aussi (via `check_ofce_version()`)
#' que le package **ofce** installé est en version `>= 1.3.39` — sinon la
#' fonction s'arrête immédiatement avec [cli::cli_abort()].
#'
#' L'extension `quarto-ife` (`_extensions/ofceweb/`) est installée par
#' [update_quarto_ife()] à sa dernière version publiée si elle est absente.
#' Présente, elle n'est pas mise à jour : un document garde la version
#' installée à sa création, et un appel à [update_quarto_ife()] le fait passer
#' à la dernière version.
#'
#' Côté PDF, `pb-pdf` (LaTeX) et `pb-typst` (Typst) sont les deux moteurs
#' légitimes. Le nom du PDF de brouillon (`pb` non attribué) est
#' `{draft-prefix}-{repo}-{version}.pdf` (ex. `ife-draft-pb-csskvv-chn-v1.pdf`),
#' identique quel que soit le moteur actif — sans segment de version si
#' `version` n'est pas encore renseignée — recalculé à chaque appel. Une
#' fois publié (`pb` connu), les deux moteurs produisent
#' `{pdf-prefix}{pb}.pdf` (ex. `IFEPB12.pdf`).
#'
#' @param path Chemin vers la racine du dépôt. Défaut `"."`.
#' @param lang Chaîne. Langue principale : `"fr"` (défaut) ou `"en"`.
#' @param hypothesis Logique. Active les commentaires Hypothesis. Défaut `FALSE`.
#' @param versionning Obsolète et ignoré (avertissement s'il est fourni) : un
#'   brouillon est toujours versionné, un PB publié ne l'est plus.
#' @param stage_target Chaîne. Destination de pré-publication (brouillon,
#'   `pb` non encore attribué) : `"auto"` (défaut), `"ftp"` (staging OFCE),
#'   `"gh-pages"`. Cf. [setup_wp()] pour la sémantique détaillée.
#'
#' @returns Invisible `NULL`. Appelée pour ses effets de bord.
#' @seealso [render_pb()], [deploy_pb()], [pb_version_up()], [update_navbar()]
#' @importFrom fs path_expand path_abs path_norm path_file path file_exists dir_exists file_copy dir_copy dir_create dir_ls path_ext path_ext_remove
#' @importFrom cli cli_h1 cli_h2 cli_li cli_abort cli_alert_success cli_alert_warning cli_alert_info
#' @importFrom yaml read_yaml
#' @importFrom gert git_remote_list
#' @export
setup_pb <- function(
    path = ".",
    lang = "fr",
    hypothesis = NULL,
    versionning = NULL,
    stage_target = NULL) {

  root <- path |>
    fs::path_expand() |>
    fs::path_abs() |>
    fs::path_norm()

  if (!fs::dir_exists(root))
    cli::cli_abort("Le dossier {.path {root}} n'existe pas.")

  if (is.na(git_repo_root(root)))
    cli::cli_abort(c(
      "Le dossier {.path {root}} n'est pas un d\u00e9p\u00f4t git.",
      "i" = "Lancer {.code git init} (ou cloner le d\u00e9p\u00f4t GitHub existant) avant {.fn setup_pb}."
    ))

  cli::cli_h1("setup_pb dans {.path {fs::path_file(root)}}")

  check_quarto_version()

  # ---- 0. connexion GitHub / DEPLOY_PAT / identite git ---------------------
  # bump_cache = FALSE: runs unconditionally on every setup_pb() call -- see
  # check_gh_setup()'s `bump_cache` parameter doc.
  check_gh_setup(root, bump_cache = FALSE)

  # Détecter les arguments fournis explicitement (avant toute modification)
  lang_provided       <- !missing(lang)
  hypothesis_provided <- !missing(hypothesis)
  version_provided      <- !missing(versionning)
  stage_target_provided <- !missing(stage_target)

  # Vérifier si les arguments ne sont pas dans un yml
  dest_yaml <- fs::path(root, "_quarto.yml")
  dest_index <- fs::path(root, "index.qmd")
  yml <- if (fs::file_exists(dest_yaml))
    tryCatch(yaml::read_yaml(dest_yaml), error = function(e) list())
  else list()

  # Garde-fous de type : un dépôt PB ne doit pas être un WP ni une prévision.
  if (isTRUE(yml[["ofce_prev"]])) {
    cli::cli_abort(c(
      "Ce dépôt est une {.strong prévision} ({.field ofce_prev: true} dans {.file _quarto.yml}).",
      "i" = "Utilisez {.fn setup_prev} pour initialiser un dépôt de prévision.",
      "x" = "{.fn setup_pb} ne peut pas être appliqué à un dépôt de prévision."
    ))
  }
  if (isTRUE(yml[["ofce_wp"]])) {
    cli::cli_abort(c(
      "Ce dépôt est un {.strong document de travail} ({.field ofce_wp: true} dans {.file _quarto.yml}).",
      "i" = "Utilisez {.fn setup_wp} pour initialiser un dépôt de document de travail.",
      "x" = "{.fn setup_pb} ne peut pas être appliqué à un dépôt WP."
    ))
  }

  if(file.exists(dest_index))
    index_yml <- get_yaml(dest_index) else
      index_yml <- list()

  # pb : plus un argument — toujours lu depuis _quarto.yml, sauf écrasement
  # par une entrée confirmée du registre central (section 10d). `annee`
  # n'est pas utilisé pour les PB (numérotation séquentielle indépendante de
  # l'année).
  pb          <- yml[["pb"]]
  pb_provided <- !is.null(pb)

  if(!is.null(yml[["lang"]])&&!lang_provided) {
    lang <- yml[["lang"]]
    lang_provided <- TRUE
  }
  if(is.null(yml[["lang"]])&&!lang_provided) {
    lang <- "fr"
    lang_provided <- TRUE
  }
  # website_title : toujours déduit d'un website.title résiduel ou du titre de
  # index.qmd.
  website_title <- NULL
  if (!is.null(yml[["website"]][["title"]])) {
    website_title <- yml[["website"]][["title"]]
  } else if (!is.null(index_yml[["title"]])) {
    website_title <- index_yml[["title"]]
  }
  if(!is.null(yml[["comment"]][["hypothesis"]])&&!hypothesis_provided) {
    hypothesis_provided <- TRUE
    hypothesis <- yml[["comment"]][["hypothesis"]]
  }
  if(is.null(yml[["comment"]][["hypothesis"]])&&!hypothesis_provided) {
    hypothesis_provided <- TRUE
    hypothesis <- is.null(pb)
  }
  if(hypothesis_provided){
      hypothesis <- isTRUE(hypothesis)
    }
  # ---- infos dépôt git (calculé tôt : nécessaire pour résoudre
  # stage-target = "auto" ci-dessous selon l'organisation GitHub) -----------
  gh        <- detect_gh_owner(root)
  repo_name <- if (is.na(gh$repo)) fs::path_file(root) else gh$repo
  gh_org    <- gh$org

  # Avertissement si le dépôt n'est pas dans l'organisation ofce.
  if (!is.na(gh$owner) && !identical(tolower(gh_org), "ofce")) {
    cli::cli_alert_info(
      "Ce dépôt est sous {.strong {gh_org}}, pas sous {.strong ofce}.
      Le rendu fonctionne, mais la publication FTP ne sera pas possible
      avant un transfert de propriété vers l'organisation {.strong ofce}
      GitHub → Settings → Danger Zone → Transfer repository).")
  }

  # ---- stage-target : gh-pages, ftp, ofce (alias hérité de ftp) ou auto ---
  if (!is.null(yml[["stage-target"]]) && !stage_target_provided) {
    stage_target_provided <- TRUE
    stage_target <- yml[["stage-target"]]
  }
  if (is.null(yml[["stage-target"]]) && !stage_target_provided) {
    stage_target_provided <- TRUE
    stage_target <- "auto"
  }
  if (stage_target_provided) {
    stage_target <- match.arg(stage_target, c("auto", "gh-pages", "ofce", "ftp"))
    if (identical(stage_target, "ofce")) stage_target <- "ftp"
  }
  stage_target_resolved <- resolve_stage_target(stage_target, org = gh_org)

  # version : uniquement pour un brouillon (supprimée à la publication,
  # section 11). `versionning` n'a plus d'effet.
  version <- yml[["version"]]
  if (version_provided)
    cli::cli_alert_warning(
      "{.arg versionning} est obsolète et ignoré : un PB brouillon est \\
       toujours versionné, un PB publié ne l'est plus.")

  # ---- 0. validation des arguments -----------------------------------------
  if (!is.null(pb)) {
    pb <- suppressWarnings(as.integer(pb))
    if (is.na(pb))
      cli::cli_abort("{.arg pb} doit être un entier ou NULL.")
  }

  if (!lang %in% c("fr", "en")) {
    cli::cli_alert_warning("{.arg lang} doit être {.val fr} ou {.val en}. Utilisation de {.val fr}.")
    lang <- "fr"
  }

  # ---- 1. branche gh-pages (toujours pour les PBs) -------------------------
  init_gh_pages_branch(root)

  # ---- 3. titre du PB -------------------------------------------------------
  final_title <- if (!is.null(website_title) && nzchar(website_title)) {
    website_title
  } else {
    repo_name
  }

  # ---- 4. localisation des gabarits -----------------------------------------
  pkg_setup_pb   <- system.file("setup_pb",   package = "ofceweb")
  pkg_share <- system.file("share", package = "ofceweb")
  if (!nzchar(pkg_setup_pb))
    pkg_setup_pb <- fs::path(find.package("ofceweb"), "inst", "setup_pb")
  if (!nzchar(pkg_setup_pb))
    pkg_setup_pb <- fs::path(root, "inst", "setup_pb")   # dev fallback
  if (!nzchar(pkg_share))
    pkg_share <- fs::path(root, "inst", "share")

  # Récapitulatif condensé de l'installation des gabarits (sections 5-8) --
  # une seule ligne en fin de section 8, plutôt qu'un succès/info par fichier.
  tmpl_status <- character()

  # ---- 5. copie _quarto.yml (seulement si absent) ---------------------------
  src_yaml  <- fs::path(pkg_setup_pb, "_quarto.yml")
  if (!fs::file_exists(dest_yaml)) {
    fs::file_copy(src_yaml, dest_yaml, overwrite = FALSE)
    tmpl_status["_quarto.yml"] <- "copié"
    # Dépôt neuf : `yml` a été lu avant cette copie (liste vide). On relit le
    # gabarit pour que ses valeurs (version: v0, pb_series, institut) soient
    # prises en compte dès ce premier appel -- sinon pb_series retomberait
    # sur "ofce" et la version serait absente de l'URL de staging et du nom
    # du PDF brouillon jusqu'au deuxième appel.
    yml     <- tryCatch(yaml::read_yaml(dest_yaml), error = function(e) list())
    version <- yml[["version"]]
  } else {
    tmpl_status["_quarto.yml"] <- "existant"
    # Gabarit 1.2.0 : la zone passe de `region`, lue par Typst, à `zone`.
    yaml_migrate_zone(dest_yaml)
  }

  # ---- 6. copie index.qmd (si absent) ---------------------------------------
  src_index    <- fs::path(pkg_setup_pb, "index.qmd")
  dest_index   <- fs::path(root, "index.qmd")
  created_index <- !fs::file_exists(dest_index)
  if (created_index) {
    fs::file_copy(src_index, dest_index, overwrite = FALSE)
    index_yml <- get_yaml(dest_index)
    tmpl_status["index.qmd"] <- "copié"
  } else {
    tmpl_status["index.qmd"] <- "existant"
  }

  # ---- 6b. format PDF : pb-pdf et pb-typst sont mutuellement exclusifs -----
  project_format_names <- names(
    tryCatch(yaml::read_yaml(dest_yaml), error = function(e) list())[["format"]]
  )
  pdf_formats_declared <- intersect(
    c("pb-pdf", "pb-typst"),
    union(project_format_names, names(index_yml[["format"]]))
  )

  if (length(pdf_formats_declared) > 1L) {
    commented_project <- tryCatch(
      yaml_comment_out_file(dest_yaml, "format.pb-pdf"),
      error = function(e) FALSE
    )
    commented_index <- tryCatch(
      yaml_comment_out_frontmatter(dest_index, "format.pb-pdf"),
      error = function(e) FALSE
    )
    if (isTRUE(commented_project) || isTRUE(commented_index)) {
      yml$format$`pb-pdf` <- NULL
      index_yml$format$`pb-pdf` <- NULL
      cli::cli_alert_warning(c(
        "Deux formats PDF étaient déclarés simultanément ({.field pb-pdf} ET {.field pb-typst}).",
        "i" = "{.field pb-pdf} a été commenté automatiquement -- {.field pb-typst} reste actif.",
        "x" = "Décommenter {.field pb-pdf} à la main (et recommenter {.field pb-typst}) pour revenir au moteur LaTeX ; les deux ne peuvent pas coexister."
      ))
      pdf_formats_declared <- "pb-typst"
    }
  } else if (identical(pdf_formats_declared, "pb-pdf") && !isTRUE(check_rsvg_convert(verbose = FALSE))) {
    tryCatch({
      yaml_patch_frontmatter_scalar(dest_index, "format.pb-pdf.fig-format", "png")
      index_yml$format$`pb-pdf`$`fig-format` <- "png"
    }, error = function(e) NULL)
    cli::cli_alert_warning(c(
      "{.code rsvg-convert} introuvable : Quarto ne peut pas rastériser nativement les figures SVG pour LaTeX ({.field pb-pdf}).",
      "i" = "{.field format.pb-pdf.fig-format: png} a été ajouté dans {.file index.qmd} pour contourner le problème.",
      "x" = "Les fichiers PDF produits seront probablement {.strong plus volumineux} (figures rasterisées en PNG plutôt que vectorielles)."
    ))
  }

  # ---- 7. copie annexes.qmd et news.qmd (si absents) -----------------------
  for (qmd in c("annexes.qmd", "news.qmd")) {
    dest_qmd <- fs::path(root, qmd)
    if (!fs::file_exists(dest_qmd)) {
      fs::file_copy(fs::path(pkg_setup_pb, qmd), dest_qmd, overwrite = FALSE)
      tmpl_status[qmd] <- "copié"
    } else {
      tmpl_status[qmd] <- "existant"
    }
  }

  # ---- 8. copie www/ depuis share/ ------------------------------------
  src_www <- fs::path(pkg_share, "www")
  if (fs::dir_exists(src_www)) {
    dest_www <- fs::path(root, "www")
    fs::dir_create(dest_www)
    for (f in fs::dir_ls(src_www, recurse = FALSE)) {
      if (fs::dir_exists(f))
        fs::dir_copy(f, fs::path(dest_www, fs::path_file(f)), overwrite = TRUE)
      else
        fs::file_copy(f, fs::path(dest_www, fs::path_file(f)), overwrite = TRUE)
    }
    tmpl_status["www/"] <- "synchronisé"
  }

  cli::cli_alert_info(
    "Gabarits : {paste(names(tmpl_status), paste0('(', tmpl_status, ')'), collapse = ', ')}"
  )

  # ---- 8b. polices Google (thèmes OFCE) -------------------------------------
  tryCatch(
    check_fonts(quiet = FALSE),
    error = function(e)
      cli::cli_alert_warning("{.fn check_fonts} a échoué : {conditionMessage(e)}")
  )

  # ---- 9. extensions Quarto OFCE (source de vérité : ofce::setup_quarto()) --
  check_ofce_version()
  tryCatch({
    ofce::setup_quarto(root, quiet = TRUE)
    if (fs::dir_exists(fs::path(root, "_extensions", "ofce", "pb"))) {
      cli::cli_alert_success(
        "Extensions Quarto OFCE installées/mises à jour ({.fn ofce::setup_quarto})."
      )
    } else {
      cli::cli_alert_warning(
        "{.fn ofce::setup_quarto} n'a signalé aucune erreur mais \
         {.path _extensions/ofce/pb} est absent — vérifier la connexion \
         réseau et l'installation de Quarto ({.code quarto check})."
      )
    }
  }, error = function(e) {
    cli::cli_alert_warning("{.fn ofce::setup_quarto} a échoué : {conditionMessage(e)}")
  })
  check_stray_ofce_extensions(root)

  # ---- 9b. extension Quarto IFE (ofceweb/quarto-ife) ------------------------
  # Installée si absente ; un document garde ensuite sa version.
  update_quarto_ife(root, only_if_absent = TRUE)

  # ---- 10. copie des workflows (toujours mis à jour depuis le package) ------
  src_wf  <- fs::path(pkg_setup_pb, "workflows")
  dest_wf <- fs::path(root, ".github", "workflows")
  if (fs::dir_exists(src_wf)) {
    fs::dir_create(dest_wf, recurse = TRUE)
    n_updated <- 0L
    for (f in fs::dir_ls(src_wf, type = "file")) {
      fname <- fs::path_file(f)
      if (fs::path_ext(fname) == "html") fname <- fs::path_ext_remove(fname)
      dest_f <- fs::path(dest_wf, fname)
      fs::file_copy(f, dest_f, overwrite = TRUE)
      n_updated <- n_updated + 1L
    }
    if (n_updated > 0L)
      cli::cli_alert_success("Mise à jour de {n_updated} workflow{?s} vers {.path .github/workflows/}")
  }

  # ---- 10d. registre central (source de vérité pour pb/draft) --------------
  cli::cli_h2("Registre central")
  registry_state <- tryCatch(
    sync_pb_registry_state(root),
    error = function(e) {
      cli::cli_alert_warning("Synchronisation du registre ignorée : {conditionMessage(e)}")
      NULL
    }
  )
  if (!is.null(registry_state) && isTRUE(registry_state$network_error)) {
    if (!is.null(pb) || !is.null(yml[["pb"]]))
      cli::cli_alert_warning(
        "{.field pb} non revalidé par le registre — traité comme absent \\
         pour cet appel (site-path, citation.*, FTP_SERVER_DIR non \\
         recalculés sur l'ancien numéro)."
      )
    pb          <- NULL
    yml[["pb"]]      <- NULL
    pb_provided <- FALSE
  } else if (!is.null(registry_state) && !isTRUE(registry_state$network_error) &&
      !is.null(registry_state$registry_entry)) {
    pb          <- as.integer(registry_state$registry_entry$pb)
    pb_provided <- TRUE
    # Le registre fait foi aussi pour la serie (deja ecrite dans _quarto.yml
    # par sync_pb_registry_state()) : on aligne le yml en memoire.
    if (!is.null(registry_state$pb_series))
      yml$pb_series <- registry_state$pb_series
  }

  # ---- 10e. série PB et ses paramètres (pb/index.json) ---------------------
  # Les préfixes d'URL et de PDF et le container-title dépendent de la série ;
  # aucune série n'est codée en dur ici. Sans index (réseau) ou pour une série
  # inconnue, les champs qui en dépendent sont laissés tels quels.
  series        <- pb_series(yml)
  series_index  <- tryCatch(fetch_pb_series_index(), error = function(e) NULL)
  series_params <- pb_series_params(series, series_index)
  if (is.null(series_index)) {
    cli::cli_alert_warning(
      "Index des séries PB inaccessible ({.file pb/index.json}) — \\
       {.field site-path}, nom du PDF et {.field citation.container-title} \\
       non recalculés.")
  } else if (is.null(series_params)) {
    cli::cli_alert_warning(
      "Série PB {.val {series}} inconnue du registre (séries : \\
       {.val {names(series_index)}}) — corriger {.field pb_series} dans \\
       {.file _quarto.yml} ; {.field site-path}, nom du PDF et \\
       {.field citation.container-title} non recalculés.")
  }

  # ---- 11. édition du _quarto.yml ------------------------------------------
  lines_before <- readLines(dest_yaml, warn = FALSE)
  lines <- lines_before

  # pb_series : toujours explicite dans _quarto.yml (défaut "ofce" pour un
  # dépôt antérieur aux séries).
  yml$pb_series <- series
  lines <- yaml_patch_scalar(lines, "pb_series", series)

  # institut (logo du PB, lu par l'extension `pb`) : "ife" par défaut s'il
  # n'est déclaré ni dans _quarto.yml ni dans index.qmd. Indépendant de
  # pb_series ; une valeur existante (ex. co-marquage "ife-ofce") n'est
  # jamais modifiée.
  if (is.null(yml[["institut"]]) && is.null(index_yml[["institut"]])) {
    yml$institut <- "ife"
    lines <- yaml_patch_scalar(lines, "institut", "ife")
    cli::cli_alert_info(
      "{.field institut} absent — {.val ife} ajouté à {.file _quarto.yml} \\
       (logo du PB ; à modifier si besoin : ofce, ife-ofce, ife-cepii, …).")
  }

  # institution (propriétaire du contenu, champ `institution` et préfixe de
  # l'`id` du manifeste) : liée à pb_series, car l'id d'un PB ne porte pas la
  # série et la numérotation repart de 1 dans chaque série. Écrite quand elle
  # est absente, corrigée (avec un avertissement) quand elle diffère. Une
  # série qui n'est pas une valeur admise d'institution n'y touche pas.
  inst_target <- pb_institution_for_series(series)
  inst_local  <- manifest_chr1(yml[["institution"]])
  if (!is.null(inst_target) && !identical(tolower(inst_local %||% ""), inst_target)) {
    yml$institution <- inst_target
    lines <- yaml_patch_scalar(lines, "institution", inst_target)
    if (is.null(inst_local)) {
      cli::cli_alert_info(
        "{.field institution} absent — {.val {inst_target}} ajouté à \
         {.file _quarto.yml} (valeur de {.field pb_series}).")
    } else {
      cli::cli_alert_warning(
        "{.field institution} valait {.val {inst_local}} — remplacé par \
         {.val {inst_target}} dans {.file _quarto.yml} : l'institution d'un \
         PB est celle de sa série ({.field pb_series}).")
    }
  }

  if (pb_provided)    { yml[["pb"]]    <- pb;    lines <- yaml_patch_scalar_or_delete(lines, "pb", pb) }
  if (lang_provided)  { yml$lang  <- lang;  lines <- yaml_patch_scalar(lines, "lang", lang) }
  # On enlève pb/annee de l'index si jamais présents (annee n'est plus
  # utilisé pour les PB, mais on nettoie une valeur résiduelle éventuelle).
  if(!is.null(index_yml$pb))
    yaml_comment_out_frontmatter(dest_index, "pb")
  if(!is.null(index_yml$annee))
    yaml_comment_out_frontmatter(dest_index, "annee")

  # author : si index.qmd porte une clé author (héritage d'un ancien gabarit,
  # ou ajout manuel), on la fait remonter dans _quarto.yml — qui est la seule
  # source de vérité pour author désormais — en remplaçant ce qui y est déjà
  # (probablement le placeholder du gabarit). Si index.qmd n'a pas de clé
  # author, on ne touche à rien (le placeholder, ou une valeur déjà correcte
  # côté _quarto.yml, reste en l'état).
  # [["author"]] (exact access): `$` silently partial-matches, so an
  # `author-title` key in index.qmd's frontmatter would masquerade as
  # `author` and clobber _quarto.yml's author block.
  index_author <- index_yml[["author"]]
  if (!is.null(index_author)) {
    yml[["author"]] <- index_author
    lines <- yaml_patch_block(lines, "author", index_author)
    yaml_comment_out_frontmatter(dest_index, "author")
    cli::cli_alert_warning(c(
      "Clé {.field author} trouvée dans {.file index.qmd} — déplacée vers \
       {.file _quarto.yml} (remplace la valeur du gabarit).",
      "i" = "{.field author} est désormais renseigné exclusivement dans \
       {.file _quarto.yml} ; la clé a été commentée dans {.file index.qmd}."
    ))
  }

  # project.type : toujours forcé à "ofce-website" pour les PBs OFCE
  yml$project$type <- "ofce-website"
  lines <- yaml_patch_scalar(lines, "project.type", "ofce-website")

  # stage-target : source de vérité pour le routage du déploiement
  yml$`stage-target` <- stage_target
  lines <- yaml_patch_scalar(lines, "stage-target", stage_target)

  # ofce_pb : marqueur de dépôt PB OFCE — toujours positionné
  yml$ofce_pb <- TRUE
  lines <- yaml_patch_scalar(lines, "ofce_pb", TRUE)

  # favicon : asset géré par le package — toujours resynchronisé
  yml$website$favicon <- "www/fofce-wp.png"
  lines <- yaml_patch_scalar(lines, "website.favicon", "www/fofce-wp.png")

  # draft-mode : toujours resynchronisé
  yml$website$`draft-mode` <- "visible"
  lines <- yaml_patch_scalar(lines, "website.draft-mode", "visible")

  # repo-url : toujours calculé depuis le remote git — forcé à chaque appel
  repo_url <- sprintf("https://github.com/%s/%s/", gh_org, repo_name)
  yml$website$`repo-url` <- repo_url
  lines <- yaml_patch_scalar(lines, "website.repo-url", repo_url)

  # site-url / site-path : toujours recalculés
  #
  # Publié (pb non nul)  : site-url = www.ofce.fr,  site-path = {path-prefix}{pb}
  #                        (pas de version : un PB publié n'est plus versionné)
  # Brouillon gh-pages : site-url = {org}.github.io/{repo}/,       pas de site-path
  # Staging FTP        : site-url = staging.ofce.fr/{repo}/[{version}/], pas de site-path
  if (!is.null(pb)) {
    yml$website$`site-url`  <- "https://www.ofce.fr/"
    lines <- yaml_patch_scalar(lines, "website.site-url", "https://www.ofce.fr/")

    # Passage en publication : la version de revue n'a plus cours.
    if (!is.null(yml[["version"]])) {
      cli::cli_alert_info(
        "PB publié : {.field version} ({.val {yml[['version']]}}) supprimée de \\
         {.file _quarto.yml} — une correction se fait en redéployant à la \\
         même adresse.")
      yml$version <- NULL
      lines <- yaml_patch_delete(lines, "version")
    }
    version <- NULL

    if (!is.null(series_params)) {
      site_path <- pb_site_path(series_params, pb)
      old_site_path <- as.character(yml$website$`site-path` %||% "")
      if (nzchar(old_site_path) && !identical(old_site_path, site_path)) {
        cli::cli_alert_warning(
          "site-path modifié : {.val {old_site_path}} → {.val {site_path}} \r
           — le prochain déploiement ira sur une {.strong URL différente}."
        )
        cli::cli_alert_info(
          "L'ancien répertoire {.val {old_site_path}} reste en place sur le \r
           serveur : le supprimer ou y poser une redirection si nécessaire."
        )
      }

      yml$website$`site-path` <- site_path
      lines <- yaml_patch_scalar(lines, "website.site-path", site_path)
    }
  } else {
    yml$website$`site-path` <- NULL
    lines <- yaml_patch_delete(lines, "website.site-path")
    draft_site_url <- if (identical(stage_target_resolved, "ftp")) {
      ver_seg <- if (!is.null(version) && nzchar(as.character(version)))
        paste0(version, "/") else ""
      sprintf("https://staging.ofce.fr/%s/%s", repo_name, ver_seg)
    } else if (!is.na(gh_org)) {
      sprintf("https://%s.github.io/%s/", gh_org, repo_name)
    } else {
      cli::cli_alert_warning(
        "Impossible de déterminer l'URL GitHub Pages (pas de remote {.code origin}, \\
         pas de compte {.code gh} authentifié) — {.field website.site-url} laissé \\
         inchangé. Ajouter un remote {.code origin} (ou lancer {.code gh auth login}) \\
         puis relancer {.run setup_pb()}."
      )
      yml$website$`site-url`
    }
    yml$website$`site-url`  <- draft_site_url
    lines <- yaml_patch_scalar_or_delete(lines, "website.site-url", draft_site_url)
  }

  # citation.url / citation.issue / nb : valeurs dérivées, toujours mises à
  # jour pour les PBs publiés.
  # - citation.url  : https://www.ofce.fr/pb/{site-path}/ (URL du PB publié)
  # - citation.issue: "{pb}"
  # - nb            : {pb}, lu par l'extension `pb` (Typst et HTML) pour
  #                   afficher le numéro et distinguer brouillon/publié ;
  #                   retiré pour un brouillon.
  citation_pb <- suppressWarnings(as.integer(yml[["pb"]] %||% NA_integer_))
  if (!is.na(citation_pb)) {
    if (is.null(yml$citation)) yml$citation <- list()
    published_site_path <- yml$website$`site-path`
    if (!is.null(published_site_path) && nzchar(published_site_path)) {
      stable_url <- pb_public_url(published_site_path)
      yml$citation$url <- stable_url
      lines <- yaml_patch_scalar(lines, "citation.url", stable_url)

      # stable_url : même valeur, exposée aussi comme clé de premier niveau
      # (hors citation.*) pour les usages autres que la citation/PDF, ex.
      # bannière/meta sur la page rendue.
      yml$stable_url <- stable_url
      lines <- yaml_patch_scalar(lines, "stable_url", stable_url)
    }

    issue <- sprintf("%d", citation_pb)
    yml$citation$issue <- issue
    lines <- yaml_patch_scalar(lines, "citation.issue", issue)

    yml$nb <- citation_pb
    lines <- yaml_patch_scalar(lines, "nb", citation_pb)
  } else {
    yml$nb <- NULL
    lines <- yaml_patch_delete(lines, "nb")
  }

  # citation.container-title : dépend de la série (brouillon comme publié).
  if (!is.null(series_params) && !is.null(series_params$container_title)) {
    if (is.null(yml$citation)) yml$citation <- list()
    yml$citation$`container-title` <- series_params$container_title
    lines <- yaml_patch_scalar(lines, "citation.container-title",
                               series_params$container_title)
  }

  # hypothesis : uniquement si fourni explicitement
  if (hypothesis_provided) {
    yml$comments <- list(hypothesis = isTRUE(hypothesis))
    lines <- yaml_patch_scalar(lines, "comments.hypothesis", isTRUE(hypothesis))
  }

  # output-file PDF : toujours recalculé pour le format PDF effectivement
  # actif (pb-pdf OU pb-typst).
  active_pdf_format <- if (length(pdf_formats_declared) == 1L) pdf_formats_declared else NA_character_
  uses_pb_pdf <- !is.na(active_pdf_format)
  if (uses_pb_pdf && !is.null(series_params)) {
    # Publié : {pdf-prefix}{pb}.pdf. Brouillon : {draft-prefix}-{repo}-{version}.pdf
    # (ex. ife-draft-pb-csskvv-chn-v1.pdf), recalculé et repatché à chaque
    # appel. Même nom quel que soit le moteur PDF actif (pb-pdf ou pb-typst).
    pdf_output <- pb_pdf_name(series_params, pb = pb, repo = repo_name, version = version)
  } else {
    # Pas de moteur PDF unique, ou paramètres de série inconnus (index
    # inaccessible) : output-file laissé tel quel.
    pdf_output <- NA_character_
  }

  if (!identical(lines_before, lines)) {
    writeLines(lines, dest_yaml)
    cli::cli_alert_success("Mise à jour de {.file _quarto.yml}")
  } else {
    cli::cli_alert_info("{.file _quarto.yml} — aucun changement nécessaire.")
  }

  if (uses_pb_pdf && !is.na(pdf_output)) {
    tryCatch({
      yaml_patch_frontmatter_scalar(
        dest_index,
        sprintf("format.%s.output-file", active_pdf_format),
        pdf_output
      )
      cli::cli_alert_success("output-file mis à jour dans {.file index.qmd}")
    }, error = function(e) {
      cli::cli_alert_warning("Impossible de patcher index.qmd : {conditionMessage(e)}")
    })

    tryCatch({
      yaml_patch_frontmatter_block(
        dest_index,
        "format-links",
        list(
          sub("^pb-", "", active_pdf_format),
          list(format = active_pdf_format, text = pdf_output, icon = "file-pdf")
        )
      )
      cli::cli_alert_success("format-links mis à jour dans {.file index.qmd}")
    }, error = function(e) {
      cli::cli_alert_warning("Impossible de patcher format-links dans index.qmd : {conditionMessage(e)}")
    })
  }

  # ---- 11b. navbar (source centralisée du package) --------------------------
  tryCatch(
    update_navbar(root),
    error = function(e)
      cli::cli_alert_warning("update_navbar() a échoué : {conditionMessage(e)}")
  )

  # Variables GitHub Actions posées ci-dessous (sections 12/12b) -- un seul
  # récapitulatif ligne unique après FTP_STAGING_DIR, plutôt qu'un
  # succès/avertissement par variable (chaque set_gh_var() appelé en
  # verbose = FALSE).
  gh_var_status <- character()
  record_gh_var <- function(name, res) {
    gh_var_status[[name]] <<- if (isTRUE(res$ok)) "ok" else "échec"
  }

  # ---- 12. server-dir dans le workflow FTP ----------------------------------
  if (!is.null(yml[["pb"]])) {
    yml_after  <- tryCatch(yaml::read_yaml(dest_yaml), error = function(e) NULL)
    server_dir <- yml_after$website$`site-path`
    if (!is.null(server_dir) && nzchar(server_dir)) {
      if (!grepl("/$", server_dir)) server_dir <- paste0(server_dir, "/")
      record_gh_var("FTP_SERVER_DIR", set_gh_var(root, "FTP_SERVER_DIR", server_dir, verbose = FALSE))
      # Pas de FTP_REDIRECT_DIR : un PB publié n'a qu'une seule adresse (pas
      # de versions), donc pas de page de redirection vers la dernière.
    }
  }

  # ---- 12b. FTP_STAGING_DIR (brouillon uniquement : {repo}/{version}/) ------
  staging_slug <- if (!is.na(gh$repo)) gh$repo else fs::path_file(root)
  staging_dir  <- NULL
  if (is.null(yml[["pb"]])) {
    staging_version <- yml$version
    staging_ver_seg <- if (!is.null(staging_version) && nzchar(as.character(staging_version)))
      paste0(staging_version, "/") else ""
    staging_dir <- sprintf("%s/%s", staging_slug, staging_ver_seg)
    record_gh_var("FTP_STAGING_DIR", set_gh_var(root, "FTP_STAGING_DIR", staging_dir, verbose = FALSE))
  }

  if (length(gh_var_status) > 0L) {
    ok_vars  <- names(gh_var_status)[gh_var_status == "ok"]
    bad_vars <- names(gh_var_status)[gh_var_status == "échec"]
    if (length(ok_vars) > 0L)
      cli::cli_alert_success("Variables GitHub mises à jour : {paste(ok_vars, collapse = ', ')}")
    if (length(bad_vars) > 0L)
      cli::cli_alert_warning("Variables GitHub en échec : {paste(bad_vars, collapse = ', ')}")
  }

  # ---- 13. .gitignore -------------------------------------------------------
  gi_path      <- fs::path(root, ".gitignore")
  gi_lines     <- if (fs::file_exists(gi_path)) readLines(gi_path, warn = FALSE) else character()
  tmpl_path    <- system.file("setup_pb/.gitignore", package = "ofceweb")
  tmpl_entries <- readLines(tmpl_path, warn = FALSE)
  tmpl_entries <- tmpl_entries[nzchar(trimws(tmpl_entries))]
  changed      <- FALSE

  for (entry in tmpl_entries) {
    if (!any(trimws(gi_lines) == entry)) {
      gi_lines <- c(gi_lines, entry)
      changed  <- TRUE
    }
  }
  if (changed) {
    writeLines(gi_lines, gi_path)
    cli::cli_alert_success("Mise à jour de {.file .gitignore}")
  }

  # ---- Résumé ---------------------------------------------------------------
  cli::cli_h2("Résumé")
  cli::cli_li("titre       : {final_title}")
  cli::cli_li("série       : {series}{if (!is.null(series_params)) paste0(' (', series_params$label, ')') else ''}")
  cli::cli_li("pb          : {if (is.null(yml[['pb']])) 'brouillon (null)' else yml[['pb']]}")
  cli::cli_li("version     : {if (is.null(yml$version)) '(aucune)' else yml$version}")
  cli::cli_li("lang        : {yml[['lang']]}")
  cli::cli_li("site-url    : {yml$website$`site-url`}")
  if (!is.null(yml$website$`site-path`))
    cli::cli_li("site-path   : {yml$website$`site-path`}")
  if (is.null(yml[["pb"]]) && identical(stage_target_resolved, "ftp")) {
    cli::cli_li("staging url : https://staging.ofce.fr/{staging_dir}")
  }
  cli::cli_li(
    "stage-target: {stage_target}{if (identical(stage_target, 'auto')) paste0(' (→ ', stage_target_resolved, ' pour ', gh_org, ')') else ''}"
  )
  cli::cli_li("draft       : {if (is.null(registry_state)) '(non consulté)' else if (isTRUE(registry_state$network_error)) 'TRUE (forcé -- registre inaccessible, pb effacé)' else registry_state$stage}")
  if (!is.null(yml$citation$issue))
    cli::cli_li("citation issue: {yml$citation$issue}")
  if (!is.null(yml$citation$url))
    cli::cli_li("citation url: {yml$citation$url}")
  cli::cli_li("hypothesis  : {isTRUE(yml$comments$hypothesis)}")
  cli::cli_li("pdf         : {if (is.na(pdf_output)) '(non applicable)' else pdf_output}")

  cli::cli_bullets(
    c(
      ">" = "{.emph commiter} et {.emph pusher} les changements avant de lancer {.run ofceweb::render_pb()}."
  ))

  invisible(NULL)
}

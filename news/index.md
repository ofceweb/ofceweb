# Changelog

## ofceweb 1.3.1

- [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  réécrit sous `https://ife.eco/ofce/` les adresses `url`, `pdf` et
  `image` qu’un manifeste donne encore en `ofce.fr` ou en
  `ofce.sciences-po.fr`, avec la règle du sitemap. Les documents n’ont
  pas à être republiés.

- [`download_gh_file()`](https://ofceweb.github.io/ofceweb/reference/download_gh_file.md)
  télécharge le fichier au chemin demandé. Elle le cherchait toujours à
  la racine du dépôt. Elle rend `NULL` quand le fichier n’existe pas, et
  une erreur dans les autres cas, par exemple un jeton refusé.

- Le workflow `tests.yaml` lance la suite de tests à chaque push sur
  `main` et sur chaque pull request. Les tests qui échouaient sont
  réparés.

## ofceweb 1.3.0

- [`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
  génère les billets et la liste du blog dans la charte de l’IFE, avec
  l’extension `quarto-ife` (0.5.0 ou plus récente). Les auteurs ne
  changent rien à leurs fichiers ni à leur façon de publier :
  `copy_post()` écrit la structure de la page autour du texte, dans la
  copie de rendu. Le PDF garde son modèle. La liste, ses filtres, « Du
  même auteur » et « Articles similaires » sont tirés du manifeste du
  blog : un billet écarté du manifeste à cause d’une erreur dans son
  en-tête manque donc aussi dans la liste, et le journal du rendu nomme
  son fichier et l’erreur. Une erreur R pendant la construction du
  manifeste arrête maintenant le rendu, et le site garde sa version
  précédente. Le dépôt du blog prend le type de projet `ife-website`, et
  sa page d’accueil anglaise s’écrit dans `index.en.qmd`.

- Le blog passe à l’adresse `https://ife.eco/blog/`, donnée par
  `site-url` dans son `_quarto.yml`.
  [`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
  publie l’accueil français dans `fr/` et l’accueil anglais dans `en/`,
  à la place de `index.html` et de `index.en.html`. `copy_post()`
  calcule l’adresse imprimée dans le PDF d’un Écographe à partir du
  dossier du billet : la clé `urlblog` de l’en-tête n’est plus lue, et
  [`create_blog_version()`](https://ofceweb.github.io/ofceweb/reference/create_blog_version.md)
  ne l’écrit plus.

## ofceweb 1.2.3

- Une mise à jour de `ggiraph`, de `plotly` ou d’une autre bibliothèque
  ne vide plus les graphiques interactifs des anciens billets du blog.
  Un billet repris du cache appelle la version avec laquelle il a été
  rendu, que le rendu suivant ne publiait plus.
  [`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
  garde maintenant toutes les versions dans `_posts_cache/_site_libs/`,
  commitées avec les billets, et remet dans le site celles qui y
  manquent. Les bibliothèques utilisées seulement par des billets en
  anglais, perdues jusqu’ici, sont aussi publiées. Une publication
  depuis un poste resté à une version antérieure d’`ofceweb` retire de
  nouveau les anciennes bibliothèques du site, jusqu’au rendu suivant
  avec la 1.2.3.

## ofceweb 1.2.2

- La zone d’un document de travail, d’un policy brief ou d’un billet du
  blog se saisit maintenant dans la clé `zone` de l’en-tête, et non plus
  dans `region`. Quarto passe `region` à Typst, qui s’en sert comme
  réglage régional du PDF et n’accepte qu’un code pays à deux lettres :
  une zone comme `world` empêchait la compilation du PDF, et `fr` ou
  `eu` changeaient son réglage régional.
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md),
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  et le manifeste du blog lisent `zone` et l’écrivent dans le champ
  `region` du manifeste ; ils ne lisent plus `region` dans l’en-tête,
  laissée au réglage de Typst.
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  et
  [`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md)
  nomment `zone` dans la ligne `classement`. Les gabarits des WP et des
  PB livrent `zone:`. Dans un dépôt existant,
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  remplacent la clé `region:` vide du gabarit 1.2.0 et son commentaire
  par `zone:` ; une clé `region` remplie reste en place, avec un message
  quand `zone` est vide. Le manifeste, son schéma, la base des contenus
  et la collecte gardent le champ `region`, que garde aussi un manifeste
  JSON écrit à la main. Une version d’ofceweb antérieure à 1.2.2 ne lit
  pas `zone`. Voir
  [`vignette("classement")`](https://ofceweb.github.io/ofceweb/articles/classement.md).

## ofceweb 1.2.1

- `jsonvalidate` est maintenant installé avec `ofceweb` (il passe de
  `Suggests` à `Imports`), pour que le contrôle des manifestes ne
  dépende plus du verrou `renv` de chaque dépôt. Le manifeste du blog
  n’était plus contrôlé au rendu depuis que `jsonvalidate` avait quitté
  le verrou du blog : une mise à jour du verrou ne garde que les
  dépendances obligatoires des packages utilisés. Le package dépend
  maintenant aussi de `V8`, par `jsonvalidate`.

## ofceweb 1.2.0

- Les thèmes (`categories`) et la zone (`region`) d’un contenu se
  choisissent dans les listes fermées de l’institut, le fichier
  `classement.yml` du dépôt `ofceweb/contentdb`, décrit par le schéma
  `inst/schema/classement-1.0.json`.
  [`check_classement()`](https://ofceweb.github.io/ofceweb/reference/check_classement.md)
  contrôle ce fichier, et
  [`check_classement_ci()`](https://ofceweb.github.io/ofceweb/reference/check_classement_ci.md)
  est le point d’entrée de son workflow de contrôle. La comparaison avec
  les listes ignore la casse et les accents. Au rendu,
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md),
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  et le manifeste du blog lisent maintenant `region`, et écrivent les
  valeurs reconnues dans la forme de la liste ;
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  et
  [`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md)
  affichent une ligne `classement`, en avertissement pour une valeur
  hors liste ou des listes injoignables, sans jamais bloquer. À la
  collecte,
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  remet les valeurs dans la forme de la liste (anomalie
  `classement_invalid` si les listes sont invalides), et le rapport de
  collecte signale les thèmes et les zones hors liste dans sa section «
  Classement », avec la règle des 30 jours des contenus sans thème. Les
  gabarits des WP et des PB reçoivent la clé `region`. Voir
  [`vignette("classement")`](https://ofceweb.github.io/ofceweb/articles/classement.md).

- [`backup_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/backup_contents_ci.md)
  sauvegarde la base des contenus à chaque publication par le workflow
  de collecte de `contentdb` : une copie horodatée de la base publiée,
  `contents-AAAA-MM-JJTHHMMZ.json`, est envoyée par SSH dans
  `data/backups/` à côté de la base, relue à son adresse publique, puis
  les anciennes copies sont élaguées (toutes gardées 30 jours, puis la
  première de chaque mois, sans limite).
  [`collect_report_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_report_ci.md)
  prend `backed_up` : une sauvegarde en échec est signalée une fois dans
  l’issue « Rapport de collecte », sans faire échouer le passage. Pour
  une base en ligne corrompue, les messages de
  [`collect_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_contents_ci.md)
  et du rapport disent maintenant de remettre la dernière sauvegarde, au
  lieu de supprimer la base.

- [`sitemap_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/sitemap_contents_ci.md)
  publie le sitemap unique du site de l’IFE à chaque publication de la
  base par le workflow de collecte de `contentdb` : un index,
  `https://ife.eco/data/sitemap.xml`, qui renvoie vers une partie tirée
  de la base (une adresse par contenu publié) et une copie du sitemap de
  chaque site hors base listé dans `sitemaps.yml` de `contentdb`,
  limitée aux adresses de sa liste `pages` quand il en a une. Les
  adresses de `ofce.fr` et de `ofce.sciences-po.fr` sont réécrites sous
  `https://ife.eco/ofce/`, une page en `…/index.html` devient `…/`, une
  adresse hors d’`ife.eco` ou hors du dossier de son sitemap est
  écartée, et chaque adresse n’apparaît qu’une fois. Un site qui ne
  répond pas garde ses adresses du passage précédent.
  [`collect_report_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_report_ci.md)
  prend `sitemap_ok` et `sitemap_report` : un sitemap non mis à jour et
  chaque site en erreur sont signalés une fois dans l’issue « Rapport de
  collecte », sans faire échouer le passage. Le package dépend
  maintenant de `xml2`.

- L’`institution` d’un PB est maintenant celle de sa série (`pb_series`)
  : l’`id` du manifeste (`{institution}-pb-{pb}-{lang}`) ne porte pas la
  série et la numérotation repart de 1 dans chaque série, si bien qu’un
  PB IFE avec `institution: ofce` prenait l’id d’un PB OFCE de même
  numéro.
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  prend la série et avertit quand la clé `institution` de `_quarto.yml`
  diffère ;
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  écrit la clé quand elle est absente et la corrige, avec un
  avertissement, quand elle diffère ;
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  signale l’écart par une ligne `institution` en `warning`. Le gabarit
  des PB livre `institution: ife`, comme `pb_series`.

- Le champ `department` du manifeste (`inst/schema/manifest-1.0.json`)
  accepte le code `DET`, pour le Département des études de l’OFCE. C’est
  un code historique, pour les contenus publiés avant la fusion de
  juillet 2026 (création de l’IFE), qui a remplacé ce département par le
  DEPMS, par exemple les policy briefs et les documents de travail des
  archives. Il ne sert pas aux nouveaux contenus.

## ofceweb 1.1.1

- Le workflow de publication installé par
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  (`ftp_deploy.yml`) publie un mini-site en production avec le compte de
  son emplacement : `WP_USER` et `WP_SSH_KEY` pour
  `ofce_server_location = "wp"`, `THREEME_USER` et `THREEME_SSH_KEY`
  pour `"threeme"`. Il publiait jusqu’ici avec le compte de staging,
  quel que soit l’emplacement. Un mini-site placé sous `wp` ou `threeme`
  prend la correction en relançant
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md),
  sauf `OFCE/threeme_ref`, qui relève des dépôts particuliers de
  [`vignette("mise-a-jour-ssh")`](https://ofceweb.github.io/ofceweb/articles/mise-a-jour-ssh.md).

## ofceweb 1.1.0

### Publication par SSH

- Les workflows installés par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  et
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  publient par SSH avec l’action `ofceweb/ssh-deploy`. Chaque compte de
  l’hébergement a un secret `*_SSH_KEY` à côté de son secret `*_USER` :
  `WP_SSH_KEY`, `PB_SSH_KEY`, `PREV_SSH_KEY`, `STAGING_SSH_KEY`,
  `FTP_SSH_KEY` et `THREEME_SSH_KEY`. Les secrets `*_PASSWORD` et
  `FTP_SERVER` ne servent plus aux workflows.
- Un dépôt passe à la publication par SSH en relançant sa fonction
  `setup_*()`, qui remplace ses workflows. Un dépôt qui garde ses
  anciens workflows continue de publier en FTP.
- Les pages de redirection de la dernière prévision et de la version
  courante d’un mini-site mènent à une adresse relative (`../prev2703/`,
  `v2/`).
- [`deploy_prev()`](https://ofceweb.github.io/ofceweb/reference/deploy_prev.md)
  écrit `prevYYMM/` dans `FTP_PUBLISH_DIR`, au lieu de `prev/prevYYMM/`,
  qui publiait dans `www/prev/prev/`.
- Le fichier `.ftp-deploy-sync-state.json` n’est plus recopié dans les
  branches de publication. L’argument `full_deploy` de
  [`site2branch()`](https://ofceweb.github.io/ofceweb/reference/site2branch.md)
  et des fonctions de publication reste accepté, sans effet.

### Référentiel des auteurs

- Nouveau schéma JSON Schema (draft-07) du référentiel des auteurs,
  `inst/schema/authors-1.0.json` : le fichier `authors.yml` de
  `ofceweb/contentdb`, une liste de fiches `id` (format `prenom-nom`),
  `name`, `aliases` et `orcid` facultatifs, aucun champ inconnu.
- Nouvelle fonction
  [`check_authors()`](https://ofceweb.github.io/ofceweb/reference/check_authors.md)
  : contrôle le référentiel (schéma, `id` unique, nom ou alias qui ne
  désigne qu’une fiche une fois normalisé, aucun `id` supprimé ou
  renommé par rapport à la version précédente) et rend toutes les
  erreurs en français.
  [`check_authors_ci()`](https://ofceweb.github.io/ofceweb/reference/check_authors_ci.md)
  est le point d’entrée de la CI de `contentdb`.
- Exemples valides et invalides dans `inst/schema/exemples-authors/`,
  avec les erreurs attendues dans `invalides.yml`.
- [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  remplit `author_ids` : chaque nom de `authors` est rapproché d’une
  fiche par son `name` ou ses `aliases`, casse, accents et ponctuation
  ignorés. Un nom non reconnu donne `null` et une anomalie
  `author_unknown`. Un référentiel absent ou invalide n’arrête pas la
  collecte : les `author_ids` d’un contenu aux auteurs inchangés sont
  repris de la base précédente, et une seule anomalie `authors_invalid`
  est signalée. Nouvel argument `authors`, le chemin du référentiel.
- L’article « Valider un manifeste » décrit le référentiel des auteurs.

### Publications en PDF seul

- Nouvel article « Décrire une publication en PDF seul »
  ([`vignette("pdf-seul")`](https://ofceweb.github.io/ofceweb/articles/pdf-seul.md))
  : adresse et identifiant du manifeste d’une étude et rapport ou d’une
  archive PDF, champs à remplir, validation et déclaration dans
  `contentdb`, cas particuliers. Il remplace l’outil de saisie prévu au
  départ.
- Nouveaux exemples valides : le manifeste d’une étude publiée en PDF
  seul (`exemples/valides/rapport-pdf.json`) et sa déclaration
  (`exemples-declaration/valides/rapport-pdf.json`).
- L’article « Décrire une publication en PDF seul » traite les cas de la
  Revue relevés par l’institut : année du numéro, introduction au rang
  0, hors-série numérotés `{annee}01`, numéro 134 en français et en
  anglais. Il annonce les chapitres des Repères comme à venir.

### Extension Quarto `quarto-ife`

- Correction : sous Windows,
  [`update_quarto_ife()`](https://ofceweb.github.io/ofceweb/reference/update_quarto_ife.md)
  ne trouvait jamais la dernière version de `quarto-ife`, car
  `git ls-remote` échouait, et n’installait donc rien.
  `GIT_TERMINAL_PROMPT` est désormais posée par
  [`Sys.setenv()`](https://rdrr.io/r/base/Sys.setenv.html),
  `system2(env =)` ne la transmettant pas sous Windows.

### Schéma du manifeste v1 et `validate_manifest()`

- Nouveau schéma JSON Schema (draft-07) du manifeste v1,
  `inst/schema/manifest-1.0.json`, avec une description par champ, et du
  manifeste collectif du blog,
  `inst/schema/manifest-collectif-1.0.json`. Ils sont publiés à
  `https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/`
  pour les outils qui ne sont pas en R. Le champ de l’institution
  s’appelle `institution` ; un champ inconnu est accepté (champs
  historiques) ; les champs réservés à l’agrégateur (`author_ids`,
  `children`, `status`, `manifest_url`, `collected_at`) sont rejetés.
- Nouvelle fonction
  [`validate_manifest()`](https://ofceweb.github.io/ofceweb/reference/validate_manifest.md)
  : valide un manifeste unitaire ou collectif depuis un fichier, une URL
  ou une liste R, vérifie en plus l’ordre des dates et le préfixe de
  l’`id`, et rend toutes les erreurs en français. Elle demande le
  package `jsonvalidate` (en `Suggests`).
- Exemples valides et invalides dans `inst/schema/exemples/`, avec les
  erreurs attendues dans `invalides.yml`.
- Nouvel article « Valider un manifeste ».

### Journal des déclarations et `check_registry()`

- Nouveau schéma JSON Schema (draft-07) de la déclaration d’un contenu
  dans le journal de `ofceweb/contentdb`,
  `inst/schema/declaration-1.0.json` : six champs obligatoires (`id`,
  `manifest_url`, `pdf_url`, `declared_at`, `declared_by`, `status`),
  aucun champ inconnu.
- Nouvelle fonction
  [`check_registry()`](https://ofceweb.github.io/ofceweb/reference/check_registry.md)
  : contrôle toutes les déclarations du dossier `registry/` (schéma,
  rangement `registry/{annee}/{id}.json`, unicité de l’`id`, absence de
  suppression) et rend toutes les erreurs en français.
  [`check_registry_ci()`](https://ofceweb.github.io/ofceweb/reference/check_registry_ci.md)
  est le point d’entrée de la CI de `contentdb`.
- Exemples valides et invalides dans
  `inst/schema/exemples-declaration/`, avec les erreurs attendues dans
  `invalides.yml`.
- L’article « Valider un manifeste » explique comment déclarer un
  contenu.
- [`check_registry()`](https://ofceweb.github.io/ofceweb/reference/check_registry.md)
  s’arrête par une erreur (classe `ofceweb_registry_not_found`) qui
  nomme le dossier attendu quand `root` n’existe pas ou n’a pas de
  dossier `registry/`, au lieu de répondre « Journal valide : 0
  déclarations ». Un `registry/` vide reste valide et s’affiche «
  Journal vide : aucune déclaration. ».

### Collecte de la base et `collect_contents()`

- Nouvelle fonction
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  : lit le journal de `contentdb`, télécharge et valide chaque
  manifeste, et rend la base des contenus (un enregistrement par
  contenu, champs v1 et cinq champs de l’agrégateur) avec la liste des
  anomalies. Un manifeste défaillant n’arrête pas la collecte : son
  enregistrement est repris de la base précédente, ou absent.
- Nouvelle fonction
  [`write_contents()`](https://ofceweb.github.io/ofceweb/reference/write_contents.md)
  : écrit la base dans `contents.json`.
- [`validate_manifest()`](https://ofceweb.github.io/ofceweb/reference/validate_manifest.md)
  attend au plus 30 secondes la réponse d’une URL.
- L’article « Valider un manifeste » explique comment collecter la base
  et lire les anomalies.

### Collecte en CI et `collect_contents_ci()`

- Nouvelle fonction
  [`collect_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_contents_ci.md),
  point d’entrée du workflow de collecte de `contentdb` : elle
  télécharge la base en ligne, s’en sert comme base précédente, collecte
  le journal et écrit `contents.json`. Une base en ligne absente (404)
  donne une collecte sans base précédente ; une base en ligne
  injoignable ou illisible arrête la session en échec, sans rien écrire,
  pour ne jamais publier une base privée de ses reprises.

### Rapport de collecte et `collect_report_ci()`

- [`collect_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_contents_ci.md)
  gagne l’argument `report` : il écrit le rapport du passage (anomalies,
  contenus publiés sans thème) même quand la base n’est pas publiée.
- Nouvelle fonction
  [`collect_report_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_report_ci.md),
  dernière étape du workflow de collecte de `contentdb` : elle affiche
  le rapport sur la page du passage et tient à jour une issue unique «
  Rapport de collecte » (étiquette `rapport-de-collecte`). Elle ne
  commente, en mentionnant les personnes de `REPORT_MENTIONS`, que quand
  un problème nouveau apparaît ou que le dernier disparaît ; elle ferme
  l’issue quand il ne reste rien et la rouvre quand un problème revient.
  Une base non publiée est signalée une seule fois tant que l’échec
  dure. Les contenus sans thème publiés depuis 30 jours au plus sont
  listés, les plus anciens comptés par type.

### Déclaration dans la base au déploiement

- En production,
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  et
  [`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  (et donc
  [`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md) et
  [`publish()`](https://ofceweb.github.io/ofceweb/reference/publish.md))
  attendent la fin du workflow FTP, puis déclarent le contenu dans le
  journal de `ofceweb/contentdb`, au nom de la personne qui déploie : un
  commit sur `registry/{annee}/{id}.json` avec l’adresse du manifeste de
  la version déployée. Une nouvelle version modifie le fichier existant.
  Rien n’est déclaré si le FTP échoue ou si le manifeste publié est
  invalide ; un contenu déjà déclaré à la même adresse ne fait aucun
  commit ; un contenu retiré n’est pas republié. Une déclaration
  impossible (pas de droit d’écriture sur `contentdb`, réseau) ne fait
  pas échouer le déploiement : un avertissement affiche le fichier à
  committer. L’adresse du document n’est annoncée qu’une fois le
  déploiement FTP terminé, et pas s’il a échoué.
- [`trigger_action()`](https://ofceweb.github.io/ofceweb/reference/trigger_action.md)
  et
  [`site2branch()`](https://ofceweb.github.io/ofceweb/reference/site2branch.md)
  renvoient désormais la référence du run déclenché (classe
  `ofceweb_workflow_run`) au lieu de `NULL`.
- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  et
  [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md)
  avec `site2branch = TRUE` ne déclarent pas un document publié, et le
  signalent.

### Manifeste du blog

- [`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
  écrit désormais `_site/manifest.json`, le manifeste collectif du blog
  (modèle de données v1) : une entrée pour le blog (`ofce-blog`), puis
  une entrée par post publié. Billets en `type: post`, graphiques de la
  semaine et Écographes en `type: gow`, Écographes à `institution: ife`.
  Chaque entrée est contrôlée au rendu ; une entrée invalide est écartée
  avec un avertissement. Sans `jsonvalidate`, le manifeste est écrit
  sans contrôle. Voir l’article « Valider un manifeste ».

### Vignettes des posts du blog

- Correction : une image `nofig-{label}` (chunk sans renvoi croisé ni
  titre de figure Quarto) est désormais traitée comme `fig-{label}`.
  `image: nofig-{label}` devient `nofig-{label}.png` (`copy_post()`,
  manifeste), et
  [`sync_back_thumbnail()`](https://ofceweb.github.io/ofceweb/reference/sync_back_thumbnail.md)
  la régénère dans `posts/` à chaque exécution du post au lieu de la
  figer à la première copie.
- Correction :
  [`sync_back_thumbnail()`](https://ofceweb.github.io/ofceweb/reference/sync_back_thumbnail.md)
  ne dépend plus de `ofce.savegraph` ni du dossier `_sav_graph/` (jamais
  alimenté sans cette option, donc aucune vignette n’était reportée).
  L’image présente dans la copie de rendu prouve qu’elle a été générée :
  elle est copiée dans `posts/` si elle y manque, ou si, nommée
  `thumbnail*`, `fig-*` ou `nofig-*`, son contenu a changé. Les formats
  `.svg`, `.jpg` et `.jpeg` sont pris en charge comme `.png`. Le
  paramètre `savegraph_dir` est supprimé.

### Homepage

- Correction :
  [`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md)
  échouait quand le `pre-render` de `_quarto.yml` était
  `Rscript -e "ofceweb::update_quarto_ife()"` : la commande était lue
  comme un nom de fichier à sourcer (`-e "..."`). `Rscript -e "expr"`
  est désormais évalué dans la session ; `Rscript fichier.R` reste
  sourcé, et toute autre commande passe par le shell.

## ofceweb 1.0.6

### Extension Quarto `quarto-ife`

L’extension de l’IFE (format `ife-html`, type de projet `ife-website`)
vit désormais dans le dépôt public `ofceweb/quarto-ife`, dont chaque
version publiée est une étiquette `vX.Y.Z`.

- Nouvelle fonction
  [`update_quarto_ife()`](https://ofceweb.github.io/ofceweb/reference/update_quarto_ife.md)
  : installe dans `_extensions/ofceweb/` la plus haute version publiée,
  lue par `git ls-remote` (sans jeton). Si GitHub ne répond pas ou si
  l’installation échoue, elle avertit et garde la version en place, sans
  erreur. `only_if_absent = TRUE` n’installe l’extension que si elle
  manque.
- [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  installe ou met à jour l’extension, et le gabarit `_quarto.yml`
  l’appelle en `pre-render` : un site suit la dernière version à chaque
  rendu.
- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  et
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  l’installent si elle manque, puis ne la mettent plus à jour : un
  document garde sa présentation.
- Les gabarits `_quarto.yml` de
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  et
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  écrivent `institution: ofce` en clair, comme ceux de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md).

### Policy briefs : séries de numérotation

Les PB sont maintenant répartis en **séries**, une par institut
d’origine, chacune numérotée à partir de 1. La série `ofce` est close ;
les nouveaux PB entrent dans la série `ife`.

- Nouvelle clé `pb_series` dans `_quarto.yml` (gabarit : `ife` ; `ofce`
  si la clé est absente). Elle est indépendante de `institut`, qui ne
  choisit que le logo.
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  l’écrit toujours explicitement.
- Registre central (`ofce/wp-registry`) : `pb/index.json` déclare les
  séries (ouverte ou close, préfixe d’URL, préfixes des PDF,
  `container-title`) et `pb/{série}.json` contient les entrées de chaque
  série. L’ancien fichier plat `pb/pb.json` n’est plus lu ni écrit.
  Aucune série n’est codée en dur dans ofceweb.
- [`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md)
  numérote dans la série du dépôt (`max + 1`, ou 1 pour une série vide),
  écrit dans `pb/{série}.json` depuis une branche
  `request/pb/{série}/{pb}`, et refuse la demande si la série est
  inconnue ou close, si l’index est inaccessible ou si le dépôt est déjà
  enregistré.
- `sync_pb_registry_state()` reprend `pb` **et** `pb_series` du registre
  ;
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  vérifie la cohérence du couple (numéro, série).

### Policy briefs : plus de version une fois publiés

Seul un brouillon est versionné. À la publication :

- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  supprime la clé `version` de `_quarto.yml` ; le `site-path` devient
  `{path-prefix}{pb}` (ex. `ife/12`) et l’adresse
  `www.ofce.fr/pb/ife/12/`, sans segment de version. Une correction se
  fait en redéployant à la même adresse.
- PDF publié `{pdf-prefix}{pb}.pdf` (ex. `IFEPB12.pdf`) ; PDF brouillon
  `{draft-prefix}-{repo}-{version}.pdf` (ex.
  `ife-draft-pb-csskvv-chn-v1.pdf`). `citation.container-title` suit la
  série.
- La redirection de production des PB est supprimée
  (`push_pb_redirect()`, `FTP_REDIRECT_DIR`, gabarit `ftp_redirect.yml`)
  : un PB publié n’a qu’une adresse. La redirection de staging des
  brouillons est conservée.
- [`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)
  refuse de tourner sur un PB publié.
- L’argument `versionning` de
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  est obsolète et ignoré.

### Policy briefs : autres changements

- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  écrit `nb` (le numéro) pour un PB publié et le retire pour un
  brouillon. L’extension Quarto `pb` s’appuie sur `nb` pour afficher le
  numéro et distinguer publié et brouillon : jusqu’ici, tout PB publié
  s’affichait comme un brouillon.
- [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  renvoie une erreur, qui bloque
  [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md),
  si la version d’ofceweb installée est inférieure à
  `min-ofceweb-version` déclarée dans `pb/index.json`. Ce contrôle ne
  concerne pas les WP.
- Correction : `yml$pb` correspondait partiellement à `pb_series` quand
  `pb` est absent (brouillon) ; les lectures passent par `yml[["pb"]]`.
- `manifest.json` gagne un champ `pb_series`.
- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  ajoute `institut: ife` à `_quarto.yml` quand `institut` n’est déclaré
  ni dans `_quarto.yml` ni dans `index.qmd` ; une valeur existante n’est
  jamais modifiée.
- Correction : sur un dépôt neuf,
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  lisait `_quarto.yml` avant d’y copier le gabarit. Au premier appel, il
  ignorait donc `version: v0` (URL de staging et PDF brouillon sans
  version) et aurait écrit `pb_series: ofce` au lieu du `ife` du
  gabarit.

## ofceweb 1.0.5

### `wp_manifest()`/`pb_manifest()` : `manifest.json` aligné sur le modèle de données v1

Le manifeste suit désormais le schéma v1 de `modele-donnees-v1.qmd`
(`architecture-base-contenus.qmd`, §3.1). Nouveaux champs :
`schema_version` (`"1.0"`), `id`, `translation_id`, `institution`,
`type` (`working-paper`/`policy-brief`), `media` (`"html"`),
`categories`, `keywords`, `jel` et `auto_update` (`true`). Les champs
historiques (`wp`, `annee`/`pb`, `version`, `stage`, `pdf-path`,
`source-repo`, `ofceweb-version`) sont **conservés** :
[`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
et `ftp_deploy.yml` les lisent, aucun workflow n’est à réinstaller.
Nouveaux helpers internes dans `R/manifest_v1.R`, partagés par les deux
générateurs.

- **`id`** : `{institution}-wp-{annee}-{wp}-{lang}` (WP) ou
  `{institution}-pb-{pb}-{lang}` (PB, **sans année** : numérotation
  séquentielle), en minuscules et sans zero-padding (ex.
  `ofce-wp-2026-6-fr`, `ofce-pb-153-fr`). Indépendant de `version`
  (stable de `v0` à `v1`) ; `null` tant que le numéro n’est pas
  enregistré (brouillon).
- **`institution`** : nouveau champ `institution` de `_quarto.yml`
  (`ofce`, `cepii`, `ife` ; livré à `ofce` par les gabarits
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)).
  `"ofce"` si absent ; valeur inconnue : avertissement et `"ofce"` (ne
  bloque jamais un rendu ou un déploiement). Le champ `institut` (logos
  Typst, co-branding) n’est **pas** lu : propriété du contenu et
  présentation restent deux notions séparées.
- **`categories`, `keywords`, `jel`** : listes lues dans `_quarto.yml`,
  sinon dans le frontmatter de `index.qmd`, sinon `[]` ; codes JEL en
  majuscules. Les gabarits `_quarto.yml` WP/PB livrent désormais ces
  trois champs vides. Les dépôts existants n’ont rien à modifier.
- **`translation_id`** : `null`, ou la valeur du champ optionnel
  `translation_id` de `_quarto.yml` (aucun mécanisme d’appariement FR/EN
  pour l’instant).
- **`date` devient `date_published`** dans le manifeste (la clé YAML
  `date` est inchangée).
- **`authors`** : liste de noms (chaînes) au lieu d’objets
  `{name, affiliation, orcid}` ; `affiliation`/`orcid` restent dans
  `_quarto.yml` pour le rendu.
- **`pdf`** : URL absolue (`https://www.ofce.fr/{pdf-path}`) ;
  changement de comportement : `null` (et non plus le nom de fichier
  seul) tant que `pdf-path` est inconnu, c’est-à-dire pour un brouillon.

Correction : le `title` du manifeste était vide quand le titre n’était
défini que dans `index.qmd` (cas de `wp-xt-travail` et
`wp-gamp-gainemploi`) ; il se replie désormais sur le frontmatter de
`index.qmd`, comme `abstract`. Les clés de `_quarto.yml` sont par
ailleurs lues par correspondance exacte (`[[`) : un `_quarto.yml` sans
`date` ne prend plus `date-modified` pour la date de publication, ni
`author-title` pour la liste d’auteurs.

Les manifestes déjà publiés sont remplacés au prochain
[`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md) +
déploiement de chaque dépôt ; les manifestes de staging/brouillon ne
sont pas conformes v1 par construction (le schéma s’applique aux
contenus publiés).

### `wp_manifest()` : `url` stable pour un WP publié, `pdf-path` dérivé de `site-path`

Pour un WP publié, `url` vaut désormais
`https://www.ofce.fr/wp/{annee}/{wp}/`, sans segment de version : c’est
l’adresse stable, atteinte par la redirection vers la dernière version
(et déjà celle de `citation.url`/`stable_url`). `pdf-path` (et donc
`pdf`) garde la version, mais est maintenant calculé depuis
`website.site-path` – le répertoire réellement déployé – plutôt que
depuis la clé `version` : les deux ne peuvent plus diverger (repli sur
`{annee}/{wp}/[{version}/]` si `site-path` est absent). Le `url` de
staging reste versionné (`staging.ofce.fr/{repo}/{version}/`). Sans
version, rien n’a changé.

Dans la foulée :
[`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
affiche, après un déploiement en production d’un WP versionné, l’URL
stable (`https://www.ofce.fr/wp/{annee}/{wp}/`) en plus de l’adresse
versionnée où les fichiers sont déposés ;
[`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
lit désormais toutes les clés YAML par correspondance exacte (`[[`),
comme
[`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md),
et une affectation morte de `title` est supprimée.

### Les variables github sont à jour

Elles sont maintenant écrites au `deploy` pour éviter les retards.

## ofceweb 1.0.4

### Vignettes du blog reportées dans `posts/`

[`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
appelle
[`sync_back_thumbnail()`](https://ofceweb.github.io/ofceweb/reference/sync_back_thumbnail.md)
après le rendu de chaque langue : la vignette générée pendant
l’exécution d’un post (hook `_utils/thumbnail.R` du blog, à partir du
premier ggplot passé à `girafy()`) est recopiée de la copie de rendu
vers `posts/<post>/`, avec le message « image créée à partir du
\#{label} du document ». Une image fournie par l’auteur n’est jamais
écrasée (seules `thumbnail*` et `fig-*.png` sont régénérées).
`copy_post()` transforme `image: fig-{label}` en
`image: fig-{label}.png` dans l’`index.qmd` de rendu pour choisir le
graphique du chunk `{label}`.

### Détection amont des collisions de fichiers de sortie dans `render_flash()`

Un document ad-hoc déclarant plusieurs formats (ex. `pres-revealjs` et
`wp-html`) dont deux résolvent vers le même fichier de sortie faisait
planter le rendu Quarto avec une erreur `NotFound ... rename` cryptique
(le premier format déplace le fichier dans `_site/`, le second n’a plus
rien à déplacer).
[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md)
interroge désormais `quarto inspect` avant le rendu pour connaître le
fichier de sortie *résolu* de chaque format et s’arrête avec un message
explicite (accompagné d’un exemple de correctif `output-file`) en cas de
collision certaine ; si la vérification est impossible, une heuristique
sur le seul frontmatter émet un avertissement non bloquant. Nouvelles
fonctions internes dans `R/adhoc_site.R` :
[`adhoc_quarto_bin()`](https://ofceweb.github.io/ofceweb/reference/adhoc_quarto_bin.md),
[`adhoc_output_collisions()`](https://ofceweb.github.io/ofceweb/reference/adhoc_output_collisions.md),
[`adhoc_collide_outputs()`](https://ofceweb.github.io/ofceweb/reference/adhoc_collide_outputs.md),
[`adhoc_output_collisions_heuristic()`](https://ofceweb.github.io/ofceweb/reference/adhoc_output_collisions_heuristic.md),
[`adhoc_guess_output_ext()`](https://ofceweb.github.io/ofceweb/reference/adhoc_guess_output_ext.md).

### `build_sitemap()` : URLs préfixées par `website.site-path`

Les URLs du sitemap sont construites avec `website.site-url` suivi de
`website.site-path`. Le sitemap du blog liste ainsi
`https://www.ofce.fr/blog2024/fr/...` (issue `ofceweb/webblog#62`).

Pour un WP ou un PB publié,
[`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
et
[`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md)
insèrent `wp/` ou `pb/` avant `site-path`. Le sitemap liste ainsi
`https://www.ofce.fr/wp/2026/10/v0/...`.

### Rapprochement du dépôt courant avec le registre insensible à la casse

`sync_wp_registry_state()`/`sync_pb_registry_state()` comparaient le
`source-repo` du remote `origin` local aux entrées du registre central
(`ofce/wp-registry`) avec
[`identical()`](https://rdrr.io/r/base/identical.html), sensible à la
casse – une divergence de casse (remote reconfiguré, renommage GitHub,
etc.) entre la casse enregistrée au moment de
[`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)/[`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md)
et celle résolue localement lors d’un
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)
ultérieur pouvait donc faire passer un dépôt pourtant déjà publié pour
un dépôt en staging. Nouvelle fonction interne `repo_slug_equal()`
(`R/git_utils.R`), utilisée dans les deux fonctions de synchronisation
pour une comparaison `"owner/repo"` insensible à la casse. Le contrôle
anti-collision des workflows `ftp_deploy.yml` (WP et PB), qui comparait
`source-repo` du `manifest.json` distant à `github.repository` avec un
`!=` bash tout aussi sensible à la casse, est corrigé de la même façon
(comparaison après passage en minuscules).

### `check_fonts()` : retour à l’installation par utilisateur sous Windows

L’installation pour tous les utilisateurs (copie dans `C:/Windows/Fonts`
et inscription `HKLM`) demandait des droits d’administrateur et échouait
malgré cela.
[`check_fonts()`](https://ofceweb.github.io/ofceweb/reference/check_fonts.md)/[`install_fonts()`](https://ofceweb.github.io/ofceweb/reference/install_fonts.md)
reviennent à l’installation par utilisateur : fichiers `.ttf` copiés
dans `%LOCALAPPDATA%/Microsoft/Windows/Fonts` et inscrits dans la ruche
`HKCU`, sans élévation de droits. `is_windows_admin()` est supprimée et
`font_dir()` retrouve son nom
[`user_font_dir()`](https://ofceweb.github.io/ofceweb/reference/user_font_dir.md).

## ofceweb 1.0.4

### Renommage de la famille “flash” (`render_folder()` -\> `render_flash()`, etc.) et slug par document

La famille de fonctions de publication rapide d’un dossier est renommée
pour refléter la terminologie déjà utilisée dans les addins/vignettes («
rendu flash », « publication flash ») : `render_folder()` devient
[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md),
`deploy_folder()` devient
[`deploy_flash()`](https://ofceweb.github.io/ofceweb/reference/deploy_flash.md),
`publish_folder()` devient
[`publish_flash()`](https://ofceweb.github.io/ofceweb/reference/publish_flash.md),
`preview_folder()` devient
[`preview_flash()`](https://ofceweb.github.io/ofceweb/reference/preview_flash.md)
(ainsi que leurs addins `render_flash_addin()`, `deploy_flash_addin()`,
`publish_flash_addin()`). Aucun changement de comportement au-delà du
nom. Par ailleurs, le `slug` auto-calculé par
[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md)
intègre désormais le nom du fichier `.qmd`/`.md` rendu (sans son
extension), en plus du chemin du dossier : deux documents rendus
séparément depuis le même dossier (via un `index` explicite) obtiennent
donc des slugs distincts, là où ils auraient auparavant collisionné
silencieusement sur la même URL de staging / branche de déploiement.

### Nouvelle fonction `safe_here()`, remplacement direct de `here::here()` robuste à `render_flash()`

[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md)
rend le dossier ciblé depuis une copie temporaire isolée (voir sa
section *Self-contained folders*) qui ne contient aucun marqueur de
racine (`.Rproj`, `.git`, `.here`) et qui n’inclut jamais les fichiers
situés hors du dossier copié. Les documents `.qmd` utilisant
[`here::here()`](https://here.r-lib.org/reference/here.html) pour
résoudre des chemins ancrés à la racine du projet – y compris vers des
fichiers hors du dossier rendu – échouaient donc silencieusement une
fois rendus via
[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md),
sans rien changer aux deux autres contextes d’exécution réels
(`quarto render` depuis le vrai projet, “Render” RStudio). La nouvelle
fonction exportée
[`safe_here()`](https://ofceweb.github.io/ofceweb/reference/safe_here.md)
a la même signature que
[`here::here()`](https://here.r-lib.org/reference/here.html) et s’y
comporte identiquement en dehors d’une copie temporaire de
[`render_flash()`](https://ofceweb.github.io/ofceweb/reference/render_flash.md)
; à l’intérieur d’une telle copie, elle résout les chemins par rapport à
la racine *réelle* du projet (capturée par
[`render_flash_worker()`](https://ofceweb.github.io/ofceweb/reference/render_flash_worker.md)
juste avant la copie, et déposée dans un marqueur `.safe_here-root`
retrouvé en remontant l’arborescence depuis le répertoire de travail
courant), permettant de lire des fichiers situés hors du dossier copié.
Cela corrige la résolution de chemin côté R
([`source()`](https://rdrr.io/r/base/source.html),
[`read.csv()`](https://rdrr.io/r/utils/read.table.html), …) mais ne
dispense pas les fichiers référencés directement par Quarto (chemin
Markdown relatif, `{{< include >}}`) d’être physiquement présents dans
le dossier rendu. Documents existants : remplacer
[`here::here()`](https://here.r-lib.org/reference/here.html) par
[`ofceweb::safe_here()`](https://ofceweb.github.io/ofceweb/reference/safe_here.md)
pour en bénéficier ; rien ne se fait automatiquement.

### Nouvelle redirection stable pour les WP/PB en staging FTP

[`push_wp_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_staging_redirect.md)/[`push_pb_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_pb_staging_redirect.md)
(analogues, côté staging, de
[`push_wp_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_redirect.md)/`push_pb_redirect()`)
génèrent désormais un `index.html` de redirection pointant vers la
version courante d’un WP/PB en révision sur `staging.ofce.fr` (lue
depuis `website.site-url`), le poussent sur la branche
`site-staging-redirect`, et déclenchent le nouveau workflow
`ftp_redirect_staging.yml` (gabarit ajouté à `inst/setup_wp/workflows/`
et `inst/setup_pb/workflows/`) pour le publier à l’URL stable
`staging.ofce.fr/{repo}/`, à l’aide de la nouvelle variable GitHub
Actions `FTP_STAGING_REDIRECT_DIR`. Appelé automatiquement par
[`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/
[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
à chaque déploiement en staging FTP, comme l’était déjà le cas pour la
redirection stable en production. Jusqu’ici, seules les prévisions
disposaient d’une redirection stable de ce type en staging
([`push_prev_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_staging_redirect.md))
; un WP/PB en révision n’avait qu’un lien versionné, à mettre à jour à
chaque nouvelle version envoyée aux relecteurs.

### Correction : le calcul du répertoire de redirection échouait sur une version personnalisée

[`push_wp_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_redirect.md)/`push_pb_redirect()`
(redirection stable en production) et
[`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md)/[`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)
(mise à jour de `FTP_REDIRECT_DIR` lors d’un changement de version)
retiraient le segment de version du `site-path` à l’aide d’une
expression régulière supposant une version purement numérique (`/v\d+$`,
ex. `v0`, `v1`, `v12`). Une version personnalisée ou suffixée
(`custom_version = "v2_corr"`, ou auto-incrémentée en
`"v3_4"`/`"v5_AS42"`), pourtant explicitement prise en charge par
[`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md)/[`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md),
ne correspondait pas à ce motif : le segment de version n’était alors
pas retiré, et `FTP_REDIRECT_DIR` se retrouvait identique au chemin
versionné complet (`FTP_SERVER_DIR`) au lieu du répertoire parent
attendu — la redirection stable de l’URL sans version ne fonctionnait
plus. Le calcul retire désormais le segment par comparaison directe avec
la valeur de version connue, plutôt que par une regex numérique.

### `setup_wp()`/`setup_pb()` : nom de PDF de brouillon unifié, avec version

Le nom du PDF de brouillon (`wp`/`pb` non attribué) suit désormais le
même gabarit `ofce-draft-{repo}-{version}.pdf` (ex.
`ofce-draft-wp-fg-loyers-v1.pdf`) quel que soit le moteur PDF actif
(`wp-pdf`/`wp-typst`, `pb-pdf`/`pb-typst`) — recalculé et repatché à
chaque appel de
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
sans segment de version tant que `version` n’est pas encore renseignée.
Auparavant, `wp-typst` gardait le nom historique `OFCEWP-draft.pdf`
(sans nom de dépôt ni version) alors que `wp-pdf` utilisait
`ofce-draft-{repo sans préfixe "wp-"}.pdf` (sans version) ; côté PB, le
nom de brouillon n’était en pratique **jamais** recalculé (`pb` est
toujours `null` pour un brouillon, ce qui rendait la condition de
déclenchement toujours fausse) — le fichier gardait le nom du gabarit
initial, `OFCEPB-draft.pdf`, quel que soit le dépôt ou la version.

### `wp_version_up()`/`pb_version_up()` fonctionnent désormais sur un brouillon

[`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md)/[`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)
refusaient jusqu’ici tout brouillon (`wp`/`pb` encore `null` dans
`_quarto.yml`) avec un
[`cli::cli_abort()`](https://cli.r-lib.org/reference/cli_abort.html),
alors qu’un brouillon porte déjà une version de revue (`version` dans
`_quarto.yml`, utilisée dans le nom du dossier de staging FTP et, pour
un brouillon en `stage-target: ftp`, dans `website.site-url`) qu’il est
légitime d’incrémenter avant même l’attribution d’un numéro WP/PB. Pour
un brouillon, `website.site-path` (qui n’existe pas encore) n’est bien
sûr plus mis à jour ; c’est `website.site-url` qui l’est à la place,
quand elle contient déjà un segment de version (cas `stage-target: ftp`
— un brouillon `gh-pages` n’a pas de segment de version dans son URL,
qui reste inchangée). Dans les deux cas (brouillon ou publié), la
variable GitHub Actions `FTP_STAGING_DIR` (`{repo}/{version}/`,
cf. [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md))
est désormais recalculée à chaque appel — elle ne l’était pas du tout
auparavant, y compris pour un WP/PB déjà publié.

## ofceweb 1.0.3

### `wp_manifest()`/`pb_manifest()` : nouveau champ `pdf-path`

`manifest.json` porte désormais un champ `pdf-path` : le chemin du
fichier `output-file` du format `wp-pdf`/`wp-typst` (ou
`pb-pdf`/`pb-typst`) actif, relatif à la racine `www.ofce.fr` (ex.
`"wp/2026/5/OFCEWP2026-5.pdf"`, ou `"pb/5/v0/OFCEPB2026-5.pdf"` si un
`version` est renseigné). Calculé dès que `wp`/`annee` (ou `pb`) sont
connus dans `_quarto.yml`, indépendamment de `stage`/`url` — c’est
l’emplacement de publication final, pas nécessairement celui où le
fichier est déjà déployé au moment de l’appel. `NULL` tant que
`wp`/`annee`/`pb` ou le fichier PDF/Typst ne sont pas encore connus (le
champ `pdf`, lui, ne portait déjà que le nom de fichier, sans chemin).

### `setup_wp()`/`setup_pb()`/`setup_prev()`/`setup_site()` exigent désormais une version minimale du package ofce

Nouvelle précondition bloquante, vérifiée juste avant l’appel à
`ofce::setup_quarto()` : le package **ofce** installé doit être en
version `>= 1.3.39`. En dessous de ce seuil (ou si `ofce` n’est pas
installé), la fonction s’arrête immédiatement avec
[`cli::cli_abort()`](https://cli.r-lib.org/reference/cli_abort.html)
plutôt que de laisser `ofce::setup_quarto()` échouer ou installer des
extensions Quarto incohérentes. Nouveau helper interne
[`check_ofce_version()`](https://ofceweb.github.io/ofceweb/reference/check_ofce_version.md)
(`R/check_ofce_version.R`), sur le modèle de
[`check_quarto_version()`](https://ofceweb.github.io/ofceweb/reference/check_quarto_version.md)
mais bloquant (celui-ci se contente d’avertir). Le package `utils` est
désormais listé dans `Imports`.

### `setup_wp()`/`setup_pb()`/`check_wp()`/`check_pb()` exigent désormais un dépôt git

Nouvelle précondition bloquante :
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
et
[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
vérifient maintenant, avant tout autre traitement, que `path` est bien
un dépôt git (`git init` ou clone GitHub existant — un dépôt local sans
remote ni commit suffit, seule l’absence totale de `.git` échoue). Sur
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
une absence de dépôt git provoque un
[`cli::cli_abort()`](https://cli.r-lib.org/reference/cli_abort.html)
immédiat. Sur
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)/[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md),
elle produit un unique diagnostic bloquant `git:repo` (avant même la
connexion GitHub ou la lecture de `_quarto.yml`) plutôt que d’enchaîner
des diagnostics qui n’auraient pas de sens hors d’un dépôt versionné.
Nouveau helper interne `git_repo_root()` (`R/git_utils.R`), utilisé par
les quatre fonctions.

### Nouvelle fonction `version_up()` : dispatch générique d’incrémentation de version

À l’image de
[`render()`](https://ofceweb.github.io/ofceweb/reference/render.md)/[`publish()`](https://ofceweb.github.io/ofceweb/reference/publish.md)/[`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md)/[`check()`](https://ofceweb.github.io/ofceweb/reference/check.md),
[`version_up()`](https://ofceweb.github.io/ofceweb/reference/version_up.md)
détecte le type de dépôt à `path` (via
[`detect_repo_type()`](https://ofceweb.github.io/ofceweb/reference/detect_repo_type.md),
ou `type=` explicite) et appelle la fonction d’incrémentation de version
interne correspondante —
[`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md),
[`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md),
[`prev_version_up()`](https://ofceweb.github.io/ofceweb/reference/prev_version_up.md)
ou
[`site_version_up()`](https://ofceweb.github.io/ofceweb/reference/site_version_up.md),
qui existaient déjà mais n’avaient jusqu’ici pas de point d’entrée
unifié. `version_up(type = "ife"|"home"|"blog")` (ou auto-détection dans
un de ces dépôts) échoue avec un message explicite, ces types n’ayant
pas d’incrémentation de version disponible.

### `setup_wp()`/`setup_pb()` n’écrasent plus `author` dans `_quarto.yml` à cause d’une clé `author-title`

Bug : la migration de la clé `author` de `index.qmd` vers `_quarto.yml`
(la clé ne doit vivre que dans `_quarto.yml`) utilisait l’accès partiel
R `index_yml$author`. En l’absence d’une clé `author` exacte dans le
frontmatter, `$` correspond silencieusement à tout préfixe — donc une
clé `author-title` (ou `authors`) était prise pour `author` : sa valeur
remplaçait le bloc `author` du `_quarto.yml` (généralement le
placeholder du gabarit), tandis que la clé restait active dans
`index.qmd` (le commentaire de
[`yaml_comment_out_frontmatter()`](https://ofceweb.github.io/ofceweb/reference/yaml_comment_out_frontmatter.md),
lui, cible la clé exacte). L’accès exact `[["author"]]` est désormais
utilisé pour la lecture comme pour l’écriture (`$<-` pratique aussi
l’appariement partiel sur le membre gauche) dans
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
et
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
avec un test de non-régression dans les deux cas : un frontmatter
portant `author-title` sans `author` ne déclenche plus la migration et
laisse le bloc `author` du `_quarto.yml` intact.

### `setup_wp()` garantit désormais `format.wp-html` dans `index.qmd` aussi

Jusqu’ici,
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
ne garantissait `format.wp-html` qu’au niveau projet (`_quarto.yml`) :
un `index.qmd` pré-existant sans cette clé (dépôt créé avec un gabarit
antérieur, ou édité à la main) n’était jamais réparé, alors que le
format PDF, lui, est garanti dans `index.qmd` (section 6b).
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
ajoute désormais `format.wp-html: default` dans le frontmatter de
`index.qmd` quand la clé y est absente — jamais en remplacement d’une
`wp-html` déjà déclarée (scalaire ou mapping personnalisé, laissée
intacte), et de façon idempotente (un second appel ne modifie rien).
Comportement inchangé côté `_quarto.yml`, où la clé reste requise pour
le rendu HTML des autres pages (`annexes.qmd`, `news.qmd`, …).

### `setup_site()` ne génère plus la section `website.other-links` du `_quarto.yml`

[`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
n’injecte plus automatiquement `website.other-links` avec une entrée par
`.qmd` trouvé. Les sites Quarto gèrent leur propre navigation —
typiquement via des liens directs dans `index.qmd` ou des définitions de
`navbar` personnalisées. L’injection automatique interfère avec cette
flexibilité. La section `website.other-links` (si elle existe) est
désormais ignorée par
[`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md),
et les utilisateurs peuvent la maintenir manuellement ou l’omettre.

## ofceweb 1.0.1

### La bannière de publication flash affiche désormais l’identité GitHub de l’auteur du déploiement

`stamp_banner_push_time()`, appelée par `deploy_folder_worker()` juste
avant le push (voir `render_folder()`/`deploy_folder()`), interroge
désormais `check_gh_login()` (`gh::gh("GET /user")`, mis en cache — voir
entrée suivante) pour ajouter `par @{login}` à côté de l’horodatage dans
la bannière rouge injectée par `inject_quick_publish_banner()`. Si `gh`
n’est pas authentifié, l’identité est simplement omise (la bannière
garde uniquement la date/heure) — cohérent avec le principe qu’un défaut
de configuration `gh` ne bloque jamais le rendu ni le déploiement,
seulement un diagnostic d’agrément.

### `check_gh_login()` et les vérifications FTP de `check_prev()` sont désormais mises en cache, comme `deploy_folder()`

Le mécanisme de cache introduit pour `adhoc_check_deploy_prereqs()`
(entrée suivante) est généralisé en un mécanisme partagé,
`gh_cached_check()` (voir `git_utils.R`) : une seule fonction, un seul
cache (`.gh_checks_cache`), un seul compteur de fraîcheur
(`.gh_setup_generation`, incrémenté par `check_gh_setup()`).
`check_gh_login()` (`gh::gh("GET /user")` — appelée sans mise en cache
par
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
[`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md),
[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
[`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md),
[`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md))
l’utilise désormais, tout comme les vérifications
`FTP_STAGING_DIR`/`FTP_PUBLISH_DIR`/`STATICRYPT_PASSWORD` de
[`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
(jusqu’ici recalculées via `gh` CLI à chaque appel). `check_gh_setup()`
gagne un paramètre interne `bump_cache` (`TRUE` par défaut) : les
appelants qui le relancent *sans condition* à chaque invocation comme
faisant partie de leur propre routine
([`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md),
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md),
[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md))
passent `bump_cache = FALSE`, sans quoi leur propre appel systématique
invaliderait en permanence les caches ci-dessus à chaque exécution, les
rendant inopérants — seul un appel direct de `check_gh_setup()` (à la
console, ou depuis `adhoc_check_deploy_prereqs()` sur cache manqué)
déclenche réellement une invalidation.

*Note* : en vérifiant ce changement, deux problèmes préexistants et sans
rapport ont été repérés et laissés en l’état (hors du périmètre de ce
correctif) :
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
ajoute déjà, avant même de lire `_quarto.yml`, des diagnostics
`gh:login`/`gh:cli`/… non pris en compte par plusieurs assertions de
`test-check_wp.R` (échecs préexistants, reproduits à l’identique avant
et après ce changement) ; et le remplacement conditionnel de `format`
par `ofce-html` dans `render_folder()` (voir plus bas) fait désormais
échouer certains tests de `test-adhoc_site-integration.R` dont les
dépôts de test ne fournissent pas l’extension `ofce`.

### Le nouveau contrôle GitHub/FTP de `deploy_folder()` est mis en cache par dépôt, et pointe vers la vignette *prerequisites* en cas d’échec

`adhoc_check_deploy_prereqs()` (voir entrée suivante) refaisait l’appel
API GitHub `FTP_SERVER` à chaque `deploy_folder()`/`publish_folder()`,
même lorsque rien n’avait changé depuis le dernier appel réussi dans la
session. Le résultat est désormais mis en cache par dépôt
(`"owner/repo"`), et n’est invalidé que lorsque `check_gh_setup()` est
relancé — que ce soit directement par l’utilisateur (typiquement après
avoir corrigé un problème signalé) ou via un autre appel interne — ce
qui permet au scénario « l’échec survient, je corrige, je relance
`check_gh_setup()` pour confirmer, puis je redéploie » de repartir sur
une vérification fraîche au lieu de rejouer un résultat mis en cache
avant la correction. Chaque message d’échec pointe maintenant
explicitement vers la vignette
[*prerequisites*](https://ofceweb.github.io/ofceweb/articles/prerequisites.html)
et rappelle de relancer `check_gh_setup()` (ou de redémarrer la session
R) pour revérifier.

### `deploy_folder()` vérifie désormais les pré-requis GitHub/FTP avant de pousser quoi que ce soit

`deploy_folder_worker()` poussait directement vers une branche
`site-{slug}` et tentait d’installer/déclencher le workflow FTP sans
avoir vérifié au préalable que le dépôt était correctement configuré
pour publier — un jeton GitHub absent, ou un dépôt sans accès au secret
d’organisation `FTP_SERVER`, n’étaient découverts qu’au milieu du
pipeline (échec de `ensure_adhoc_workflow()`) ou pire, après coup dans
les logs d’Actions (déploiement FTP silencieusement raté). Une nouvelle
vérification interne, `adhoc_check_deploy_prereqs()`, s’exécute
maintenant en tout début de `deploy_folder_worker()` : elle rapporte le
diagnostic `gh`/git partagé (`check_gh_setup()`, jamais bloquant), exige
un jeton GitHub (`DEPLOY_PAT`, ou `gitcreds` en local — erreur explicite
sinon), puis vérifie que le secret `FTP_SERVER` est visible pour le
dépôt (au niveau du dépôt ou hérité d’un secret d’organisation) —
utilisé comme indicateur que le dépôt est autorisé à publier sur
l’infrastructure FTP de l’OFCE. Un secret `FTP_SERVER` confirmé absent
bloque le déploiement avec un message explicite ; un contrôle non
concluant (API GitHub injoignable) se contente d’un avertissement.

### `render_folder()` ne rend plus qu’un seul document, et ignore tout `_quarto.yml` préexistant

`render_folder_worker()` appelait
[`quarto::quarto_render()`](https://quarto-dev.github.io/quarto-r/reference/quarto_render.html)
sans restriction dans la copie temporaire du dossier : si celui-ci (ou
un `_extensions/` collecté au passage) contenait d’autres fichiers
`.qmd`/`.md` que le document visé, ils étaient rendus eux aussi —
travail inutile, et source d’échecs sur des documents sans rapport. Le
fichier à rendre (`index`) est désormais résolu par la nouvelle fonction
interne
[`adhoc_resolve_index()`](https://ofceweb.github.io/ofceweb/reference/adhoc_resolve_index.md),
dans l’ordre suivant : `index` fourni explicitement (ce que fait déjà
`render_folder_addin()` via le document actif) ; sinon
`index.qmd`/`index.md` s’il existe ; sinon le fichier `.qmd`/`.md` le
plus récemment modifié parmi les candidats trouvés directement dans le
dossier (un message informatif indique alors le choix retenu, et invite
à préciser `index` pour un autre résultat) — l’ancien comportement, qui
échouait dès que plusieurs candidats existaient sans `index` explicite,
est ainsi remplacé par un choix par défaut. Le `_quarto.yml` écrit dans
la copie temporaire restreint désormais le rendu à ce seul fichier via
`project.render`, et **tout `_quarto.yml` déjà présent dans le dossier
source est ignoré** (non fusionné) : une publication flash vise un
document unique, pas une configuration de projet multi-pages
préexistante — pour ce cas, utiliser
[`render_site()`](https://ofceweb.github.io/ofceweb/reference/render_site.md)/[`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md).

### Les addins ad-hoc (Publier/Rendre/Déployer) utilisent désormais le document actif, pas la racine du projet

`publish_folder_addin()`, `render_folder_addin()` et
`deploy_folder_addin()` (exposés dans le menu RStudio *Addins*)
résolvaient le dossier à publier via
[`rstudioapi::getActiveProject()`](https://rstudio.github.io/rstudioapi/reference/getActiveProject.html)
— c’est-à-dire la racine du projet RStudio ouvert, quel que soit le
document effectivement actif dans l’éditeur. Pour un projet contenant
plusieurs notes/documents ad-hoc, cela publiait systématiquement (ou
tentait de publier) tout le dépôt plutôt que le document en cours
d’édition. Les trois addins utilisent maintenant le contexte de
l’éditeur
([`rstudioapi::getSourceEditorContext()`](https://rstudio.github.io/rstudioapi/reference/rstudio-editors.html))
: le dossier publié est celui du document actif, et ce document sert
directement d’`index` (la boîte de dialogue de sélection de fichier a
été retirée, devenue inutile). Un document non enregistré, ou qui n’est
pas un fichier `.qmd`/`.md`, produit désormais une erreur explicite
plutôt qu’un comportement silencieusement incorrect.
`inst/rstudio/addins.dcf` a été mis à jour en conséquence (noms et
descriptions).

### Correction : `yaml_block_end()` sous-estimait les séquences dont le tiret est à la même colonne que la clé

YAML autorise deux styles pour une séquence de blocs : les éléments
`- ...` peuvent être indentés sous leur clé parente (style utilisé par
les gabarits du package, ex. `author:\n - name: ...`) ou écrits à la
**même** indentation que la clé elle-même (ex. `author:\n- name: ...`,
produit notamment par
[`yaml::write_yaml()`](https://yaml.r-lib.org/reference/write_yaml.html)).
`yaml_block_end()` — utilisée par
[`yaml_patch_block()`](https://ofceweb.github.io/ofceweb/reference/yaml_patch_block.md),
[`yaml_comment_out()`](https://ofceweb.github.io/ofceweb/reference/yaml_comment_out.md)
et donc par
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`update_navbar()`](https://ofceweb.github.io/ofceweb/reference/update_navbar.md)/etc.
pour localiser l’étendue d’une clé — ne reconnaissait que le premier
style : avec le second, elle considérait que le sous-arbre s’arrêtait
immédiatement après la ligne de la clé, ce qui pouvait corrompre le
`_quarto.yml` (doublons, YAML invalide) lors d’un remplacement. Les deux
styles sont désormais gérés correctement.

### `setup_wp()`/`setup_pb()` remontent un `author` trouvé dans `index.qmd` vers `_quarto.yml`

Si `index.qmd` porte une clé `author` (héritage d’un ancien gabarit, ou
ajout manuel),
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
la déplacent désormais vers `_quarto.yml` — remplaçant la valeur qui y
était déjà (probablement le placeholder du gabarit) — puis la commentent
dans `index.qmd`, avec un avertissement décrivant le déplacement.
`_quarto.yml` est désormais la seule source de vérité pour `author`. Si
`index.qmd` n’a pas de clé `author`, rien n’est modifié : le placeholder
(ou une valeur déjà correcte) côté `_quarto.yml` reste inchangé, sans
avertissement.

### `wp-typst` devient le moteur PDF par défaut pour les WP

Quand un nouveau document de travail (WP) n’a **ni** `wp-pdf` **ni**
`wp-typst` déjà déclaré dans `index.qmd`,
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
ajoute désormais `wp-typst` par défaut (au lieu de `wp-pdf`/LaTeX
auparavant) : Typst gère nativement les figures SVG, sans dépendance
externe à `rsvg-convert` ni risque de PDF volumineux si cet outil est
absent. Le gabarit `inst/setup_wp/index.qmd` (copié par
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
sur un tout nouveau dépôt) est mis à jour de la même façon — il
s’alignait déjà avec `pb-typst` pour les policy briefs. `wp-pdf` reste
pleinement disponible en le déclarant explicitement, et un
`wp-pdf`/`wp-typst` déjà présent n’est jamais remplacé. Les policy
briefs (PB) utilisaient déjà `pb-typst` par défaut — cette rupture
d’asymétrie entre WP et PB était non intentionnelle.

## ofceweb v1.0.0

### ⚠️ Rupture de compatibilité — API render/publish/deploy/check/registry simplifiée

Seuls cinq points d’entrée sont désormais exportés pour piloter le cycle
de vie d’un dépôt (rendu, publication, déploiement, diagnostic, demande
de numéro registre) :
**[`render()`](https://ofceweb.github.io/ofceweb/reference/render.md)**,
**[`publish()`](https://ofceweb.github.io/ofceweb/reference/publish.md)**,
**[`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md)**,
**[`check()`](https://ofceweb.github.io/ofceweb/reference/check.md)** et
**[`registry_request()`](https://ofceweb.github.io/ofceweb/reference/registry_request.md)**.
Chacun détecte automatiquement le type de dépôt (`wp`, `prev`, `pb`,
`ife`, `home`, `blog`, `site`, via
\[[`detect_repo_type()`](https://ofceweb.github.io/ofceweb/reference/detect_repo_type.md)\])
et appelle la fonction interne correspondante — un argument `type=`
explicite reste disponible pour forcer le type sans passer par la
détection.

**Rupture, sans période de dépréciation** : les fonctions spécifiques
par type ci-dessous ne sont plus exportées
([`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md),
[`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md),
[`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md),
[`render_ife()`](https://ofceweb.github.io/ofceweb/reference/render_ife.md),
[`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md),
[`render_site()`](https://ofceweb.github.io/ofceweb/reference/render_site.md),
[`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md),
[`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md),
[`publish_pb()`](https://ofceweb.github.io/ofceweb/reference/publish_pb.md),
[`publish_ife()`](https://ofceweb.github.io/ofceweb/reference/publish_ife.md),
[`publish_home()`](https://ofceweb.github.io/ofceweb/reference/publish_home.md),
`stage_site()` (renommée
[`publish_site()`](https://ofceweb.github.io/ofceweb/reference/publish_site.md)),
[`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md),
[`deploy_prev()`](https://ofceweb.github.io/ofceweb/reference/deploy_prev.md),
[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md),
[`deploy_site()`](https://ofceweb.github.io/ofceweb/reference/deploy_site.md),
[`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
[`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md),
[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md),
[`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md),
[`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md),
[`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md))
— les appeler via `ofceweb::` s’arrête désormais avec une erreur R
standard (“could not find function”). Migration :

| Avant | Après |
|----|----|
| [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md), [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md), [`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md), [`render_ife()`](https://ofceweb.github.io/ofceweb/reference/render_ife.md), [`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md), [`render_site()`](https://ofceweb.github.io/ofceweb/reference/render_site.md) | [`render()`](https://ofceweb.github.io/ofceweb/reference/render.md) |
| [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md), [`publish_pb()`](https://ofceweb.github.io/ofceweb/reference/publish_pb.md), [`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md), [`publish_ife()`](https://ofceweb.github.io/ofceweb/reference/publish_ife.md), [`publish_home()`](https://ofceweb.github.io/ofceweb/reference/publish_home.md), `stage_site()` | [`publish()`](https://ofceweb.github.io/ofceweb/reference/publish.md) |
| [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md), [`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md), [`deploy_prev()`](https://ofceweb.github.io/ofceweb/reference/deploy_prev.md), [`deploy_site()`](https://ofceweb.github.io/ofceweb/reference/deploy_site.md) | [`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md) |
| [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md), [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md), [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md) | [`check()`](https://ofceweb.github.io/ofceweb/reference/check.md) |
| [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md), [`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md) | [`registry_request()`](https://ofceweb.github.io/ofceweb/reference/registry_request.md) |

[`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)/[`publish_blog()`](https://ofceweb.github.io/ofceweb/reference/publish_blog.md)
restent exportées et inchangées — le blog est explicitement exclu de ce
round (sa logique de publication va évoluer séparément avec une future
fonctionnalité de soumission).
[`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md)
reste également exportée sous ce nom (distincte de
[`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md),
elle garde tout son sens dans le cycle de vie des prévisions).

Nouveautés permises par cette consolidation :

- **[`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md)**
  gagne des routes pour `ife` et `home`
  ([`deploy_ife()`](https://ofceweb.github.io/ofceweb/reference/deploy_ife.md)/
  [`deploy_home()`](https://ofceweb.github.io/ofceweb/reference/deploy_home.md),
  désormais des fonctions internes dédiées — auparavant, ce push vers
  `site-deploy` était fait par du code dupliqué directement dans
  [`render_ife()`](https://ofceweb.github.io/ofceweb/reference/render_ife.md)/[`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md)).
- **[`check()`](https://ofceweb.github.io/ofceweb/reference/check.md)**
  couvre `wp`/`prev`/`pb` ; pour `ife`/`home`/`site`/`blog`, qui n’ont
  pas (encore) de diagnostic par dépôt, elle échoue avec un message
  explicite plutôt que de chercher une fonction inexistante.
  [`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md)
  reste interne, appelée par
  [`submit_blog()`](https://ofceweb.github.io/ofceweb/reference/submit_blog.md)
  comme aujourd’hui — son diagnostic porte sur un post, pas sur la
  racine du dépôt, donc `check(type = "blog")` renvoie vers
  [`submit_blog()`](https://ofceweb.github.io/ofceweb/reference/submit_blog.md).
- **[`registry_request()`](https://ofceweb.github.io/ofceweb/reference/registry_request.md)**
  couvre `wp`/`pb` (les deux seuls types avec un registre central
  aujourd’hui) et échoue explicitement pour les autres types.
- [`detect_repo_type()`](https://ofceweb.github.io/ofceweb/reference/detect_repo_type.md)
  reconnaît un nouveau marqueur `ofce_home: true` dans `_quarto.yml`,
  qui rend le type `home` (jusqu’ici seulement accessible en appelant
  directement
  [`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md)/[`publish_home()`](https://ofceweb.github.io/ofceweb/reference/publish_home.md))
  atteignable par détection automatique.
- Pour `blog`/`ife`/`home`, qui ont chacun un unique dépôt canonique en
  pratique, le nom du dossier local est désormais vérifié
  (`webblog`/`ife_webhome`/`webhome`) avant tout rendu/publication/
  déploiement — un dépôt mal nommé arrête l’exécution avec un message
  explicite plutôt que l’ancien avertissement suivi d’une confirmation
  interactive
  ([`render_ife()`](https://ofceweb.github.io/ofceweb/reference/render_ife.md)/[`render_home()`](https://ofceweb.github.io/ofceweb/reference/render_home.md)),
  incompatible avec un usage non interactif (CI).

**Dépôts déjà déployés** : aucune action requise pour continuer à
fonctionner en CI au prochain run — mais pour profiter des workflows
GitHub Actions mis à jour (qui appellent désormais
[`ofceweb::render()`](https://ofceweb.github.io/ofceweb/reference/render.md)
plutôt que la fonction spécifique au type), il faut relancer
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/
[`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)/[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
une fois, qui rafraîchit les fichiers de workflow comme à chaque
exécution.

### Nouveau champ `stable_url`

- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  écrivent désormais aussi un champ `stable_url` de premier niveau dans
  `_quarto.yml`, en plus de `citation.url` (même valeur, sans le segment
  de version `/v{x}`) — pour les usages hors citation/PDF (bannière,
  meta sur la page rendue, etc.).
- Les posts de blog reçoivent le même champ `stable_url` (URL canonique
  du post, sans notion de version) dans le front matter de la copie
  rendue, à côté de `share$permalink`.

## ofceweb v0.10.13

### Nouvelle fonction `render_folder()` — publication rapide d’ad-hoc

Nouvelle fonctionnalité de publication légère pour partager du contenu
non-officiel (notes de travail, slides, brouillons de blog) sans passer
par le pipeline complet WP/PB/prévisions. Permet de désigner **n’importe
quel dossier** dans un dépôt git, de le rendre en tant que site Quarto
autonome, et de le déployer vers une URL privée et unique sous
`staging.ofce.fr`.

#### Public API

- **`render_folder(path, index, slug, progress, preview, as_job)`** —
  Rend un dossier arbitraire en tant que site Quarto dans un répertoire
  temporaire isolé, laissant un artifact `.site/` seul en place. Génère
  un slug déterministe basé sur le chemin relatif du dossier,
  auto-détecte le fichier index s’il n’existe qu’un seul `.qmd`/`.md`,
  injecte une bannière OFCE fixe dans chaque page HTML. Supporte
  l’exécution en arrière-plan via RStudio Jobs (`as_job = TRUE`) avec
  streaming d’erreur en direct et export du résultat vers
  `adhoc_last_render`.

- **`deploy_folder(path, slug, encrypt, progress, trigger, full_deploy, as_job)`**
  — Pousse le `.site/` déjà rendu vers une branche git et déclenche le
  déploiement FTP. Auto-installe le workflow
  `.github/workflows/ftp_deploy_profile.yml` si manquant (PR fallback
  sur les branches par défaut protégées). Nouveau paramètre `encrypt`
  pour la publication sans staticrypt, même si `STATICRYPT_PASSWORD` est
  configuré.

- **`preview_folder(path)`** — Lance un serveur live-reload local sur
  `.site/` via
  [`servr::httw()`](https://rdrr.io/pkg/servr/man/httd.html),
  réutilisable indépendamment de comment `.site/` a été produit.

#### Infrastructure

- Workflow `ftp_deploy_profile.yml` met à jour : support du marqueur
  `.no-staticrypt` pour l’opt-out de chiffrement au moment du
  déploiement.
- Dépôt : paramètre `rstudioapi` ajouté à `Suggests` pour la détection
  RStudio.
- `.gitignore` : ajout de `.site/` pour éviter les commits accidentels.

#### Design

- Rendu isolé : le dossier cible est copié dans un répertoire temporaire
  avant la configuration Quarto, jamais modifié in-place (sauf l’ajout
  de `.site/` final). Élimine les risques de collision avec les
  configurations parentes.
- Slug déterministe : basé sur le chemin relatif + CRC32 6-char, même
  slug = même URL à chaque republication. Persiste dans
  `.site/.adhoc-meta.json`.
- Extension auto-discovery : remonte l’arbre du dépôt pour collecter les
  répertoires `_extensions/` découverts (le plus proche gagne).
- Bannière OFCE : injecté en post-traitement HTML, indépendamment de la
  configuration Quarto (prise en charge revealjs, plain HTML, etc.).
- Jobs RStudio : erreurs entièrement streamées au pane Background Jobs +
  résumé exporté vers l’environnement global pour consultation
  ultérieure.

## ofceweb v0.10.12

### `annee` supprimé de la famille `pb_*` — numérotation PB strictement séquentielle

Contrairement aux WP (numérotés `{annee}/{wp}`), les policy briefs sont
numérotés de manière strictement séquentielle depuis l’origine,
indépendamment de l’année de publication (confirmé par le registre
central : les PB 140 à 152 couvrent 2025, 153 à 157 couvrent 2026, sans
redémarrage à 1 en 2026). Le champ `annee` n’avait donc aucune valeur
d’indexation pour les PB et a été retiré de l’ensemble du pipeline
`pb_*`.

- `site-path` / URLs : `{pb}[/vX]` au lieu de `{annee}/{pb}[/vX]` — ex.
  `www.ofce.fr/pb/153/` au lieu de `www.ofce.fr/pb/2026/153/`.
- `citation.issue` devient simplement `"{pb}"` (au lieu de
  `"{annee}-{pb}"`).
- PDF de sortie : `OFCEPB{pb}.pdf` (au lieu de
  `OFCEPB{annee}-{pb}.pdf`).
- Registre central : `pb/pb.json` remplace le sharding par année
  (`pb/{annee}.json` + `pb/index.json`) — fichier plat unique,
  numérotation auto = `max(pb existants) + 1` toutes années confondues.
  Migration des entrées existantes (140–157) effectuée via une PR contre
  `ofce/wp-registry`.
- Branches de demande d’enregistrement : `request/pb/{pb}` (au lieu de
  `request/pb/{annee}/{pb}`).
- [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  : n’exige/ne valide plus `annee` ; `site-path` attendu au format `N`
  ou `N/vX`.
- [`complete_pb_yaml()`](https://ofceweb.github.io/ofceweb/reference/complete_pb_yaml.md)
  : ne complète plus `annee`.
- [`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md)
  : perd l’argument `annee` ;
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md),
  [`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md),
  `push_pb_redirect()` ne lisent/écrivent plus `annee`.
- **Rupture de compatibilité** : un `_quarto.yml` PB existant avec
  `annee` résiduel n’est pas affecté (le champ est simplement ignoré) ;
  relancer
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  pour recalculer `site-path`/`citation.*` sur le nouveau format.

## ofceweb v0.10.11

### Nouvelle famille `pb_*` — policy briefs OFCE

Nouveau type de dépôt supporté, en plus des WP/prévisions/blog/sites :
les **policy briefs** (PB). Le patron suit celui déjà établi pour
`prev_*` et `wp_*` — duplication préfixée plutôt que paramétrisation
d’une fonction unique — et réutilise tous les helpers déjà génériques
([`site2branch()`](https://ofceweb.github.io/ofceweb/reference/site2branch.md),
`resolve_stage_target()`, `detect_gh_owner()`,
[`update_navbar()`](https://ofceweb.github.io/ofceweb/reference/update_navbar.md),
[`encrypt_site()`](https://ofceweb.github.io/ofceweb/reference/encrypt_site.md),
tous les `yaml_patch_*()`, etc.).

- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  — équivalent PB de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md).
  Copie les gabarits embarqués (`inst/setup_pb/`), installe l’extension
  Quarto `_extensions/ofce/pb` (formats `pb-html`/`pb-pdf`/`pb-typst`),
  pose le drapeau `ofce_pb: true`, calcule les champs dérivés
  (`site-url`, `site-path`, `citation.*`,
  `FTP_SERVER_DIR`/`FTP_STAGING_DIR`/`FTP_REDIRECT_DIR`) et synchronise
  `pb`/`annee`/`draft` depuis le registre central. Refuse un dépôt déjà
  marqué `ofce_wp`/`ofce_prev`, et réciproquement côté
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md).
- [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  — diagnostics bloquants/avertissements avant rendu (formats
  `pb-html` + `pb-pdf`/`pb-typst`, drapeau `ofce_pb`, cohérence
  `site-path`, etc.), équivalent PB de
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md).
- [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md)
  /
  [`publish_pb()`](https://ofceweb.github.io/ofceweb/reference/publish_pb.md)
  — orchestration du rendu
  ([`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  → nettoyage `_site/` → `quarto render` → sitemap →
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  → resynchronisation `FTP_SERVER_DIR`) et publication
  (resynchronisation du registre +
  [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md) +
  [`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)),
  équivalents PB de
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)/
  [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md).
- [`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  — routage identique à
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  selon `stage` (registre) et `stage-target` : publié → FTP production
  (`www.ofce.fr/pb/{annee}/{N}/`) + redirection stable
  (`push_pb_redirect()`, interne) ; sinon → FTP staging ou GitHub Pages
  selon `stage-target`/ propriétaire GitHub.
- [`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)
  — incrémente la version d’un PB versionné (`/vN`), équivalent PB de
  [`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md).
- [`rescan_pb()`](https://ofceweb.github.io/ofceweb/reference/rescan_pb.md)
  — alias de
  [`rescan_site()`](https://ofceweb.github.io/ofceweb/reference/rescan_site.md)
  pour les dépôts PB, équivalent PB de
  [`rescan_wp()`](https://ofceweb.github.io/ofceweb/reference/rescan_wp.md)
  (comportement identique, aucune logique PB-spécifique).
- [`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md)
  — ouvre une pull request proposant l’entrée `{annee, pb, source-repo}`
  pour le dépôt PB local. **Le registre est partagé avec les WP** : pas
  de dépôt `pb-registry` séparé — les entrées PB vivent dans le
  sous-dossier `pb/` d’`ofceweb/wp-registry` (`wp/` pour les WP), avec
  le même mécanisme d’auto-numérotation
  (`max(pb existants pour l'année) + 1`), la même gouvernance (branch
  protection + `CODEOWNERS` sur `wp-registry`), et le même filet de
  sécurité réseau que
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)/`sync_wp_registry_state()`
  (`sync_pb_registry_state()`, interne : une vérification impossible
  efface `pb`/`annee` et force `draft: true`, jamais traitée comme une
  confirmation implicite). Pour éviter toute collision de nom de branche
  avec
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  dans ce dépôt désormais partagé, les branches de demande PB sont
  préfixées : `request/pb/{annee}/{pb}` (WP : `request/{annee}/{wp}`).
- PDF de sortie : `OFCEPB{annee}-{pb}.pdf` (publié) / `OFCEPB-draft.pdf`
  (brouillon), par analogie avec `OFCEWP{annee}-{wp}.pdf`.
- Espace de noms disjoint du legacy `/pdf/pbrief/{annee}/` : le pipeline
  PB n’écrit jamais sous ce chemin, uniquement sous `pb/{annee}/{N}/` —
  aucune redirection ni migration n’est requise entre les deux.
- Nouvelle section *Policy briefs* dans la référence pkgdown, listant
  `setup_pb`, `check_pb`, `render_pb`, `publish_pb`, `deploy_pb`,
  `rescan_pb`, `pb_version_up` et `pb_registry_request`.

## ofceweb v0.10.10

- traite le cas de PR dupliquées

## ofceweb v0.10.9

### `sync_wp_registry_state()` : une vérification impossible efface `wp`/`annee` au lieu de les conserver

- Corrige un bug de conception dans `sync_wp_registry_state()` (partagée
  par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md))
  : lorsque le registre central (`ofceweb/wp-registry`) était
  inaccessible (réseau, `wp/index.json` introuvable), la fonction était
  **fail-soft** — elle laissait `draft`/`wp`/ `annee` inchangés dans
  `_quarto.yml`. Une vérification échouée était donc silencieusement
  traitée comme une confirmation implicite du statu quo, avec le risque
  qu’un WP publié sur un numéro jamais réellement revalidé (ex. numéro
  repris entre-temps par un autre dépôt) parte malgré tout en production
  au prochain
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md).
- En cas d’échec de consultation du registre, `sync_wp_registry_state()`
  efface désormais `wp`/`annee` de `_quarto.yml` et force `draft: true`
  — une vérification impossible n’est jamais traitée comme une
  publication confirmée. La fonction continue de signaler
  `network_error = TRUE` à ses appelant·e·s.
- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  répercute cet effacement sur les valeurs déjà lues en mémoire
  (site-path, `citation.*`, `FTP_SERVER_DIR` ne sont donc plus
  recalculés à partir de l’ancien numéro non revalidé) et avertit
  explicitement dans ce cas.
  [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)
  avertit de même et invite à relancer une fois le registre de nouveau
  accessible.

### `wp_registry_request()` : push direct sur `wp-registry` quand l’appelant·e y a déjà des droits d’écriture

- Corrige un bug dans
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  : la fonction échouait systématiquement
  (`"Le fork [...] n'est pas devenu disponible à temps"`, sans ouverture
  de PR) pour un token GitHub qui dispose déjà d’un accès en écriture
  sur `ofceweb/wp-registry` (ex. compte admin/maintainer du registre).
  GitHub refuse silencieusement de forker un dépôt vers un compte qui y
  a déjà accès en écriture : la demande de fork renvoie bien
  `202 Accepted`, mais le fork n’apparaît ensuite jamais, quel que soit
  le délai d’attente.
- [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  vérifie désormais les droits du token sur `registry_repo`
  (`GET /repos/{registry_repo}`, champ `permissions.push`) avant de
  recourir à un fork. Si l’accès en écriture est présent, la fonction
  travaille directement sur `registry_repo` : clonage direct (sans
  resynchronisation `upstream`), push de la branche
  `request/{annee}/{wp}` sur `registry_repo` lui-même, puis ouverture
  d’une pull request **intra-dépôt** (`head` = nom de branche seul).
- Pour tous les autres appelant·e·s (l’immense majorité, sans droit
  d’écriture sur `wp-registry`), le comportement est inchangé : flux par
  **fork personnel**, comme documenté précédemment.

### `stage-target: auto` persiste désormais tel quel dans `_quarto.yml`

- Corrige un bug dans
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  : `stage-target: auto` était résolu une fois pour toutes en
  `"gh-pages"` ou `"ftp"` selon le propriétaire GitHub *au moment de
  l’appel de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)*,
  puis cette valeur concrète était réécrite dans `_quarto.yml` —
  `"auto"` ne persistait donc jamais. Un transfert ultérieur du dépôt
  vers (ou hors de) l’organisation `ofce` n’était alors plus pris en
  compte sans relancer
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md).
- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  écrit désormais `"auto"` littéralement dans `_quarto.yml` lorsque
  c’est la valeur effective (par défaut pour un nouveau dépôt, ou déjà
  présente telle quelle dans un `_quarto.yml` existant) ; les valeurs
  explicites `"gh-pages"`/`"ftp"`/`"ofce"` restent, elles, écrites
  telles quelles (`"ofce"` normalisé en `"ftp"`).
- [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  réévalue maintenant `"auto"` à **chaque déploiement**, selon le
  propriétaire GitHub actuel du dépôt (nouvelle fonction interne
  partagée `detect_gh_owner()`) — au lieu de le lire comme une valeur
  déjà figée. Un transfert de propriété vers `ofce` (ou une
  fork/duplication vers un compte personnel) change donc la destination
  du déploiement dès le prochain
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md),
  sans repasser par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et sans modifier les workflows GitHub Actions.
- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  continue de calculer une valeur résolue concrète (`gh-pages`/`ftp`)
  pour ses propres besoins internes (URL de brouillon
  `website.site-url`, résumé affiché en console), mais celle-ci n’est
  jamais celle persistée dans `_quarto.yml` quand la valeur effective
  est `"auto"`.

## ofceweb v0.10.8

### `setup_wp()` : correction de l’URL GitHub Pages / `stage-target` sans remote

- Corrige un bug dans
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  : en l’absence de remote git `origin` (nouveau dépôt local, pas encore
  poussé), la fonction présumait silencieusement que le dépôt
  appartiendrait à l’organisation `ofce`. Deux conséquences erronées en
  découlaient :
  - `stage-target: auto` se résolvait à tort en `"ftp"` (staging OFCE)
    au lieu de `"gh-pages"`, pour n’importe quel nouveau dépôt local
    sans remote, qu’il soit destiné à `ofce` ou non ;
  - l’URL de brouillon `website.site-url` calculée pour `gh-pages` était
    fixée à `https://ofce.github.io/{repo}/`, ce qui est faux dès que le
    dépôt n’appartient pas à l’organisation OFCE.
- La résolution de repli utilise désormais le compte `gh` authentifié
  (`check_gh_login()`) comme meilleure estimation du propriétaire GitHub
  — au lieu de présumer `ofce`. Si ni remote ni compte `gh` authentifié
  ne sont disponibles, `website.site-url` n’est plus fabriquée à tort :
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  laisse le champ inchangé et affiche un avertissement invitant à
  relancer la fonction une fois un remote `origin` ajouté (ou
  `gh auth login` effectué).
- Pour rappel, la résolution `stage-target: "auto"` (`"ftp"` pour
  l’organisation `ofce`, `"gh-pages"` sinon), ainsi que l’alias hérité
  `"ofce"` pour `"ftp"`, existaient déjà (`resolve_stage_target()`) — ce
  correctif ne fait que réparer leur résolution en l’absence de remote,
  qui n’avait jusqu’ici aucune couverture de tests.

### `wp_registry_request()` : ouverture de PR via fork personnel

- [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  n’exige plus que l’auteur·e soit collaborateur·rice avec droit
  d’écriture sur `ofceweb/wp-registry` : la fonction crée (ou réutilise)
  désormais un **fork personnel** du registre sous le compte GitHub
  associé au token utilisé, y pousse la branche `request/{annee}/{wp}`,
  puis ouvre une pull request **cross-repo**
  (`head = "{login}:{branche}"`) contre `ofceweb/wp-registry`.
  Auparavant, la fonction poussait directement sur
  `ofceweb/wp-registry`, ce qui échouait (`git push`, code 128 — *not
  allowed to push*) pour tout·e auteur·e membre de l’organisation `ofce`
  mais non ajouté·e comme collaborateur·rice sur le dépôt registre.
- Ce changement aligne le comportement de la fonction sur le modèle de
  gouvernance documenté (`note-equipe-publication-wp.md`) : seule la
  **fusion** d’une PR dans `wp-registry` doit être protégée (branch
  protection + `CODEOWNERS`), pas l’ouverture d’une PR.
- Le login GitHub associé au token (`DEPLOY_PAT` ou identifiants
  `gitcreds`) devient obligatoire pour ouvrir une PR (le fork vit sous
  ce compte) ; il reste optionnel en mode `dry_run`, qui ne fait aucun
  appel réseau vers le fork.
- La sortie (`stdout`/`stderr`) de l’étape `git push` est désormais
  capturée et affichée en cas d’échec, au lieu d’être silencieusement
  ignorée — pour diagnostiquer plus facilement une future erreur de
  push.
- Documentation : nouvelle section `@details` dans
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  décrivant le flux fork → push → PR cross-repo, et paragraphe
  correspondant ajouté à la vignette `working-papers.Rmd`.

## ofceweb v0.10.7

### Compteur de déploiement dans le bandeau « Version préliminaire »

- Les workflows de staging (`ftp_deploy_staging.yml` pour les
  prévisions, `ftp_stage.yml` pour les WPs) écrivent désormais
  `push-count.json` (`{"count": <github.run_number>, ...}`) à la racine
  du site déployé, à chaque exécution.
- Le bandeau « Version préliminaire ($`version`$) » (extensions `ofce`
  et `wp` de `ofce-quarto-extensions`) lit ce fichier côté client et
  complète le bandeau avec « · déploiement n°N » — sans changer le
  numéro de `version` ni le `site-path` (l’URL staging reste stable).
  Absent du fichier (ex. pages publiées, pas de bandeau), le bandeau
  reste inchangé.
- Nécessite une mise à jour des extensions Quarto OFCE
  (`ofce::setup_quarto()` / relancer
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)/[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md))
  et un nouveau rendu pour prendre effet.

### Redirection stable pour les prévisions en staging

- Nouvelle fonction
  [`push_prev_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_staging_redirect.md)
  : génère et déploie une page de redirection stable pour les prévisions
  en staging (`staging.ofce.fr/{prev_id}/`), analogues aux redirections
  existantes pour les WP en publication (`www.ofce.fr/wp/{annee}/{wp}/`)
  et les prévisions publiées (`www.ofce.fr/prev/derniere/`). Cela permet
  une URL stable quand plusieurs versions de la prévision existent en
  staging (v0, v1, v2, …), toujours pointant vers la dernière.
- Nouveau workflow `ftp_redirect_staging.yml` : déploie la redirection
  staging via FTP sur la branche `site-staging-redirect` (séparée du
  contenu en `site-staging`).
- [`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md)
  appelle automatiquement
  [`push_prev_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_staging_redirect.md)
  après déploiement (paramètre `trigger_staging_redirect = TRUE`), sauf
  si l’utilisateur passe `FALSE`. Cela maintient l’URL stable à jour
  sans manipulation manuelle.
- Mise à jour de `AGENTS.md` : documentation de
  `FTP_STAGING_REDIRECT_DIR`, branche `site-staging-redirect` et
  architecture des redirections staging.

### Correctif : redirection staging auto-référente + URL doublée sur dépôts non migrés

- [`push_prev_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_staging_redirect.md)
  générait une page de redirection auto-référente : la cible du
  méta-refresh/lien était calculée comme le répertoire **parent**
  (`/prev2609/`), identique à l’emplacement de la page de redirection
  elle-même — la redirection ne menait donc jamais à la version publiée.
  Corrigé pour utiliser une cible **relative** vers le sous-dossier de
  version (`v{N}/`, comme pour les WP via
  [`push_wp_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_redirect.md)),
  l’URL canonique restant absolue
  (`https://staging.ofce.fr/{prev_id}/v{N}/`).
- [`push_prev_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_staging_redirect.md)
  et le message affiché par
  [`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md)
  tolèrent désormais un préfixe `staging/` périmé dans `site-path` de
  `_quarto-staging.yml` (dépôts non re-migrés depuis le renommage de
  domaine en v0.10.5, cf. plus bas) : le préfixe est ignoré pour le
  calcul de l’URL (au lieu de produire
  `staging.ofce.fr/staging/{prev_id}/...`), avec un avertissement
  invitant à relancer
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  pour corriger le fichier de façon permanente.
  [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  continue de signaler ce préfixe comme une erreur bloquante
  (`staging/site-path`).

## ofceweb v0.10.5

### Domaine de staging OFCE renommé en `staging.ofce.fr`

- L’URL publique de l’espace de staging FTP OFCE change de
  `www.ofce.fr/staging/{repo}/{version}/` à
  `staging.ofce.fr/{repo}/{version}/` (le segment `staging/` est absorbé
  par le sous-domaine). Impacte les WP en brouillon avec
  `stage-target: "ftp"`
  ([`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md),
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md))
  et les prévisions en staging
  ([`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
  [`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md)/[`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md),
  [`prev_version_up()`](https://ofceweb.github.io/ofceweb/reference/prev_version_up.md)).
- Pour les prévisions, `website.site-path` de `_quarto-staging.yml` perd
  son préfixe `staging/` (`prev{YYMM}/v{N}` au lieu de
  `staging/prev{YYMM}/v{N}`) et `website.site-url` est désormais
  explicitement fixé à `https://staging.ofce.fr/` (auparavant hérité du
  `site-url` partagé avec le profil `publish`).
  [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  valide ces deux champs en conséquence (nouvelle vérification
  `staging/site-url`, regex `site-path` mise à jour). Le chemin FTP
  effectif (`FTP_STAGING_DIR`, chroot `www/staging/{repo}/{version}/`)
  est inchangé — seule l’URL publique bouge.
- correction incidente de
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md)
  : l’URL de staging calculée pour le `manifest.json` utilisait par
  erreur `www.ofce.fr/stage/wp/{repo}/` (incohérent avec le reste du
  package) — désormais alignée sur `staging.ofce.fr/{repo}/{version}/`.

## ofceweb v0.10.4

### `render_site()` / `render_wp()` — suppression du patch des hashes Bootstrap

- Suppression de l’étape `patch_sitelibs_hashes()` (renommage des
  fichiers hashés de `_site/site_libs/` vers des noms stables et
  réécriture des références HTML correspondantes) dans
  [`render_site()`](https://ofceweb.github.io/ofceweb/reference/render_site.md)
  et
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  : ce patch provoquait un bug pernicieux et n’est plus nécessaire.
  [`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md)
  n’a jamais eu cette étape. La vignette
  `build-a-site.Rmd`/`working-papers.Rmd` et `work/setup_site.md` sont
  mis à jour en conséquence.

### `setup_wp()` — suppression des arguments `wp`/`annee`/`website_title`

- `wp` et `annee` ne sont plus des arguments de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  : ils sont désormais toujours lus depuis un `_quarto.yml` existant, ou
  écrasés par une entrée confirmée du registre central
  (`ofceweb/wp-registry`), jamais choisis librement par l’appelant. Pour
  changer le numéro d’un WP déjà publié, éditer directement
  `_quarto.yml` (ou passer par le registre).
- `website_title` disparaît également : le titre affiché dans le résumé
  de fin d’appel est toujours déduit de `index.qmd` (ou du nom du dépôt
  GitHub), comme c’était déjà le cas par défaut.

## ofceweb v0.10.3

### Consultation du registre central déplacée de `render_wp()` vers `setup_wp()`/`publish_wp()`

- La consultation d’`ofceweb/wp-registry` et la synchronisation de
  `draft`/`wp`/`annee` dans `_quarto.yml` (auparavant faites dans
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md),
  juste avant le rendu) sont désormais faites par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  — `_quarto.yml` est donc déjà correct et cohérent (`draft`, `wp`,
  `annee`, `site-path`, `citation.*`) juste après
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  sans attendre un rendu. Logique extraite dans le helper interne
  partagé `sync_wp_registry_state()` (`R/wp_registry_sync.R`).

- [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)
  rafraîchit à nouveau l’état du registre juste avant d’appeler
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md),
  pour rattraper un enregistrement survenu depuis le dernier
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  (PR `wp-registry` fusionnée). Ce rafraîchissement ne recalcule que
  `draft`/`wp`/`annee` ; si le numéro WP change à cette étape, un
  avertissement invite à relancer
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  pour recalculer les champs dérivés (`site-path`, `citation.*`,
  `FTP_SERVER_DIR`).

- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  ne consulte plus le registre : il lit `draft` directement dans
  `_quarto.yml` (déjà synchronisé par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/
  [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)),
  ce qui le rend plus rapide et indépendant du réseau — mais un
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  isolé (sans
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/
  [`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)
  récent) ne détecte plus un changement d’état du registre.

- **Priorité** : quand le dépôt a une entrée confirmée dans le registre,
  celle-ci l’emporte toujours sur les arguments `wp=`/`annee=` passés à
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md).
  Ces arguments ne restent utiles que pour un dépôt pas encore
  enregistré.

- **Comportement changé en cas d’échec réseau** : auparavant, un
  registre inaccessible forçait `draft: true` et effaçait `wp`/`annee` —
  même pour un WP déjà publié. La consultation est désormais fail-soft :
  en cas d’échec, `draft`/`wp`/`annee` restent inchangés dans
  `_quarto.yml`, avec un avertissement invitant à réessayer.

### `render_prev()` / `setup_prev()` — alignement sur le pattern `wp`

- Paramètre `check_repo` supprimé de
  [`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md),
  [`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md),
  [`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md)
  et `render_prev_publish()` (et l’appel à `check_repo_status()`) : le
  rendu Quarto ne dépend pas de l’état du dépôt git, comme pour
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md).

- Nouveau diagnostic de connexion GitHub (`gh::gh("GET /user")`,
  factorisé dans le helper interne `check_gh_login()` partagé avec
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md))
  : appelé désormais par
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
  [`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md)
  et
  [`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md)
  pour avertir tôt si l’utilisateur n’est pas authentifié auprès de
  GitHub (opérations staging/registry indisponibles sans connexion).

- [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  : même diagnostic `gh:login` que
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  (même helper `check_gh_login()`), pour une parité complète des
  vérifications wp / prev.

### Bandeau « Version provisoire » — persistance de `draft`

- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  : l’état `stage` déterminé depuis le registre central n’est plus
  injecté comme métadonnée éphémère à
  `quarto::quarto_render(metadata = list(stage = stage))`, mais persisté
  comme clé `draft` dans `_quarto.yml` avant le rendu — lue comme
  n’importe quelle autre métadonnée par les extensions
  `ofce-quarto-extensions` pour afficher le bandeau « Version provisoire
  — non publiée » dans le HTML, le PDF et le Typst produits. Le gabarit
  `inst/setup_wp/_quarto.yml` déclare désormais `draft: true` par
  défaut.

- [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  : même bandeau pour les prévisions, mais porté statiquement par les
  profils plutôt que calculé dynamiquement — les gabarits
  `inst/setup_prev/_quarto-staging.yml` et `_quarto-publish.yml`
  déclarent respectivement `draft: true` et `draft: false`.

### `project.type` et registre central

- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  forçait `project.type: website` au lieu de
  `project.type: ofce-website` (gabarit `inst/setup_wp/_quarto.yml`
  inclus) — corrigé.
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  gagne un nouveau diagnostic `project.type` (warning si la valeur
  diffère de `ofce-website`, suggérant de relancer
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)),
  identique à celui déjà présent dans
  [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md).

- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  synchronise désormais automatiquement `wp`/`annee` dans `_quarto.yml`
  d’après l’entrée trouvée dans le registre central
  (`ofceweb/wp-registry`) : écrits depuis l’entrée quand le dépôt est
  enregistré, effacés sinon (registre inaccessible ou dépôt non
  enregistré). Ces clés ne sont plus jamais laissées à la charge de
  l’auteur·e — leur absence dans `_quarto.yml` signale sans ambiguïté
  l’état staging. Corrige au passage un contrôle de la synchronisation
  `FTP_SERVER_DIR` qui relisait la valeur de `wp` d’avant cette
  synchronisation.

- [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  : le contrôle de l’organisation du dépôt (`ofce`) était sensible à la
  casse et rejetait un remote orthographié `OFCE/...` — comparaison
  désormais insensible à la casse
  ([`tolower()`](https://rdrr.io/r/base/chartr.html)). L’entrée JSON
  proposée pour la pull request s’affichait aussi mal (les accolades
  littérales du JSON pretty-printé étaient interprétées comme des
  expressions glue par
  [`cli::cli_text()`](https://cli.r-lib.org/reference/cli_text.html)) —
  remplacé par
  [`cli::cli_verbatim()`](https://cli.r-lib.org/reference/cli_verbatim.html).

### `website.draft-mode` — toujours resynchronisé

- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  et
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  forcent désormais `website.draft-mode` à chaque appel, même sur un
  `_quarto.yml` existant créé avant l’introduction de cette clé :
  `"visible"` pour les WPs et les prévisions, `"gone"` pour les sites
  génériques.

### `website.title` — clé supprimée

- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  n’écrivent plus jamais la clé `website.title` dans `_quarto.yml` (le
  titre calculé depuis `website_title`/`index.qmd`/nom du dépôt ne sert
  plus qu’au résumé affiché en fin d’appel). Le gabarit
  `inst/setup_prev/_quarto.yml` et `inst/setup_site/_quarto.yml`, qui la
  codaient en dur, sont aussi corrigés (`inst/setup_wp/_quarto.yml` ne
  l’avait jamais eue).

- [`update_navbar()`](https://ofceweb.github.io/ofceweb/reference/update_navbar.md)
  supprime désormais `website.title` si la clé est encore présente
  (dépôt initialisé avant ce changement), en plus de synchroniser les
  menus depuis `navbar.yml`.

- `site_redirect.R` : la page de redirection utilisait `website.title`
  comme titre HTML ; retombe désormais sur la clé `title` de premier
  niveau en priorité (présente pour les WPs), avec `website.title` en
  second repli pour les dépôts pas encore nettoyés par
  [`update_navbar()`](https://ofceweb.github.io/ofceweb/reference/update_navbar.md).

### Workflows de staging — corrections

- `ftp_deploy_staging.yml` (gabarit `setup_prev`) : le secret GitHub
  Actions utilisé pour l’utilisateur FTP de staging était mal nommé
  (`STAGING_USERNAME` au lieu de `STAGING_USER`), provoquant l’échec de
  l’authentification FTP en CI. Corrigé.

- `ftp_deploy_staging.yml` (gabarit `setup_prev`) et `ftp_stage.yml`
  (gabarit `setup_wp`) : la commande `staticrypt` ciblait `./` (le
  dossier courant lui-même) au lieu de `./*` (son contenu). Corrigé.

### `setup_wp()` / `setup_prev()` — workflows toujours mis à jour

- Workflows GitHub Actions (`.github/workflows/`) : changement de
  politique. Auparavant,
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  ne créait les workflows que s’ils n’existaient pas ;
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  les remplaçait toujours. Désormais les deux fonctions **forcent la
  mise à jour** à chaque appel. Les workflows sont la source de vérité
  du package et ne doivent pas être modifiés manuellement. Cela garantit
  que les corrections et améliorations de templates (comme le fix
  `STAGING_USERNAME` → `STAGING_USER` ci-dessus) sont propagées
  automatiquement à l’appel suivant de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  ou
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md).

- Docstring de
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  clarifiée : explique désormais que les fichiers utilisateur (`.qmd`,
  YAML) sont non-destructifs, mais les workflows (gabarits du package)
  sont toujours remplacés.

### divers

- plus d’appel à
  [`future::plan()`](https://future.futureverse.org/reference/plan.html)
  dans
  [`render()`](https://ofceweb.github.io/ofceweb/reference/render.md)

## ofceweb v0.10.0

### Registre central — nouvelle disposition `wp/` (restructuration en 3 étapes)

`ofceweb/wp-registry` a été restructuré : `registry.json` (racine, un
seul fichier) devient `wp/index.json` (liste des années) +
`wp/{annee}.json` (un fichier par année), en préparation de futurs
registres pour d’autres types de documents (`prev/`, `rapports/`, …).
Cette version est l’**étape 2/3** de la migration (voir PR
[\#7](https://github.com/ofceweb/wp-registry/pull/7) pour l’étape 1) :
[`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
et
[`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
lisent désormais exclusivement `wp/*.json`.

- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  : la consultation du registre télécharge `wp/index.json`, puis chaque
  `wp/{année}.json` listé, et fusionne les entrées obtenues (au lieu de
  télécharger un unique `registry.json`). Une année individuellement
  illisible est ignorée avec un avertissement, sans bloquer la recherche
  dans les autres années. Le repli sûr en cas de registre inaccessible
  (`stage = TRUE`) est inchangé.

- [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  : l’auto-numérotation et la vérification de collision ne lisent plus
  que `wp/{annee}.json` (au lieu de tout le registre). Si c’est la
  première demande pour une année donnée (fichier absent), la fonction
  crée `wp/{annee}.json` **et** met à jour `wp/index.json` dans le même
  commit, pour que
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  sache immédiatement aller le chercher.

- Le champ `annee` est conservé dans chaque entrée malgré la redondance
  avec le nom de fichier (une entrée copiée ou affichée isolément reste
  ainsi auto-suffisante) ; la CI de `wp-registry` vérifie cette
  cohérence.

- **Avertissement pour les versions antérieures d’`ofceweb`** : à
  l’issue de l’étape 3 (suppression de
  `registry.json`/`registry.schema.json` à la racine de `wp-registry`),
  toute version d’`ofceweb` antérieure à `0.10.0` ne trouvera plus le
  registre et basculera silencieusement en `stage = TRUE` — un WP déjà
  publié réafficherait alors le bandeau « Version provisoire »
  (comportement de repli sûr mais inattendu pour un document déjà
  publié). Mettre à jour `ofceweb` avant que l’étape 3 ne soit
  fusionnée.

## ofceweb v0.9.4

### `setup_wp()` — refonte du routage et des URLs

- Nouveau paramètre `stage_target` (`"gh-pages"` ou `"ftp"`) et nouvelle
  clé YAML `stage-target` : source de vérité pour la destination de
  déploiement des WPs non encore publiés. Valeur par défaut `gh-pages`
  dans le gabarit.
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  force-patche `stage-target` à chaque appel (comme `ofce_wp`).

- `website.site-url` désormais toujours recalculé selon la cible
  effective : `https://www.ofce.fr/` (WP publié),
  `https://{org}.github.io/{repo}/` (brouillon gh-pages),
  `https://www.ofce.fr/staging/{repo}/[{version}/]` (staging FTP). Le
  champ `website.site-path` est supprimé pour les brouillons.

- `website.repo-url` désormais toujours force-patché depuis le remote
  git (`gh_org`/`repo_name`), sans condition sur la présence du remote.

- `project.type: website` désormais toujours forcé (comme
  `ofce_wp: true`).

- Gabarit `_quarto.yml` : section `navbar` supprimée (gérée par
  [`update_navbar()`](https://ofceweb.github.io/ofceweb/reference/update_navbar.md))
  ; `stage-target: gh-pages` ajouté dans la section éditable.

### `check_wp()` — vérification de la connexion GitHub

- Nouveau diagnostic `gh:login` : appelle `gh::gh("GET /user")` et
  affiche le login GitHub de l’utilisateur (`ok`) ou un avertissement
  non bloquant si aucune authentification n’est détectée (`warning`).
  Les opérations staging et registry sont indisponibles sans connexion.

### `render_wp()` — simplification

- Paramètre `check_repo` supprimé (et l’appel à `check_repo_status()`) :
  le rendu Quarto ne dépend pas de l’état du dépôt git.

- Avertissement « dépôt sous {owner}, pas sous ofce » supprimé (couvert
  par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)).

- `git_status()` supprimé de la fin de la fonction ; retour
  `invisible(NULL)` à la place de `invisible(status)`.

### `deploy_wp()` — routage depuis le YAML

- Paramètre `target` supprimé. La cible effective est lue depuis
  `yml[["stage-target"]]` (avec fallback `"gh-pages"`). Le registre
  central reste prioritaire : `stage = FALSE` → FTP production quoi
  qu’il arrive.

- URL de staging corrigée :
  `https://www.ofce.fr/staging/{repo}/{version}/` (était `stage/wp/`,
  sans `index.html`).

- URL de production : `index.html` supprimé, zéro-padding (`%03d`)
  supprimé.

### FTP staging — chemin simplifié

- `FTP_STAGING_DIR` passe de `stage/wp/{repo}/{version}/` à
  `{repo}/{version}/`. L’utilisateur FTP de staging a un chroot sur
  `www/staging/` — chemin effectif inchangé sur le serveur
  (`www/staging/{repo}/{version}/`).

- Message de résumé
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  : affiche désormais l’URL publique complète
  `https://www.ofce.fr/staging/{staging_dir}` plutôt que la variable
  brute.

## ofceweb v0.9.3

### Registre central WP (`ofceweb/wp-registry`) — nouveau

Nouveau mécanisme d’autorisation de publication : un dépôt doit être
enregistré dans le registre central avant de pouvoir publier sur le
chemin FTP numéroté. Cela ferme deux failles de sécurité de la Phase 1
(contournement via `custom_version`, absence d’autorisation préalable).

- [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  — nouvelle fonction exportée. Résout `{annee, wp, source-repo}` pour
  le dépôt local, vérifie l’organisation (`ofce` requis), auto-numérote
  le WP si `wp = NULL` (max existant + 1 pour l’année, tous types
  confondus), contrôle les collisions si `wp` est fourni explicitement,
  résout `contact` depuis `git config user.email`, clone
  `ofceweb/wp-registry`, pousse une branche `request/{annee}/{wp}` et
  ouvre une PR via l’API GitHub. Fire-and-forget : un·e admin fusionne
  la PR, puis
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  détecte automatiquement l’enregistrement. Paramètre `dry_run` pour
  inspecter l’entrée sans ouvrir de PR.

- [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  — nouvelle étape 2.5 : consultation du registre central avant le rendu
  Quarto. Détermine `stage = TRUE` (dépôt non encore enregistré →
  staging FTP) ou `stage = FALSE` (enregistré → publication numérotée).
  Injecte `stage` comme métadonnée Quarto (pour le banner « Version
  provisoire » dans les extensions `ofce-quarto-extensions`). Passe
  `stage` à
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md).
  Synchronise `FTP_SERVER_DIR` uniquement si `stage = FALSE`. Affiche
  une notice si le dépôt n’est pas sous l’organisation `ofce`.

- [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md)
  — nouveau paramètre `stage` (défaut `NULL` pour la
  rétrocompatibilité). Écrit le champ `stage` dans `manifest.json`.
  Adapte le champ `url` : URL FTP production (`stage = FALSE`), URL FTP
  staging `stage/wp/{repo}/{version}/` (`stage = TRUE`), URL GitHub
  Pages (`stage = NULL` sans `wp`).

- [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  — routage à trois branches basé sur `manifest$stage` : `FALSE` → FTP
  production (`ftp_deploy.yml`, branche `site-deploy`, inchangé) ;
  `TRUE` → FTP staging (`ftp_stage.yml`, branche `site-staging`,
  nouveau) ; `NULL` → GitHub Pages (`quarto publish gh-pages`,
  inchangé). Affiche une suggestion
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  si le manifeste est présent mais sans champ `stage`.

### Staging FTP versionnée (nouveau)

- `inst/setup_wp/workflows/ftp_stage.yml` — nouveau workflow copié par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md).
  Déclenché sur push vers `site-staging` ou `workflow_dispatch`. Utilise
  les secrets `STAGING_USERNAME` / `STAGING_PASSWORD` (chroot `stage/`
  côté serveur FTP — aucun risque d’écriture sur les chemins de
  production) et la variable `FTP_STAGING_DIR`. Chiffrement staticrypt
  optionnel. Conserve l’état FTP incrémental sur la branche
  `site-staging`.

- [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  — nouvelle section 12b : positionne toujours la variable GitHub
  `FTP_STAGING_DIR` à `stage/wp/{repo}/{version}/`, indépendamment du
  numéro WP. Affiche une notice informative si le dépôt n’est pas sous
  l’organisation `ofce` (le rendu fonctionne, mais la publication FTP
  sera bloquée).

### Documentation

- La vignette `vignettes/working-papers.Rmd` doit être mise à jour pour
  décrire le nouveau flux de publication :
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  → approbation admin →
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)
  (détecte l’enregistrement) →
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  (route automatiquement vers staging ou production). Le fonctionnement
  en deux temps (staging FTP avant numérotation définitive) et les URLs
  de staging (`stage/wp/{repo}/{version}/`) doivent y être documentés.

### Contrôles et diagnostics

- [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  — suppression du contrôle d’appartenance à l’organisation `ofce`
  (redondant : l’enregistrement dans le registre implique une
  vérification admin, et l’absence des secrets FTP bloque naturellement
  la publication hors `ofce`).
- [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  — le champ `citation` n’est plus un bloquant. En mode staging (`wp`
  absent), le contrôle est ignoré entièrement. Quand `wp` est présent,
  l’absence de `citation` génère un avertissement (relancer
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md))
  mais ne bloque pas le rendu — `citation` est calculé automatiquement
  par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  dès que `annee`/`wp` sont fournis.
- [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  — tous les contrôles de `site-path` (absence, format incorrect,
  incohérence avec `annee`, incohérence avec `wp`, incohérence avec
  `version`) passent de `"error"` à `"warning"`. `site-path` est
  entièrement dérivé par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  à partir de `annee` et `wp` — toute incohérence se corrige en
  relançant
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
  jamais en bloquant le rendu.
- [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  — `annee` et `wp` absents passent de `"error"` à `"warning"`. `annee`
  est calculé par
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  (année courante par défaut) ; `wp` est attribué par le registre
  central après
  [`wp_registry_request()`](https://ofceweb.github.io/ofceweb/reference/wp_registry_request.md)
  — son absence est le cas normal en phase de staging. Un WP sans numéro
  peut désormais se rendre sans blocage.
- `check_repo_status()` — nouveau paramètre `timeout` (défaut : 10 s).
  Le `git fetch` tourne désormais dans un sous-processus `callr` afin
  que le délai soit respecté sur toutes les plateformes (Windows
  inclus). Si GitHub ne répond pas dans le délai imparti, la
  vérification est silencieusement ignorée avec un avertissement plutôt
  que de bloquer indéfiniment le rendu.

## ofceweb v0.5.6

- Ajout d’une CI qui fait le rendu et qui envoie sur le FTP de l’OFCE
- Appliquée aux WP et aux sites

## ofceweb v0.5.5

- Nouvelle stratégie commune pour l’encryption : l’encryption est faite
  pour le staging uniquement, à condition que le secret
  STATICRYPT_PASSWORD soit défini. L’encryption est faite par
  github.com (CI) juste avant d’envoyer en FTP.
- Cette stratégie sera la même pour tous les types de documents.
- La redirection éventuelle est aussi ajoutée à la fin du process de
  rendu (que ce soit en local ou sur la CI).

## ofceweb v0.5.4

- [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  est aligné sur
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  pour plus de cohérence
- workflow `render-deploy` (peut être lancé sur un push)
- redirection pour une url stable dans le cas de versions
  (staging/*site*/ renvoie vers staging/*site*/vx)

## ofceweb v0.5.3

- la fonction `preview_qmd` permet la prévisualisation du qmd actif.
  Pratique non ?

## ofceweb v0.5.2

- Corrections de bugs pour la prévision, nettoyage des paramètres (dont
  `profile`).
- profils génériques (ie `review`) en plus de `publish`et `staging`
  déployés sur staging et cryptés avec ALT_STATICRYPT_PASSWORD u
- Documentation mise à jour pour la prévision, avec une vignette

## ofceweb v0.5.1

- protection ajoutée à
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  et
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  pour ne pas faire le setup si le dossier est autre chose.

## ofceweb v0.5.0

### Suite de fonctions prévision (nouveau)

- [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  — initialise un dépôt de prévision : copie les gabarits
  (`_quarto.yml`, profils staging/publish, `.qmd`, scripts
  `data_pays/`), installe les extensions Quarto depuis `inst/share/`,
  configure les variables GitHub Actions `FTP_STAGING_DIR` /
  `FTP_PUBLISH_DIR`, met à jour `.gitignore`. Détecte et corrige
  automatiquement `project.type: website` → `ofce-website`. Déduit
  `prev`, `annee` et `mois` du nom du dossier (`prev{YY}0{3|9}`).
- [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  — valide la configuration d’un dépôt (12 contrôles : nom du dossier,
  sous-dossiers, champs YAML, cohérence des `site-path`, présence des
  workflows, variables et secret GitHub).
- `render_prev(profile)` — rendu Quarto pur avec profil `"staging"`
  (défaut) ou `"publish"`. Le chiffrement est appliqué en CI, pas
  localement.
- [`stage_prev()`](https://ofceweb.github.io/ofceweb/reference/stage_prev.md)
  — `render_prev("staging")` + push `_site_staging/` vers la branche
  `site-staging` (en clair ; le workflow CI chiffre avant FTP).
- [`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md)
  — `render_prev("publish")` + push `_site_publish/` vers
  `site-publish`.
- `deploy_prev(target)` — déploiement seul (sans rendu), staging ou
  publish.
- [`site2staging()`](https://ofceweb.github.io/ofceweb/reference/site2staging.md)
  — wrapper de
  [`site2branch()`](https://ofceweb.github.io/ofceweb/reference/site2branch.md)
  pour la branche `site-staging`.
- [`prev_version_up()`](https://ofceweb.github.io/ofceweb/reference/prev_version_up.md)
  — incrémente la version staging dans `_quarto-staging.yml` et met à
  jour `FTP_STAGING_DIR`.
- `render_prev_publish()` — dépréciée, redirige vers
  [`publish_prev()`](https://ofceweb.github.io/ofceweb/reference/publish_prev.md).

### Templates et ressources

- `inst/setup_prev/` : gabarits YAML (`_quarto.yml` avec
  `type: ofce-website`, profils staging/publish), 23 fichiers `.qmd`,
  scripts `data_pays/` (`data_pays.R`, `tab_synthese.R`, `data_vars.R`,
  `graphiques.R`), workflows GitHub Actions (`ftp_deploy_staging.yml`
  avec chiffrement staticrypt, `ftp_deploy_publish.yml`).
- `inst/share/_extensions/` : ajout des extensions `ofce/ofce` (format
  `ofce-html`), `crossref-listings`, `mcanouil/iconify`,
  `pandoc-ext/section-bibliographies`.
- `inst/share/www/` : ajout de `ofce_banner_alt2.png`, `webex.css`,
  `webex.js`.

### Corrections

- `render_wp.R` : correction d’un bug où le chiffrement
  `encrypt_site: true` n’était pas appliqué lors du rendu local.
- plus d’utilisation de “/tmp” mais
  [`tempdir()`](https://rdrr.io/r/base/tempfile.html) à la place pour
  éviter un bug possible sur windows
- NAMESPACE mis à jour avec les 9 nouvelles exportations.

## ofceweb v0.4.1

- divers bugs dans les fonctions pour les documents de travail corrigés

## ofceweb v0.4.0

- fonctions pour les documents de travail
- documentation du package et site associé
- NEWS dans le repo !

# Décrire une publication en PDF seul

Une publication entre dans la base des contenus quand son manifeste est
publié en ligne et déclaré dans
[`ofceweb/contentdb`](https://github.com/ofceweb/contentdb). Un document
de travail ou un policy brief rédigé avec Quarto écrit et déclare son
manifeste de lui-même au déploiement. Une publication qui n’existe qu’en
PDF n’a pas ce pipeline : cet article dit comment écrire son manifeste à
la main, où le publier, et comment le déclarer.

## À qui sert cette procédure

- **Les études et rapports**, toujours diffusés en PDF.
- **Les archives de l’OFCE** (anciens documents de travail, policy
  briefs, numéros et articles de la Revue, rapports), dont les
  manifestes sont générés en masse pendant la migration des contenus.

Les nouveaux documents de travail et policy briefs se rédigent avec
Quarto et ne passent plus par un PDF seul (voir
[`vignette("working-papers")`](https://ofceweb.github.io/ofceweb/articles/working-papers.md)
et
[`vignette("policy-briefs")`](https://ofceweb.github.io/ofceweb/articles/policy-briefs.md)).

Les chapitres des Repères (collections France et Europe de l’OFCE,
International du CEPII) ne se décrivent pas encore : ils demandent leurs
propres types dans le schéma, et leur règle sera ajoutée à cet article.

En quatre étapes :

1.  écrire le manifeste, un fichier JSON ;
2.  le publier en ligne, à côté du PDF ;
3.  le valider avec
    [`validate_manifest()`](https://ofceweb.github.io/ofceweb/reference/validate_manifest.md)
    ;
4.  le déclarer dans `contentdb`.

La collecte, lancée à chaque déclaration, fait ensuite entrer la
publication dans la base.

## Où publier le manifeste

Le manifeste se nomme `{id}.json`, où `{id}` est l’identifiant de la
publication (section suivante). Il se place **dans le même dossier que
le PDF**, sous `https://ife.eco/ofce/pdf/`. Plusieurs PDF partagent
souvent un même dossier : nommer le manifeste d’après l’identifiant
évite toute confusion, et l’adresse ne contient jamais d’espace.

| PDF | Manifeste |
|----|----|
| `https://ife.eco/ofce/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf` | `https://ife.eco/ofce/pdf/etudes/2025/ofce-report-2025-rtp-dric-2025-ofce-fr.json` |

Comment le fichier arrive sur le serveur :

- **Étude et rapport** : le PDF et le manifeste sont ajoutés au dépôt
  `webhome`, sous `pdf/etudes/{annee}/`, puis publiés par le déploiement
  FTP habituel du site.
- **Archive dont le PDF n’est que sur le serveur** : le manifeste est
  déposé par FTP dans le dossier du PDF. Le déploiement de `webhome` ne
  supprime pas les fichiers qu’il n’a pas envoyés lui-même.
- **PDF hébergé hors de `ife.eco/ofce/pdf/`**, par exemple sur
  `cepii.fr` : voir « Cas particuliers » plus bas.

## L’identifiant

L’identifiant (`id`) est unique dans la base et **ne change jamais**,
même si le titre ou l’adresse du PDF changent. Il est en minuscules,
fait de lettres, de chiffres et de tirets, sans tiret au début ni à la
fin, ni deux tirets de suite. Les numéros s’écrivent sans zéro de
remplissage (`6`, pas `06`). [lang](https://mlverse.github.io/lang/) est
la langue du PDF, `fr` ou `en`.

| Publication | Identifiant | `{annee}` | Exemple |
|----|----|----|----|
| Étude et rapport | `{institution}-report-{annee}-{nom du PDF}-{lang}` | année de `date_published` | `ofce-report-2025-rtp-dric-2025-ofce-fr` |
| Document de travail | `ofce-wp-{annee}-{numéro}-{lang}` | année du numéro | `ofce-wp-2019-12-fr` |
| Policy brief | `ofce-pb-{numéro}-{lang}` | sans année | `ofce-pb-82-fr` |
| Numéro de la Revue | `ofce-revue-{annee}-{numéro}-{lang}` | année du numéro | `ofce-revue-2026-194-fr` |
| Article de la Revue | `ofce-revue-article-{annee}-{numéro}-{rang}-{lang}` | année du numéro | `ofce-revue-article-2026-194-1-fr` |

L’année du numéro d’un document de travail est celle de son adresse
`/wp/{annee}/{n}/` et de son nom de fichier : `WP2006-05.pdf` donne
`ofce-wp-2006-5-fr`. Elle peut différer de l’année de `date_published`,
et c’est elle qui compte : `WP2006-05.pdf`, daté du 2005-03-01 dans
`working_papers.yml`, prendrait avec l’année de la date l’identifiant de
`WP2005-05.pdf`. De même, un numéro ou un article de la Revue prend
l’année de son numéro (voir « Les cas de la Revue » ci-dessous).

Pour une étude et rapport, le **nom du PDF** se transforme ainsi, dans
cet ordre :

1.  décoder le nom s’il est encodé comme dans une adresse (`%20` devient
    une espace) ;
2.  retirer `.pdf` ;
3.  retirer les accents (`é` devient `e`, `œ` devient `oe`) ;
4.  passer en minuscules ;
5.  remplacer chaque suite de caractères autres que `a-z` et `0-9` par
    un seul tiret ;
6.  retirer les tirets du début et de la fin.

| Nom du PDF                         | Nom normalisé              |
|------------------------------------|----------------------------|
| `RTP-DRIC-2025-OFCE.pdf`           | `rtp-dric-2025-ofce`       |
| `OFCE RA 2018-2019.pdf`            | `ofce-ra-2018-2019`        |
| `Étude prévisions 2024.pdf`        | `etude-previsions-2024`    |
| `OFCE%20February%202024_final.pdf` | `ofce-february-2024-final` |
| `rapport_œuvre.pdf`                | `rapport-oeuvre`           |

En R, le résultat est le même sur tous les systèmes :

``` r

normaliser_nom_pdf <- function(fichier) {
  nom <- utils::URLdecode(fichier)
  nom <- tools::file_path_sans_ext(nom)
  nom <- tolower(stringi::stri_trans_general(nom, "Latin-ASCII"))
  gsub("^-|-$", "", gsub("[^a-z0-9]+", "-", nom))
}
normaliser_nom_pdf("OFCE%20February%202024_final.pdf")
#> [1] "ofce-february-2024-final"
```

### Les cas de la Revue

Pour un article de la Revue, le **rang** est celui de l’article dans le
numéro, tel qu’il figure au début du nom de son PDF, sans zéro devant :
`1-194OFCE_2026.pdf` est l’article 1 du numéro 194. Le numéro et l’année
se lisent dans `publications/revue-data.yml` du dépôt `webhome` (`num`
et `year` du numéro). Quelques numéros sortent de cette règle.

**L’année est toujours celle du numéro**, et non celle du dossier où le
PDF est rangé. `2-134` est rangé sous `pdf/revue/2005/`, mais il
appartient au numéro 134 de 2014 : `ofce-revue-article-2014-134-2-fr`.

**Un fichier qui porte un `r` devant le numéro** (`1-r150`) est
l’introduction du numéro : il prend le rang 0. C’est le nom du fichier
qui compte, pas le titre : un article intitulé « Introduction » dont le
fichier n’a pas de `r` garde le rang de son fichier.

| Fichier                            | `id`                               |
|------------------------------------|------------------------------------|
| `1-r150`                           | `ofce-revue-article-2017-150-0-fr` |
| `1-150`                            | `ofce-revue-article-2017-150-1-fr` |
| `7-144`, intitulé « Introduction » | `ofce-revue-article-2015-144-7-fr` |

**Un hors-série** prend comme numéro le `num` qu’il a dans
`revue-data.yml`, de la forme `{annee}01`. Ses articles prennent comme
rang l’entier au début du nom de leur fichier, sans zéro devant, quelle
que soit la suite du nom :

| Fichier                   | `id`                                  |
|---------------------------|---------------------------------------|
| numéro hors-série de 2013 | `ofce-revue-2013-201301-en`           |
| `1-si2013`                | `ofce-revue-article-2013-201301-1-en` |
| `02-si2015`               | `ofce-revue-article-2015-201501-2-en` |
| `1-2012-1`                | `ofce-revue-article-2012-201201-1-fr` |
| `1-202201OFCE`            | `ofce-revue-article-2022-202201-1-fr` |

Un article du hors-série `201601` rangé sous `pdf/revue/2017/` prend
l’année 2016. Si le nom d’un fichier ne commence pas par un entier, ne
lui inventez pas de rang : signalez-le à Data Champ’.

**Le numéro 134 existe en français et en anglais.** Dans
`revue-data.yml`, la version anglaise, « Reforming Europe », est le
numéro `1341`, sans articles. Ce n’est pas un numéro de la Revue : elle
prend l’identifiant anglais du numéro 134, et les deux versions sont
reliées par leur `translation_id`. Les articles anglais, rangés sous le
numéro 134 dans `revue-data.yml` (`1-134-en`, `2-134-en`…), ont pour
`parent` le numéro anglais.

| Publication | `id` | `translation_id` | `parent` |
|----|----|----|----|
| Numéro 134 en français | `ofce-revue-2014-134-fr` | `ofce-revue-2014-134` | `null` |
| Numéro `1341`, en anglais | `ofce-revue-2014-134-en` | `ofce-revue-2014-134` | `null` |
| Article `1-134` | `ofce-revue-article-2014-134-1-fr` | `ofce-revue-article-2014-134-1` | `ofce-revue-2014-134-fr` |
| Article `1-134-en` | `ofce-revue-article-2014-134-1-en` | `ofce-revue-article-2014-134-1` | `ofce-revue-2014-134-en` |

## Les champs

Le schéma
[`manifest-1.0.json`](https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/manifest-1.0.json)
fait foi pour la liste des champs et leurs valeurs admises ; chaque
champ y porte une description.
[`vignette("manifestes")`](https://ofceweb.github.io/ofceweb/articles/manifestes.md)
explique le modèle.

**Obligatoires**, toujours présents :

| Champ | Pour un PDF seul |
|----|----|
| `schema_version` | `"1.0"` |
| `id` | l’identifiant ci-dessus |
| `translation_id` | s’il existe une traduction, l’`id` de la version française sans `-fr` (voir « Cas particuliers »), sinon `null` |
| `institution` | `"ofce"`, `"cepii"` ou `"ife"` ; l’`id` commence par cette valeur |
| `type` | `"report"`, `"working-paper"`, `"policy-brief"`, `"revue"` ou `"revue-article"` |
| `media` | `"pdf"` |
| `lang` | `"fr"` ou `"en"` |
| `title` | le titre imprimé sur le PDF |
| `authors` | les noms tels qu’imprimés, par exemple `["Sébastien Bock", "Aya Elewa"]` ; `[]` si aucun |
| `categories` | des thèmes de la liste fermée de l’institut ([`classement.yml`](https://github.com/ofceweb/contentdb/blob/main/classement.yml)), en français ou en anglais ; `[]` si aucun |
| `keywords`, `jel` | des listes, `[]` si vides |
| `date_published` | la date de publication, `AAAA-MM-JJ` |
| `url` | l’adresse de la publication ; pour un PDF seul, celle du PDF |
| `pdf` | l’adresse `https://` du PDF (obligatoire dès que `media` vaut `"pdf"`) |
| `auto_update` | `false` |

**Facultatifs**, à remplir quand l’information existe : `parent` (pour
un article de la Revue, l’`id` de son numéro), `subtitle`, `abstract`,
`department`, `region` (le code d’une zone de `classement.yml`, par
exemple `"fr"` ; le manifeste JSON garde ce nom de champ, alors que
l’en-tête d’un document Quarto utilise la clé `zone`), `date_modified`,
`image`, `doi`. La casse et les accents des thèmes et de la zone n’ont
pas d’importance : la base garde la forme de la liste. Une valeur hors
liste est signalée par le rapport de collecte (voir
[`vignette("classement")`](https://ofceweb.github.io/ofceweb/articles/classement.md)).

Toutes les adresses sont absolues et commencent par `https://`.

## Exemple complet

Le manifeste de l’étude « L’Europe sous contrainte », publié à
`https://ife.eco/ofce/pdf/etudes/2025/ofce-report-2025-rtp-dric-2025-ofce-fr.json`
(résumé raccourci ici) :

``` json
{
  "schema_version": "1.0",
  "id": "ofce-report-2025-rtp-dric-2025-ofce-fr",
  "translation_id": null,
  "institution": "ofce",
  "type": "report",
  "media": "pdf",
  "lang": "fr",
  "parent": null,
  "title": "L’Europe sous contrainte : des coûts maîtrisés, des gammes entravées",
  "subtitle": null,
  "authors": ["Sébastien Bock", "Aya Elewa", "Lionel Nesta", "Evens Salies"],
  "abstract": "L’Europe connaît un décrochage économique vis-à-vis des Etats-Unis…",
  "categories": [],
  "keywords": [],
  "jel": [],
  "department": ["DRIC"],
  "date_published": "2025-10-03",
  "date_modified": null,
  "url": "https://ife.eco/ofce/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf",
  "pdf": "https://ife.eco/ofce/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf",
  "image": "https://ife.eco/ofce/images/rapport/couve-DRIC-2025.jpg",
  "doi": null,
  "auto_update": false
}
```

Le fichier complet est livré avec le package :

``` r

system.file("schema", "exemples", "valides", "rapport-pdf.json",
            package = "ofceweb")
```

Écrit depuis R, un manifeste passe par
`jsonlite::write_json(manifeste, fichier, auto_unbox = TRUE, null = "null")`,
et ses listes (`authors`, `categories`…) s’écrivent avec
[`list()`](https://rdrr.io/r/base/list.html), pour rester des tableaux
JSON même avec un seul élément. Sans `null = "null"`, un champ `NULL`
(par exemple `translation_id`) s’écrit
[`{}`](https://rdrr.io/r/base/Paren.html) au lieu de `null`, ce qui rend
le manifeste invalide.

## Valider

Avant de publier, on valide le fichier local ; après, l’adresse en ligne
:

``` r

library(ofceweb)

res <- validate_manifest("ofce-report-2025-rtp-dric-2025-ofce-fr.json")
res <- validate_manifest(paste0(
  "https://ife.eco/ofce/pdf/etudes/2025/",
  "ofce-report-2025-rtp-dric-2025-ofce-fr.json"
))
res$valid
res$errors
```

`res$valid` vaut `TRUE` quand le manifeste est conforme ; sinon
`res$errors` liste chaque erreur, en français. Pour un lot de manifestes
générés en masse, on appelle la fonction dans une boucle : elle ne
s’arrête pas sur un manifeste invalide. Pour valider hors de R, voir la
section « Valider hors de R » de
[`vignette("manifestes")`](https://ofceweb.github.io/ofceweb/articles/manifestes.md).

## Déclarer

Un manifeste publié n’entre dans la base qu’une fois déclaré : un
fichier `registry/{annee}/{id}.json` dans `contentdb`. Ici, `{annee}`
est toujours l’année de `date_published`, même quand l’identifiant porte
une autre année : `WP2006-05.pdf`, daté du 2005-03-01, se déclare dans
`registry/2005/ofce-wp-2006-5-fr.json`.

``` json
{
  "id": "ofce-report-2025-rtp-dric-2025-ofce-fr",
  "manifest_url": "https://ife.eco/ofce/pdf/etudes/2025/ofce-report-2025-rtp-dric-2025-ofce-fr.json",
  "pdf_url": "https://ife.eco/ofce/pdf/etudes/2025/RTP-DRIC-2025-OFCE.pdf",
  "declared_at": "2026-12-01T10:00:00Z",
  "declared_by": "xtimbeau",
  "status": "published"
}
```

`declared_at` est l’heure de la déclaration en UTC, et `declared_by`
votre login GitHub. Le [README de
`contentdb`](https://github.com/ofceweb/contentdb#readme) explique
comment committer la déclaration (commit direct ou pull request) et ce
que vérifie le contrôle automatique. Pour un lot d’archives, une pull
request par lot permet de voir le contrôle passer avant la fusion.

À la fusion, la collecte se lance et la publication apparaît dans la
base quelques minutes plus tard. Le journal de la collecte (onglet
**Actions** de `contentdb`) signale un manifeste injoignable ou
invalide.

## Cas particuliers

### PDF sans résumé ni mots-clés

`abstract` vaut `null`, et `keywords`, `categories` et `jel` valent
`[]`. Le manifeste reste valide et la publication entre dans la base :
un classement incomplet ne bloque pas la publication.

### Auteur absent du référentiel des auteurs

Le nom s’écrit dans `authors` tel qu’il est imprimé sur le PDF, sans
rien ajouter. La base garde les noms tels que saisis, et le
rapprochement avec le référentiel des auteurs se fait ensuite, sans rien
demander de plus dans le manifeste.

### Publication en français et en anglais

Deux PDF donnent deux manifestes, chacun avec son `id` et sa langue.
Chaque version garde l’identifiant tiré de son propre PDF, et les deux
ont le même `translation_id` : l’`id` de la version française sans son
suffixe `-fr`.

| PDF | `id` | `translation_id` |
|----|----|----|
| `EtudeOFCE-05-2025.pdf` | `ofce-report-2025-etudeofce-05-2025-fr` | `ofce-report-2025-etudeofce-05-2025` |
| `EtudeOFCE-05-2025-EN.pdf` | `ofce-report-2025-etudeofce-05-2025-en-en` | `ofce-report-2025-etudeofce-05-2025` |
| Document de travail en français | `ofce-wp-2019-12-fr` | `ofce-wp-2019-12` |
| Document de travail en anglais | `ofce-wp-2019-12-en` | `ofce-wp-2019-12` |

Chaque manifeste se déclare à part. Une publication en une seule langue
a `translation_id: null`.

### PDF corrigé après publication

- **Le PDF garde son adresse** : on remplace le PDF et on met à jour
  `date_modified` dans le manifeste, sans changer son adresse. Aucune
  nouvelle déclaration : chaque collecte relit le manifeste.
- **Le PDF change de nom** : on met à jour `pdf` (et `url`) dans le
  manifeste, puis `pdf_url`, `declared_at` et `declared_by` dans la
  déclaration. L’`id` et le nom du manifeste ne changent pas.

### PDF hébergé hors de `ife.eco/ofce/pdf/`

Quand le PDF est sur un autre site, par exemple `cepii.fr`, le manifeste
est quand même publié sur `ife.eco` : il est ajouté au dépôt `webhome`
sous `manifestes/{institution}/{annee}/{id}.json`, puis publié par le
déploiement du site, à
`https://ife.eco/ofce/manifestes/{institution}/{annee}/{id}.json`. Dans
le manifeste, `url` et `pdf` pointent vers le site d’origine.

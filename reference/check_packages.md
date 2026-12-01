# Vérifie (et propose d'installer) les packages R utilisés par un dépôt

Parcourt le dépôt, relève les packages R qu'il utilise, les compare aux
packages installés et, s'il en manque, propose de les installer.

## Usage

``` r
check_packages(
  root = ".",
  install = interactive(),
  ask = TRUE,
  description = TRUE,
  quiet = FALSE
)
```

## Arguments

- root:

  Racine du dépôt à parcourir. Défaut : le dossier courant.

- install:

  Si \`TRUE\`, propose d'installer les packages manquants. Défaut :
  \`interactive()\`. En session non interactive avec \`ask = TRUE\`,
  rien n'est installé.

- ask:

  Si \`TRUE\` (défaut), demande confirmation avant d'installer. Si
  \`FALSE\`, installe sans demander.

- description:

  Si \`TRUE\` (défaut), inclut aussi les packages déclarés dans le
  \`DESCRIPTION\` de la racine.

- quiet:

  Si \`TRUE\`, n'affiche aucun message.

## Value

Invisible, un tibble avec une ligne par package relevé : \`package\`,
\`installed\` (\`TRUE\` s'il est installé \*\*après\*\* l'éventuelle
installation), \`version\` (\`NA\` si absent) et \`files\` (liste des
fichiers où il est utilisé, relatifs à \`root\`).

## Details

Les packages sont relevés dans :

\- les fichiers \`.R\`, \`.Rmd\`, \`.qmd\` et \`.Rprofile\` (pour les
documents, seuls les chunks \`r\` et le code en ligne “ \`r ...\` “ sont
lus) : appels \`library()\`, \`require()\`, \`requireNamespace()\`,
\`loadNamespace()\`, \`attachNamespace()\` avec un nom littéral, et
références \`pkg::fn\` / \`pkg:::fn\` ; - le fichier \`DESCRIPTION\` de
la racine, s'il existe (\`Depends\`, \`Imports\`, \`Suggests\`,
\`LinkingTo\`), sauf si \`description = FALSE\`.

Le code est analysé syntaxiquement (pas par expression régulière), donc
les mentions dans des commentaires ou des chaînes de texte sont
ignorées. Un fichier qui ne peut pas être analysé (code R invalide,
shortcode Quarto dans un chunk...) est lu par expression régulière,
moins précise. Les appels dynamiques (\`library(pkg, character.only =
TRUE)\`, noms construits) ne sont pas détectés.

Sont ignorés : les packages livrés avec R, le package du dépôt lui-même
(champ \`Package\` de \`DESCRIPTION\`) et les dossiers \`renv/\`,
\`\_site/\`, \`\_freeze/\`, \`\_book/\`, \`.git/\`, \`.Rproj.user/\`,
\`node_modules/\`, \`packrat/\`.

Seuls les packages de CRAN (ou du dépôt configuré dans
\`getOption("repos")\`) sont installables par
\[utils::install.packages()\]. Si \`pak\` est installé, il est utilisé à
la place, package par package. Un package hors CRAN (par exemple
\`ofce\`, sur GitHub) doit être installé à la main, par exemple avec
\`pak::pak("ofce/ofce")\` : il est alors signalé comme toujours absent.

## Examples

``` r
if (FALSE) { # \dontrun{
check_packages()
check_packages("~/github/webblog", install = FALSE)
} # }
```

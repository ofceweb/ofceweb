# Génère ou met à jour le manifeste JSON d'un document de travail

Lit les métadonnées depuis \`\_quarto.yml\` (et \`index.qmd\` pour
l'abstract, le titre et les listes éditoriales en repli), construit un
\`manifest.json\` normalisé et l'écrit à la racine du dépôt (pour être
commité) et dans \`\_site/\` (pour être déployé).

## Usage

``` r
wp_manifest(path = ".", stage = NULL)
```

## Arguments

- path:

  Chemin vers la racine du dépôt. Défaut \`"."\`.

## Value

La liste du manifeste (invisible).

## Details

Le manifeste est collecté par \`webhome\` via la GitHub API pour
construire l'index des documents de travail OFCE.

\# Modèle de données v1

Le manifeste suit le schéma v1 (\`schema_version: "1.0"\`, voir
\`modele-donnees-v1.qmd\`) :

\* \`id\` : \`institution-wp-annee-wp-lang\` (minuscules, sans
zero-padding, ex. \`"ofce-wp-2026-6-fr"\`), stable d'une version à
l'autre ; \`NULL\` tant que \`wp\`/\`annee\` ne sont pas enregistrés
(brouillon). \* \`institution\` : lu dans \`institution\` de
\`\_quarto.yml\` uniquement (\`ofce\`, \`cepii\` ou \`ife\`) ;
\`"ofce"\` si absent, avertissement et \`"ofce"\` si la valeur est
inconnue. Le champ \`institut\` (logos Typst) n'est pas lu. \* \`type =
"working-paper"\`, \`media = "html"\`, \`auto_update = TRUE\`. \*
\`translation_id\` : champ optionnel \`translation_id\` de
\`\_quarto.yml\`, sinon \`NULL\`. \* \`title\` : \`\_quarto.yml\`, sinon
\`index.qmd\`. \* \`authors\` : liste de noms (chaînes) ;
\`affiliation\`/\`orcid\` restent dans \`\_quarto.yml\`. \*
\`categories\`, \`keywords\`, \`jel\` : listes lues dans
\`\_quarto.yml\`, sinon dans le frontmatter de \`index.qmd\`, sinon
\`\[\]\` ; codes JEL en majuscules. \* \`region\` : zone lue dans la clé
\`zone\` de \`\_quarto.yml\`, sinon de \`index.qmd\`, sinon \`null\`. La
clé \`region\` de l'en-tête n'est pas lue : Quarto la passe à Typst, qui
s'en sert comme réglage régional. \* \`categories\` et \`region\` sont
écrits dans la forme des listes du classement (\`classement.yml\` de
\`ofceweb/contentdb\`, lu en ligne une fois par session) quand la valeur
n'en diffère que par la casse ou les accents ; une valeur hors liste est
gardée telle quelle (\[check_wp()\] la signale). Sans accès aux listes,
les valeurs sont écrites telles quelles. \* \`date_published\` (clé YAML
\`date\`) et \`date_modified\`. \* \`url\` : pour un WP publié, URL
\*\*stable\*\* \`https://www.ofce.fr/wp/annee/wp/\`, sans segment de
version (une redirection y mène à la dernière version) ; en staging, URL
versionnée \`staging.ofce.fr/repo/version/\`. \* \`pdf\` : URL absolue
(\`https://www.ofce.fr/pdf-path\`) ou \`NULL\` tant que \`pdf-path\` est
inconnu.

Les champs historiques \`wp\`, \`annee\`, \`version\`, \`stage\`,
\`pdf-path\`, \`source-repo\` et \`ofceweb-version\` sont conservés (lus
par \`deploy_wp()\` et \`ftp_deploy.yml\`). Les manifestes de
staging/brouillon ne sont pas conformes v1 par construction : le schéma
s'applique aux contenus publiés.

Inclut un champ \`source-repo\` (\`"owner/repo"\`, résolu depuis le
remote \`origin\` local) utilisé par le workflow \`ftp_deploy.yml\` pour
détecter qu'un autre dépôt tente de publier sous le même numéro de WP
(même \`annee\`/\`wp\`) et bloquer ce déploiement avant d'écraser le WP
existant.

Inclut aussi un champ \`pdf-path\` : le chemin du fichier
\`output-file\` du format \`wp-pdf\`/\`wp-typst\` actif, relatif à la
racine \`www.ofce.fr\` (ex. \`"wp/2026/5/v1/OFCEWP2026-5.pdf"\`, ou sans
\`v1/\` pour un WP non versionné) : le répertoire est
\`website.site-path\`, donc il porte la version quand il y en a une.
Calculé dès que \`wp\`/\`annee\` sont connus, indépendamment de
\`stage\`/\`url\` : c'est l'emplacement de publication final, pas
nécessairement celui où le fichier est déployé au moment de l'appel.
\`NULL\` si \`wp\`/\`annee\` ou le fichier PDF/Typst ne sont pas encore
connus.

Inclut aussi un champ \`ofceweb-version\` : la version du package
\*\*ofceweb\*\* (\[utils::packageVersion()\]) ayant généré le manifeste
— utile pour diagnostiquer un manifeste produit par une version
antérieure du package.

## See also

\[render_wp()\], \[wp_version_up()\]

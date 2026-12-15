# Point d'entrée de la CI de collecte de \`contentdb\`

Collecte la base des contenus pour la publier : c'est la seule fonction
qu'appelle le workflow de collecte de \`ofceweb/contentdb\`
(\`.github/workflows/collect.yml\`), qui publie ensuite le fichier écrit
par SSH. Le dépôt ne contient aucune logique.

## Usage

``` r
collect_contents_ci(
  root = ".",
  previous_url = NULL,
  path = "contents.json",
  report = NULL
)
```

## Arguments

- root:

  Racine du dépôt, qui doit contenir le dossier \`registry/\`.

- previous_url:

  Adresse publique de la base en ligne. \`NULL\` ou \`""\` : collecte
  sans base précédente.

- path:

  Fichier où écrire la nouvelle base.

- report:

  Fichier où écrire le rapport de collecte, lu ensuite par
  \[collect_report_ci()\]. \`NULL\` : pas de rapport.

## Value

Le résultat de \[collect_contents()\], invisible, quand la base a été
écrite.

## Details

1\. La base en ligne, à \`previous_url\`, est téléchargée (délai de 60
secondes) et sert de base précédente à \[collect_contents()\]. Une
réponse 404 signifie qu'aucune base n'est encore publiée : la collecte
se fait sans base précédente. Toute autre erreur (5xx, délai dépassé,
réseau) termine la session R avec le code de sortie 1, sans collecter :
publier sans base précédente ferait disparaître tout contenu dont le
manifeste ne répond pas au même moment. 2. \[collect_contents()\]
collecte tout le journal, et le résultat est affiché, anomalies
comprises. Si \`report\` est donné, le rapport de collecte (problèmes du
passage, contenus sans thème) y est écrit, pour \[collect_report_ci()\],
même quand la base n'est ensuite pas écrite. 3. Si la base en ligne est
illisible (anomalie \`previous_invalid\`), la session se termine avec le
code de sortie 1 et \`path\` n'est pas écrit : la base en ligne reste
inchangée. Si elle est réellement corrompue, remettre à sa place la
dernière sauvegarde (voir \[backup_contents_ci()\] et le README de
\`contentdb\`) débloque la collecte, sans perdre les contenus dont le
manifeste ne répond pas. 4. Sinon, la base est écrite dans \`path\` par
\[write_contents()\]. Les autres anomalies ne changent pas le code de
sortie.

Si \`root\` n'existe pas ou n'a pas de dossier \`registry/\`, l'erreur
de \[check_registry()\] arrête la session, \`Rscript\` sort en échec, et
\`path\` n'est pas écrit.

## See also

\[collect_contents()\], \[write_contents()\], \[collect_report_ci()\],
\[check_registry_ci()\].

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de collecte de contentdb
ofceweb::collect_contents_ci(".", Sys.getenv("CONTENTS_URL"), "contents.json")
} # }
```

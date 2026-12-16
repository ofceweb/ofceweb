# Publie le sitemap unique du site de l'IFE depuis la CI de \`contentdb\`

Étape du workflow de collecte de \`ofceweb/contentdb\`
(\`.github/workflows/collect.yml\`) qui suit la publication de la base :
elle ne tourne que si la base en ligne vient d'être publiée et vérifiée.
Le dépôt ne contient aucune logique.

## Usage

``` r
sitemap_contents_ci(
  path = "publish/contents.json",
  sites = "sitemaps.yml",
  contents_url = Sys.getenv("CONTENTS_URL"),
  user = Sys.getenv("SSH_USER"),
  key = Sys.getenv("SSH_KEY"),
  report = "sitemap-report.json"
)
```

## Arguments

- path:

  Fichier de la base publiée par le passage.

- sites:

  Liste des sites hors base : un YAML, liste d'éléments \`name\`
  (minuscules, chiffres et tirets, ni \`base\` ni doublon), \`url\`
  (adresse d'un sitemap sous \`https://ife.eco/\`) et, facultatif,
  \`pages\` (liste des seules adresses à garder de ce sitemap, sous
  \`https://ife.eco/\`, écrites comme dans le sitemap unique).

- contents_url:

  Adresse publique de la base (variable \`CONTENTS_URL\` du dépôt) ; le
  sitemap est dans le même dossier.

- user:

  Compte SSH de la base (secret \`SSH_USER\`).

- key:

  Clé privée SSH de ce compte (secret \`SSH_KEY\`).

- report:

  Fichier où écrire le résultat pour \[collect_report_ci()\] : sites en
  échec, adresses écartées par site, erreur de l'étape.

## Value

Le nombre d'adresses de chaque partie, invisible.

## Details

Le sitemap unique est un index, \`sitemap.xml\`, écrit dans le dossier
de la base (\`https://ife.eco/data/sitemap.xml\`), qui renvoie vers une
partie par source, dans \`sitemaps/\` à côté :

\* \`base.xml\` : une adresse par contenu publié de la base, celle de sa
page (son PDF pour une publication en PDF seul, dont l'adresse est le
PDF), datée de sa modification, sinon de sa publication ; \*
\`\<nom\>.xml\` : pour chaque site de la liste des sites hors base
(\`sites\`, \`sitemaps.yml\` de \`contentdb\`), les adresses de son
propre sitemap, ou seulement celles de sa liste \`pages\` quand il en a
une (par exemple les pages du blog qui ne sont pas des billets : un
billet retiré de la base ne revient pas par le sitemap du blog).

Les adresses de \`ofce.fr\`, \`www.ofce.fr\`, \`ofce.sciences-po.fr\` et
\`www.ofce.sciences-po.fr\` sont réécrites sous
\`https://ife.eco/ofce/\`, et une page écrite \`…/index.html\` devient
\`…/\`. Une adresse d'un site qui n'est pas sous \`https://ife.eco/\`,
ou pas sous le dossier de son sitemap, est écartée. Une adresse
n'apparaît qu'une fois : la base d'abord, puis les sites dans l'ordre de
la liste. Une partie sans adresse n'est pas publiée : le protocole
n'admet pas un sitemap vide.

Un site dont le sitemap ne répond pas, ou est illisible, garde sa partie
du passage précédent, relue à son adresse publique et filtrée de nouveau
; il est signalé dans le fichier \`report\`, que lit
\[collect_report_ci()\], mais ne fait pas échouer l'étape. Sans partie
précédente (404), le site n'a pas de partie ; si la partie précédente ne
peut pas être relue pour une autre raison, l'étape échoue avant tout
envoi, comme pour toute autre erreur.

Chaque fichier est envoyé par SSH sous un nom temporaire puis renommé,
les parties d'abord et l'index en dernier. L'index est relu à son
adresse publique et comparé octet par octet, puis les parties d'un site
retiré de la liste, ou devenues vides, sont supprimées. Toute autre
erreur arrête l'étape là où elle en est (rien n'est supprimé), l'écrit
dans \`report\` et termine la session R avec le code de sortie 1. La
base en ligne n'est pas en cause : le workflow laisse le passage
réussir, et le sitemap en ligne reste celui du passage précédent.

## See also

\[collect_contents_ci()\], \[backup_contents_ci()\],
\[collect_report_ci()\].

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de collecte de contentdb
ofceweb::sitemap_contents_ci("publish/contents.json", "sitemaps.yml")
} # }
```

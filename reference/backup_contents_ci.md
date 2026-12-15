# Sauvegarde la base des contenus publiée par la CI de \`contentdb\`

Étape du workflow de collecte de \`ofceweb/contentdb\`
(\`.github/workflows/collect.yml\`) qui suit la publication de la base :
elle ne tourne que si la base en ligne vient d'être publiée et vérifiée.
Le dépôt ne contient aucune logique.

## Usage

``` r
backup_contents_ci(
  path = "publish/contents.json",
  contents_url = Sys.getenv("CONTENTS_URL"),
  user = Sys.getenv("SSH_USER"),
  key = Sys.getenv("SSH_KEY")
)
```

## Arguments

- path:

  Fichier de la base publiée par le passage.

- contents_url:

  Adresse publique de la base (variable \`CONTENTS_URL\` du dépôt) ; les
  copies sont dans le dossier \`backups/\` à côté.

- user:

  Compte SSH de la base (secret \`SSH_USER\`).

- key:

  Clé privée SSH de ce compte (secret \`SSH_KEY\`).

## Value

Le nom de la copie, invisible.

## Details

1\. La base publiée, \`path\`, est envoyée par SSH dans le dossier
\`backups/\` du compte de la base, sous le nom
\`contents-AAAA-MM-JJTHHMMZ.json\` (heure UTC du passage, à la minute) :
écrite sous un nom temporaire puis renommée, pour qu'aucun lecteur ne
voie une copie à moitié écrite. 2. La copie est relue à son adresse
publique, à côté de \`contents_url\` (\`…/backups/contents-….json\`), et
comparée octet par octet à \`path\`. 3. Les copies que la règle de
conservation ne garde pas sont supprimées : toutes les copies des 30
derniers jours sont gardées, et au-delà la première copie de chaque mois
calendaire, sans limite de durée. Un fichier du dossier dont le nom ne
suit pas ce format n'est jamais supprimé.

Toute erreur arrête la sauvegarde là où elle en est (une copie ratée ne
supprime rien) et termine la session R avec le code de sortie 1. La base
en ligne n'est pas en cause : le workflow laisse le passage réussir, et
\[collect_report_ci()\] signale la sauvegarde en échec.

Pour remettre une copie en ligne, voir le README de \`contentdb\`.

## See also

\[collect_contents_ci()\], \[collect_report_ci()\].

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de collecte de contentdb
ofceweb::backup_contents_ci("publish/contents.json")
} # }
```

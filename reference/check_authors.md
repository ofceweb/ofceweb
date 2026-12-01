# Contrôle le référentiel des auteurs de la base des contenus

Vérifie le référentiel des auteurs, le fichier \`authors.yml\` du dépôt
\`ofceweb/contentdb\`, et rend \*\*toutes\*\* les erreurs trouvées, en
français, chacune rattachée à sa fiche et à son champ. La fonction ne
lève pas d'erreur R sur un référentiel fautif : elle rend un verdict.

## Usage

``` r
check_authors(path = "authors.yml", previous = NULL)
```

## Arguments

- path:

  Chemin du référentiel, en général \`authors.yml\` à la racine d'un
  clone de \`contentdb\`.

- previous:

  Chemin de la version précédente du référentiel, pour repérer un \`id\`
  supprimé ou renommé, ou \`NULL\`. Un fichier absent, vide ou illisible
  ne compare rien.

## Value

Une liste de classe \`ofceweb_authors_check\` : \* \`valid\` : \`TRUE\`
si le référentiel est conforme ; \* \`n_authors\` : le nombre de fiches
lues ; \* \`errors\` : un tibble à une ligne par erreur, de colonnes
\`entry\` (la position de la fiche, \`NA\` pour une erreur qui porte sur
tout le fichier), \`id\` (l'\`id\` de la fiche quand il est connu),
\`field\` (le champ concerné, ou \`NA\`) et \`message\` ; \* \`authors\`
: les fiches lues, en liste R.

## Details

Le référentiel est une liste de fiches, une par auteur (personne,
signature collective ou pseudonyme) :

“\`yaml - id: herve-peleraux name: Hervé Péléraux aliases: \[Hervé
Péléreaux\] - id: xavier-timbeau name: Xavier Timbeau orcid:
"0000-0002-6198-5953" “\`

La fonction vérifie :

1\. le fichier avec le schéma JSON Schema \`authors-1.0.json\`
(draft-07), livré dans \`system.file("schema", package = "ofceweb")\` et
publié à
\<https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/authors-1.0.json\>
: \`id\` au format \`prenom-nom\` et \`name\` obligatoires, \`aliases\`
et \`orcid\` facultatifs, aucun champ inconnu ; 2. l'unicité : un \`id\`
n'est porté que par une fiche ; 3. les noms : un \`name\` ou un alias,
une fois normalisé (casse, accents et ponctuation ignorés, voir
\[collect_contents()\]), ne désigne qu'une fiche, et contient au moins
une lettre ou un chiffre ; 4. les suppressions : chaque \`id\` de
\`previous\` est encore présent. Un \`id\` ne se supprime ni ne se
renomme : après un changement de nom, on change \`name\` et on ajoute
l'ancien nom aux \`aliases\`.

Un fichier absent, vide ou qui n'est pas du YAML lisible est refusé.

Le package \`jsonvalidate\` est nécessaire. Il n'est pas installé avec
ofceweb : la fonction propose de l'installer au premier appel.

## See also

\[check_authors_ci()\] pour la CI de \`contentdb\`,
\[collect_contents()\], qui rapproche les noms des manifestes de ce
référentiel.

## Examples

``` r
if (FALSE) { # \dontrun{
# Depuis la racine d'un clone de ofceweb/contentdb
check_authors("authors.yml")

# Comparer à la version de main
system("git show origin/main:authors.yml > authors-main.yml")
check_authors("authors.yml", previous = "authors-main.yml")
} # }
```

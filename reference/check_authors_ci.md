# Point d'entrée de la CI du référentiel des auteurs de \`contentdb\`

Lance \[check_authors()\], affiche le résultat, et termine la session R
avec le code de sortie 1 si le référentiel n'est pas conforme. C'est la
seule fonction qu'appelle le workflow de contrôle du référentiel de
\`ofceweb/contentdb\` (\`.github/workflows/check-authors.yml\`) : le
dépôt ne contient aucune logique.

## Usage

``` r
check_authors_ci(path = "authors.yml", previous_file = NULL)
```

## Arguments

- path:

  Chemin du référentiel.

- previous_file:

  Chemin de la version précédente du référentiel (celle d'avant le push,
  ou celle de la branche cible d'une pull request). Un fichier absent ou
  vide, ou \`NULL\`, signifie qu'il n'y a rien à comparer.

## Value

Le résultat de \[check_authors()\], invisible, quand le référentiel est
conforme.

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de contentdb, après
# git show <avant>:authors.yml > authors-before.yml
ofceweb::check_authors_ci("authors.yml", "authors-before.yml")
} # }
```

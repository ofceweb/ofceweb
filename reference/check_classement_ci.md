# Point d'entrée de la CI des listes du classement de \`contentdb\`

Lance \[check_classement()\], affiche le résultat, et termine la session
R avec le code de sortie 1 si les listes ne sont pas conformes. C'est la
seule fonction qu'appelle le workflow de contrôle des listes de
\`ofceweb/contentdb\` (\`.github/workflows/check-classement.yml\`) : le
dépôt ne contient aucune logique.

## Usage

``` r
check_classement_ci(path = "classement.yml")
```

## Arguments

- path:

  Chemin des listes.

## Value

Le résultat de \[check_classement()\], invisible, quand les listes sont
conformes.

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de contentdb
ofceweb::check_classement_ci("classement.yml")
} # }
```

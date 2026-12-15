# Contrôle les listes du classement de la base des contenus

Vérifie les listes fermées du classement, le fichier \`classement.yml\`
du dépôt \`ofceweb/contentdb\`, et rend \*\*toutes\*\* les erreurs
trouvées, en français, chacune rattachée à son entrée et à son champ. La
fonction ne lève pas d'erreur R sur une liste fautive : elle rend un
verdict.

## Usage

``` r
check_classement(path = "classement.yml")
```

## Arguments

- path:

  Chemin des listes, en général \`classement.yml\` à la racine d'un
  clone de \`contentdb\`.

## Value

Une liste de classe \`ofceweb_classement_check\` : \* \`valid\` :
\`TRUE\` si les listes sont conformes ; \* \`errors\` : un tibble à une
ligne par erreur, de colonnes \`list\` (\`themes\`, \`regions\`, ou
\`NA\` pour une erreur qui porte sur tout le fichier), \`entry\` (la
position de l'entrée dans sa liste, ou \`NA\`), \`field\` (le champ
concerné, ou \`NA\`) et \`message\` ; \* \`classement\` : les listes
lues, en liste R.

## Details

Le fichier porte deux listes : les thèmes, valeurs du champ
\`categories\` des manifestes, et les zones, valeurs du champ
\`region\`.

“\`yaml themes: - fr: Politique budgétaire en: Fiscal policy - fr:
Agriculture en: Agriculture regions: - code: fr fr: France en: France
“\`

Un auteur écrit l'un des deux libellés d'un thème, et le code d'une
zone. La comparaison ignore la casse et les accents, et rien d'autre :
une valeur reconnue est écrite dans la forme de la liste dans le
manifeste et dans la base.

La fonction vérifie :

1\. le fichier avec le schéma JSON Schema \`classement-1.0.json\`
(draft-07), livré dans \`system.file("schema", package = "ofceweb")\` et
publié à
\<https://raw.githubusercontent.com/ofceweb/ofceweb/main/inst/schema/classement-1.0.json\>
: \`themes\` et \`regions\` obligatoires, un thème a un libellé \`fr\`
et un libellé \`en\`, une zone un \`code\` en minuscules et deux
libellés, aucun champ inconnu ; 2. les thèmes : un libellé, casse et
accents ignorés, ne désigne qu'un thème, qu'il soit français ou anglais.
Les deux libellés d'un même thème peuvent être égaux (« Agriculture ») ;
3. les zones : un code, et un libellé, casse et accents ignorés, ne
désignent qu'une zone.

Une entrée peut être retirée d'une liste : les contenus qui l'emploient
deviennent hors liste. Un fichier absent, vide ou qui n'est pas du YAML
lisible est refusé.

Le package \`jsonvalidate\` est nécessaire. Il n'est pas installé avec
ofceweb : la fonction propose de l'installer au premier appel.

## See also

\[check_classement_ci()\] pour la CI de \`contentdb\`,
\[collect_contents()\], qui remet les valeurs reconnues dans la forme de
la liste.

## Examples

``` r
if (FALSE) { # \dontrun{
# Depuis la racine d'un clone de ofceweb/contentdb
check_classement("classement.yml")
} # }
```

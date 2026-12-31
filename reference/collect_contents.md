# Collecte la base des contenus depuis le journal des déclarations

Lit le journal des déclarations d'un dépôt comme \`ofceweb/contentdb\`,
télécharge le manifeste de chaque contenu déclaré, le valide, et
construit la base des contenus : un enregistrement par contenu, trié par
\`id\`. La fonction rend la base et la liste des anomalies. Elle ne lève
pas d'erreur R sur un contenu défaillant : le contenu est repris de la
base précédente, ou absent, et l'anomalie est signalée.

## Usage

``` r
collect_contents(
  root = ".",
  previous = NULL,
  authors = file.path(root, "authors.yml"),
  classement = file.path(root, "classement.yml")
)
```

## Arguments

- root:

  Racine du dépôt, qui contient le dossier \`registry/\`.

- previous:

  Base précédente : chemin d'un \`contents.json\`, liste R
  d'enregistrements (le \`contents\` d'une collecte précédente), ou
  \`NULL\`. Un fichier absent vaut \`NULL\` ; un fichier illisible ou
  qui n'est pas une base est signalé, et la collecte se fait sans base
  précédente.

- authors:

  Chemin du référentiel des auteurs, par défaut \`authors.yml\` à la
  racine du dépôt.

- classement:

  Chemin des listes du classement, par défaut \`classement.yml\` à la
  racine du dépôt.

## Value

Une liste de classe \`ofceweb_contents_collection\` : \* \`contents\` :
la base, liste d'enregistrements triée par \`id\` ; \* \`anomalies\` :
un tibble à une ligne par anomalie, de colonnes \`type\`, \`id\` (le
contenu concerné, \`NA\` s'il est inconnu), \`file\` (le fichier de
déclaration, ou le chemin de la base précédente) et \`message\`, en
français. Les types sont : - \`declaration_invalid\` : déclaration
refusée par \[check_registry()\] ; - \`manifest_unreachable\` :
manifeste qui ne répond pas (404, 5xx, délai dépassé) ; -
\`manifest_invalid\` : manifeste illisible ou refusé par la validation
; - \`id_mismatch\` : manifeste qui ne porte pas l'\`id\` de sa
déclaration ; - \`duplicate_id\` : entrée écartée parce que son \`id\`
est déjà pris ; - \`parent_unresolved\` : \`parent\` qui ne désigne
aucun enregistrement ; - \`previous_invalid\` : base précédente
illisible ; - \`author_unknown\` : nom d'auteur absent du référentiel,
une anomalie par nom et par contenu ; - \`authors_invalid\` :
référentiel des auteurs absent ou invalide (une seule anomalie, \`id\`
vaut \`NA\`, \`file\` le chemin du référentiel) ; -
\`classement_invalid\` : listes du classement absentes ou invalides (une
seule anomalie, \`id\` vaut \`NA\`, \`file\` le chemin des listes) ; \*
\`n_declarations\` : le nombre de fichiers trouvés dans \`registry/\` ;
\* \`classement\` : les listes du classement quand elles sont valides,
sinon \`NULL\`. Le rapport de collecte s'en sert pour signaler les
valeurs hors liste.

## Details

La collecte est complète à chaque appel : tout le journal est relu et
tous les manifestes sont retéléchargés, en HTTP à leur \`manifest_url\`.

1\. Le journal est contrôlé par \[check_registry()\]. Une déclaration
refusée est ignorée ; un \`id\` déclaré dans plusieurs fichiers est
ignoré dans tous. 2. Chaque manifeste, \`published\` ou \`retired\`, est
téléchargé (délai de 30 secondes), puis validé comme par
\[validate_manifest()\]. Son \`id\`, ou pour un manifeste collectif
l'\`id\` de l'une de ses entrées, doit être celui de la déclaration. Un
manifeste collectif dont une seule entrée est invalide est invalide en
entier. 3. Quand le manifeste ne répond pas, est invalide ou porte un
autre \`id\`, les enregistrements de la base précédente qui venaient de
ce manifeste (même \`manifest_url\`) sont repris tels quels, avec leur
\`collected_at\` et leur \`manifest_url\`, mais avec le \`status\` de la
déclaration en cours. Un enregistrement dont l'\`id\` a sa propre
déclaration n'est pas repris pour une autre. Sans base précédente, le
contenu est absent de la base. 4. Chaque entrée d'un manifeste devient
un enregistrement. Un enregistrement garde les champs v1 du manifeste
(schéma \`manifest-1.0.json\`), dans l'ordre du schéma, et ajoute les
cinq champs de l'agrégateur : \* \`author_ids\` : de même longueur et
dans le même ordre que \`authors\`, l'\`id\` de la fiche du référentiel
des auteurs qui porte ce nom, ou \`null\` (voir l'étape 6) ; \*
\`children\` : les \`id\` des enregistrements dont le \`parent\` désigne
ce contenu, triés par \`date_published\` puis par \`id\` ; \* \`status\`
: celui de la déclaration (celle d'\`ofce-blog\` pour un post) ; \*
\`manifest_url\` : l'URL du manifeste qui a produit l'enregistrement ;
\* \`collected_at\` : date et heure UTC du téléchargement réussi.

Les champs historiques ou inconnus du manifeste (\`wp\`, \`stage\`,
\`source-repo\`…) ne passent pas dans la base.

Les adresses \`url\`, \`pdf\` et \`image\` en \`ofce.fr\` ou en
\`ofce.sciences-po.fr\` sont réécrites sous \`https://ife.eco/ofce/\`,
dans les enregistrements repris aussi. \`manifest_url\` ne change pas.
5. Pour un même \`id\`, la base garde, dans l'ordre : l'enregistrement
de la déclaration de cet \`id\`, téléchargé ou repris ; puis une entrée
d'un manifeste téléchargé ; puis une entrée reprise. Une entrée
téléchargée écartée est signalée ; une entrée reprise écartée ne l'est
pas, c'est une copie ancienne. Un manifeste téléchargé remplace tout ce
qui venait de lui : une entrée reprise de même \`manifest_url\` n'est
pas gardée. Entre deux entrées téléchargées de même \`id\`, la première
est gardée. Un manifeste partagé par plusieurs déclarations (un post
déclaré à part avec l'adresse du manifeste du blog) n'est lu et ne
compte qu'une fois : ses déclarations réussissent ou échouent ensemble,
l'entrée de chaque déclaration garde le statut de sa déclaration, sans
doublon, et les autres entrées prennent celui de la déclaration de leur
\`parent\`. 6. Les noms de \`authors\` de chaque enregistrement, y
compris ceux repris de la base précédente, sont rapprochés du
référentiel des auteurs (\`authors.yml\`, contrôlé par
\[check_authors()\]). Un nom est reconnu quand il est égal au \`name\`
ou à l'un des \`aliases\` d'une fiche, une fois les deux normalisés :
casse, accents et ponctuation (tirets, points, apostrophes) ignorés,
espaces en trop supprimés. « Guillaume Allégre » est ainsi reconnu par
la fiche « Guillaume Allègre », sans alias. Il n'y a pas de
rapprochement approché. Un nom non reconnu donne \`null\` et une
anomalie \`author_unknown\`.

Si le référentiel est absent ou invalide, la collecte continue : un
enregistrement dont \`authors\` est identique à celui de la base
précédente reprend ses \`author_ids\`, les autres reçoivent des
\`null\`. Une seule anomalie \`authors_invalid\` reprend les erreurs du
référentiel, sans anomalie \`author_unknown\`. 7. Les thèmes
(\`categories\`) et la zone (\`region\`) de chaque enregistrement, y
compris ceux repris, sont comparés aux listes du classement
(\`classement.yml\`, contrôlé par \[check_classement()\]), casse et
accents ignorés. Une valeur reconnue est remplacée par la forme de la
liste, les doublons qui en résultent sont retirés ; une valeur hors
liste est gardée telle qu'elle est écrite. Les valeurs hors liste ne
sont pas des anomalies : le rapport de collecte les calcule. Si les
listes sont absentes ou invalides, rien n'est remplacé, et une seule
anomalie \`classement_invalid\` reprend leurs erreurs.

## See also

\[write_contents()\] pour écrire \`contents.json\`,
\[check_registry()\], \[validate_manifest()\].

## Examples

``` r
if (FALSE) { # \dontrun{
# Depuis la racine d'un clone de ofceweb/contentdb
res <- collect_contents(".", previous = "contents.json")
res
res$anomalies
write_contents(res, "contents.json")
} # }
```

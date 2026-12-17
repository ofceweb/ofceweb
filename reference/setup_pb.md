# Initialise un dépôt de policy brief (PB) OFCE

Équivalent PB de \[setup_wp()\]. Copie les gabarits embarqués dans le
package (\`inst/setup_pb/\`) à la racine du dépôt, initialise la branche
\`gh-pages\` pour la pré-publication, et adapte le \`\_quarto.yml\` avec
les métadonnées du PB (titre, numéro, année, langue, URLs).

## Usage

``` r
setup_pb(
  path = ".",
  lang = "fr",
  hypothesis = NULL,
  versionning = NULL,
  stage_target = NULL
)
```

## Arguments

- path:

  Chemin vers la racine du dépôt. Défaut \`"."\`.

- lang:

  Chaîne. Langue principale : \`"fr"\` (défaut) ou \`"en"\`.

- hypothesis:

  Logique. Active les commentaires Hypothesis. Défaut \`FALSE\`.

- versionning:

  Obsolète et ignoré (avertissement s'il est fourni) : un brouillon est
  toujours versionné, un PB publié ne l'est plus.

- stage_target:

  Chaîne. Destination de pré-publication (brouillon, \`pb\` non encore
  attribué) : \`"auto"\` (défaut), \`"ftp"\` (staging OFCE),
  \`"gh-pages"\`. Cf. \[setup_wp()\] pour la sémantique détaillée.

## Value

Invisible \`NULL\`. Appelée pour ses effets de bord.

## Details

Précondition bloquante : \`path\` doit déjà être un dépôt git (\`git
init\`, ou un clone d'un dépôt GitHub existant) — sinon la fonction
s'arrête immédiatement avec \[cli::cli_abort()\]. \`\_quarto.yml\`, lui,
n'a pas besoin d'exister au préalable : \`setup_pb()\` le crée depuis le
gabarit du package si absent.

La fonction est \*\*non-destructive\*\* pour les fichiers utilisateur :
sur un dépôt existant, les fichiers gabarits \`.qmd\` et scripts (dont
\`\_quarto.yml\`) ne sont pas écrasés, et les champs YAML ne sont mis à
jour que si l'argument correspondant a été fourni explicitement.
\`repo-url\`, \`favicon\` et \`ofce_pb: true\` sont toujours
positionnés. \`website.site-url\`/\`site-path\` sont toujours
(re)calculés dès que \`pb\` est non nul.

La zone du PB se saisit dans la clé \`zone\` de \`\_quarto.yml\` :
Quarto passe \`region\` à Typst, qui l'utilise comme réglage régional.
Sur un \`\_quarto.yml\` créé avec ofceweb 1.2.0, une clé \`region:\`
vide et son commentaire sont remplacés par \`zone:\` et le commentaire à
jour ; une clé \`region\` remplie est laissée en place, avec un message
si \`zone\` est vide.

En revanche, les \*\*workflows GitHub Actions\*\*
(\`.github/workflows/\`) sont \*\*toujours mis à jour\*\* depuis la
version de référence du package.

\`pb\` n'est \*\*pas\*\* un argument : il est soit lu depuis un
\`\_quarto.yml\` déjà existant, soit écrasé par une entrée confirmée du
registre central (\`ofce/wp-registry\`, sous-dossier \`pb/\`), jamais
choisi librement par l'appelant. Un dépôt sans \`\_quarto.yml\` et sans
entrée de registre reste un brouillon (\`pb\` absent) ; pour obtenir un
numéro, utiliser \[pb_registry_request()\] puis relancer \`setup_pb()\`
une fois la PR fusionnée. Le champ \`annee\` n'est pas utilisé pour les
PB : chaque série (clé \`pb_series\` de \`\_quarto.yml\`, \`"ofce"\` si
absente) est numérotée à partir de 1, indépendamment de l'année de
publication. Les paramètres de la série (préfixe d'URL, préfixes des
PDF, \`container-title\`) sont lus dans \`pb/index.json\` du registre
central ; si l'index est inaccessible, les champs qui en dépendent ne
sont pas recalculés.

\*\*Versions\*\* : seul un brouillon est versionné (clé \`version\`, URL
de staging \`staging.ofce.fr/repo/version/\`). À la publication (\`pb\`
attribué), la clé \`version\` est supprimée de \`\_quarto.yml\` et le PB
est déployé sans segment de version à \`www.ofce.fr/pb/path-prefixpb/\`
; une correction ultérieure se fait en redéployant à la même adresse.
\`nb\` (numéro lu par l'extension \`pb\` pour distinguer brouillon et
publié) est écrit à la publication et retiré pour un brouillon.

\`institut\` (logo du PB) vaut \`"ife"\` par défaut : il est ajouté à
\`\_quarto.yml\` s'il n'est déclaré ni là ni dans \`index.qmd\`. Il ne
dépend pas de \`pb_series\`, et une valeur existante n'est jamais
modifiée.

\`institution\` (propriétaire du contenu, préfixe de l'\`id\` du
manifeste) vaut toujours la série (\`pb_series\`) : l'\`id\` d'un PB ne
porte pas la série, et la numérotation repart de 1 dans chaque série.
Elle est écrite dans \`\_quarto.yml\` si elle est absente, et corrigée,
avec un avertissement, si elle diffère.

\`author\` est destiné à ne vivre que dans \`\_quarto.yml\` : si
\`index.qmd\` en porte une (héritage d'un ancien gabarit, ou ajout
manuel), elle est déplacée vers \`\_quarto.yml\` – remplaçant la valeur
qui y était déjà, généralement le placeholder du gabarit – puis
commentée dans \`index.qmd\`, avec un avertissement décrivant le
déplacement. Un \`index.qmd\` sans clé \`author\` ne déclenche aucune
modification.

Les extensions Quarto OFCE (\`\_extensions/\`) sont installées/mises à
jour via \[ofce::setup_quarto()\], qui les récupère depuis le dépôt
GitHub \`OFCE/ofce-quarto-extensions\` — la fonction nécessite donc un
accès réseau. Juste avant cet appel, \`setup_pb()\` vérifie aussi (via
\`check_ofce_version()\`) que le package \*\*ofce\*\* installé est en
version \`\>= 1.3.39\` — sinon la fonction s'arrête immédiatement avec
\[cli::cli_abort()\].

L'extension \`quarto-ife\` (\`\_extensions/ofceweb/\`) est installée par
\[update_quarto_ife()\] à sa dernière version publiée si elle est
absente. Présente, elle n'est pas mise à jour : un document garde la
version installée à sa création, et un appel à \[update_quarto_ife()\]
le fait passer à la dernière version.

Côté PDF, \`pb-pdf\` (LaTeX) et \`pb-typst\` (Typst) sont les deux
moteurs légitimes. Le nom du PDF de brouillon (\`pb\` non attribué) est
\`draft-prefix-repo-version.pdf\` (ex.
\`ife-draft-pb-csskvv-chn-v1.pdf\`), identique quel que soit le moteur
actif — sans segment de version si \`version\` n'est pas encore
renseignée — recalculé à chaque appel. Une fois publié (\`pb\` connu),
les deux moteurs produisent \`pdf-prefixpb.pdf\` (ex. \`IFEPB12.pdf\`).

## See also

\[render_pb()\], \[deploy_pb()\], \[pb_version_up()\],
\[update_navbar()\]

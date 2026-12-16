# Tient à jour le rapport de collecte de \`contentdb\`

Dernière étape du workflow de collecte de \`ofceweb/contentdb\`
(\`.github/workflows/collect.yml\`) : lit le rapport écrit par
\[collect_contents_ci()\], l'affiche en résumé sur la page du passage et
tient à jour l'issue « Rapport de collecte » du dépôt. Le dépôt ne
contient aucune logique.

## Usage

``` r
collect_report_ci(
  report = "collect-report.json",
  published = TRUE,
  run_url = paste0(Sys.getenv("GITHUB_SERVER_URL", "https://github.com"), "/",
    Sys.getenv("GITHUB_REPOSITORY"), "/actions/runs/", Sys.getenv("GITHUB_RUN_ID")),
  repo = Sys.getenv("GITHUB_REPOSITORY"),
  mentions = Sys.getenv("REPORT_MENTIONS"),
  token = Sys.getenv("GITHUB_TOKEN"),
  summary = Sys.getenv("GITHUB_STEP_SUMMARY"),
  backed_up = TRUE,
  sitemap_ok = TRUE,
  sitemap_report = NULL
)
```

## Arguments

- report:

  Fichier de rapport écrit par \[collect_contents_ci()\].

- published:

  \`TRUE\` si le passage a publié la base.

- run_url:

  Adresse du passage, par défaut construite avec les variables
  d'environnement de GitHub Actions.

- repo:

  Dépôt GitHub, \`propriétaire/nom\`.

- mentions:

  Logins GitHub des personnes à prévenir, séparés par des espaces ou des
  virgules (variable \`REPORT_MENTIONS\` du dépôt).

- token:

  Jeton GitHub qui peut écrire les issues du dépôt.

- summary:

  Fichier du résumé de la page du passage (\`GITHUB_STEP_SUMMARY\`) ;
  \`""\` : pas de résumé.

- backed_up:

  \`TRUE\` si la sauvegarde de la base publiée a réussi.

- sitemap_ok:

  \`TRUE\` si l'étape du sitemap a réussi.

- sitemap_report:

  Fichier écrit par \[sitemap_contents_ci()\] (sites en erreur, cause
  d'un échec), ou \`NULL\`.

## Value

\`NULL\`, invisible.

## Details

Le rapport regroupe, par section : la base non publiée, les manifestes
et déclarations en erreur, les auteurs non reconnus (ou le référentiel
invalide), le classement, et les autres anomalies de
\[collect_contents()\]. La section du classement signale les contenus
publiés sans thème, les thèmes et les zones hors des listes du
classement (\`classement.yml\`, casse et accents ignorés), ou les listes
invalides. Un contenu publié depuis 30 jours au plus est listé ; les
plus anciens sont seulement comptés, par type, et ce décompte ne garde
pas l'issue ouverte. Une zone absente n'est pas signalée.

L'issue est celle qui porte l'étiquette \`rapport-de-collecte\` (la plus
ancienne). Son état d'un passage à l'autre est gardé dans un commentaire
HTML de sa description : les clés des problèmes et une empreinte des
sections. Un problème se reconnaît à son type et à son contenu (et au
nom, pour un auteur non reconnu, ou à la valeur, pour un thème ou une
zone hors liste), pas à son message.

\* Aucun problème et pas d'issue : rien. \* Des problèmes et pas d'issue
: l'étiquette et l'issue sont créées, et un commentaire liste les
problèmes en mentionnant \`mentions\`. \* Rapport inchangé : l'issue
n'est pas modifiée. \* Rapport changé : la description est mise à jour.
Un commentaire, avec les mentions, ne liste que les problèmes nouveaux ;
un problème résolu ne donne pas de commentaire. \* Plus aucun problème :
un commentaire le dit et l'issue est fermée ; un problème qui revient la
rouvre. \* Issue fermée à la main alors qu'il reste des problèmes : elle
reste fermée tant que le rapport ne change pas, puis est rouverte et
mise à jour, avec un commentaire seulement s'il y a des problèmes
nouveaux. \* Base non publiée (\`published = FALSE\`) : signalée comme
un problème, une seule fois tant que l'échec dure ; la description garde
le lien du dernier passage. Sans fichier \`report\` (collecte qui n'a
pas abouti), les problèmes du passage précédent sont repris tels quels.
\* Base publiée mais sauvegarde en échec (\`backed_up = FALSE\`, étape
de \[backup_contents_ci()\]) : signalée comme un problème, une seule
fois tant que l'échec dure, puis retirée au premier passage dont la
sauvegarde réussit. Ignorée quand la base n'est pas publiée : rien n'a
été sauvegardé. \* Base publiée mais sitemap non mis à jour
(\`sitemap_ok = FALSE\`, étape de \[sitemap_contents_ci()\]), ou sitemap
d'un site de la liste en erreur (\`sitemap_report\`) : signalés de la
même façon, une seule fois tant que l'échec dure, chaque site à part,
puis retirés au premier passage où l'étape réussit ou le site répond.
Ignorés quand la base n'est pas publiée. \* Description marquée par
l'étape de secours du workflow (\`\<!– ofceweb-collect-fallback –\>\`,
passage échoué avant R) : traitée comme un rapport changé. La
description est réécrite sans le marqueur, ce qui réarme l'étape de
secours, et l'issue rouverte par elle est fermée s'il ne reste aucun
problème.

Le commentaire est envoyé avant que les clés ne soient écrites dans la
description : s'il échoue, ses problèmes restent nouveaux et le passage
suivant le renvoie. Il est tronqué, comme la description, sous la limite
de GitHub.

Une erreur de l'API GitHub termine la session R avec le code de sortie 1
: seul le rapport est en cause, la base a été traitée par les étapes
précédentes du workflow.

## See also

\[collect_contents_ci()\], \[collect_contents()\].

## Examples

``` r
if (FALSE) { # \dontrun{
# Dans le workflow de collecte de contentdb
ofceweb::collect_report_ci("collect-report.json", published = TRUE)
} # }
```

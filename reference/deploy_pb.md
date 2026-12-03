# Déploie un policy brief (PB) OFCE

Équivalent PB de \[deploy_wp()\]. Route le déploiement selon l'état du
registre (\`stage\` dans \`manifest.json\`) et, avant publication, selon
\`stage-target\` dans \`\_quarto.yml\` (positionné par \[setup_pb()\]) :

- \*\*Publié\*\* (\`stage: FALSE\`) : toujours vers FTP production
  (\`ftp_deploy.yml\`), quelle que soit la valeur de \`stage-target\`, à
  l'adresse unique \`www.ofce.fr/pb/site-path/\` (un PB publié n'est pas
  versionné, donc pas de page de redirection).

- \*\*Non encore publié\*\* (\`stage: TRUE\` ou \`stage\` absent) :
  destination lue depuis \`stage-target\` (\`"auto"\` réévalué à chaque
  appel selon le propriétaire GitHub actuel — \`"ftp"\` pour
  l'organisation \`ofce\`, \`"gh-pages"\` sinon ; \`"ftp"\` ou
  \`"gh-pages"\` forcent la destination).

## Usage

``` r
deploy_pb(
  path = ".",
  progress = TRUE,
  trigger = TRUE,
  full_deploy = FALSE,
  ...
)
```

## Arguments

- path:

  Chemin vers la racine du dépôt. Défaut \`"."\`.

- progress:

  Logique. Affichage de la progression. Défaut \`TRUE\`.

- trigger:

  Passé à \[site2branch()\]. Déclenche le workflow GitHub Actions FTP.
  Défaut \`TRUE\`.

- full_deploy:

  Passé à \[site2branch()\]. Défaut \`FALSE\`.

- ...:

  Arguments supplémentaires passés à \[site2branch()\].

## Value

En production ou en staging FTP, invisiblement la valeur de
\[site2branch()\] (référence au run FTP déclenché, ou \`NULL\`) ; sinon
invisiblement \`NULL\`.

## Details

Dans les deux cas, la variable GitHub Actions FTP correspondante
(\`FTP_SERVER_DIR\` ou \`FTP_STAGING_DIR\`) est resynchronisée depuis
\`\_quarto.yml\` juste avant de déclencher le workflow (voir
\[sync_ftp_dir_var()\]), pour rester correcte même si \`version\`/
\`website.site-path\` a été modifié en dehors de \[pb_version_up()\]/
\[setup_pb()\] depuis le dernier déploiement.

En production, cette resynchronisation est \*\*bloquante\*\* : sans
\`website.site-path\`, ou si \`FTP_SERVER_DIR\` ne peut pas être posée,
le déploiement est annulé avant tout push. Les workflows
\`ftp_deploy.yml\` et \`render_and_deploy.yml\` refusent eux aussi de
tourner sans cette variable.

En production, avec \`trigger = TRUE\`, \`deploy_pb()\` attend ensuite
la fin du workflow FTP et déclare le PB dans le journal de la base des
contenus (\`ofceweb/contentdb\`), selon les mêmes règles que
\[deploy_wp()\]. L'adresse d'un PB publié ne change pas : il n'est
déclaré qu'à son premier déploiement, les suivants ne font aucun commit.

## See also

\[render_pb()\], \[site2branch()\], \[pb_version_up()\],
\[pb_registry_request()\]

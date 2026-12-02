# Déploie un document de travail (WP) OFCE

Route le déploiement selon l' du registre (\`stage\` dans
\`manifest.json\`) et, avant publication, selon \`stage-target\` dans
\`\_quarto.yml\` (positionn9 par \[setup_wp()\]) :

- \*\*Publi9\*\* (\`stage: FALSE\`) : toujours vers FTP production
  (\`ftp_deploy.yml\`), quelle que soit la valeur de \`stage-target\`.

- \*\*Non encore publi9\*\* (\`stage: TRUE\` ou \`stage\` absent) :
  destination lue depuis \`stage-target\` :

  - \`"auto"\` : r99 0 \*\*chaque appel\*\* de \`deploy_wp()\`, selon le
    propri GitHub \*actuel\* du d – \`"ftp"\` (staging OFCE,
    \`ftp_stage.yml\`, branche \`site-staging\`) pour l'organisation
    \`ofce\`, \`"gh-pages"\` (\`quarto publish gh-pages\`) sinon.
    \`"auto"\` est conserv9 litt dans \`\_quarto.yml\` par
    \[setup_wp()\] – un transfert de propri9 du d vers (ou hors de)
    \`ofce\` change donc la destination d le prochain \`deploy_wp()\`,
    sans repasser par \[setup_wp()\].

  - \`"ftp"\` : FTP staging (\`ftp_stage.yml\`, branche
    \`site-staging\`) ind du propri actuel du d.

  - \`"gh-pages"\` : GitHub Pages (\`quarto publish gh-pages\`) ind du
    propri actuel du d.

## Usage

``` r
deploy_wp(
  path = ".",
  progress = TRUE,
  trigger = TRUE,
  full_deploy = FALSE,
  ...
)
```

## Arguments

- path:

  Chemin vers la racine du d. D \`"."\`.

- progress:

  Logique. Affichage de la progression. D \`TRUE\`.

- trigger:

  Pass9 0 \[site2branch()\] (WP staged ou publi9 uniquement). D le
  workflow GitHub Actions FTP. D \`TRUE\`.

- full_deploy:

  Pass9 0 \[site2branch()\]. D \`FALSE\`.

- ...:

  Arguments suppl pass 0 \[site2branch()\].

## Value

En production ou en staging FTP, invisiblement la valeur de
\[site2branch()\] (référence au run FTP déclenché, ou \`NULL\`) ; sinon
invisiblement \`NULL\`.

## Details

Dans les deux cas, la variable GitHub Actions FTP correspondante
(\`FTP_SERVER_DIR\` ou \`FTP_STAGING_DIR\`) est resynchronis depuis
\`\_quarto.yml\` juste avant de d le workflow (voir
\[sync_ftp_dir_var()\]), pour rester correcte m si \`version\`/
\`website.site-path\` a 9 modifi9 en dehors de \[wp_version_up()\]/
\[setup_wp()\] depuis le dernier d.

En production, cette resynchronisation est \*\*bloquante\*\* et porte
sur \`FTP_SERVER_DIR\` et \`FTP_REDIRECT_DIR\` : sans
\`website.site-path\`, ou si l'une des deux variables ne peut pas pos,
le d est annul9 avant tout push. Les workflows \`ftp_deploy.yml\`,
\`ftp_redirect.yml\` et \`render_and_deploy.yml\` refusent eux aussi de
tourner sans ces variables.

En production, avec \`trigger = TRUE\`, \`deploy_wp()\` attend ensuite
la fin du workflow FTP (15 minutes au plus) et déclare le WP dans le
journal de la base des contenus (\`ofceweb/contentdb\`), au nom de la
personne qui déploie : un commit sur le fichier du WP dans
\`registry/\`, avec l'adresse du manifeste de la version déployée. Rien
n'est déclaré si le FTP échoue ou si le manifeste publié est invalide ;
un WP déjà déclaré avec la même adresse ne fait aucun commit ; un WP
retiré (\`status: retired\`) n'est pas republié. Si la déclaration est
impossible (pas de droit d'écriture sur \`contentdb\`, réseau), le
déploiement reste fait et un avertissement affiche le fichier à
committer par un admin. Avec \`trigger = FALSE\`, rien n'est déclaré. Le
staging et GitHub Pages ne sont jamais déclarés.

## Working Paper (WP) Users

## See also

\[render_wp()\], \[site2branch()\], \[wp_version_up()\],
\[wp_registry_request()\]

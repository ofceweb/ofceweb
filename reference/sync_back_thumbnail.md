# Reporte les vignettes générées pendant le rendu vers les posts source

Pendant l'exécution d'un post, \`ofce::girafy()\` écrit l'image déclarée
dans le YAML (\`image:\`) à partir du graphe du chunk dont le label est
égal au nom de cette image (extension exclue). Cette image n'existe que
dans la copie de rendu (\`\_fr/fr/...\`) : elle est ici recopiée dans
\`posts/\`.

## Usage

``` r
sync_back_thumbnail(cached, lang)
```

## Arguments

- cached:

  Data frame renvoyé par \[get_from_cache()\] (colonnes \`from_cache\`,
  \`origin\`, \`source\`, \`name\`, \`yaml\`).

- lang:

  Chaîne. \`"fr"\` ou \`"en"\`.

## Value

Invisiblement, le nombre de vignettes reportées.

## Details

La présence de l'image dans la copie de rendu suffit à prouver qu'elle a
été générée : on ne dépend ni de \`ofce.savegraph\` ni du dossier
\`\_sav_graph/\`. Un post qui n'a pas été ré-exécuté (servi par
\`\_freeze/\` ou par \`\_posts_cache/\`) n'a pas d'image dans la copie
de rendu et est ignoré.

L'image est reportée si elle est absente de \`posts/\`, ou si elle y est
présente sous un nom généré à chaque exécution (\`thumbnail\*\`,
\`fig-\*\` ou \`nofig-\*\`, en \`.png\`, \`.svg\`, \`.jpg\` ou
\`.jpeg\`) et que son contenu a changé. Une image fournie par l'auteur
n'est jamais écrasée.

Avec \`image: fig-label\` dans le YAML du post (transformé en
\`fig-label.png\` par \[copy_post()\]), la vignette vient du chunk
\`label\`. Le préfixe \`nofig-\` (chunk sans renvoi croisé ni titre de
figure) est traité de la même façon que \`fig-\`.

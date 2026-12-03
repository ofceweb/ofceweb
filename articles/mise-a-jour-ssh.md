# Mettre à jour un dépôt pour publier par SSH

## Publication par SSH

Depuis la version 1.1.0 d’`ofceweb`, les workflows installés par
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md),
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md),
[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
et
[`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
publient sur l’hébergement de l’OFCE par SSH, avec l’action
`ofceweb/ssh-deploy`. Les workflows précédents publiaient en FTP, un
protocole qui envoie le mot de passe du compte en clair à chaque
publication.

Un dépôt garde ses workflows tant qu’on ne relance pas sa fonction
`setup_*()`. Il continue alors de publier en FTP. Un dépôt qui ne publie
plus, comme une prévision ancienne, n’a pas besoin d’être mis à jour.

## Prérequis

Chaque compte de l’hébergement a une clé SSH, déposée comme secret de
l’organisation GitHub `OFCE` à côté de l’identifiant du compte. Le dépôt
n’a rien à configurer.

| Type de dépôt | Fonction | Production | Staging |
|:---|:---|:---|:---|
| Document de travail | [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md) | `WP_USER`, `WP_SSH_KEY` | `STAGING_USER`, `STAGING_SSH_KEY` |
| Policy brief | [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md) | `PB_USER`, `PB_SSH_KEY` | `STAGING_USER`, `STAGING_SSH_KEY` |
| Prévision | [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md) | `PREV_USER`, `PREV_SSH_KEY` | `STAGING_USER`, `STAGING_SSH_KEY` |
| Mini-site | [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md) | selon l’emplacement : `STAGING_*`, `WP_*` ou `THREEME_*` | `STAGING_USER`, `STAGING_SSH_KEY` |

La clé `THREEME_SSH_KEY` est déposée dans le seul dépôt qui s’en sert,
`threeme_ref`.

La publication demande aussi `GITHUB_PAT` et `DEPLOY_PAT` dans
l’environnement, comme avant : voir
[`vignette("prerequisites")`](https://ofceweb.github.io/ofceweb/articles/prerequisites.md).

## Mise à jour d’un dépôt

1.  Installer la version 1.1.0 du package, ou une version plus récente,
    puis redémarrer R.

    ``` r

    pak::pak("ofceweb/ofceweb")
    packageVersion("ofceweb")
    ```

2.  Se placer à la racine du dépôt, sur sa branche principale à jour, et
    relancer la fonction de son type.

    ``` r

    ofceweb::setup_wp()    # document de travail
    ofceweb::setup_pb()    # policy brief
    ofceweb::setup_prev()  # prévision
    ```

    Pour un mini-site,
    [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
    doit recevoir l’emplacement où le site est déjà publié, c’est-à-dire
    le premier segment du `site-path` de `_quarto.yml` (`staging`, `wp`
    ou `threeme`). Sans cet argument, la fonction prend `staging` : un
    site publié sous `wp/` publierait alors avec le compte de staging,
    dans un dossier qui n’est pas le sien.

    ``` r

    # _quarto.yml contient site-path: wp/mon-site/v0
    ofceweb::setup_site(ofce_server_location = "wp")
    ```

3.  Relire les changements avec `git status` et `git diff`. La fonction
    remplace les fichiers de `.github/workflows/`. Elle peut aussi
    mettre à jour d’autres fichiers, comme les extensions Quarto, qui se
    commitent ou s’écartent comme à l’habitude.

4.  Commiter les workflows et les pousser sur la branche principale.
    GitHub Actions lit les workflows sur cette branche, et la
    publication suivante utilise donc les nouveaux.

5.  Publier comme d’habitude, par exemple avec
    [`publish()`](https://ofceweb.github.io/ofceweb/reference/publish.md).

## Vérification de la publication

Dans l’onglet **Actions** du dépôt, le run de la publication contient
une étape **Publication par SSH**, ou **Publication par SSH de la
redirection** pour une page de redirection, qui utilise
`ofceweb/ssh-deploy@v1`. Aucune étape ne mentionne `FTP-Deploy-Action`.

Le journal de cette étape donne, dans l’ordre :

- la ligne `Dossier de publication :`, suivie du dossier du serveur où
  le site est publié ;
- la ligne `Fichiers à supprimer :`, suivie des fichiers supprimés sur
  le serveur, un par ligne ;
- une ligne par fichier envoyé, qui commence par `<f`.

L’action ne supprime que des fichiers qu’une publication précédente du
même dépôt avait envoyés et qui ont disparu du site rendu. Elle garde
pour cela la liste des fichiers publiés sur le serveur, dans
`.ssh-deploy-files.txt`. Elle ne supprime jamais un fichier déposé par
un autre dépôt ou à la main.

À sa première publication par SSH, un dépôt supprime donc les fichiers
retirés du site depuis sa dernière publication en FTP : ils apparaissent
sous `Fichiers à supprimer :`.

## Messages d’erreur

| Message dans le journal | Cause | Correction |
|:---|:---|:---|
| `Load key "…": error in libcrypto` | Le secret `*_SSH_KEY` ne contient pas la clé entière, souvent sans ses lignes `-----BEGIN OPENSSH PRIVATE KEY-----` et `-----END OPENSSH PRIVATE KEY-----` | Recoller le fichier de la clé en entier dans le secret |
| `Permission denied (publickey)` | La clé ne correspond pas au compte `*_USER`, ou le compte n’accepte pas SSH | Vérifier que la clé et l’identifiant désignent le même compte |
| `server-dir n'est pas défini : rien n'est envoyé ni supprimé` | La variable GitHub du dossier de publication (`FTP_SERVER_DIR`, `FTP_REDIRECT_DIR`…) est absente | Relancer la fonction `setup_*()` du dépôt |

Dans ces trois cas, rien n’a été envoyé ni supprimé sur le serveur.

## Page « Dernière prévision »

La page « Dernière prévision », `prev/derniere/`, renvoie vers la
prévision courante. Elle se met à jour à la main, depuis la racine du
dépôt de la nouvelle prévision, juste après sa première publication :

``` r

ofceweb:::push_prev_redirect()
```

La fonction lit la prévision dans le `site-path` de
`_quarto-publish.yml`, génère la page, la pousse sur la branche
`site-redirect` du dépôt et lance le workflow `ftp_redirect.yml`, qui la
publie par SSH. Une fois la publication terminée, la page « Dernière
prévision » du site mène à la nouvelle prévision.

Une prévision ancienne republiée pour être corrigée ne lance pas cette
fonction : la page renverrait sinon vers l’ancienne prévision.

## Dépôts particuliers

Les dépôts qui n’ont qu’un workflow `ftp_deploy_profile.yml`, comme
`OFCE/ofce`, se mettent à jour à leur prochain
[`deploy_flash()`](https://ofceweb.github.io/ofceweb/reference/deploy_flash.md),
sans autre action.

Un dépôt dont les workflows ont été écrits à la main, et que les
fonctions `setup_*()` ne savent pas remettre au modèle, se met à jour au
cas par cas.

`OFCE/threeme_ref` et `OFCE/les_archives` sont protégés par un mot de
passe et publient par SSH avec des workflows réglés à la main.
[`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
ne doit pas y être relancé : il remplacerait ces workflows par ceux du
modèle, dont la publication en production ne chiffre pas les pages, et
le site serait mis en ligne sans mot de passe. Un mini-site qui chiffre
sa publication en production relève du même cas.

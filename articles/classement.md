# Classer un contenu : thèmes et zone

Chaque contenu de la base des contenus porte des **thèmes** (champ
`categories`) et, s’il y a lieu, une **zone** géographique (champ
`region` du manifeste, clé `zone` de l’en-tête d’un document). Le site
les affiche en étiquettes et par un drapeau, et sa recherche filtre par
thème et par zone. Pour que ces filtres fonctionnent, les valeurs
viennent de deux listes fermées, arrêtées par l’institut.

## Où sont les listes

Les deux listes vivent dans le fichier
[`classement.yml`](https://github.com/ofceweb/contentdb/blob/main/classement.yml)
du dépôt `ofceweb/contentdb` :

``` yaml
themes:
  - fr: Politique budgétaire
    en: Fiscal policy
  - fr: Emploi
    en: Employment
regions:
  - code: fr
    fr: France
    en: France
  - code: eu
    fr: Union européenne
    en: European Union
```

Un thème a un libellé français et un libellé anglais. Une zone a un
code, celui qu’on écrit, et deux libellés, qui servent à l’affichage.

## Quoi écrire

**Thèmes.** Écrivez un ou plusieurs libellés de la liste, en général
dans la langue du contenu : « Politique budgétaire » dans un document
français, « Fiscal policy » dans sa traduction. Les deux libellés sont
acceptés quelle que soit la langue. Il n’y a pas de limite au nombre de
thèmes.

**Zone.** Écrivez le code d’une zone (`fr`, `eu`…), une seule par
contenu, ou rien : la zone est facultative.

La casse et les accents n’ont pas d’importance : `politique budgetaire`
ou `POLITIQUE BUDGÉTAIRE` sont reconnus comme « Politique budgétaire »,
et `FR` comme `fr`. Le manifeste et la base portent alors la forme de la
liste ; votre en-tête n’est pas modifié. Toute autre différence (faute
de frappe, pluriel, mot en plus) rend la valeur hors liste.

### Document de travail ou policy brief

Dans `_quarto.yml` (ou dans l’en-tête de `index.qmd`) :

``` yaml
categories: [Politique budgétaire, Dette publique]
zone: fr
```

N’écrivez pas la zone dans `region` : Quarto passe cette clé à Typst,
qui s’en sert comme réglage régional du PDF et n’accepte qu’un code pays
à deux lettres. Une zone comme `world` y empêcherait la compilation du
PDF.

Mettez d’abord ofceweb à jour : une version antérieure à 1.2.2 ne lit
pas `zone`. Dans un dépôt créé avant 1.2.2, relancez ensuite
[`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
ou
[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
: une clé `region:` vide du gabarit 1.2.0 est remplacée par `zone:`,
avec son commentaire. Une clé `region` remplie reste en place, et un
message rappelle que la zone se saisit dans `zone`. Un dépôt créé avant
1.2.0 n’a aucune des deux clés : ajoutez `zone:` à la main, à côté de
`categories`.

### Billet du blog ou Écographe

Dans l’en-tête du billet :

``` yaml
categories: ["Politique budgétaire", "Écographe"]
zone: fr
```

Les libellés de série (« Écographe », « EcoGraph ») restent dans
l’en-tête pour l’affichage du blog ; ils ne sont pas des thèmes et ne
sont pas contrôlés. Dans la traduction anglaise :

``` yaml
categories: ["Fiscal policy"]
zone: fr
```

Le blog affiche ses étiquettes telles qu’elles sont écrites dans
l’en-tête.

### Publication en PDF seul

Dans le manifeste écrit à la main (voir
[`vignette("pdf-seul")`](https://ofceweb.github.io/ofceweb/articles/pdf-seul.md))
:

``` json
"categories": ["Politique budgétaire"],
"region": "fr",
```

Un manifeste JSON garde le champ `region` : seul l’en-tête d’un document
Quarto utilise `zone`, parce que Typst réserve `region` à son réglage
régional. Au rendu, ofceweb lit `zone` dans l’en-tête et l’écrit dans le
champ `region` du manifeste.

## Ce que vous voyez au rendu

Avant le rendu d’un document de travail ou d’un policy brief,
[`check()`](https://ofceweb.github.io/ofceweb/reference/check.md)
télécharge les listes et affiche une ligne `classement`. Pour un billet,
[`submit_blog()`](https://ofceweb.github.io/ofceweb/reference/submit_blog.md)
affiche la même ligne avant la soumission :

- tout est dans la liste : la ligne est verte ;
- une valeur est hors liste : un avertissement nomme la valeur et son
  champ, et renvoie vers la liste. Le rendu et le déploiement continuent
  : la valeur entre dans le manifeste telle qu’elle est écrite ;
- la liste est injoignable (pas de réseau, GitHub indisponible) : un
  avertissement dit que le classement n’a pas été contrôlé, et le rendu
  continue. Les valeurs sont écrites telles quelles ; la collecte les
  remettra dans la forme de la liste.

Les listes sont téléchargées une fois par session R : relancez R pour
prendre en compte une liste modifiée pendant la session.

Au rendu du blog, le manifeste du blog liste dans un seul avertissement
les billets qui ont une valeur hors liste. Le blog se rend dans GitHub
Actions : cet avertissement n’apparaît que dans le journal du rendu.
Pour l’auteur d’un billet, le vrai signal est le rapport de collecte.

## Ce que dit le rapport de collecte

À chaque passage, la collecte de `contentdb` compare les thèmes et la
zone de chaque contenu aux listes, y compris les contenus en PDF seul,
et remet les valeurs reconnues dans la forme de la liste. L’issue «
Rapport de collecte » de `contentdb` a une section **Classement** qui :

- liste un par un les contenus publiés depuis 30 jours au plus qui n’ont
  pas de thème, ou qui ont un thème ou une zone hors liste, avec la
  valeur en cause ;
- compte seulement, par type, les contenus plus anciens. Ce décompte ne
  garde pas l’issue ouverte ;
- signale des listes invalides : les valeurs restent alors telles
  qu’elles sont écrites jusqu’à la correction.

Une zone absente n’est pas signalée. Une valeur hors liste reste dans la
base telle qu’elle est écrite ; le site ne retient que les valeurs de la
liste.

## Corriger ou demander une valeur

Une valeur hors liste se corrige dans l’en-tête, avec un thème ou une
zone de la liste, puis en redéployant le contenu.

S’il manque une valeur à la liste, demandez-la à l’institut : la liste
se modifie par une pull request sur `classement.yml`, que son contrôle
vérifie (le README de `contentdb` explique comment). Une fois la pull
request fusionnée, le rendu suivant et la collecte suivante acceptent la
nouvelle valeur, sans nouvelle version d’ofceweb.

Pour contrôler un fichier de listes avant de proposer la pull request :

``` r

ofceweb::check_classement("classement.yml")
```

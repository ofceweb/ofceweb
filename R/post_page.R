# Page d'un billet du blog : copy_post() écrit autour du texte de l'auteur la structure
# d'une page d'article de `quarto-ife` (bandeau, sommaire, texte, partage, actions,
# articles liés). C'est celle des articles d'exemple du site de l'IFE. Le fichier de
# l'auteur ne change pas. Le PDF du même billet ignore cette structure, que
# l'extension retire hors HTML (`ife-website/article/page-layout.lua`).

# La classe `column-screen` est écrite en HTML brut : dans un bloc Markdown, Quarto
# changerait aussi la mise en page du PDF.
.post_screen <- function(lines) {
  c("```{=html}", "<div class=\"column-screen\">", "```", "",
    lines, "",
    "```{=html}", "</div>", "```")
}

.post_head <- c(
  .post_screen(c("{{< ife-article-band >}}", "", "{{< ife-article-info >}}")),
  "",
  "::::::::::::: {.ife-article}",
  ":::::::::::: {.ife-article__inner}",
  "::::::::::: {.ife-article__start}",
  ":::::::::::",
  "",
  "::::::::::: {.ife-article__main}",
  ""
)

.post_tail <- c(
  "",
  "{{< ife-article-authors >}}",
  "",
  "{{< ife-article-share >}}",
  ":::::::::::",
  "",
  "::::::::::: {.ife-article__end}",
  "{{< ife-article-actions >}}",
  ":::::::::::",
  "::::::::::::",
  ":::::::::::::",
  "",
  .post_screen(c("{{< ife-article-same-author >}}", "", "{{< ife-article-related >}}"))
)

# Bloc de liens du template, dans la page seulement : le PDF a ses propres rubriques.
.post_links <- function(title, lines) {
  c("", "::::: {.content-visible when-format=\"html\"}", ":::: {.ife-links}",
    paste("##", title), "", lines, "::::", ":::::")
}

# « Voir aussi » : les liens de la clé `extraref`, une liste de `texte` et `lien`.
.post_see_also <- function(extraref, lang) {
  if (!length(extraref)) return(NULL)
  items <- vapply(extraref, function(ref) {
    if (is.null(ref$lien)) paste("-", ref$texte) else paste0("- [", ref$texte, "](", ref$lien, ")")
  }, "")
  .post_links(if (lang == "en") "See also" else "Voir aussi", items)
}

# Bibliographie : Quarto l'ajoute en fin de document, sous l'article, sauf si le texte
# dit où la mettre. L'extension retire ce bloc quand le billet ne cite rien.
.post_references <- function(yaml, body, lang) {
  if (is.null(yaml$bibliography) || any(grepl("#refs\\b", body))) return(NULL)
  .post_links(if (lang == "en") "Bibliography" else "Bibliographie", c("::: {#refs}", ":::"))
}

# Bloc `ife-article` de l'en-tête : ce que Quarto n'a pas. `kind` : blog, gow ou
# ecograph ; `year` : année du dossier du billet, si sa date est illisible.
.post_article <- function(yaml, kind, lang, year, pdf) {
  source <- if (kind == "ecograph") "IFE" else "OFCE"
  date <- blog_date(yaml$date)
  if (!is.null(date)) year <- substr(date, 1, 4)
  authors <- paste(unlist(manifest_authors(yaml)), collapse = ", ")

  article <- list(
    type = if (kind == "blog") "Blog" else "Ecograph",
    source = source,
    citation = if (lang == "en")
      paste0(authors, " (", year, "). \u201c", yaml$title, "\u201d, *", source, " Blog*.")
    else
      paste0(authors, " (", year, "). \u00ab ", yaml$title, " \u00bb, *Blog de l'", source, "*.")
  )
  if (!is.null(yaml$nb)) article$collection <- switch(
    kind,
    gow = paste0("L'\u00c9coGraphe n\u00b0", yaml$nb, " (", year, ")"),
    ecograph = paste0("EcoGraph n\u00b0", yaml$nb, " (IFE - ", year, ")")
  )
  if (!is.null(pdf)) article$downloads <- list(list(format = "PDF", file = pdf))
  article
}

# Liens de langue de l'en-tête, relatifs à la page du billet. Un billet sans traduction
# mène à la liste du blog dans l'autre langue.
.post_lang_links <- function(folder, translated) {
  up <- .post_up(folder)
  list(
    fr = paste0(up, "fr/", folder, "/"),
    en = if (isTRUE(translated)) paste0(up, "en/", folder, "/") else paste0(up, "index.en.html")
  )
}

# Chemin de la page d'un billet (`fr/{folder}/`) vers la racine du blog.
.post_up <- function(folder) {
  strrep("../", length(fs::path_split(folder)[[1]]) + 1L)
}

# Réécrit le billet copié : en-tête `yaml`, puis le texte dans la structure de l'article.
write_post_page <- function(yaml, path, lang) {
  body <- readLines(path, warn = FALSE)
  body <- body[seq_along(body) > grep("^---\\s*$", body)[2]]
  put_yaml(
    yaml, path,
    insert = c("", .post_head),
    append = c(
      .post_see_also(yaml$extraref, lang),
      .post_references(yaml, body, lang),
      .post_tail
    )
  )
}

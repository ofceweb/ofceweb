#' Reporte les vignettes générées pendant le rendu vers les posts source
#'
#' Pendant l'exécution d'un post, `ofce::girafy()` écrit l'image déclarée dans
#' le YAML (`image:`) à partir du graphe du chunk dont le label est égal au nom
#' de cette image (extension exclue). Cette image n'existe que dans la copie
#' de rendu (`_fr/fr/...`) : elle est ici recopiée dans `posts/`.
#'
#' La présence de l'image dans la copie de rendu suffit à prouver qu'elle a été
#' générée : on ne dépend ni de `ofce.savegraph` ni du dossier `_sav_graph/`.
#' Un post qui n'a pas été ré-exécuté (servi par `_freeze/` ou par
#' `_posts_cache/`) n'a pas d'image dans la copie de rendu et est ignoré.
#'
#' L'image est reportée si elle est absente de `posts/`, ou si elle y est
#' présente sous un nom généré à chaque exécution (`thumbnail*`, `fig-*` ou
#' `nofig-*`, en `.png`, `.svg`, `.jpg` ou `.jpeg`) et que son contenu a changé.
#' Une image fournie par l'auteur n'est jamais écrasée.
#'
#' Avec `image: fig-{label}` dans le YAML du post (transformé en
#' `fig-{label}.png` par [copy_post()]), la vignette vient du chunk `{label}`.
#' Le préfixe `nofig-` (chunk sans renvoi croisé ni titre de figure) est
#' traité de la même façon que `fig-`.
#'
#' @param cached Data frame renvoyé par [get_from_cache()] (colonnes
#'   `from_cache`, `origin`, `source`, `name`, `yaml`).
#' @param lang Chaîne. `"fr"` ou `"en"`.
#' @return Invisiblement, le nombre de vignettes reportées.
#' @keywords internal
sync_back_thumbnail <- function(cached, lang) {
  to_sync <- dplyr::filter(cached, !from_cache)

  n <- purrr::pmap_int(to_sync, \(origin, source, name, yaml, ...) {
    image <- post_image_name(yaml[["image"]])
    if (!is.character(image) || length(image) != 1L || image == "")
      return(0L)
    generated <- fs::path_join(c(origin, image))
    if (!fs::file_exists(generated)) return(0L)

    target <- fs::path_join(c(source, image))
    if (fs::file_exists(target)) {
      if (!thumbnail_generated(image)) return(0L)
      if (identical(unname(tools::md5sum(generated)),
                    unname(tools::md5sum(target))))
        return(0L)
    }

    fs::dir_create(fs::path_dir(target))
    fs::file_copy(generated, target, overwrite = TRUE)
    cli::cli_alert_success(
      "{name} ({lang}) : image {.file {image}} reportée dans posts/")
    1L
  })

  if (sum(n) == 0L)
    cli::cli_alert_info("Vignettes ({lang}) : aucune image créée.")
  invisible(sum(n))
}

# Images régénérées à chaque exécution du post
thumbnail_generated <- function(image) {
  file <- fs::path_file(image)
  stringr::str_detect(
    file,
    paste0("^(thumbnail|", post_figure_prefix, ")[^/]*\\.(png|svg|jpe?g)$"))
}

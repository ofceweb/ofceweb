# Adresse publique du site de l'OFCE. Toutes les adresses de production que le
# package écrit en partent : site-url, citation, manifestes, sitemap. Les
# adresses de staging (staging.ofce.fr) n'en dépendent pas.
ofce_public_url <- function(path = "") {
  paste0("https://ife.eco/ofce/", path)
}

# Remplace les anciennes adresses du site de l'OFCE dans les champs
# `affiliation-url` des lignes d'un fichier YAML. Seule l'adresse nue est
# remplacée : une autre valeur, les guillemets et les commentaires sont gardés.
patch_affiliation_url <- function(lines) {
  sub(
    paste0("^(\\s*(?:- +)?affiliation-url:\\s+)([\"']?)",
           "https?://(?:www\\.)?ofce\\.(?:fr|sciences-po\\.fr)/?",
           "\\2(\\s*|\\s+#.*)$"),
    paste0("\\1\\2", ofce_public_url(), "\\2\\3"),
    lines,
    perl = TRUE
  )
}

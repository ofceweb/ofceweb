# Adresse publique du site de l'OFCE. Toutes les adresses de production que le
# package écrit en partent : site-url, citation, manifestes, sitemap. Les
# adresses de staging (staging.ofce.fr) n'en dépendent pas.
ofce_public_url <- function(path = "") {
  paste0("https://ife.eco/ofce/", path)
}

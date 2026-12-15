# Les listes du classement ne sont jamais téléchargées dans les tests : la
# session les tient pour injoignables, et un test qui en a besoin remplace
# classement_fetch().
.manifest_cache$classement <- NULL
.manifest_cache$classement_fetched <- TRUE

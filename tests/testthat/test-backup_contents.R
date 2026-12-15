contents_url <- "https://ife.eco/data/contents.json"
backup_url <- "https://ife.eco/data/backups/"

# Faux hébergement : `srv$files` liste les noms du dossier des copies,
# `srv$content` garde le contenu des copies envoyées. `fail` : commande qui
# répond en échec ("envoi", "liste" ou "suppression"). `served` : texte servi
# à l'adresse publique à la place de la copie ; une condition : téléchargement
# en échec.
local_backup <- function(files = character(), fail = NULL, served = NULL, env = parent.frame()) {
  srv <- new.env()
  srv$files <- files
  srv$content <- list()
  srv$commands <- character()
  srv$fetched <- character()
  exit <- new.env()
  local_mocked_bindings(
    collect_now = function() "2026-12-15T06:17:42Z",
    collect_ci_exit = function(status) {
      exit$status <- status
      rlang::abort("sortie de la CI", class = "test_ci_exit")
    },
    backup_ssh = function(ssh, command, input = NULL) {
      srv$commands <- c(srv$commands, command)
      kind <- if (startsWith(command, "mkdir")) "envoi" else if (startsWith(command, "ls")) "liste" else "suppression"
      if (identical(fail, kind)) return(list(status = 1L, output = "Permission denied"))
      if (kind == "envoi") {
        name <- sub(".* '?backups/([^' ]+)'?$", "\\1", command)
        srv$files <- union(srv$files, name)
        srv$content[[name]] <- readBin(input, "raw", file.size(input))
        return(list(status = 0L, output = character()))
      }
      if (kind == "liste") return(list(status = 0L, output = srv$files))
      gone <- regmatches(command, gregexpr("'[^']+'", command))[[1]]
      gone <- setdiff(gsub("'", "", gone), "backups")
      srv$files <- setdiff(srv$files, gone)
      list(status = 0L, output = character())
    },
    backup_fetch = function(url, dest) {
      srv$fetched <- c(srv$fetched, url)
      if (inherits(served, "condition")) return(list(error = conditionMessage(served)))
      name <- sub("\\?.*$", "", sub("^.*/", "", url))
      bytes <- if (is.null(served)) srv$content[[name]] else charToRaw(served)
      if (is.null(bytes)) return(list(error = "HTTP 404 Not Found"))
      writeBin(bytes, dest)
      list(path = dest)
    },
    .env = env
  )
  srv$exit <- exit
  srv
}

local_base <- function(text = '[{"id":"ofce-wp-2026-6-fr"}]\n', env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  writeBin(charToRaw(enc2utf8(text)), path)
  path
}

run_backup <- function(path, url = contents_url, user = "ofceslud-contentdb", key = "cle") {
  tryCatch(
    suppressMessages(backup_contents_ci(path, contents_url = url, user = user, key = key)),
    test_ci_exit = function(e) NULL
  )
}

old_files <- c(
  "contents-2026-08-03T0017Z.json", # première d'août : gardée
  "contents-2026-08-20T1217Z.json",
  "contents-2026-10-01T0017Z.json", # première d'octobre, septembre sans copie
  "contents-2026-10-31T1817Z.json",
  "contents-2026-11-02T0617Z.json", # première de novembre, avant la limite
  "contents-2026-11-10T0617Z.json",
  "contents-2026-11-15T0017Z.json", # juste avant la limite des 30 jours
  "contents-2026-11-15T0617Z.json", # pile 30 jours : gardée
  "contents-2026-11-20T0617Z.json",
  "contents-2026-12-15T0017Z.json"
)
foreign_files <- c("notes.txt", "contents-2026-01-01.json", ".contents-2026-02-01T0017Z.json.tmp", "contents-2026-02-01T0017Z.json.bak")
expected_deleted <- c(
  "contents-2026-08-20T1217Z.json", "contents-2026-10-31T1817Z.json",
  "contents-2026-11-10T0617Z.json", "contents-2026-11-15T0017Z.json"
)

test_that("rotation : tout sur 30 jours, puis la première copie de chaque mois", {
  now <- as.POSIXct("2026-12-15 06:17:00", tz = "UTC")
  expect_equal(backup_rotation(c(old_files, foreign_files), now), expected_deleted)
  # L'ordre des noms ne change rien.
  expect_equal(backup_rotation(rev(c(foreign_files, old_files)), now), expected_deleted)
})

test_that("rotation : sans copie, ou sans copie ancienne, rien à supprimer", {
  now <- as.POSIXct("2026-12-15 06:17:00", tz = "UTC")
  expect_equal(backup_rotation(character(), now), character())
  expect_equal(backup_rotation(c("contents-2026-12-15T0617Z.json", foreign_files), now), character())
})

test_that("une copie horodatée, identique à la base, est envoyée et relue à son adresse publique", {
  srv <- local_backup()
  path <- local_base('[{"id":"ofce-wp-2026-6-fr","title":"Écart"}]\n')
  name <- run_backup(path)

  expect_null(srv$exit$status)
  expect_equal(name, "contents-2026-12-15T0617Z.json")
  expect_equal(srv$files, name)
  expect_identical(srv$content[[name]], readBin(path, "raw", file.size(path)))
  # Écrite sous un nom temporaire puis renommée.
  expect_match(srv$commands[1], ".contents-2026-12-15T0617Z.json.tmp", fixed = TRUE)
  expect_match(srv$commands[1], "mv ", fixed = TRUE)
  expect_true(startsWith(srv$fetched, paste0(backup_url, name, "?run=")))
})

test_that("le nettoyage supprime ce que rend la rotation, jamais un fichier hors format", {
  srv <- local_backup(c(old_files, foreign_files))
  run_backup(local_base())

  expect_null(srv$exit$status)
  expect_setequal(srv$files, c(setdiff(old_files, expected_deleted), foreign_files, "contents-2026-12-15T0617Z.json"))
})

test_that("un envoi en échec sort en 1 sans rien supprimer", {
  srv <- local_backup(old_files, fail = "envoi")
  run_backup(local_base())

  expect_equal(srv$exit$status, 1L)
  expect_setequal(srv$files, old_files)
  expect_length(srv$commands, 1L)
})

test_that("une copie illisible à son adresse publique sort en 1 sans rien supprimer", {
  srv <- local_backup(old_files, served = simpleCondition("Timeout was reached"))
  run_backup(local_base())
  expect_equal(srv$exit$status, 1L)
  expect_true(all(old_files %in% srv$files))
  expect_false(any(startsWith(srv$commands, "ls")))
})

test_that("une copie servie différente de la base sort en 1 sans rien supprimer", {
  srv <- local_backup(old_files, served = "[]")
  run_backup(local_base())
  expect_equal(srv$exit$status, 1L)
  expect_true(all(old_files %in% srv$files))
  expect_false(any(startsWith(srv$commands, "ls")))
})

test_that("une liste ou une suppression en échec sort en 1", {
  srv <- local_backup(old_files, fail = "liste")
  run_backup(local_base())
  expect_equal(srv$exit$status, 1L)

  srv <- local_backup(old_files, fail = "suppression")
  run_backup(local_base())
  expect_equal(srv$exit$status, 1L)
})

test_that("un réglage manquant sort en 1 sans connexion", {
  for (args in list(list(url = ""), list(user = ""), list(key = ""))) {
    srv <- local_backup()
    do.call(run_backup, c(list(local_base()), args))
    expect_equal(srv$exit$status, 1L)
    expect_length(srv$commands, 0L)
  }
})

test_that("une base absente sort en 1 sans connexion", {
  srv <- local_backup()
  run_backup(file.path(tempdir(), "absente.json"))
  expect_equal(srv$exit$status, 1L)
  expect_length(srv$commands, 0L)
})

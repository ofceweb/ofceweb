# Comment- and layout-preserving YAML editing primitives.
#
# yaml::read_yaml()/write_yaml() round-trip a YAML file through a plain R
# list: comments, blank-line spacing, key ordering, and quoting style are
# all lost on write. The functions below instead edit the raw text lines of
# a YAML file in place, touching only the specific key requested and
# leaving everything else byte-identical. They are deliberately narrow: a
# small indentation-based scanner, not a general YAML parser, and only
# understand plain block-style mappings/sequences (the style used
# throughout the package's own `_quarto.yml` templates).
#
# Used by setup_wp(), setup_prev(), setup_site() and update_navbar() to
# edit `_quarto.yml` (and friends) without discarding a user's comments.

# Is `key` a "stray" HTML format key -- i.e. some other `*-html` (or bare
# `html`) engine key, distinct from the one canonical `wp-html` key that
# setup_wp() keeps active? Used to flag/clean up leftover `format.html` or
# duplicated `format.wp-html`-like keys found in index.qmd/_quarto.yml.
is_stray_html_format_key <- function(key) {
  grepl("(^html$|-html$)", key) && !identical(key, "wp-html")
}

# Is `key` a "stray" PDF-producing format key -- i.e. anything other than
# the two legitimate PDF engines `wp-pdf` (LaTeX) and `wp-typst` (Typst),
# which are never treated as stray relative to each other (their mutual
# arbitration is the separate wp-pdf/wp-typst conflict tie-break, not this
# stray-key cleanup).
is_stray_pdf_format_key <- function(key) {
  grepl("(^pdf$|-pdf$|^typst$|-typst$)", key) && !key %in% c("wp-pdf", "wp-typst")
}

# Returns the number of leading spaces of `line` (0 for blank lines).
yaml_indent_of <- function(line) {
  nchar(regmatches(line, regexpr("^ *", line)))
}

# Escapes a literal key for use inside a regular expression.
yaml_key_regex <- function(key) {
  gsub("([.^$|()\\[\\]{}*+?\\\\])", "\\\\\\1", key, perl = TRUE)
}

# Index (in `lines`) of the last line belonging to the value/subtree that
# starts on `key_line`, which is at indentation `indent`. Blank lines are
# folded in while scanning, but trailing blank lines are trimmed back off
# so callers don't accidentally swallow spacer lines between sections.
#
# YAML allows a block sequence's `- ` items to sit at the *same*
# indentation as their parent mapping key (e.g. `author:` followed by
# `- name: ...` at column 0) rather than indented under it, which is the
# style this package's own templates use (`  - name: ...`). Both are
# valid, and a user's hand-edited `_quarto.yml` may use either -- so a
# same-indent `- ` line immediately following `key_line` is detected and
# treated as belonging to the subtree, along with any of its own more
# deeply indented content (e.g. `  email: ...` under a `- name: ...`
# item), rather than ending the block right after the key's own line.
yaml_block_end <- function(lines, key_line, indent) {
  n <- length(lines)

  first <- key_line + 1L
  while (first <= n && !nzchar(trimws(lines[[first]]))) first <- first + 1L
  same_indent_seq <- first <= n &&
    yaml_indent_of(lines[[first]]) == indent &&
    grepl("^-(\\s|$)", trimws(lines[[first]]))

  j <- key_line + 1L
  while (j <= n) {
    line <- lines[[j]]
    if (!nzchar(trimws(line))) { j <- j + 1L; next }
    li <- yaml_indent_of(line)
    if (li > indent) { j <- j + 1L; next }
    if (same_indent_seq && li == indent && grepl("^-(\\s|$)", trimws(line))) {
      j <- j + 1L
      next
    }
    break
  }
  end <- j - 1L
  while (end > key_line && !nzchar(trimws(lines[[end]]))) end <- end - 1L
  end
}

# Finds a top-level (column 0) `key:` line. Returns the line index, or NA.
yaml_find_top_level <- function(lines, key) {
  pat <- paste0("^", yaml_key_regex(key), ":(\\s|$)")
  idx <- grep(pat, lines)
  if (length(idx) == 0L) return(NA_integer_)
  idx[[1L]]
}

# Finds a direct child `key:` inside the block [parent_line+1, parent_end],
# whatever indentation that block's children happen to use. Returns a list
# with $found and, when found, $line/$indent; when not found, $child_indent
# reports the indentation direct children of this block use (NA if the
# block is currently empty), so callers know where to insert a new one.
yaml_find_child <- function(lines, parent_line, parent_end, key) {
  if (parent_line >= parent_end) return(list(found = FALSE, child_indent = NA_integer_))
  rng <- (parent_line + 1L):parent_end
  nonblank <- rng[nzchar(trimws(lines[rng]))]
  if (length(nonblank) == 0L) return(list(found = FALSE, child_indent = NA_integer_))
  child_indent <- yaml_indent_of(lines[[nonblank[[1L]]]])
  pat <- paste0("^ {", child_indent, "}", yaml_key_regex(key), ":(\\s|$)")
  hit <- rng[grepl(pat, lines[rng])]
  if (length(hit) == 0L) return(list(found = FALSE, child_indent = child_indent))
  list(found = TRUE, line = hit[[1L]], indent = child_indent)
}

# Locates a dotted `path` (e.g. "website.site-path") in `lines`.
#
# On success: list(found = TRUE, line, indent, end) where [line, end] is
# the full range of the key's own line plus its value/subtree.
#
# On failure: list(found = FALSE, missing_from, ...) with enough context
# (parent_line/parent_end/parent_indent/child_indent, or nothing at all
# when even the top-level segment is missing) for a caller to insert the
# missing chain of keys.
yaml_locate <- function(lines, path) {
  segments <- strsplit(path, ".", fixed = TRUE)[[1L]]

  top_line <- yaml_find_top_level(lines, segments[[1L]])
  if (is.na(top_line)) {
    return(list(found = FALSE, missing_from = 1L))
  }

  cur_line   <- top_line
  cur_indent <- 0L
  cur_end    <- yaml_block_end(lines, cur_line, cur_indent)

  if (length(segments) == 1L) {
    return(list(found = TRUE, line = cur_line, indent = cur_indent, end = cur_end))
  }

  for (i in 2:length(segments)) {
    child <- yaml_find_child(lines, cur_line, cur_end, segments[[i]])
    if (!isTRUE(child$found)) {
      return(list(
        found = FALSE, missing_from = i,
        parent_line = cur_line, parent_end = cur_end, parent_indent = cur_indent,
        child_indent = child$child_indent
      ))
    }
    cur_line   <- child$line
    cur_indent <- child$indent
    cur_end    <- yaml_block_end(lines, cur_line, cur_indent)
  }

  list(found = TRUE, line = cur_line, indent = cur_indent, end = cur_end)
}

# Drops trailing blank lines from a character vector.
yaml_trim_trailing_blank <- function(lines) {
  while (length(lines) > 0L && !nzchar(trimws(lines[[length(lines)]]))) {
    lines <- lines[-length(lines)]
  }
  lines
}

# Builds the lines needed to create a missing key chain, e.g. for
# segments = c("citation", "url"), missing_from = 1, start_indent = 0,
# leaf = "url: https://...": c("citation:", "  url: https://...").
yaml_build_chain <- function(segments, missing_from, start_indent, leaf) {
  n <- length(segments)
  out <- character(0)
  indent <- start_indent
  if (missing_from < n) {
    for (i in missing_from:(n - 1L)) {
      out <- c(out, paste0(strrep(" ", indent), segments[[i]], ":"))
      indent <- indent + 2L
    }
  }
  c(out, paste0(strrep(" ", indent), leaf))
}

# Inserts a missing key chain described by a failed `yaml_locate()` result
# (`loc`), with `leaf` as the text of the final segment's own line (without
# leading indentation — that's added here).
yaml_insert_missing <- function(lines, loc, segments, leaf) {
  if (identical(loc$missing_from, 1L)) {
    chain <- yaml_build_chain(segments, 1L, 0L, leaf)
    return(c(yaml_trim_trailing_blank(lines), chain))
  }
  start_indent <- if (!is.na(loc$child_indent)) loc$child_indent else loc$parent_indent + 2L
  chain <- yaml_build_chain(segments, loc$missing_from, start_indent, leaf)
  append(lines, chain, after = loc$parent_end)
}

# Renders a length-1 scalar the way it would appear after a `key: ` prefix,
# reusing yaml::as.yaml()'s quoting/escaping rules rather than
# reimplementing them. Falls back to a manually single-quoted string if
# as.yaml() would need a block/multiline representation (not expressible
# on a single `key: value` line).
yaml_scalar_repr <- function(value) {
  if (is.null(value))
    stop("yaml_scalar_repr(): value is NULL; use yaml_patch_delete() to remove a key.")
  if (is.logical(value))
    return(if (isTRUE(value)) "true" else "false")
  if (is.numeric(value))
    return(format(value, trim = TRUE, scientific = FALSE))
  if (!is.character(value) || length(value) != 1L)
    stop("yaml_scalar_repr(): value must be a length-1 character, numeric, or logical.")

  raw <- sub("\n$", "", yaml::as.yaml(value))
  if (grepl("\n", raw, fixed = TRUE)) {
    # A block/multiline scalar can't be expressed on a single `key: value`
    # line; fall back to a double-quoted string with escaped control chars.
    escaped <- value
    escaped <- gsub("\\", "\\\\", escaped, fixed = TRUE)
    escaped <- gsub("\"", "\\\"", escaped, fixed = TRUE)
    escaped <- gsub("\n", "\\n", escaped, fixed = TRUE)
    escaped <- gsub("\t", "\\t", escaped, fixed = TRUE)
    escaped <- gsub("\r", "\\r", escaped, fixed = TRUE)
    raw <- paste0("\"", escaped, "\"")
  }
  raw
}

#' Set a scalar value at a dotted YAML path, preserving the rest of the file
#'
#' Edits `lines` (as returned by `readLines()`) in place to set the scalar
#' at `path` (e.g. `"website.site-path"`) to `value`, touching only that
#' key's own line. Missing intermediate mapping keys are created as needed,
#' appended at the end of the relevant parent block (or end of file for a
#' brand-new top-level key).
#'
#' @param lines Character vector of file lines.
#' @param path Dotted path to the key, e.g. `"wp"` or `"website.site-path"`.
#' @param value Length-1 character, numeric, or logical scalar.
#' @returns The updated character vector of lines.
#' @keywords internal
yaml_patch_scalar <- function(lines, path, value) {
  segments <- strsplit(path, ".", fixed = TRUE)[[1L]]
  key      <- segments[[length(segments)]]
  repr     <- yaml_scalar_repr(value)
  leaf     <- paste0(key, ": ", repr)

  loc <- yaml_locate(lines, path)
  if (isTRUE(loc$found)) {
    new_line <- paste0(strrep(" ", loc$indent), leaf)
    before <- if (loc$line > 1L) lines[seq_len(loc$line - 1L)] else character(0)
    after  <- if (loc$end < length(lines)) lines[(loc$end + 1L):length(lines)] else character(0)
    return(c(before, new_line, after))
  }
  yaml_insert_missing(lines, loc, segments, leaf)
}

#' Set a scalar at a dotted YAML path, or delete it if `value` is `NULL`
#'
#' Convenience wrapper around [yaml_patch_scalar()] / [yaml_patch_delete()]
#' for call sites where the target value is sometimes absent by design
#' (e.g. a WP's `wp:` key is `NULL` for drafts).
#'
#' @inheritParams yaml_patch_scalar
#' @param value Length-1 character, numeric, or logical scalar, or `NULL`
#'   to delete the key.
#' @returns The updated character vector of lines.
#' @keywords internal
yaml_patch_scalar_or_delete <- function(lines, path, value) {
  if (is.null(value)) yaml_patch_delete(lines, path) else yaml_patch_scalar(lines, path, value)
}

#' Delete a key (and its subtree) at a dotted YAML path
#'
#' No-op if the path doesn't exist. Only the key's own line range is
#' removed; blank lines or comments immediately adjacent to it are left
#' untouched.
#'
#' @param lines Character vector of file lines.
#' @param path Dotted path to the key.
#' @returns The updated character vector of lines.
#' @keywords internal
yaml_patch_delete <- function(lines, path) {
  loc <- yaml_locate(lines, path)
  if (!isTRUE(loc$found)) return(lines)
  lines[-(loc$line:loc$end)]
}

#' Replace a whole structural value (list/sequence) at a dotted YAML path
#'
#' Serializes `value` via [yaml::as.yaml()] and splices it in place of the
#' existing subtree at `path` (or inserts it if absent), re-indented to
#' match. Comments *inside* the replaced subtree are necessarily lost (the
#' whole thing is regenerated); comments elsewhere in the file are
#' untouched. `value = NULL` deletes the key instead (see
#' [yaml_patch_delete()]).
#'
#' @param lines Character vector of file lines.
#' @param path Dotted path to the key.
#' @param value An R list/vector to serialize as the new value, or `NULL`
#'   to delete the key.
#' @returns The updated character vector of lines.
#' @keywords internal
yaml_patch_block <- function(lines, path, value) {
  if (is.null(value)) return(yaml_patch_delete(lines, path))

  segments <- strsplit(path, ".", fixed = TRUE)[[1L]]
  key      <- segments[[length(segments)]]

  wrapped <- list(value)
  names(wrapped) <- key
  raw <- yaml::as.yaml(
    wrapped,
    indent.mapping.sequence = TRUE,
    handlers = list(logical = yaml::verbatim_logical)
  )
  raw_lines <- strsplit(raw, "\n", fixed = TRUE)[[1L]]
  raw_lines <- raw_lines[nzchar(raw_lines)]

  loc <- yaml_locate(lines, path)
  if (isTRUE(loc$found)) {
    indented <- paste0(strrep(" ", loc$indent), raw_lines)
    before <- if (loc$line > 1L) lines[seq_len(loc$line - 1L)] else character(0)
    after  <- if (loc$end < length(lines)) lines[(loc$end + 1L):length(lines)] else character(0)
    return(c(before, indented, after))
  }

  # Build any missing intermediate mapping headers (e.g. `navbar:` when
  # patching "website.navbar.left" and `navbar:` doesn't exist yet) before
  # the serialized `raw_lines`, which already carries the final segment's
  # own `key:` line.
  start_indent <- if (identical(loc$missing_from, 1L)) {
    0L
  } else if (!is.na(loc$child_indent)) {
    loc$child_indent
  } else {
    loc$parent_indent + 2L
  }
  headers <- character(0)
  indent  <- start_indent
  if (loc$missing_from < length(segments)) {
    for (i in loc$missing_from:(length(segments) - 1L)) {
      headers <- c(headers, paste0(strrep(" ", indent), segments[[i]], ":"))
      indent  <- indent + 2L
    }
  }
  indented <- c(headers, paste0(strrep(" ", indent), raw_lines))

  if (identical(loc$missing_from, 1L)) {
    c(yaml_trim_trailing_blank(lines), indented)
  } else {
    append(lines, indented, after = loc$parent_end)
  }
}

#' Comment out a key (and its subtree) at a dotted YAML path
#'
#' Prefixes every line of the key's own line and its value/subtree with
#' `# ` (respecting each line's existing indentation), disabling it without
#' deleting its content — a human can later restore it by removing the
#' `# ` prefixes. No-op if `path` doesn't exist, or if its first line is
#' already commented out.
#'
#' @param lines Character vector of file lines.
#' @param path Dotted path to the key, e.g. `"format.wp-pdf"`.
#' @returns The updated character vector of lines.
#' @keywords internal
yaml_comment_out <- function(lines, path) {
  loc <- yaml_locate(lines, path)
  if (!isTRUE(loc$found)) return(lines)
  if (grepl("^\\s*#", lines[[loc$line]])) return(lines)  # already commented out

  rng <- loc$line:loc$end
  commented <- vapply(lines[rng], function(l) {
    if (!nzchar(trimws(l))) return(l)
    indent <- yaml_indent_of(l)
    paste0(strrep(" ", indent), "# ", substring(l, indent + 1L))
  }, character(1))

  before <- if (loc$line > 1L) lines[seq_len(loc$line - 1L)] else character(0)
  after  <- if (loc$end < length(lines)) lines[(loc$end + 1L):length(lines)] else character(0)
  c(before, unname(commented), after)
}

#' Comment out a key inside a plain YAML file on disk
#'
#' Like [yaml_comment_out()], but reads/writes `path` directly — for a
#' project-level file such as `_quarto.yml`, as opposed to a `.qmd`/`.Rmd`
#' frontmatter block (see [yaml_comment_out_frontmatter()]).
#'
#' @param path Path to a plain YAML file.
#' @param key_path Dotted path to the key.
#' @returns Invisibly, `TRUE` if the file was changed, `FALSE` otherwise
#'   (key absent, or already commented out).
#' @keywords internal
yaml_comment_out_file <- function(path, key_path) {
  lines <- readLines(path, warn = FALSE)
  new_lines <- yaml_comment_out(lines, key_path)
  if (identical(lines, new_lines)) return(invisible(FALSE))
  writeLines(new_lines, path)
  invisible(TRUE)
}

#' Comment out a key inside a `.qmd`/`.Rmd` file's YAML frontmatter
#'
#' Like [yaml_patch_frontmatter_scalar()], but comments the key out (see
#' [yaml_comment_out()]) rather than setting a new scalar value. The
#' document body, and any comments/layout in the frontmatter outside the
#' commented key, are left untouched.
#'
#' @param path Path to a `.qmd`/`.Rmd` file with `---`-delimited frontmatter.
#' @param key_path Dotted path to the key within the frontmatter.
#' @returns Invisibly, `TRUE` if the file was changed, `FALSE` otherwise
#'   (key absent, or already commented out).
#' @keywords internal
yaml_comment_out_frontmatter <- function(path, key_path) {
  lines <- readLines(path, warn = FALSE)
  delimiters <- grep("^---\\s*$", lines)
  if (length(delimiters) < 2L)
    stop("yaml_comment_out_frontmatter(): no YAML frontmatter delimiters found in ", path)

  fm_range <- (delimiters[[1L]] + 1L):(delimiters[[2L]] - 1L)
  fm <- if (length(fm_range) > 0L) lines[fm_range] else character(0)
  new_fm <- yaml_comment_out(fm, key_path)
  if (identical(fm, new_fm)) return(invisible(FALSE))

  before <- lines[seq_len(delimiters[[1L]])]
  after  <- lines[delimiters[[2L]]:length(lines)]
  writeLines(c(before, new_fm, after), path)
  invisible(TRUE)
}

#' Patch a scalar inside a `.qmd`/`.Rmd` file's YAML frontmatter
#'
#' Like [yaml_patch_scalar()], but operates on the `---`-delimited
#' frontmatter block of a file on disk: the document body, and any
#' comments/layout in the frontmatter outside the patched key, are left
#' untouched.
#'
#' @param path Path to a `.qmd`/`.Rmd` file with `---`-delimited frontmatter.
#' @param key_path Dotted path to the key within the frontmatter.
#' @param value Length-1 character, numeric, or logical scalar.
#' @returns Invisibly, `path`.
#' @keywords internal
yaml_patch_frontmatter_scalar <- function(path, key_path, value) {
  lines <- readLines(path, warn = FALSE)
  delimiters <- grep("^---\\s*$", lines)
  if (length(delimiters) < 2L)
    stop("yaml_patch_frontmatter_scalar(): no YAML frontmatter delimiters found in ", path)

  fm_range <- (delimiters[[1L]] + 1L):(delimiters[[2L]] - 1L)
  fm <- if (length(fm_range) > 0L) lines[fm_range] else character(0)
  fm <- yaml_patch_scalar(fm, key_path, value)

  before <- lines[seq_len(delimiters[[1L]])]
  after  <- lines[delimiters[[2L]]:length(lines)]
  writeLines(c(before, fm, after), path)
  invisible(path)
}

#' Patch a structural value (list/sequence) inside a `.qmd`/`.Rmd` file's
#' YAML frontmatter
#'
#' Like [yaml_patch_block()], but operates on the `---`-delimited
#' frontmatter block of a file on disk: the document body, and any
#' comments/layout in the frontmatter outside the patched key, are left
#' untouched.
#'
#' @param path Path to a `.qmd`/`.Rmd` file with `---`-delimited frontmatter.
#' @param key_path Dotted path to the key within the frontmatter.
#' @param value An R list/vector to serialize as the new value, or `NULL`
#'   to delete the key.
#' @returns Invisibly, `path`.
#' @keywords internal
yaml_patch_frontmatter_block <- function(path, key_path, value) {
  lines <- readLines(path, warn = FALSE)
  delimiters <- grep("^---\\s*$", lines)
  if (length(delimiters) < 2L)
    stop("yaml_patch_frontmatter_block(): no YAML frontmatter delimiters found in ", path)

  fm_range <- (delimiters[[1L]] + 1L):(delimiters[[2L]] - 1L)
  fm <- if (length(fm_range) > 0L) lines[fm_range] else character(0)
  fm <- yaml_patch_block(fm, key_path, value)

  before <- lines[seq_len(delimiters[[1L]])]
  after  <- lines[delimiters[[2L]]:length(lines)]
  writeLines(c(before, fm, after), path)
  invisible(path)
}

# Commentaire du gabarit 1.2.0 au-dessus de `region:`, et celui qui le
# remplace au-dessus de `zone:`. Le second doit rester identique aux gabarits
# inst/setup_wp/_quarto.yml et inst/setup_pb/_quarto.yml.
zone_comment_1_2_0 <- "# region : code d'une zone de la même liste (ex. fr), ou vide."
zone_comment <- c(
  "# zone : code d'une zone de la même liste (ex. fr), ou vide.",
  "#   Ne pas utiliser `region` : Typst la lit comme réglage régional."
)

# Is the top-level `key` on line `i` empty: no value, or `~`, `null`, `""`,
# `''` (what YAML reads as an absent value), and no indented block below?
yaml_top_level_empty <- function(lines, i, key) {
  pat <- paste0("^", yaml_key_regex(key), ":\\s*(~|null|\"\"|'')?\\s*(#.*)?$")
  grepl(pat, lines[[i]]) && yaml_block_end(lines, i, 0L) == i
}

#' Replace the 1.2.0 template's `region:` key with `zone:` in `_quarto.yml`
#'
#' ofceweb 1.2.2 reads a document's zone from the `zone` header key, because
#' Quarto passes `region` to Typst, which uses it as its regional setting. A
#' `_quarto.yml` created from the 1.2.0 template has an empty `region:` key
#' under a comment telling the author to write the zone there. This edits the
#' raw lines, so the author's comments and layout are kept:
#'
#' * empty `region` and no `zone`: `region:` becomes `zone:`, and the exact
#'   1.2.0 comment is replaced by the new one (`"migrated"`);
#' * empty `region` and a `zone` key: the `region:` line and the 1.2.0
#'   comment are removed, no second `zone` key is added (`"removed"`);
#' * filled `region` and no filled `zone`: nothing changes, a warning says
#'   the zone now goes in `zone` (`"kept"`);
#' * otherwise (no `region`, or both filled): nothing changes, silently
#'   (`"none"`).
#'
#' The file is rewritten only when it changes; other lines stay identical.
#'
#' @param path Path to `_quarto.yml`.
#' @returns Invisibly, `"migrated"`, `"removed"`, `"kept"` or `"none"`.
#' @keywords internal
yaml_migrate_zone <- function(path) {
  lines <- readLines(path, warn = FALSE)
  i_region <- yaml_find_top_level(lines, "region")
  if (is.na(i_region)) return(invisible("none"))
  i_zone <- yaml_find_top_level(lines, "zone")

  if (!yaml_top_level_empty(lines, i_region, "region")) {
    if (!is.na(i_zone) && !yaml_top_level_empty(lines, i_zone, "zone")) {
      return(invisible("none"))
    }
    cli::cli_alert_warning(paste(
      "`region` n'est plus lue comme zone : la zone se saisit maintenant dans `zone`,",
      "et `region` sert au réglage régional de Typst (code pays à deux lettres, ex. FR)."
    ))
    return(invisible("kept"))
  }

  i_comment <- which(lines == zone_comment_1_2_0)
  if (is.na(i_zone)) {
    lines[[i_region]] <- sub("^region:", "zone:", lines[[i_region]])
    if (length(i_comment)) {
      i <- i_comment[[1L]]
      lines <- append(lines[-i], zone_comment, after = i - 1L)
    }
    status <- "migrated"
  } else {
    lines <- lines[-c(i_region, utils::head(i_comment, 1L))]
    status <- "removed"
  }
  writeLines(lines, path)
  if (status == "migrated") {
    cli::cli_alert_success("Clé `region` remplacée par `zone` dans `_quarto.yml` : la zone se saisit dans `zone`.")
  }
  invisible(status)
}

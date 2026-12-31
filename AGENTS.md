# NA

## Deployment architecture (SSH)

Every workflow template publishes with `ofceweb/ssh-deploy@v1` (rsync
over SSH), one account and one key per folder of the hosting: the
`*_USER` secret and the `*_SSH_KEY` secret with the same prefix. The
action only deletes the files that the previous publication of the same
repo sent, listed in `.ssh-deploy-files.txt` on the server, and fails
when `server-dir` is undefined. Workflow file names keep their `ftp_`
prefix:
[`trigger_action()`](https://ofceweb.github.io/ofceweb/reference/trigger_action.md)
calls them by name, in repos already deployed. Variables keep their
`FTP_` prefix for the same reason.

### Production — Content Deployment (`ftp_deploy.yml` / `ftp_deploy_publish.yml`)

- Credentials : `WP_USER` / `WP_SSH_KEY` (WP), `PB_USER` / `PB_SSH_KEY`
  (PB), `PREV_USER` / `PREV_SSH_KEY` (prevision publish); for a site,
  the account chosen by `patch_ftp_workflow_secrets()`
- Destination : `${{ vars.FTP_SERVER_DIR }}`
  - **WP**: `{annee}/{wp}/` or `{annee}/{wp}/v{n}` (with version suffix)
  - **Prevision publish** (`FTP_PUBLISH_DIR`): `prev{YYMM}/` (the
    account lands in `www/prev`)
- Effective server path (production): paths under `/wp/` or `/prev/`

### Production — Redirection (`ftp_redirect.yml`)

- Credentials : `WP_USER` / `WP_SSH_KEY` or `PREV_USER` / `PREV_SSH_KEY`
- Variable `FTP_REDIRECT_DIR` : parent path for stable redirect (without
  version segment)
  - **WP**: `{annee}/{wp}/` → generates `index.html` redirecting to
    latest version. **PB: none** — a published PB is not versioned (see
    “PB versions” below), so it has a single address and no redirect
    page; `push_pb_redirect()` and the PB `ftp_redirect.yml` template
    were removed.
  - **Prevision**: `derniere/` → redirects to current published
    prevision
- Branch: `site-redirect` (separate from content branches)
- [`push_wp_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_redirect.md)
  computes the parent dir by stripping the trailing `/<version>` segment
  from `site-path`, matched by value (not by a numeric regex) — a
  custom/suffixed version (e.g. `v2_corr`, `v5_AS42`) must still be
  stripped correctly.
- **Automatic vs. manual**: for WP, called automatically from
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)
  on every production deploy (redirect always follows the current
  version). For `prev`,
  [`push_prev_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_prev_redirect.md)
  is **not** called automatically — republishing a prevision can also
  mean *correcting an old one*, in which case `/prev/derniere/` must not
  be repointed; call it manually once a new prevision should become
  “current”.

### Staging — Content Deployment (`ftp_deploy_staging.yml`)

- Credentials : `STAGING_USER` / `STAGING_SSH_KEY`
- The staging account has a **chroot on `www/staging/`**
- `FTP_STAGING_DIR` is set by
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  /
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)
  to `{repo}/{version}/`
- Effective server path : `www/staging/{repo}/{version}/`

### Staging — Redirection (`ftp_redirect_staging.yml`)

- Credentials : `STAGING_USER` / `STAGING_SSH_KEY`
- Variable `FTP_STAGING_REDIRECT_DIR` : parent path for staging redirect
  - **Prevision**: `prev{YYMM}/` → generates `index.html` redirecting to
    latest version
  - **WP**/**PB**: `{repo}/` → generates `index.html` redirecting to
    latest version
    ([`push_wp_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_staging_redirect.md)/[`push_pb_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_pb_staging_redirect.md),
    reading the versioned `website.site-url` of the form
    `https://staging.ofce.fr/{repo}/{version}/`)
  - Effective server path: `www/staging/prev{YYMM}/` or
    `www/staging/{repo}/`
- Branch: `site-staging-redirect` (separate from staging content branch
  `site-staging`)
- Called automatically: for `prev`, from
  [`render_prev()`](https://ofceweb.github.io/ofceweb/reference/render_prev.md)
  after
  [`site2staging()`](https://ofceweb.github.io/ofceweb/reference/site2staging.md);
  for WP/PB, from
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  on every staging FTP deploy.

### Deploy-time resync of `FTP_SERVER_DIR`/`FTP_STAGING_DIR`/`FTP_PUBLISH_DIR`

- `sync_ftp_dir_var(root, name, dir_value)` (`R/git_utils.R`) is a small
  shared helper: normalizes `dir_value` with a trailing slash and pushes
  it via `set_gh_var()`, no-op on `NULL`/empty, downgrades a
  `set_gh_var()` failure to a non-blocking `cli_alert_warning()`.
- [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  call it immediately before triggering the relevant workflow:
  `FTP_SERVER_DIR` from the live `yml$website$site-path` in the “Publié”
  (production) branch, `FTP_STAGING_DIR` from the same
  `repo_slug`/`ver_seg` used to build `final_url` in the “FTP staging”
  branch (so the GitHub variable and the URL shown to the user can never
  disagree).
  [`deploy_prev()`](https://ofceweb.github.io/ofceweb/reference/deploy_prev.md)
  does the same for `profile = "staging"`/`"publish"`, reading
  `_quarto-staging.yml`/`_quarto-publish.yml` fresh each time. A custom
  `deploy_prev(profile = ...)` has nothing to resync —
  `ftp_deploy_profile.yml` computes `server-dir` inline from the repo
  name + profile input, no GitHub variable involved.
- This exists as a **defensive, deploy-time checkpoint** on top of the
  “proactive” writers
  ([`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
  [`wp_version_up()`](https://ofceweb.github.io/ofceweb/reference/wp_version_up.md)/[`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)/[`prev_version_up()`](https://ofceweb.github.io/ofceweb/reference/prev_version_up.md),
  which are unchanged): if
  `_quarto.yml`/`_quarto-staging.yml`/`_quarto-publish.yml` is edited by
  some other path (manual edit, merge, …) without rerunning one of
  those, the next
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)/[`deploy_prev()`](https://ofceweb.github.io/ofceweb/reference/deploy_prev.md)
  still deploys to the right FTP directory.
  `FTP_REDIRECT_DIR`/`FTP_STAGING_REDIRECT_DIR` were already safe
  without this —
  [`push_wp_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_redirect.md)/[`push_wp_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_wp_staging_redirect.md)/[`push_pb_staging_redirect()`](https://ofceweb.github.io/ofceweb/reference/push_pb_staging_redirect.md)
  already recompute them fresh from `_quarto.yml` on every call (see
  above).

## PB versions and series-derived paths

- **Only a draft PB is versioned** (no `pb` yet): `version` key, staging
  URL `staging.ofce.fr/{repo}/{version}/` + staging redirect,
  [`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md),
  draft PDF `{draft-prefix}-{repo}-{version}.pdf`. **A published PB
  (`pb` assigned by the registry) has no version**:
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  deletes the `version` key, `site-path` is `{path-prefix}{pb}`
  (e.g. `ife/12`; `158` for the unprefixed `ofce` series), the URL is
  `www.ofce.fr/pb/{site-path}/`, the PDF `{pdf-prefix}{pb}.pdf`, and a
  correction is a redeploy to the same address.
  [`pb_version_up()`](https://ofceweb.github.io/ofceweb/reference/pb_version_up.md)
  aborts on a published PB; `setup_pb(versionning =)` is obsolete
  (warning, ignored).
- Series parameters come only from the registry’s `pb/index.json`, via
  `pb_series_params(pb_series(yml), fetch_pb_series_index())`; path/name
  helpers live in `R/pb_paths.R` (`pb_site_path()`, `pb_public_url()`,
  `pb_pdf_name()`).
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`complete_pb_yaml()`](https://ofceweb.github.io/ofceweb/reference/complete_pb_yaml.md)
  leave series-derived fields untouched (with a warning in
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md))
  when the index is unreachable or the series unknown;
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  then falls back to a structural `site-path` check.
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  need no network: they read the `site-path` written by
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md).
- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  writes `nb: {pb}` for a published PB and removes it for a draft: the
  `pb` Quarto extension (Typst and HTML) uses `nb` to show the number
  and to tell a published PB from a draft.
- [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  adds `institut: ife` to `_quarto.yml` when `institut` is declared
  neither there nor in `index.qmd` (a plain default, deliberately not
  derived from `pb_series`); an existing value is never changed.
- **A PB’s `institution` is its series** (`pb_institution_for_series()`,
  `pb_manifest_institution()` in `R/manifest_v1.R`): the PB `id`
  `{institution}-pb-{pb}-{lang}` carries no series and numbering
  restarts at 1 in each series, so only this rule keeps the `id` unique.
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  takes `pb_series` and warns when the `institution` key differs;
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  writes `institution` when absent and overwrites it (warning) when it
  differs;
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  adds an `institution` row (`"warning"` when absent or different). A
  series outside the `institution` enum falls back to
  `manifest_institution()` and is left alone by
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md).
  Read `institut` with `yml[["institut"]]`: `yml$institut`
  partial-matches `institution` when `institut` is absent.
- On a fresh repo,
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  re-reads `_quarto.yml` right after copying the template: `yml` is read
  at the very start, before the copy, so without this refresh the first
  call would miss the template’s `version: v0` and `pb_series: ife`
  (falling back to `"ofce"`).
- **Minimum ofceweb version for PBs**: `pb/index.json` may declare
  `min-ofceweb-version`; `fetch_pb_series_index()` exposes it as the
  `min_ofceweb_version` attribute, and `pb_ofceweb_version_diag()` turns
  it into an `"ofceweb:version"` row of
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  (`"error"` when the installed package is older, which blocks
  [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md)).
  Deliberately PB-only: not in `check_gh_setup()`, which
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  shares.

## Console verbosity conventions (`setup_wp()`/`setup_pb()`)

- `check_gh_setup()` (called by
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  with `bump_cache = FALSE`) prints a single condensed
  `cli_alert_success()` line (“gh installé et configuré à {user_name}
  \<{user_email}\> (jeton : {source})”) when all 4 sub-checks (`gh:cli`,
  `gh:auth`, `gh:deploy_pat`, `git:identity`) pass. It falls back to one
  line per check (as before) only when at least one fails.
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)/[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)/[`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  still call it with `verbose = FALSE` and read the returned
  `data.frame` themselves — unaffected.
- Template installation (`_quarto.yml`, `index.qmd`, `annexes.qmd`,
  `news.qmd`, `www/`) no longer prints a success/info line per file.
  Each is tracked into a `tmpl_status` named vector
  (`"copié"`/`"existant"`/`"synchronisé"`) and reported as one
  `cli_alert_info("Gabarits : ...")` line after the `www/` copy step.
- `set_gh_var(root, name, value, verbose = TRUE)` gained a `verbose`
  argument and now always returns (invisibly)
  `list(ok = logical, message = chaîne)`.
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  call it with `verbose = FALSE` for
  `FTP_SERVER_DIR`/`FTP_REDIRECT_DIR`/`FTP_STAGING_DIR` and collapse the
  results into one
  `cli_alert_success("Variables GitHub mises à jour : ...")` (+ a
  separate warning line listing any that failed). All other callers
  (`wp_redirect.R`, `pb_redirect.R`, `prev_redirect.R`,
  `site_redirect.R`,
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md),
  [`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md),
  `*_version_up()`,
  [`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md),
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md))
  keep the default `verbose = TRUE` and are unaffected.

## Registry consistency check in `check_wp()`/`check_pb()`

- `registry_diag_rows(entries, source_repo, local_id, local_annee = NULL, kind = c("wp", "pb"), local_series = NULL)`
  (`R/git_utils.R`) is a shared, **read-only** diagnostic: it compares
  `_quarto.yml`’s `wp`/`annee` (or `pb`) against the matching entry in
  `ofce/wp-registry` (found via `repo_slug_equal()` on the `origin`
  remote), and returns `list(field = "registry", status, message)` rows
  for `add_diag()`. Unlike
  `sync_wp_registry_state()`/`sync_pb_registry_state()` (called by
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`publish_wp()`](https://ofceweb.github.io/ofceweb/reference/publish_wp.md)/[`publish_pb()`](https://ofceweb.github.io/ofceweb/reference/publish_pb.md)),
  it never writes `_quarto.yml` — safe to call unconditionally from
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)/[`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  on every invocation.
- [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md)
  calls it with `fetch_wp_entries()` + `yml$wp`/`yml$annee`,
  `kind = "wp"`;
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  with `fetch_pb_entries()` + `yml[["pb"]]` +
  `local_series = pb_series(yml)` (no `local_annee` — each PB series is
  numbered from 1, independent of year), `kind = "pb"`. Both fetch calls
  are unauthenticated (`raw.githubusercontent.com`), so this check runs
  even without `gh` auth.
- **PB registry is per series** (`R/pb_registry_sync.R`):
  `pb/index.json` lists the series and their parameters (`open`,
  `label`, `path-prefix`, `pdf-prefix`, `draft-prefix`,
  `container-title`; nothing is hard-coded in ofceweb), and
  `pb/{series}.json` holds that series’ entries. `fetch_pb_registry()`
  reads the index, then every series file, tags each entry with
  `pb_series` (the file name wins), and returns `NULL` if the index or
  *any* series file fails (a failure must never look like an empty
  series, or
  [`pb_registry_request()`](https://ofceweb.github.io/ofceweb/reference/pb_registry_request.md)
  would propose number 1). `pb/pb.json` is frozen and never read or
  written. The series of a repo is the top-level `pb_series` key of
  `_quarto.yml` (`pb_series(yml)`, default `"ofce"` when absent;
  independent of `institut`, which only picks the logo). Read PB keys
  from `_quarto.yml` with `yml[["pb"]]`, not `yml$pb`: `$`
  partial-matches `pb_series` when `pb` is absent (draft).
- With `local_series` non-`NULL` (PB), `"ok"` requires both the number
  and `pb_series` to match the registry entry; otherwise a `"warning"`
  `pb/pb_series locaux (N/s) ne correspondent pas au registre central (N'/s')`
  (relancer
  [`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)).
  `sync_pb_registry_state()` writes both `pb` and `pb_series` from the
  matched entry (registry is the source of truth; warns when the local
  series is corrected) and leaves `pb_series` untouched on a network
  error or when the repo is unregistered.
- Outcomes: `"ok"` when local and registry numbers (and, for PB, series)
  match (or when absent from both, i.e. still a draft); `"warning"` for
  any mismatch, a registered entry not yet reflected locally (relancer
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)),
  a local number no longer found in the registry, an unreachable
  registry, or an unresolved `origin` remote.
  [`check_prev()`](https://ofceweb.github.io/ofceweb/reference/check_prev.md)
  has no equivalent — previsions have no registry (`repo_type.R` lists
  `registry = NULL` for `prev`).

## JSON read/write conventions

- Always pair
  [`jsonlite::write_json()`](https://rdrr.io/pkg/jsonlite/man/read_json.html)
  (and `toJSON()`) with `auto_unbox = TRUE` when writing scalar fields
  (e.g. `slug`, `stage`, `pb`). Without it, every scalar is wrapped in a
  single-element JSON array (`"slug": ["x"]` instead of `"slug": "x"`),
  which then round-trips back as a length-1 **list** on read — silently
  breaking anything expecting a plain string (e.g. GitHub
  `workflow_dispatch` inputs, which reject arrays). This caused a real
  bug in `adhoc_site.R`’s ad-hoc metadata file (`.adhoc-meta.json`).
- On the read side,
  [`jsonlite::read_json()`](https://rdrr.io/pkg/jsonlite/man/read_json.html)
  defaults to `simplifyVector = FALSE`; pass `simplifyVector = TRUE`
  when you expect scalar fields back as atomic vectors rather than
  lists.
- Fields that are genuinely arrays (e.g. registry entries, FTP state
  `data`) are fine to read/manipulate as lists — no change needed there.

## `quarto-ife` extension (`update_quarto_ife()`)

- The IFE Quarto extension (`ife-html` format, `ife-website` project
  type) lives in the public repo `ofceweb/quarto-ife` and installs under
  `_extensions/ofceweb/`. A published version is a `vX.Y.Z` tag;
  [`update_quarto_ife()`](https://ofceweb.github.io/ofceweb/reference/update_quarto_ife.md)
  lists tags with `git ls-remote --tags --refs` (no token, no API
  quota), keeps the `vX.Y.Z` ones and installs the highest by
  [`numeric_version()`](https://rdrr.io/r/base/numeric_version.html).
  Quarto names the install folder after the GitHub owner, hence
  `_extensions/ofceweb/`, not `_extensions/ife/`. Untagged commits never
  reach a repo.

- [`quarto_ife_install()`](https://ofceweb.github.io/ofceweb/reference/quarto_ife_install.md)
  runs
  [`quarto::quarto_add_extension()`](https://quarto-dev.github.io/quarto-r/reference/quarto_add_extension.html)
  in an empty temp folder, then replaces each folder of
  `_extensions/ofceweb/` in the project: `quarto add` loads the current
  project and fails with “Unsupported project type ife-website” when
  that project’s extension is missing.

- Sites vs. documents:
  [`setup_site()`](https://ofceweb.github.io/ofceweb/reference/setup_site.md)
  calls `update_quarto_ife(root)` (always latest) and its `_quarto.yml`
  template runs it as `pre-render`, so a site follows the latest version
  on every render.
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)/[`setup_prev()`](https://ofceweb.github.io/ofceweb/reference/setup_prev.md)
  call it with `only_if_absent = TRUE`: these are re-run often, and
  reinstalling would change a published document’s look. A document is
  updated only by an explicit
  [`update_quarto_ife()`](https://ofceweb.github.io/ofceweb/reference/update_quarto_ife.md).

- It never raises an error: a failed tag listing (no network, no `git`)
  or a failed/incomplete install gives a `cli_alert_warning()` naming
  the kept version, and returns (invisibly) the installed version or
  `NULL`. A render must not fail because GitHub is down.

- The installed version is read from
  `_extensions/ofceweb/ife/_extension.yml`. Tests mock
  [`quarto_ife_remote_tags()`](https://ofceweb.github.io/ofceweb/reference/quarto_ife_remote_tags.md)
  and
  [`quarto_ife_install()`](https://ofceweb.github.io/ofceweb/reference/quarto_ife_install.md)
  (`tests/testthat/test-quarto_ife.R`). \## Manifest schema

- The v1 manifest format is defined by `inst/schema/manifest-1.0.json`
  (JSON Schema draft-07, one `description` per field) and
  `inst/schema/manifest-collectif-1.0.json` (array of manifests,
  e.g. the blog). Their `$id` is their `raw.githubusercontent.com` URL
  on `main`: that is the published address for non-R tools, protected by
  the version in the file name — a breaking change goes into a new
  `manifest-<version>.json`, never into the existing file.

- [`validate_manifest()`](https://ofceweb.github.io/ofceweb/reference/validate_manifest.md)
  (`R/validate_manifest.R`) applies the schema with `jsonvalidate`
  (engine `ajv`, in `Imports`), then two cross-field rules the schema
  cannot express (`date_modified >= date_published`, `id` starts with
  `{institution}-`), and translates every ajv error into French. It
  never raises an R error on an invalid or unreadable manifest. File/URL
  text is validated as is (no jsonlite round-trip); a JSON array is a
  collective manifest, validated entry by entry with the unit schema.

- `inst/schema/exemples/invalides.yml` is the only list of invalid cases
  (file → expected `field`/`message`);
  `tests/testthat/test-validate_manifest.R` loops over it and checks it
  matches the `invalides/` folder both ways.

- A schema change must be mirrored in the examples, in `invalides.yml`,
  and in `webdocs` (`architecture-base-contenus.qmd` §3.1,
  `modele-donnees-v1.qmd` §2), which explain the model and point to the
  schema for the field list.

## Declaration schema and `check_registry()`

- A declaration (`ofceweb/contentdb`, `registry/{annee}/{id}.json`)
  follows `inst/schema/declaration-1.0.json` (draft-07,
  `additionalProperties: false`, same `$id` convention as the manifest
  schema).
- [`check_registry()`](https://ofceweb.github.io/ofceweb/reference/check_registry.md)
  (`R/check_registry.R`) checks the whole `registry/` folder: schema,
  layout (four-digit year folder, `id` equal to the file name), `id`
  uniqueness, and no deletion (paths passed in `deleted`; a move shows
  up as a deletion of the old path). It reuses
  `manifest_translate_errors()` from `R/validate_manifest.R` for French
  messages: a new keyword or field format goes there, not in a copy.
  Never raises an R error on a bad declaration.
- Its only R error: a missing `root` or a `root` without `registry/`
  aborts with class `ofceweb_registry_not_found`, naming the folder (an
  empty `registry/` stays valid, printed “Journal vide”).
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  relies on it so that a wrong folder never builds an empty base.
- [`check_registry_ci()`](https://ofceweb.github.io/ofceweb/reference/check_registry_ci.md)
  is the only entry point of the `contentdb` workflow
  (`.github/workflows/check-registry.yml`), which computes deleted files
  with `git diff --no-renames --diff-filter=D` and installs ofceweb from
  GitHub: `contentdb` holds no logic. Changing its signature breaks that
  workflow.
- `inst/schema/exemples-declaration/invalides.yml` is the only list of
  invalid declaration cases; `tests/testthat/test-check_registry.R`
  loops over it.
- A change to the declaration schema must be mirrored in the examples,
  in the `contentdb` README, in `webdocs`
  (`architecture-base-contenus.qmd` §4.2), and in
  `declaration_build()`/`declaration_json()` (`R/declare_content.R`).

## Declaration at deploy time (`declare_after_deploy()`)

- Only the production branches of
  [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  call `declare_after_deploy()` (`R/declare_content.R`), and only with
  `trigger = TRUE`. Staging, gh-pages,
  [`render_wp()`](https://ofceweb.github.io/ofceweb/reference/render_wp.md)/[`render_pb()`](https://ofceweb.github.io/ofceweb/reference/render_pb.md)
  with `site2branch = TRUE` (they print a line pointing to
  [`deploy()`](https://ofceweb.github.io/ofceweb/reference/deploy.md))
  and the `render_and_deploy.yml` workflow never declare.
- Order of the rules: wait for the FTP run (`wait_workflow_run()`, 10 s
  polling, 15 min max) → nothing if it failed or did not finish; read
  the published manifest at
  `https://www.ofce.fr/wp/{site-path}/manifest.json` (PB:
  `pb_public_url()` + `manifest.json`) and validate it with
  `manifest_validate_text()` → nothing if invalid or if `jsonvalidate`
  is missing; then in `contentdb`: `status: retired` → left as is, with
  a warning; same `manifest_url` and `pdf_url` → no commit; otherwise a
  `PUT` on the existing file (year folder never changes) or on
  `registry/{year of date_published}/{id}.json`, one retry after a
  409/422.
- [`deploy_wp()`](https://ofceweb.github.io/ofceweb/reference/deploy_wp.md)/[`deploy_pb()`](https://ofceweb.github.io/ofceweb/reference/deploy_pb.md)
  print the “disponible” URL only after the declaration, once the FTP
  result is known, and not at all when `declare_after_deploy()` returns
  `"ftp_failed"`.
- It never raises an R error and never fails the deploy: any failure
  goes through `declaration_warn()`, which prints the path and the full
  JSON to commit (login placeholder `<votre-login-github>` when the
  GitHub login is unknown).
- Read manifest fields with `[[ ]]`, never `$`: `manifest$pdf` partially
  matches `pdf-path` when `pdf` is absent.
- `contentdb_api()` is the only HTTP call to `api.github.com` of the
  declaration (user’s token from `github_token()`, shared with
  [`trigger_action()`](https://ofceweb.github.io/ofceweb/reference/trigger_action.md)),
  and is reused by
  [`collect_report_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_report_ci.md)
  with the workflow token; tests mock it, with `wait_workflow_run()`,
  `manifest_read_url()`, `github_token()` and
  `declaration_can_validate()`
  (`tests/testthat/test-declare_content.R`).
- [`trigger_action()`](https://ofceweb.github.io/ofceweb/reference/trigger_action.md)
  and
  [`site2branch()`](https://ofceweb.github.io/ofceweb/reference/site2branch.md)
  return an `ofceweb_workflow_run` reference (`id`, `owner`, `repo`,
  `workflow`, `dispatched_at`). `id` comes from `workflow_run_id` in a
  200 response of the dispatch API, and is `NULL` on a 204;
  `wait_workflow_run()` then picks the oldest `workflow_dispatch` run of
  that workflow created since `dispatched_at` minus 60 s.

## Authors reference (`check_authors()`)

- The authors reference is `authors.yml` in `ofceweb/contentdb`: a YAML
  list of records `id` (`prenom-nom`, immutable), `name`, optional
  `aliases` and `orcid`, defined by `inst/schema/authors-1.0.json`
  (draft-07, same `$id` convention as the manifest schema). Person data
  (email, status, department, photo) lives in the institute’s team base,
  which reuses the same `id`: do not add those fields here.
- [`check_authors()`](https://ofceweb.github.io/ofceweb/reference/check_authors.md)
  (`R/check_authors.R`) reads the YAML with a `seq` handler that keeps
  every sequence a list (`aliases: [x]` must stay a JSON array),
  validates it with ajv, translates errors with
  `manifest_translate_one()` (paths `/k/field` are mapped to record k +
  1; a new pattern message goes into `manifest_pattern_message()`), then
  checks what the schema cannot: duplicate `id`, a normalized
  `name`/alias pointing to two records, a name with no letter or digit,
  and every `id` of `previous` still present (a rename counts as a
  deletion). Missing, empty or unreadable file: one error, never an R
  error.
- `author_key()` is the only normalization
  (`stringi::stri_trans_general(x, "Latin-ASCII")`, lowercase,
  punctuation → space, `str_squish()`): never
  `iconv(..., "ASCII//TRANSLIT")`, which depends on the platform. No
  fuzzy matching.
- [`check_authors_ci()`](https://ofceweb.github.io/ofceweb/reference/check_authors_ci.md)
  is the only entry point of `contentdb`’s
  `.github/workflows/check-authors.yml`, which writes the previous
  version (`git show <before>:authors.yml`) to `authors-before.yml`.
  Changing its signature breaks that workflow.
- `inst/schema/exemples-authors/invalides.yml` is the only list of
  invalid reference cases; `tests/testthat/test-check_authors.R` loops
  over it.
- A change to the reference schema must be mirrored in the examples, in
  the `contentdb` README, in `vignettes/manifestes.Rmd` and in `webdocs`
  (`architecture-base-contenus.qmd` §3.3, `modele-donnees-v1.qmd`).

## Classification lists (`check_classement()`)

- The closed lists of themes (`categories`) and zones (`region`) are
  `classement.yml` in `ofceweb/contentdb`: an object
  `{themes: [{fr, en}], regions: [{code, fr, en}]}`, defined by
  `inst/schema/classement-1.0.json` (draft-07, same `$id` convention as
  the manifest schema). An author writes either label of a theme and the
  `code` of a zone; zone labels are for display only.
- [`check_classement()`](https://ofceweb.github.io/ofceweb/reference/check_classement.md)
  (`R/classement.R`) reads the YAML with `authors_read()` (sequences
  stay lists), validates it with ajv, translates errors with
  `manifest_translate_one()` (paths `/themes/k/field` and
  `/regions/k/field` are mapped to entry k + 1), then checks what the
  schema cannot: a label (fr and en together) pointing to two themes, a
  zone code or label pointing to two zones. The two labels of one theme
  may be equal (“Agriculture”). Entries may be removed (no comparison
  with a previous version, unlike
  [`check_authors()`](https://ofceweb.github.io/ofceweb/reference/check_authors.md)).
  Missing, empty or unreadable file: one error, never an R error.
- `classement_key()` is the only normalization of the classification:
  `stringi::stri_trans_general(trimws(x), "Latin-ASCII; Lower")`,
  i.e. case and accents only. Never reuse `author_key()`, which also
  ignores punctuation. No aliases: a renamed label makes its contents
  unlisted.
- `classement_index()` maps each key to the form of the list (a theme
  label to itself, so the base keeps the language written; a zone code
  to the code), `classement_apply()` replaces recognized values, keeps
  unlisted ones as written and drops duplicates after replacement.
- A document’s or post’s zone is read from the `zone` header key
  (`manifest_zone()` in `R/manifest_v1.R`, `blog_post_entry()`,
  [`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md))
  and written to the manifest’s `region` field; the header key `region`
  is never read, because Quarto passes it to Typst as its regional
  setting (two-letter country code only). The manifest, the schema, the
  base and the collection keep `region`. Unlisted rows name the field
  `zone`, the key the author wrote.
  [`yaml_migrate_zone()`](https://ofceweb.github.io/ofceweb/reference/yaml_migrate_zone.md)
  (`R/yaml_patch.R`), called by
  [`setup_wp()`](https://ofceweb.github.io/ofceweb/reference/setup_wp.md)/[`setup_pb()`](https://ofceweb.github.io/ofceweb/reference/setup_pb.md)
  on an existing `_quarto.yml`, replaces the 1.2.0 template’s empty
  `region:` key and its comment by `zone:`; a filled `region` is left in
  place, with a message only when `zone` is empty.
- At render time, `classement_fetch()` downloads the lists from
  `raw.githubusercontent.com` (10 s, no token) once per session (result
  cached in `.manifest_cache`, `NULL` when unreachable or invalid;
  without `jsonvalidate` the lists are taken unchecked).
  `manifest_classement()` is used by
  [`wp_manifest()`](https://ofceweb.github.io/ofceweb/reference/wp_manifest.md),
  [`pb_manifest()`](https://ofceweb.github.io/ofceweb/reference/pb_manifest.md)
  and `blog_post_entry()`; `classement_diag()` adds a `classement` row
  to
  [`check_wp()`](https://ofceweb.github.io/ofceweb/reference/check_wp.md),
  [`check_pb()`](https://ofceweb.github.io/ofceweb/reference/check_pb.md)
  and
  [`check_blog()`](https://ofceweb.github.io/ofceweb/reference/check_blog.md),
  never `"error"`. Tests never download:
  `tests/testthat/helper-classement.R` marks the lists as fetched and
  unreachable, and a test that needs lists mocks `classement_fetch()`.
- [`check_classement_ci()`](https://ofceweb.github.io/ofceweb/reference/check_classement_ci.md)
  is the only entry point of `contentdb`’s
  `.github/workflows/check-classement.yml`. Changing its signature
  breaks that workflow.
- `inst/schema/exemples-classement/invalides.yml` is the only list of
  invalid cases; `tests/testthat/test-check_classement.R` loops over it.
- A change to the lists schema must be mirrored in the examples, in the
  `contentdb` README, in `vignettes/classement.Rmd` and in `webdocs`
  (`architecture-base-contenus.qmd`, `modele-donnees-v1.qmd`).

## Content collection (`collect_contents()`)

- [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)
  (`R/collect_contents.R`) is the entry point the `contentdb` collection
  workflow will call: full collection on every call (whole journal,
  every manifest re-downloaded), with an optional previous base.
  [`write_contents()`](https://ofceweb.github.io/ofceweb/reference/write_contents.md)
  writes `contents.json`. Neither raises an R error on a faulty content.
- Declarations rejected by
  [`check_registry()`](https://ofceweb.github.io/ofceweb/reference/check_registry.md)
  are skipped; an `id` declared in several files is skipped in all of
  them. Manifests are read by `manifest_read_url()` (30 s timeout) and
  validated by `manifest_validate_text()`, the text-level core of
  [`validate_manifest()`](https://ofceweb.github.io/ofceweb/reference/validate_manifest.md):
  one download per `manifest_url` per run (`read_once()` in
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)),
  shared by every declaration of that URL, so declarations sharing a
  manifest succeed or fail together and share its `collected_at` (time
  of the download). A collective manifest with one invalid entry is
  invalid as a whole.
- **Reuse on failure** (`collect_reuse()`): the records reused from the
  previous base are those whose `manifest_url` equals the `manifest_url`
  of the previous record of the declared `id` — that is how the blog
  partition is found, with no extra field in the base — minus the
  records whose `id` has its own declaration. Reused records keep
  `collected_at` and `manifest_url`, but take the `status` of the
  current declaration.
- **Merge order**, applied once: (1) the own record of each declaration,
  downloaded or reused; (2) the other entries of downloaded manifests,
  once per `manifest_url` — one whose `id` is taken is dropped and
  reported (`duplicate_id`); when several declarations share a manifest
  (a post declared with the blog URL), the entries of those declarations
  are skipped without anomaly, and each other entry takes the `status`
  of its `parent`’s declaration, else of the first sharing declaration
  by `id` (never file order); (3) the other reused entries, in
  declaration `id` order (not file order), those whose `parent` is the
  reusing declaration first — one whose `id` is taken, or whose
  `manifest_url` was downloaded in this run (a downloaded manifest
  replaces its whole partition), is dropped silently: it is a stale
  copy. The reuse anomaly counts the records actually kept. Previous
  records whose `id` is no longer declared are not reused.
- Record fields: `properties` of `manifest-1.0.json` minus the five
  aggregator fields, in schema order (read from the schema, cached in
  `.manifest_cache$collect_fields`), then `author_ids`, `children`,
  `status`, `manifest_url`, `collected_at`. Array fields stay
  [`list()`](https://rdrr.io/r/base/list.html) so
  [`write_contents()`](https://ofceweb.github.io/ofceweb/reference/write_contents.md)
  writes them as JSON arrays even with one element. Sorts use
  `method = "radix"` (locale-independent) for a reproducible base.
- **Addresses**: right after the merge, `url`, `pdf` and `image` of
  every record, reused ones included, go through `sitemap_rewrite()`
  (`R/sitemap_contents.R`), so the base holds no `ofce.fr` address.
  `manifest_url` is never rewritten: `collect_reuse()` compares it.
- **Author matching** (step 6, after the hierarchy, on the whole base
  including reused records): `authors` (default `{root}/authors.yml`) is
  checked by
  [`check_authors()`](https://ofceweb.github.io/ofceweb/reference/check_authors.md).
  Valid: each name maps through `authors_index()` (`author_key()` of
  every `name` and alias → `id`), else `NULL` plus one `author_unknown`
  anomaly per name and record, in record `id` order. Absent or invalid:
  the run goes on and still publishes; a record whose `authors` is
  [`identical()`](https://rdrr.io/r/base/identical.html) to the previous
  record’s reuses its `author_ids`, others get `NULL`s; one single
  `authors_invalid` anomaly (`id` `NA`, `file` `"authors.yml"`), no
  `author_unknown`.
- **Classification** (step 7, after the authors, on the whole base
  including reused records): `classement` (default
  `{root}/classement.yml`) is checked by
  [`check_classement()`](https://ofceweb.github.io/ofceweb/reference/check_classement.md).
  Valid: `categories` and `region` of every record go through
  `classement_apply()` (form of the list, unlisted values kept as
  written), and the lists are returned in `res$classement`. Absent or
  invalid: nothing is replaced, `res$classement` is `NULL`, one single
  `classement_invalid` anomaly (`id` `NA`, `file` `"classement.yml"`).
  Unlisted values are not anomalies: the report computes them from the
  records.
- Anomaly `type` codes (`declaration_invalid`, `manifest_unreachable`,
  `manifest_invalid`, `id_mismatch`, `duplicate_id`,
  `parent_unresolved`, `previous_invalid`, `author_unknown`,
  `authors_invalid`, `classement_invalid`) are a contract with the
  collection report: renaming one breaks it.
- Tests mock `manifest_read_url()` and `collect_now()` with
  `local_mocked_bindings()`: no network call. The shared
  journal/manifest fixtures live in
  `tests/testthat/helper-collect_contents.R`; `local_journal()` writes a
  one-author `authors.yml` and a small `classement.yml` by default
  (`authors = NULL`, `classement = NULL` for none), so a test without
  them would see an `authors_invalid` or `classement_invalid` anomaly.
- [`collect_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_contents_ci.md)
  is the collection entry point of `contentdb`’s
  `.github/workflows/collect.yml` (which then uploads the file over
  SSH): a 404 on the online base means no previous base; any other
  download error, or a `previous_invalid` anomaly, exits 1 without
  writing `path`, so the online base is never replaced by a base
  stripped of its reused records. `hosting_fetch()` and
  `collect_ci_exit()` are mocked in tests. Changing its signature breaks
  that workflow. With `report`, it writes the collection report
  (`collect_report()`: anomalies plus published records dated within 30
  days without `categories` (`categories_missing`) or with a theme or
  zone outside the lists (`category_unlisted`, `region_unlisted`, one
  problem per value, only when `res$classement` is not `NULL`), older
  ones counted by type in `stock` and `stock_unlisted`) before the
  `previous_invalid` exit. A record whose themes are all unlisted is not
  `categories_missing`.
- `R/hosting.R` holds what the collection steps share to write next to
  the base: `hosting_runner()` (runs commands on the base’s SSH account
  through `hosting_ssh()`, `system2("ssh")` with key and `known_hosts`
  written LF-only to temp files, and calls the step’s `fail()` on
  error), `hosting_put()` (upload as a hidden `.tmp` then `mv`),
  `hosting_verify()` (download at the public URL and compare bytes),
  `hosting_prune()` (`ls -1` then `rm -f` of the names a selector
  returns), `hosting_missing_setting()` and `hosting_fetch()` (60 s
  timeout; `list(path)`, `list(absent = TRUE)` on a 404, or
  `list(error)`). Host and host keys are copied from
  `ofceweb/ssh-deploy`’s `action.yml` (`hosting_ssh_host`,
  `hosting_known_hosts`): change both together. A new step writing next
  to the base reuses these helpers.
- [`backup_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/backup_contents_ci.md)
  (`R/backup_contents.R`) is the step “Sauvegarder la base” of
  `collect.yml`, run only once the online base has been published and
  checked, with `continue-on-error` (a failed backup never fails the run
  nor blocks publication). It uploads `path` over SSH as
  `backups/contents-AAAA-MM-JJTHHMMZ.json` (UTC minute from
  `collect_now()`, written as a hidden `.tmp` then renamed), downloads
  it again next to `CONTENTS_URL` and compares bytes, then deletes what
  `backup_rotation()` returns: every copy of the last 30 days (reference
  time = the copy’s own minute) and the first copy of each calendar
  month are kept; a file not matching the name pattern is never deleted.
  Any error stops there (a failed upload deletes nothing) and exits 1.
  It goes through the hosting helpers of `R/hosting.R` (see below).
  `backups/` is not in the deploy step’s `.ssh-deploy-files.txt`, so
  that step never touches it. Tests mock `hosting_ssh()`,
  `hosting_fetch()`, `collect_now()` and `collect_ci_exit()` with an
  in-memory hosting (`tests/testthat/test-backup_contents.R`). Changing
  its signature breaks that workflow.
- [`sitemap_contents_ci()`](https://ofceweb.github.io/ofceweb/reference/sitemap_contents_ci.md)
  (`R/sitemap_contents.R`) is the step “Publier le sitemap” of
  `collect.yml`, after the backup, run only once the online base has
  been published and checked, with `continue-on-error`. It builds one
  part per source: `base` (published records, `url` = page, or PDF for a
  PDF-only publication, `lastmod` = `date_modified` else
  `date_published`), then one per site of `contentdb`’s `sitemaps.yml`
  (`sitemap_sites_read()`: `name` `[a-z0-9-]+`, not `base`, unique;
  `url` a `.xml` under `https://ife.eco/`; optional `pages`, a list
  column, the only addresses kept from that site after rewrite,
  normalization and scope, never counted as dropped), read with `xml2`
  (`sitemap_parse()`, root `urlset` required). Every address goes
  through `sitemap_rewrite()` (rule of the switch to `ife.eco/ofce`:
  `(www.)ofce.fr` and `(www.)ofce.sciences-po.fr` →
  `https://ife.eco/ofce/`), `sitemap_normalize()` (`/index.html` → `/`,
  the base’s form) and `sitemap_in_scope()` (under `https://ife.eco/`
  and under the folder of its sitemap; dropped addresses counted per
  part in the report, never flagged in the issue); `sitemap_merge()`
  keeps an address only in the first part giving it (base first, then
  list order). An empty part is neither uploaded nor listed in the index
  (the sitemaps.org schema requires at least one `<url>`), and its
  previous file is deleted; no part at all exits 1. A site whose sitemap
  fails keeps its previous part, downloaded from
  `data/sitemaps/<name>.xml` and filtered again (empty only on a 404;
  any other download error of that copy exits 1 before any upload, so
  the copy is never deleted), and is listed in `failed` of the `report`
  file (`sitemap-report.json`); this does not fail the step. Parts are
  uploaded over SSH (hidden `.tmp` then `mv`) to `sitemaps/`, then the
  index `sitemap.xml` (last, so it never points to a missing part), the
  index is downloaded again and compared bytes, then parts no longer
  published (`^[a-z0-9-]+\.xml$` only) are deleted. Any other error
  writes `error` to the report and exits 1 (nothing deleted). Goes
  through the hosting helpers of `R/hosting.R`. Tests mock
  `hosting_ssh()` and `hosting_fetch()` with an in-memory hosting
  (`tests/testthat/test-sitemap_contents.R`). Changing its signature
  breaks that workflow.
- [`collect_report_ci()`](https://ofceweb.github.io/ofceweb/reference/collect_report_ci.md)
  (`R/collect_report.R`) is the last step of `collect.yml`: it writes
  the step summary and keeps one issue “Rapport de collecte” up to date,
  found by the label `rapport-de-collecte` (oldest one). Its state
  between runs (problem keys and an md5 of the sections) is a hidden
  HTML comment of the issue body; the sections are truncated so that
  body and state together stay under GitHub’s 65,536-character limit
  (`reserve` of `collect_report_markdown()`), and the sections sit
  between `<!-- sections -->` markers, reused as is when the collection
  wrote no report. A problem key is type + content
  (`collect_problem_key()`), never the message, except for
  `author_unknown` (message = name + fixed text) and the unlisted types
  (type + id + value, passed as `value`), stored as the first 10 hex
  characters of its md5 so that thousands of keys fit in the body. New
  keys and changes are always compared with the stored state, whether
  the issue is open or closed: closing by the report stores an empty
  state, and an issue closed by hand keeps its keys and stays closed
  until the report changes. It comments (with `REPORT_MENTIONS`) only on
  new keys or when closing, and posts the comment before writing the
  keys into the body (an issue is created with an empty state), so a
  failed comment is sent again by the next run; the comment is truncated
  like the body (`collect_report_new_text()`). The old stocks (without
  theme, unlisted) never keep the issue open; `published = FALSE` adds
  the key `unpublished`; `published = TRUE` with `backed_up = FALSE`
  (outcome of the backup step) adds the key `backup_failed` and a
  “Sauvegarde en échec” block outside the sections (so outside the md5:
  the key alone makes it commented once and removed by the next
  successful backup); likewise, with `published = TRUE`,
  `sitemap_ok = FALSE` (outcome of the sitemap step) adds the key
  `sitemap_failed` and each site of `failed` in `sitemap_report` the key
  `sitemap_site:<name>`, kept in clear, with blocks “Sitemap non mis à
  jour” and “Sitemap d’un site en erreur” outside the sections. These
  step problems (keys `unpublished`, `backup_failed`, `sitemap_failed`,
  `sitemap_site:<name>`, kept in clear in the issue state: never rename
  them) are built in one place, `collect_report_steps()`, which returns
  their comment lines by key and their blocks, passed as `steps` to
  `collect_report_markdown()` and `collect_report_new_text()`; a new
  step problem is added there. A run without report drops all these
  carried keys (`collect_report_step_key_pattern`). A body carrying the
  marker `<!-- ofceweb-collect-fallback -->` (appended by the shell
  fallback step of `collect.yml` when R could not be installed) counts
  as a changed report: the body is rewritten without it, which re-arms
  the fallback step, and an issue left with no problem is closed with a
  comment. Any GitHub API error exits 1. Categories and unlisted values
  are computed from records, not as anomalies of
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md);
  `collect_report_read()` reads an older report without `stock_unlisted`
  as an empty one. Tests mock `contentdb_api()` with an in-memory
  GitHub, `collect_today()`, `collect_now()` and `collect_ci_exit()`
  (`tests/testthat/test-collect_report.R`). Section titles map the
  anomaly types above: a new type falls into “Autres anomalies”.

## Blog manifest (`write_blog_manifest()`)

- [`render_blog()`](https://ofceweb.github.io/ofceweb/reference/render_blog.md)
  calls `blog_manifest(posts, root)` once, right after `posts_db()`: the
  listing and the related articles are built from it before the render.
  `write_blog_manifest(manifest, root)` then runs right after
  `build_sitemap()`: it writes `_site/manifest.json`, the blog’s
  collective manifest, deployed with the site and declared once in
  `contentdb` as `ofce-blog`. Code in `R/blog_manifest.R` (internal
  functions).
- Entries: `ofce-blog` first, then one per non-draft post file (FR, then
  EN when `translated`), YAML re-read with `get_yaml()` (`posts_db()`
  columns are not extended, `posts_db.qs2` is read by webstat). Billet →
  `type: post`, `institution: ofce`; `gow: true` → `type: gow`, `ofce`;
  `ecograph: true` (wins over `gow`) → `type: gow`, `ife`. `lang` comes
  from the file name (`.en.qmd`), never from the YAML.
- `id` = `{institution}-{post|gow}-{annee}-{dossier}-{lang}`, folder
  lowercased with `_` → `-`. The `id` is immutable in the content base:
  never change this rule.
- `categories` (series labels removed first) and the `zone` header key
  (written to `region`) go through `manifest_classement()`; unlisted
  values are kept and returned in `unlisted` (`file`, `field`, `value`),
  reported by `write_blog_manifest()` in one warning, never excluded.
  Unreachable lists: one `cli_alert_warning()` line.
- Each entry is checked with `manifest_check_one()`; an invalid entry,
  or a second entry with the same `id`, is dropped and reported in one
  warning, so that one faulty post never freezes the whole blog in the
  base (a collective manifest is valid or invalid as a whole for
  [`collect_contents()`](https://ofceweb.github.io/ofceweb/reference/collect_contents.md)).
  Without `jsonvalidate` (`blog_manifest_can_validate()`, mocked in
  tests) the manifest is written unchecked, with a warning. An R error
  stops the render, and the site keeps its previous version: without a
  manifest the listing would be empty.
- `post_image_name()` (`fig-{label}` → `fig-{label}.png`) and
  `post_pdf_name()` (file name without `.qmd` and `.en`, then
  `.{lang}.pdf`: `x.fr.qmd` → `x.fr.fr.pdf`) are shared with
  `copy_post()`, so the manifest announces the image and the PDF the
  render publishes.

## Blog pages (`copy_post()`, `write_blog_listing()`)

- `copy_post()` writes each post as an article page of `quarto-ife` in
  the render copy: `R/post_page.R` puts the page structure (the one of
  the example articles of `ife_webhome`) around the author’s text, plus
  “Voir aussi” (`extraref`) and the bibliography, and fills
  `ife-article` and `ife-lang-links` in the header. The author’s file
  never changes. The page uses the format `ife-html`; the PDF keeps
  `blog-typst`, `gow-typst` or `ecograph-typst`, and `quarto-ife` drops
  the page structure from it.
- The page language is the one of the copy (`_fr`, `_en`), set in
  `ife-html` only: a post whose header has the wrong `lang` still gets
  an English page, and its PDF does not change.
- `R/blog_listing.R` builds the listing and the related articles from
  `blog_manifest()` alone, so an entry the manifest drops is missing
  from the listing too. `write_blog_listing()` writes
  `_listing/resultats.json` and `_listing/filtres.json` in the render
  copy, read by `index.qmd` (`index.en.qmd` for English, copied as
  `index.qmd` by `copy_files()`). `write_blog_related()` writes one JSON
  file per block next to the copied post.
- Authors are matched with `authors.yml` and topics with
  `classement.yml`, both read online once per session
  (`authors_fetch()`, `classement_fetch()`, mocked in tests). When a
  list is unreachable the render goes on: author names are compared as
  written, and the topic filter is left out.
- Related articles are computed when the post is rendered: a cached page
  does not show the posts published later.
- [`detect_repo_type()`](https://ofceweb.github.io/ofceweb/reference/detect_repo_type.md)
  looks for `posts/` before `project: type: ife-website`, which the blog
  shares with the IFE site.

## Préparer un worktree

- Le dépôt n’a pas de `renv.lock`. Les dépendances du package viennent
  de la bibliothèque du poste, plus celles qui y manquent. `R_LIBS`
  ajoute une bibliothèque qui les contient, par exemple celle de `renv`
  d’`ife_webhome`, sans rien écrire dans le dépôt. `jsonvalidate`,
  obligatoire depuis la version 1.2.1, peut y manquer : les tests ne
  démarrent pas sans lui, et il s’installe alors dans une bibliothèque
  temporaire ajoutée à `R_LIBS`.
- Tests :
  `Rscript -e 'testthat::test_local(".", stop_on_failure = FALSE)'`.
- `.github/workflows/tests.yaml` lance toute la suite à chaque push sur
  `main` et sur chaque pull request, sans jeton GitHub : un test qui a
  besoin d’un jeton, d’une identité git ou du réseau les simule. Les
  tests ont besoin du package `ofce`, de Quarto, et d’`ofceweb` installé
  pour ceux de `test-adhoc_site-integration.R`.
- `roxygen2::roxygenise()` reformate `NAMESPACE` selon la version
  installée : ne pas le commiter s’il n’est que reformaté.

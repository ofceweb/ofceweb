# Replace the 1.2.0 template's \`region:\` key with \`zone:\` in \`\_quarto.yml\`

ofceweb 1.2.2 reads a document's zone from the \`zone\` header key,
because Quarto passes \`region\` to Typst, which uses it as its regional
setting. A \`\_quarto.yml\` created from the 1.2.0 template has an empty
\`region:\` key under a comment telling the author to write the zone
there. This edits the raw lines, so the author's comments and layout are
kept:

## Usage

``` r
yaml_migrate_zone(path)
```

## Arguments

- path:

  Path to \`\_quarto.yml\`.

## Value

Invisibly, \`"migrated"\`, \`"removed"\`, \`"kept"\` or \`"none"\`.

## Details

\* empty \`region\` and no \`zone\`: \`region:\` becomes \`zone:\`, and
the exact 1.2.0 comment is replaced by the new one (\`"migrated"\`); \*
empty \`region\` and a \`zone\` key: the \`region:\` line and the 1.2.0
comment are removed, no second \`zone\` key is added (\`"removed"\`); \*
filled \`region\` and no filled \`zone\`: nothing changes, a warning
says the zone now goes in \`zone\` (\`"kept"\`); \* otherwise (no
\`region\`, or both filled): nothing changes, silently (\`"none"\`).

The file is rewritten only when it changes; other lines stay identical.

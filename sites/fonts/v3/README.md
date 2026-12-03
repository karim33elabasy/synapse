Fonts of the design language (spec 026): subset WOFF2 files, all under the SIL Open Font License 1.1 (licence texts in
`licenses/`). Sources: the npm packages `@fontsource-variable/{readex-pro, alexandria, noto-naskh-arabic,
baloo-bhaijaan-2, rubik, fraunces}` 5.x, `@fontsource/instrument-serif` 5.x and `@fontsource/ibm-plex-sans-arabic` 5.x.

Rebuild: `python3 sites/tools/fonts_subset.py <dir with those packages in node_modules> sites/fonts/v3` (fontTools ≥ 4.6:
subset to Arabic letters + harakat + Arabic-Indic digits + Arabic punctuation (`*-ar`) or Basic Latin + digits + common
punctuation (`*-la`), all OpenType layout features kept, variable axes limited to the weights the themes use).
Upload each file once to R2 `synapse-sites/fonts/<file>` (served at `/_fonts/<file>`, immutable):
`wrangler r2 object put synapse-sites/fonts/<file> --file fonts/v3/<file> --content-type font/woff2 --remote`.

Icons: `@phosphor-icons/core` 2.1.1 (MIT, `licenses/phosphor-icons-MIT.txt`), extracted at build time into
`src/icons_ph.ts` by `node sites/tools/icons_build.mjs <…/@phosphor-icons/core/assets> sites/src/icons_ph.ts`.

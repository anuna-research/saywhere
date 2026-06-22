#!/usr/bin/env bash
# Build the deployable web app into dist/: copy web/ verbatim, then minify the
# app bundle with esbuild. Run before deploying:  ./build-web.sh && wrangler
# pages deploy dist --project-name saywhere --branch main
#
# web/ stays the readable source; dist/ is the (gitignored) build output.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"

rm -rf "$ROOT/dist"
cp -R "$ROOT/web" "$ROOT/dist"

# Minify the single app bundle (it has no imports, so no bundling needed).
# Loaded as <script type=module>, so keep ESM output.
npx --yes esbuild "$ROOT/web/js/app.js" \
  --minify --format=esm --legal-comments=none \
  --outfile="$ROOT/dist/js/app.js"

echo "built dist/  (app.js $(wc -c < "$ROOT/web/js/app.js") -> $(wc -c < "$ROOT/dist/js/app.js") bytes)"

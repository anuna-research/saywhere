#!/usr/bin/env bash
# Build the deployable web app into dist/: copy web/ verbatim, minify the app
# bundle with esbuild, and content-hash it. Run before deploying:
#   ./build-web.sh && wrangler pages deploy dist --project-name saywhere --branch main
#
# web/ stays the readable source; dist/ is the (gitignored) build output.
#
# The hash matters: index.html is served no-cache (always fresh), but app.js is
# edge-cached ~4h, so without a hashed name a deploy can take hours to reach
# users. A content-hashed filename is fetched immediately on the next reload.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"

rm -rf "$ROOT/dist"
cp -R "$ROOT/web" "$ROOT/dist"

# Minify the single app bundle (no imports -> no bundling needed; ESM output
# because it's loaded as <script type=module>).
npx --yes esbuild "$ROOT/web/js/app.js" \
  --minify --format=esm --legal-comments=none \
  --outfile="$ROOT/dist/js/app.js"

# Content-hash app.js and point index.html at the hashed name.
HASH="$(shasum -a 256 "$ROOT/dist/js/app.js" | cut -c1-8)"
mv "$ROOT/dist/js/app.js" "$ROOT/dist/js/app.$HASH.js"
sed -i.bak "s#/js/app\.js#/js/app.$HASH.js#g" "$ROOT/dist/index.html"
rm -f "$ROOT/dist/index.html.bak"

echo "built dist/  (app.$HASH.js, $(wc -c < "$ROOT/dist/js/app.$HASH.js") bytes)"

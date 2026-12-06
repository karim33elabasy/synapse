#!/usr/bin/env bash
# Builds the hosted copy of the platform-admin console (admin/) and uploads it to R2 `synapse-sites`
# under `platform/admincontrol/`, where the Worker `synapse-sites` serves it at https://bondxtech.com/admincontrol/
# (sites/worker/index.ts "admin console"; admin/README.md).
#
# Usage:  CLOUDFLARE_API_TOKEN=… tool/publish_admin.sh [PROJECT_URL PUBLISHABLE_KEY]
#
# The project URL and the publishable key default to SUPABASE_URL / SUPABASE_ANON_KEY in sites/worker/wrangler.toml
# (both public). The Cloudflare token is read from the environment only: never pass it as an argument, never write it
# to a file. Needs `npm ci` in sites/ (wrangler). Re-runnable: every file is overwritten; index.html goes last so the
# page never points at files that are not there yet. PAUSE (seconds, default 2) spaces the puts: R2 throttles bursts.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
toml="$root/sites/worker/wrangler.toml"
wrangler="$root/sites/node_modules/.bin/wrangler"
bucket="synapse-sites"
prefix="platform/admincontrol"
pause="${PAUSE:-2}"

if [ -z "${CLOUDFLARE_API_TOKEN:-}" ]; then
  echo "CLOUDFLARE_API_TOKEN is not set (pass it in the environment of this command only)" >&2
  exit 2
fi
[ -x "$wrangler" ] || { echo "wrangler not found: run npm ci in sites/" >&2; exit 2; }

var() { sed -nE "s/^$1 = \"([^\"]+)\".*/\\1/p" "$toml" | head -1; }
url="${1:-$(var SUPABASE_URL)}"
key="${2:-$(var SUPABASE_ANON_KEY)}"

out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
python3 "$root/tool/build_admin_site.py" "$out" "$url" "$key"

type_of() {
  case "$1" in
    *.html) echo "text/html; charset=utf-8" ;;
    *.js) echo "text/javascript; charset=utf-8" ;;
    *.css) echo "text/css; charset=utf-8" ;;
    *.ttf) echo "font/ttf" ;;
    *.woff2) echo "font/woff2" ;;
    *.png) echo "image/png" ;;
    *.svg) echo "image/svg+xml" ;;
    *) echo "text/plain; charset=utf-8" ;;
  esac
}

put() {
  local rel="$1" n
  for n in 1 2 3 4 5; do
    if (cd "$root/sites" && "$wrangler" r2 object put "$bucket/$prefix/$rel" --file "$out/$rel" \
          --content-type "$(type_of "$rel")" --remote >/dev/null); then
      echo "put $prefix/$rel"
      sleep "$pause"
      return 0
    fi
    echo "retry $n: $prefix/$rel" >&2
    sleep $((pause * n * 2))
  done
  echo "failed: $prefix/$rel" >&2
  return 1
}

# Files for the static-host copy only (GitHub Pages / robots at a site root) are not served here: the Worker sends
# X-Robots-Tag and never serves .md.
mapfile -t rels < <(cd "$out" && find . -type f ! -name index.html ! -name README.md ! -name .nojekyll ! -name robots.txt \
  | sed 's#^\./##' | LC_ALL=C sort)
for rel in "${rels[@]}"; do put "$rel"; done
put index.html
echo "published ${#rels[@]} files + index.html → https://bondxtech.com/admincontrol/"

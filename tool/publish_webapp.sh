#!/usr/bin/env bash
# Test-only web build of the app, hosted on Cloudflare Pages project `synapse-webapp` (https://app.bondxtech.com/).
# Usage:  CLOUDFLARE_API_TOKEN=… tool/publish_webapp.sh
# The token is read from the environment only (never an argument, never a file). Needs `npm ci` in sites/ (wrangler).
# Rebuilds the PowerSync web worker from the locked package (the downloaded release worker can lag behind the
# locked sqlite_async), downloads sqlite3.wasm with `dart run powersync:setup_web` when missing, then builds and deploys.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
wrangler="$root/sites/node_modules/.bin/wrangler"
project="synapse-webapp"
cd "$root"
if [ -z "${CLOUDFLARE_API_TOKEN:-}" ]; then echo "CLOUDFLARE_API_TOKEN is not set" >&2; exit 2; fi
[ -x "$wrangler" ] || { echo "wrangler not found: run npm ci in sites/" >&2; exit 2; }

[ -f web/sqlite3.wasm ] || dart run powersync:setup_web --no-worker 2>/dev/null || dart run powersync:setup_web
pkg="$(dart pub deps --json >/dev/null 2>&1; python3 -c "import json;d=json.load(open('.dart_tool/package_config.json'));print([p['rootUri'] for p in d['packages'] if p['name']=='powersync'][0])")"
dart compile js -O4 --packages=.dart_tool/package_config.json -o web/powersync_db.worker.js "${pkg#file://}/lib/src/web/worker.dart"
rm -f web/powersync_db.worker.js.deps web/powersync_db.worker.js.map

flutter build web --release --base-href / --no-wasm-dry-run

for n in 1 2 3 4 5; do
  if (cd sites && "$wrangler" pages deploy "$root/build/web" --project-name "$project" --branch main --commit-dirty=true); then
    echo "published → https://app.bondxtech.com/"; exit 0
  fi
  echo "retry $n" >&2; sleep $((n * 5))
done
echo "failed" >&2; exit 1

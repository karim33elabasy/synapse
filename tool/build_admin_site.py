#!/usr/bin/env python3
"""Builds the public copy of the admin console for a static host (GitHub Pages, Netlify, Cloudflare Pages).

Usage: build_admin_site.py OUT_DIR PROJECT_URL PUBLISHABLE_KEY

The copy holds only the page, its config (the project URL and the publishable key, both public by design) and
files that keep it out of search engines. It adds a Content-Security-Policy that lets the page run only its own
script and the pinned supabase-js file (checked by its hash) and talk only to this Supabase project.
Never pass a secret or service-role key: the script refuses one.
"""
import base64, hashlib, json, os, re, sys

out, url, key = sys.argv[1], sys.argv[2].rstrip('/'), sys.argv[3]
if not re.fullmatch(r'https://[a-z0-9]{20}\.supabase\.co', url):
    sys.exit('project URL must look like https://<ref>.supabase.co')
if key.startswith('sb_secret_') or 'service_role' in key:
    sys.exit('refusing a secret key: only the publishable key may be published')
if not key.startswith('sb_publishable_'):
    sys.exit('use the publishable key (sb_publishable_...)')

SUPABASE_JS = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js'
SUPABASE_JS_SRI = 'sha384-GFr3yTh5lJznCbZfpTtXnwboFsxqtTQoeTZCRHhE0579KrRmlCzen5AA8ohaB5ug'

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
html = open(os.path.join(root, 'admin', 'index.html'), encoding='utf-8').read()

src_tag = f'<script src="{SUPABASE_JS}"></script>'
if src_tag not in html:
    sys.exit('the supabase-js version changed: update SUPABASE_JS and SUPABASE_JS_SRI')
html = html.replace(src_tag, f'<script src="{SUPABASE_JS}" integrity="{SUPABASE_JS_SRI}" crossorigin="anonymous" referrerpolicy="no-referrer"></script>')

inline = re.findall(r'<script>(.*?)</script>', html, re.S)
hashes = ' '.join("'sha256-" + base64.b64encode(hashlib.sha256(s.encode('utf-8')).digest()).decode() + "'" for s in inline)
host = url.split('//', 1)[1]
csp = (f"default-src 'none'; script-src 'self' https://cdn.jsdelivr.net {hashes}; style-src 'unsafe-inline'; "
       f"connect-src {url} wss://{host}; img-src 'self' data:; font-src 'self' data:; "
       "base-uri 'none'; form-action 'none'; object-src 'none'")
head = (f'<meta http-equiv="Content-Security-Policy" content="{csp}">\n'
        '<meta name="referrer" content="no-referrer">\n'
        '<meta name="robots" content="noindex, nofollow">\n')
html = html.replace('<meta charset="utf-8">', '<meta charset="utf-8">\n' + head, 1)

os.makedirs(out, exist_ok=True)
files = {
    'index.html': html,
    'config.js': '// Public values only: the project URL and its publishable key. Admin actions are checked on the server.\n'
                 f'window.SYNAPSE_ADMIN_CONFIG = {json.dumps({"url": url, "key": key}, indent=2)};\n',
    'robots.txt': 'User-agent: *\nDisallow: /\n',
    '.nojekyll': '',
    'README.md': '# Control center\n\nA static page. Nothing here is secret: it signs in with a platform-admin account, and every '
                 'action is checked by the server. Built from the main repository by `tool/build_admin_site.py`; do not edit here.\n',
}
for name, text in files.items():
    with open(os.path.join(out, name), 'w', encoding='utf-8') as f:
        f.write(text)
print('built', out, '|', len(inline), 'inline script(s) hashed')

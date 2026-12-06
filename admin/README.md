# SYNAPSE Control Center

The web console for platform admins (see `specs/admin-console/plan.md`).

## Where it lives

**https://bondxtech.com/admincontrol/** (the company domain; the project URL and publishable key are built in, so the
page only asks for the platform-admin email and password). Served by the Worker `synapse-sites` (`sites/worker/`,
route `bondxtech.com/admincontrol*`, apex only; the rest of the apex stays on its Pages project) from R2
`synapse-sites/platform/admincontrol/`, with its own headers: a Content-Security-Policy that allows only this origin,
the pinned supabase-js on jsdelivr and the page's own inline scripts (hashed by the Worker), and data only to this
Supabase project (https + wss); `frame-ancestors 'none'` + `X-Frame-Options: DENY`; `Referrer-Policy: no-referrer`;
`X-Robots-Tag: noindex, nofollow`; `no-store` for `index.html` and `config.js`, 5 minutes for the rest (nothing is
content-hashed); `no-transform` so the edge injects nothing. Any other path under it is 404; clinic subdomains never
serve it (`admincontrol` is a reserved label).

Publish after changing anything in `admin/` (builds with `tool/build_admin_site.py`, `config.js` from
`sites/worker/wrangler.toml`, uploads one file at a time, `index.html` last; needs `npm ci` in `sites/`):

```sh
CLOUDFLARE_API_TOKEN=… tool/publish_admin.sh            # token in the environment only, never in a file
```

A file removed from `admin/` stays in R2 until it is deleted there (`wrangler r2 object delete
synapse-sites/platform/admincontrol/<file> --remote`). A change to the Worker (headers, routes) is deployed with the
Worker (`sites/README.md`). Sign-in is email + password only (no magic link).

### Forgot password (نسيت كلمة السر؟)

The sign-in view has **Forgot password?**: it asks Supabase Auth (`resetPasswordForEmail`, redirect
`https://bondxtech.com/admincontrol/`) to e-mail a reset link and always answers "If this email has an account, a reset
link was sent" (no account enumeration; the button waits 60 s between sends). The link (implicit flow, supabase-js
2.45.4's default: `#access_token=…&type=recovery`) opens the **Set a new password** view (at least 12 characters, typed
twice; `updateUser`), then signs out and returns to sign-in. The token is cleared from the address bar; a spent or expired
link says so. A custom e-mail template that sends `?token_hash=…&type=recovery` also works (checked with `verifyOtp`).

Needs, in Supabase › Authentication: **URL Configuration › Redirect URLs** must include
`https://bondxtech.com/admincontrol/` (otherwise the link goes to the Site URL), and e-mail delivery: the built-in
sender only mails the project's team members' addresses and only a few per hour; for any other address set up custom
SMTP (Authentication › Emails › SMTP Settings).

## Use it

1. Open https://bondxtech.com/admincontrol/, or open `index.html` in a browser (double-click works), or host the folder (below).
2. First time only: paste the Supabase project URL and the publishable key
   (Supabase › Project Settings › API Keys). They are public values and stay in that browser.
3. Sign in with your platform-admin email and password.

## Look (specs/020 Obsidian Glass)

The console wears the app's look: dark by default with a light toggle in the side menu (kept in this browser),
the same colours, radii and motion (`tokens.css`, generated: `flutter test test/tool/export_tokens_test.dart`
then `dart run tool/gen_admin_tokens.dart`), and the app's fonts from bundled files in `fonts/` (no font host;
refresh with `python3 tool/build_admin_site.py --fonts`). Empty states show Hairline figures
(`vendor/hairline/`, MIT) when the page is hosted; a double-clicked `file://` copy shows the words only because
browsers do not load ES modules from files.

## Host it (free)

Supabase cannot serve web pages on its own domain, so host this folder on a static host:

- **Netlify:** app.netlify.com › Add new site › Deploy manually › drag the `admin` folder.
- **Cloudflare Pages:** dash.cloudflare.com › Workers & Pages › Create › Pages › Upload assets ›
  drag the `admin` folder.

Optional: copy `config.example.js` to `config.js` with your URL and key before uploading, so the
page does not ask for them.

## Public copy (GitHub Pages)

`python3 tool/build_admin_site.py OUT_DIR https://<ref>.supabase.co sb_publishable_...` builds the copy for a
public host: the page with a strict Content-Security-Policy (only its own script and the pinned supabase-js,
checked by hash, and only this Supabase project), `config.js` with the two public values, `robots.txt` and
`noindex` so search engines skip it. It refuses a secret key. Publish only that folder, never this repository.

## Growth engine pages (specs/016)

- **Synapse team** (nav): the people who can use this console and enter clinics from the Windows app's
  "Synapse team" link. Only the owner adds, removes and sets passcodes; others see the list.
- **Clinic › WhatsApp** tab: connect the clinic's own WhatsApp number with its Meta values. The receiving address
  and verify token are shown once after connecting. Steps for the clinic's Meta side: `docs/whatsapp-setup.md`.
- **Switches** (nav): pause Inbox, WhatsApp sending or Tags and set the lowest app version, for all clinics or one.

## Clinic websites (specs/024)

- **Sites** (nav): every clinic's website on `bondxtech.com` with its address, state, form state, this month's visits,
  form opens and requests against the monthly cap (meter). Per site: close or reopen the form (reopening a form at its
  cap offers a higher cap), the monthly cap, a new address (Synapse only; the clinic publishes again afterwards), take
  down or restore (a reason is required), the site's last 20 changes, and (specs/025) **Builder** (credit footer on / light /
  off and custom code on / off, each with a reason, and the palette lock) and **Storage** (use by kind and the clinic's
  limit, with a reason). Builder and Storage send `site_set` fields `credit_footer`, `custom_code`, `palette_locked` and
  `org_set {org_id, storage_limit_bytes, reason}` (both now in `platform-admin`); the console checks the list after saving and says so when the function did not apply them. **Reserved names**: reserve an address or
  free one. All through `platform-admin` (`sites_list`, `site_set`, `site_reserved`); the database checks the platform
  admin and writes `site_audit` and `platform_audit`.

## Support & contact (الدعم والتواصل)

- **Support & contact** (nav): the Synapse team's support phones (or a 5-digit Egyptian hotline), WhatsApp numbers and
  emails (up to 5 each, with a label), when we are available and an optional support message (English and Arabic), and
  the social links (Facebook, Instagram, TikTok, YouTube, LinkedIn, X, website; https on each network's own host). Every
  clinic's app shows them in Settings › Help and support, also offline from its last sync; the first phone, WhatsApp
  number and hours also become the licence renewal contact (the old "Renewal contact" stays as the fallback and keeps the
  ways to pay). Saved through `platform-admin` (`support_get`, `support_set`); `platform_support_set` checks the platform
  admin, validates every field and writes `platform_audit` (migration `20270511010000_support_settings`). The app gets the
  row through the `platform` stream of `powersync/sync-config.yaml`.

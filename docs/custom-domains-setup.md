# Custom domains for clinic sites — owner setup

A clinic can serve its site on its own domain (`www.drahmed-clinic.com`) instead of `drahmed.bondxtech.com`. The whole
feature is built and deployed (editor › Settings › «دومين خاص بالعيادة», Edge Function `site-domain`, Worker host mapping,
admin console › Sites › Custom domains). Until the three steps below are done, the editor shows the plain notice
"not available on the platform yet" and nothing is created.

Checked on 2026-12-10 with the Cloudflare API:

- `GET zones/0f4e1d5e8084b6931206f53ac81274ea/custom_hostnames` → error **1404** "No quota has been allocated for this zone"
- `GET …/custom_hostnames/fallback_origin` → error **1456** "available with SSL for SaaS"
- The zone `bondxtech.com` is on the **Free** plan. Cloudflare for SaaS is available on Free (the first 100 custom
  hostnames are included) but must be switched on in the dashboard, which asks for a payment method on the account.

## Step 1 — switch on Cloudflare for SaaS (dashboard)

1. dash.cloudflare.com › account › **bondxtech.com** › **SSL/TLS** › **Custom Hostnames**.
2. Press **Enable Cloudflare for SaaS** (add a payment method if asked; 100 hostnames are free, then a small fee each).
3. **Fallback Origin**: type `sites.bondxtech.com` and press **Add Fallback Origin**. It is already reachable: the
   wildcard DNS record `AAAA * → 100::` (proxied) covers it. Wait until it says **Active**.

## Step 2 — route custom hostnames to the Worker

Requests for a clinic's domain arrive at the zone with the clinic's host name; the Worker must receive them:

1. **Workers Routes** (zone › Workers Routes) › **Add route**: pattern `*/*`, Worker `synapse-sites`.
2. Keep the apex and `www` on the Pages project: add a route `bondxtech.com/*` with **Worker: None** (the existing
   `www.bondxtech.com/*` → None route stays). The more specific routes win, so `*.bondxtech.com/*` and
   `bondxtech.com/admincontrol*` keep going to `synapse-sites` as today.

(Equivalent with the API: `POST zones/<zone>/workers/routes {"pattern":"*/*","script":"synapse-sites"}` and
`{"pattern":"bondxtech.com/*"}` without a script.)

## Step 3 — the Edge secret `CLOUDFLARE_API_TOKEN`

The Edge Functions `site-domain` and `platform-admin` call Cloudflare with an API token kept as a Supabase Edge secret.

1. dash.cloudflare.com › My Profile › **API Tokens** › Create Token › Custom token, permissions:
   - Zone › **SSL and Certificates › Edit** (custom hostnames) — zone `bondxtech.com`
   - Zone › **Zone › Read** — zone `bondxtech.com`
   - Account › **Turnstile › Edit** (adds a clinic's domain to the form widget `synapse-sites`)
2. Supabase › Project `synapse` › **Edge Functions › Secrets** › add `CLOUDFLARE_API_TOKEN` = that token
   (or `supabase secrets set CLOUDFLARE_API_TOKEN=… --project-ref cusbnavrvygblecvqlcj` on your machine).

Optional secrets (defaults in brackets): `CLOUDFLARE_ZONE_ID` [bondxtech.com's id], `CLOUDFLARE_ACCOUNT_ID`,
`CLOUDFLARE_FALLBACK_ORIGIN` [`sites.bondxtech.com`].

Nothing needs a redeploy: within 10 minutes of the secret existing (and SaaS enabled) the editor offers the form.

## How it works once enabled

1. The owner (permission **sites.publish**) types the domain in the editor. `site-domain` refuses platform names
   (`bondxtech.com` and every subdomain), IP addresses, reserved / other platforms' names (`_shared/domain_rules.ts`),
   a domain already used by any site, and more than 5 attempts a day per clinic. It creates the custom hostname at
   Cloudflare (TXT validation) and, if asked, the partner (`drahmed-clinic.com` ↔ `www.drahmed-clinic.com`), which only
   redirects to the main one.
2. The editor shows the exact records to add at the registrar: `CNAME <domain> → sites.bondxtech.com` and the TXT
   records Cloudflare returns (ownership `_cf-custom-hostname…`, certificate `_acme-challenge…`). For a bare domain
   whose registrar refuses a CNAME, use ALIAS / ANAME / CNAME flattening.
3. «اتأكد دلوقتي» checks at once (30 checks an hour per clinic); the open panel checks every minute; the Worker's
   hourly cron asks `site-domain` to re-check every pending domain (for 14 days).
4. **Only when Cloudflare reports the hostname and its certificate active** does the row become `active`; only then does
   the Worker serve the clinic's site on that host (`site_domain_resolve`). A host the database does not mark active
   answers 404. On activation the domain is added to the Turnstile widget's allowed domains.
5. The owner publishes again: canonical links, the sitemap, `robots.txt` and OG tags then use the domain. With the
   toggle on (default), `<sub>.bondxtech.com` answers 301 to the domain for pages (the editor, `/_api`, previews and
   media stay on the subdomain).
6. Remove (editor or admin console) deletes the hostname(s) at Cloudflare, takes the domain off the Turnstile widget and
   deletes the row; the Worker stops serving it within a minute.

## Limits to know

- **Turnstile**: the widget `synapse-sites` allows `bondxtech.com` (and its subdomains). Each clinic domain is added to
  its list on activation. The Free Turnstile plan allows **10 hostnames per widget**; beyond ~9 clinic domains either
  move to Turnstile Enterprise ("any hostname") or create one widget per clinic domain (not built). If the token lacks
  Turnstile permission the domain row shows `turnstile_domain_not_added` and the booking form there refuses until the
  domain is added by hand (Turnstile › synapse-sites › Hostname management).
- Online booking, the request form and click counters work on the domain (same-origin checks use the domain; the
  database always resolves the clinic from its subdomain).
- One custom domain per site.

# Quickstart 024 (phase 1 validation)

Prerequisites: migrations applied; sync config redeployed; Worker on `*.bondxtech.com/*` with R2, KV, Turnstile and secrets; `sites-public` deployed; the
demo clinic Elmagd (`ae093728-e282-4745-9171-852558bfc0b4`, fake data).

1. **Template and publish (US1)**: sign in as the owner → Settings › «المواقع» → pick "General clinic" → the
   address `elmagd` → Preview (opens the browser; doctors and services are there with no typing) → Publish.
   `curl -sI https://elmagd.bondxtech.com/` → `200`, `content-type: text/html`, a `content-security-policy` header.
   `curl -s https://elmagd.bondxtech.com/ | grep -c 'dir="rtl"'` → 1.
1a. **Languages and flags**: add English → `/en/` is LTR with a switcher and `hreflang`; a service without an
   English name shows its Arabic name; turn "shown online" off on one doctor → gone after the next publish; the
   branch has no address or phone → those blocks are absent and publish still works.
2. **Rollback**: publish again, roll back to 1; the page shows version 1 within a minute; `site_audit` has both.
3. **Form → lead (US2)**: open `https://elmagd.bondxtech.com/?utm_campaign=test&fbclid=abc` on a phone, send the
   form. In SYNAPSE: a lead with "From: Home", a website-request task on the desk (confirm / decline / call); in SQL one `site_submissions`, one `ad_touches`
   (`channel = form`). Send again with a patient's phone: no new person, first touch unchanged.
4. **Abuse (US3)**:
   - 10 posts in a minute from one IP → 429 after the limit, no new lead.
   - body with `"org_id": "<another clinic>"` → lead lands in Elmagd only.
   - name `<script>alert(1)</script>` → shown as text in the app.
   - 5 KB body → refused before parsing; wrong `Origin` → refused; filled honeypot → `{ok:true}` and nothing stored.
   - `curl https://elmagd.bondxtech.com/sites/elmagd/1/index.html` and an old version path → 404.
   - set `submission_cap` to the current count → next visitor sees "Call us or write on WhatsApp"; reopen with
     `platform_site_set`.
5. **Permissions (US4)**: a receptionist does not see «المواقع»; a custom role with `sites.view` sees the list and
   numbers without Publish.
6. **Checks**: `python3 tool/pgtap_wrap.py supabase/tests/024_sites.test.sql`,
   `supabase/tests/permission_matrix.test.sql`, `flutter test test/core/auth/permission_matrix_test.dart`,
   `deno test sites/test`, `flutter analyze`, `dart run tool/check_ui_rules.dart`,
   `python3 tool/make_male_arabic.py --check`.

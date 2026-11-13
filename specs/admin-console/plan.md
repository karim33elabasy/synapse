# Admin control center: plan (2026-11-13)

**Goal.** A web page for us (platform admins) to manage the clinics that use SYNAPSE: see every
clinic's health, create clinics, manage licences and staff access, and keep a record of what we did.
It follows Master Plan §5 (licensing, "a platform admin console") and constitution IV (the database
decides: every admin action is checked on the server).

## Who

Only users in `platform_admins` (Karim's account today). They sign in with email and password. Clinic
staff cannot use it: every function refuses a caller who is not a platform admin.

## Server (Supabase, dev project)

- Migration `20261113120000_create_platform_admin_console`:
  - `subscriptions`: licence periods per clinic (trial, active, grace, expired, suspended; dates,
    plan, period, amount). Clinic members can read their own; nobody writes except the functions.
  - `platform_audit`: every admin action (who, what, which clinic, details). No policies.
  - Functions (security definer, `admin_assert()` first): `admin_overview`, `admin_list_clinics`,
    `admin_clinic_detail`, `admin_set_licence` (a reason is required to suspend), `admin_recent_log`,
    `admin_log`.
- Edge Function `platform-admin` (checks the token and `is_platform_admin`, then uses the service
  role): `create_clinic` (Auth user + `create_clinic` + country + 30-day trial), `reset_password`
  (owner or staff; they choose a new one at next sign-in), `set_member_active` (Auth ban and the
  member row; a reason to turn off). It sends CORS headers so a static page can call it.

## The page (`admin/index.html`)

One static file, no build: supabase-js from a pinned CDN version, light and dark, phone width.
Overview (totals, licences ending in 14 days), Clinics (search; licence, staff, PCs, patients,
bookings in 7 days, last seen, app version), a clinic panel (Staff with reset password and turn
on/off, PCs, Licence history with Set licence, the clinic's own activity, our admin log), and the
platform's Admin activity.

## Hosting

Supabase serves no web pages on `*.supabase.co`: an Edge Function's `text/html` is rewritten to
`text/plain` unless the project has a custom domain (paid). So the page is a static file that talks
to Supabase directly, hosted anywhere static: Cloudflare Pages or Netlify (free, drag and drop the
`admin/` folder), or opened from disk. If we buy a custom domain for Supabase later, the same file can
be served by an Edge Function.

## Later (not in this step)

- The app acting on the licence (read-only when expired or suspended, the 14-day offline cache).
- Data imports, adding branches and PCs from the console, an Arabic version of the console.
- Two-factor sign-in for platform admins (Supabase Auth MFA).

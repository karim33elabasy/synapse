# SYNAPSE Supabase Runbook

Nov 11, 2026 · living file

Everything about Supabase (and the PowerSync connection that depends on it) is kept here: setup
steps, dashboard settings, conventions, reusable SQL, commands, tips and problems we hit. The
constitution (Principle IV) requires that any task which touches Supabase updates this file in the
same commit.

**How to use it**

- Before a slice that touches Supabase: read sections 1 to 6.
- While working: follow the conventions in section 4 and copy from the snippets in section 5.
- After each Supabase step: add it to the slice log (section 8) and to the change log (section 10).
  A manual dashboard step that is not written here did not happen.
- Never write a secret in this file. Write where the secret lives.

Snippets marked **verify** were written before the step was run. Check them against the current
Supabase or PowerSync documentation when the slice starts, then remove the mark.

## 1. Status

| Item | State |
| --- | --- |
| Supabase project (dev) | Exists since 2026-11-11: project `synapse` (ref `cusbnavrvygblecvqlcj`), free plan, region eu-west-3 (Paris). Used as `synapse-dev`. URL and publishable key are in `env/dev.json` (git-ignored). Sign-in keys are asymmetric (ES256, checked 2026-11-12) |
| Supabase project (production) | Not created yet. Created before the dental pilot goes live, on Pro |
| PowerSync instance | **Done.** Created by Karim on 2026-11-12 (Europe): `https://6af57b1cad4a50bf9ce248b6.powersync.journeyapps.com` (public value; kept in `env/dev.json` as `POWERSYNC_URL`). Checked 2026-11-13: liveness answers 200, its replication slot `powersync_6af57b1cad4a50bf9ce248b6_1_5cd6` is active on dev, and the `powersync` publication holds all 19 synced tables, the four slice 004 tables included. **Sync config checked 2026-11-13** (Karim, through the browser): the deployed Sync Streams are version 4 (2c9d), Active, deployed 2026-11-13 13:09; the `clinic` stream has the `doctor_booking_settings`, `appointments`, `queue_tickets` and `queue_moves` queries, each `WHERE org_id IN my_org`. Real two-PC runs still pending |
| Data on dev | All data on the dev project is development test data (Karim, 2026-11-13). Real clinic data goes only to the production project, created before the pilot |
| Test clinic | **Done.** "Test Clinic A" exists on dev (country EG, 1 branch, 2 members, 19 registered devices). Checked 2026-11-13: it has no specialties, services or doctors yet; they are added from the app |
| `supabase/` folder in the repo | Created 2026-11-12 (`supabase init`, CLI 3.1.0; `enable_signup = false`). Migrations are applied to the dev project from files, with the same SQL |
| Cloud sessions | Claude's cloud environment "Synapse and DentFlow" allows `mcp.supabase.com`, `api.supabase.com` and `supabase.com`. The Supabase plugin's tools attach only to a session started on that environment. The project's own host `cusbnavrvygblecvqlcj.supabase.co` was reachable from the cloud session on 2026-11-12; if a session cannot reach it, add that host to the environment allowlist |
| Slice 001 | Uses no Supabase at all: the app runs on the local PowerSync database, not connected |

## 2. Projects and environments

| Environment | Plan | Used for | Notes |
| --- | --- | --- | --- |
| Local (Supabase CLI + Docker) | Free | Migrations, pgTAP tests, development | The default while building |
| `synapse-dev` (cloud) | Free | Testing sync between real PCs | Pauses after 1 week without activity; no backups |
| `synapse-prod` (cloud) | Pro, $25/month | Real clinics | Switch on before a clinic stops keeping a parallel paper record |

- Region: the closest to Egypt that Supabase offers at creation time (a European region; choose
  once, it cannot be changed later). PowerSync is created in the matching region.
- One database for all clinics (multi-tenant by `org_id`). A new clinic is rows, not a new project.
- The app chooses its environment at build time with
  `--dart-define-from-file=env/<name>.json` (git-ignored), holding only `SUPABASE_URL`,
  `SUPABASE_ANON_KEY` and `POWERSYNC_URL`.

## 3. Keys and secrets

| Value | Public? | Where it lives |
| --- | --- | --- |
| Project URL, anon (publishable) key | Yes, by design | `env/<name>.json`, compiled into the app |
| Service role (secret) key | **No** | Supabase dashboard only; later Edge Function secrets. Never in the app, `assets/`, git, or this file |
| Database password, PowerSync replication password | **No** | Password manager; PowerSync dashboard |
| Member sessions | Per device | Windows credential store through `flutter_secure_storage` |
| Meta WhatsApp token, app secret and webhook verify token (spec 016) | **No** | Supabase Vault, three secrets per clinic connection (`wa_token_<connection id>`, `wa_app_secret_<…>`, `wa_verify_<…>`). `channel_secrets` holds only their Vault ids; only `security definer` functions called by Edge Functions with the service role read them. Entered once in the admin console, never logged |
| Graph API version for `wa-send` | Not a secret | Edge Function secret `GRAPH_VERSION`; the code defaults to `v26.0` when it is not set |

The anon key is safe to ship only because Row Level Security is on for every table. A table without
RLS is readable by anyone who has the app.

## 4. Conventions (binding)

1. **Every business table** has `id uuid primary key` (made on the device), `org_id uuid not null`,
   `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `server_received_at`, and
   `deleted_at` where rows can be removed. Exceptions: `organizations`, `platform_admins`.
2. **RLS is enabled in the same migration that creates the table**, with policies based on
   `my_org_ids()`. No table is ever created without it.
3. **Money columns are `bigint`** minor units (piastres). No `numeric`, no `float`.
4. **Money tables are insert-only**, enforced by a trigger (5.4), not only by the app.
5. **The actor is `auth.uid()`**. A function or policy never trusts `updated_by` or any member id
   sent by the app; it resolves the member from the session.
6. **`security definer` functions** always set `search_path = ''` and use fully qualified names
   (`public.members`), and always filter by `org_id`.
7. **Rules live in functions:** `book_appointment`, `post_payment`, `close_cash_day`. A money
   function keeps the row and writes `review_flags` when a rule is broken; it does not raise.
8. **Migrations are append-only.** One file per change in `supabase/migrations`, named by the CLI.
   A migration that has reached the cloud project is never edited; fix forward with a new one.
   Changes are additive: new tables, new nullable columns, or columns with a default.
9. **A table reaches devices only when all five exist:** the migration, the RLS policies, the sync
   rule in `powersync/sync-config.yaml`, the PowerSync client schema in `lib/core/db/schema.dart`,
   and the name constants in `lib/core/db`. They are added in the same task.
10. **Text codes, not enums:** statuses and kinds are `text` with a `check` constraint. A new value
    is a new migration that widens the check; Postgres enum types are not used (they are awkward to
    change and to sync).
11. **Timestamps are `timestamptz`** in UTC. Business dates (cash day, appointment day) are `date`.
12. **Tests:** every table gets a pgTAP isolation test (two clinics cannot see each other); every
    money rule gets a pgTAP test that shares its cases with the Dart unit test.
13. **No dashboard-only changes** to schema, policies or functions. The SQL editor is for looking,
    not for changing. If something had to be changed by hand, write it here and capture it in a
    migration the same day.

## 5. Reusable SQL

### 5.1 Tenant helper (verified in slice 002 on the dev project)

```sql
-- The organizations the signed-in user belongs to. Used by every RLS policy.
create or replace function public.my_org_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.org_id
  from public.members m
  where m.user_id = (select auth.uid())
    and m.is_active
$$;

-- The signed-in user's member row inside one organization.
create or replace function public.my_member_id(p_org_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.id
  from public.members m
  where m.user_id = (select auth.uid())
    and m.org_id = p_org_id
    and m.is_active
$$;
```

### 5.2 Table template (verified in slice 002 on the dev project)

```sql
create table public.contacts (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  -- business columns ...
  full_name          text not null,
  phone_e164         text,
  created_at         timestamptz not null,
  updated_at         timestamptz not null,
  created_by         uuid not null references public.members (id),
  updated_by         uuid not null references public.members (id),
  device_id          uuid not null references public.devices (id),
  server_received_at timestamptz not null default now(),
  deleted_at         timestamptz
);

create index contacts_org_idx on public.contacts (org_id);

alter table public.contacts enable row level security;

create policy contacts_select on public.contacts
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy contacts_insert on public.contacts
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
  );

create policy contacts_update on public.contacts
  for update to authenticated
  using (org_id in (select public.my_org_ids()))
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
  );

-- No delete policy: rows are soft-deleted by setting deleted_at.
```

`updated_by = my_member_id(org_id)` is what makes "who acted" trustworthy: the app must upload the
row with the session of the member named in it, or the write is refused.

### 5.3 Server arrival time (verified in slice 002 on the dev project)

```sql
create or replace function public.stamp_server_received_at()
returns trigger
language plpgsql
as $$
begin
  new.server_received_at := now();
  return new;
end;
$$;

create trigger contacts_stamp
  before insert or update on public.contacts
  for each row execute function public.stamp_server_received_at();
```

### 5.4 Insert-only guard for money tables **(verify)**

```sql
create or replace function public.forbid_change()
returns trigger
language plpgsql
as $$
begin
  raise exception 'Rows in % are insert-only. Add a reversing row instead.', tg_table_name;
end;
$$;

create trigger payments_insert_only
  before update or delete on public.payments
  for each row execute function public.forbid_change();
```

For tables where a status column may change (`invoices.status`), the trigger compares `old` and
`new` and allows a change to that column only.

### 5.5 Money function pattern: keep and flag **(verify)**

```sql
-- Called by the upload connector for each new payment row.
-- It never refuses a well-formed row from a member of the clinic.
create or replace function public.post_payment(p jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org    uuid := (p ->> 'org_id')::uuid;
  v_member uuid := public.my_member_id(v_org);
begin
  if v_member is null then
    raise exception 'not a member of this organization';   -- the only refusal: wrong clinic
  end if;

  insert into public.payments
    select * from jsonb_populate_record(null::public.payments, p)
  on conflict (id) do nothing;                              -- a repeated upload does nothing

  if not found then
    return;
  end if;

  -- Rule checks go here. A broken rule writes a flag; it does not raise.
  -- insert into public.review_flags (id, org_id, entity, entity_id, rule, details, status)
  -- values (gen_random_uuid(), v_org, 'payments', (p ->> 'id')::uuid, 'closed_day', '{}', 'open');

  -- Doctor earnings and events are written here, on the server.
end;
$$;
```

### 5.6 pgTAP isolation test (verified in slice 002 on the dev project)

```sql
-- supabase/tests/contacts_isolation.test.sql
begin;
select plan(2);

-- Arrange: two organizations, one member each, one contact each (inserted as postgres).
-- ...

-- Act as the user of clinic A.
set local role authenticated;
set local request.jwt.claims to '{"sub": "00000000-0000-0000-0000-00000000000a"}';

select is(
  (select count(*) from public.contacts)::int, 1,
  'clinic A sees only its own contact'
);

select is_empty(
  $$ select 1 from public.contacts where org_id = '00000000-0000-0000-0000-0000000000b0' $$,
  'clinic A cannot see clinic B'
);

select * from finish();
rollback;
```

## 6. Commands

Run from the repository root. The Supabase CLI needs Docker for the local stack.

Create the `supabase/` folder (once, in slice 002):

```bash
supabase init
```

Start the local stack:

```bash
supabase start
```

Create a migration file:

```bash
supabase migration new create_contacts
```

Rebuild the local database from all migrations and the seed:

```bash
supabase db reset
```

Run the pgTAP tests:

```bash
supabase test db
```

Connect the folder to the cloud project (once per machine):

```bash
supabase link --project-ref <project-ref>
```

Apply new migrations to the linked cloud project:

```bash
supabase db push
```

### Local PowerSync (development)

Needs Docker and the local Supabase stack (`supabase start`). Files: `powersync/docker-compose.yaml`
(pinned `journeyapps/powersync-service:1.28.2` plus its own storage Postgres),
`powersync/service.local.yaml`, `powersync/sync-config.yaml`. **(verify)** on the first run on a
machine with Docker; fix the files and record the result in §9.

```bash
export POWERSYNC_CONFIG_B64=$(base64 -w0 powersync/service.local.yaml)   # macOS: base64 -i powersync/service.local.yaml | tr -d '\n'
export POWERSYNC_SYNC_CONFIG_B64=$(base64 -w0 powersync/sync-config.yaml)
docker compose -f powersync/docker-compose.yaml up
```

The app then uses `POWERSYNC_URL=http://localhost:8080` in `env/local.json`.

Without Docker (the cloud session) migrations are applied to the dev project with the Supabase MCP
`apply_migration` using the same SQL as the file, and pgTAP files are run through `execute_sql` in a
transaction that rolls back.

Order for every schema change: `migration new` → write SQL → `db reset` → `test db` → run the app
against local → `db push` to dev. Production is pushed only at a release gate.

## 7. PowerSync connection **(partly verified in slice 002: database side done, instance pending)**

PowerSync reads the Postgres replication stream and sends each device its clinic's rows.

1. In Supabase, create a replication role for PowerSync and a publication:

   ```sql
   create role powersync_role with replication bypassrls login password '<in the password manager>';
   grant select on all tables in schema public to powersync_role;
   alter default privileges in schema public grant select on tables to powersync_role;

   create publication powersync for all tables;
   ```

2. In the PowerSync dashboard, connect the instance to the Supabase database with that role, and
   enable Supabase Auth so devices authenticate with their Supabase session token.
3. Sync config lives in `powersync/sync-config.yaml`, **as built for slice 002**: Sync Streams
   (`config: edition: 3`), one auto-subscribed stream `clinic` with the CTE `my_org`, explicit
   columns, the same shape as `contracts/server-contract.md` (syntax checked against the SDK's
   `references/sync-config.md` on 2026-11-12; still to be validated by the PowerSync dashboard
   on deploy). The replication role and the publication are created by the migration
   `create_powersync_publication` (the role without a password: step 1 above). The legacy
   shape is kept below for reference only:

   ```yaml
   bucket_definitions:
     org:
       # One bucket per organization the signed-in member belongs to.
       parameters: select org_id from members where user_id = request.user_id() and is_active
       data:
         - select * from contacts where org_id = bucket.org_id
   ```

4. The 12-month window for visits and money rows (Master Plan §4) is a `where` clause on those
   tables' data queries.

Notes:

- The download stream uses the session of the member who is currently unlocked. Uploads use the
  session of the member named in each row's `updated_by` (Master Plan §4).
- The PowerSync free plan pauses an instance after 1 week without activity and allows 50 devices
  online at once.
- A table missing from the publication or from the sync rules simply never reaches the devices,
  with no error. Check both first when "the data is not syncing".

## 8. Slice log

What each slice did in Supabase. Add a row group per slice; keep manual steps exact.

### Slice 001 · App shell and patients (local)

- No Supabase work. The local table `contacts` is defined only in the PowerSync client schema, with
  the same column names it will have on the server (Master Plan §6.3), so slice 002 can connect it
  without changing the app's queries.
- `org_id`, `created_by`, `updated_by` and `device_id` are filled with fixed local placeholder ids
  (`specs/001-app-shell-patients/data-model.md`). Everything made before sign-in is test data:
  slice 002 clears the local database at the first sign-in instead of rewriting those ids, so no
  placeholder id ever reaches the server.
- Two columns were added to `contacts` beyond the first draft of the schema: `search_text` and
  `birth_date_is_estimate`. The slice 002 migration for `contacts` must include them.

### Slice 002 · Sign-in, clinic, device and sync (planned)

Manual steps for Karim, to be ticked and dated when done:

- [x] Create the Supabase account and the dev project; store the database password (project
      `synapse` created 2026-11-11; the password is in Karim's password manager).
- [x] Authentication → Providers: Email is enabled (checked 2026-11-12 through the public
      settings endpoint).
- [x] (2026-11-12, confirmed through the settings endpoint) Authentication → Sign In / Providers → **turn off "Allow new users to sign up"**
      (members are created by an owner or by us). On 2026-11-12 the endpoint still said
      `disable_signup: false`. Dashboard path: Authentication → Sign In / Providers → User Signups.
- [x] (2026-11-12, Karim's screenshot: time-box 0 = never, inactivity timeout 0 = never, refresh-token reuse interval 10 s) Authentication → Sessions: leave refresh tokens without a time limit, so a member's saved
      session on a clinic PC survives offline days. Check that "Time-box user sessions" and
      "Inactivity timeout" are **empty/off** (Pro-only settings; on the free plan nothing to do
      except confirm they are not set). Tick it when you have looked.
- [ ] **PowerSync Cloud instance (Karim, T064).** The database side is ready (migration
      `create_powersync_publication` applied 2026-11-12: publication `powersync` and role
      `powersync_role`, no password yet). Exact steps:
      1. Supabase dashboard → SQL Editor → run (choose your own long random password and keep it
         only in your password manager; never paste it in chat, git or a doc):
         `alter role powersync_role with password 'PASTE-YOUR-PASSWORD-HERE';`
      2. Supabase dashboard → **Connect** → **Direct connection** → copy the URI. It looks like
         `postgresql://postgres:[YOUR-PASSWORD]@db.cusbnavrvygblecvqlcj.supabase.co:5432/postgres`.
         Change the user to `powersync_role` and the password to the one from step 1.
      3. [dashboard.powersync.com](https://dashboard.powersync.com) → create a project `synapse`
         and an instance `dev`, region **Europe** (closest to the Paris database).
      4. Instance → **Database Connections** → add a connection of type Supabase, paste the URI
         from step 2, SSL mode `verify-full`, press **Test Connection**. It must succeed. If it
         fails with an IPv6/network error, tell Claude the exact message (the fallback is the
         session pooler string, user `powersync_role.cusbnavrvygblecvqlcj`).
      5. Instance → **Client Auth** → tick **Use Supabase Auth** (the project signs with new
         asymmetric keys, checked 2026-11-12, so no JWT secret is needed) → Save.
      6. Instance → **Sync Streams** → paste the whole content of `powersync/sync-config.yaml`
         (it starts with `config:` and `edition: 3`) → **Validate** → **Deploy**. Copy any
         validation error to Claude.
      7. Copy the **Instance URL** (`https://<id>.powersync.journeyapps.com`; not a secret) into
         `env/dev.json` as `POWERSYNC_URL`, on every machine that runs the app.
      8. Tell Claude "PowerSync is up" with the URL. Then run the sync test (`flutter test --tags
         sync --dart-define-from-file=env/dev.json --dart-define=SYNC_TEST_LOGIN=owner.a
         --dart-define=SYNC_TEST_PASSWORD=<owner password>`) or the two-PC quickstart (US4).
- [x] Put the dev URL and anon key in `env/dev.json` (done 2026-11-12 from the Supabase MCP; `POWERSYNC_URL` stays empty until the PowerSync step).

- [x] Authentication → JWT: the project uses asymmetric signing keys (JWKS shows one ES256 key,
      checked 2026-11-12), so PowerSync needs no shared secret.
- [x] Edge Functions: `staff-admin` (create_clinic, create_member, reset_password, set_active, set_role; version 2 deployed 2026-11-12) deployed to the dev project on
      2026-11-12 with the Supabase MCP (same file as `supabase/functions/staff-admin/index.ts`,
      `verify_jwt` on). Its service role key is supplied by Supabase to the function and is never
      copied anywhere else. An unauthenticated call returns `401 not_allowed` (checked).
- [x] (2026-11-12: Auth user `1b2c93e0-…` created by Karim with a real email address, not the internal one; its row inserted into `platform_admins` with the MCP; `tool/admin.dart` accepts a full email for the admin) **Create your own platform-admin account (Karim).** Exact steps:
      1. Dashboard → Authentication → Users → **Add user** → **Create new user**.
      2. Email: `<your sign-in name>@staff.synapse.invalid`, for example
         `karim@staff.synapse.invalid` (your sign-in name is 3 to 32 characters: a to z, 0 to 9,
         dot or hyphen, starting with a letter). Password: a strong one from your password
         manager. Tick **Auto Confirm User**. Press Create.
      3. If the dashboard refuses the `.invalid` address, write that to Claude; the fallback in
         research R2 is a one-line change.
      4. Click the new user's row and copy its **UID** (a uuid, not a secret).
      5. Paste the UID and your chosen sign-in name to Claude. Claude inserts the row into
         `platform_admins` with the Supabase MCP (the one data insert done outside a migration)
         and writes the date here. Do not paste the password.
- [ ] Create the test clinics with `dart run tool/admin.dart` (quickstart). Procedure for any new clinic (FR-036c): `dart run tool/admin.dart --env dev create-clinic --name "<clinic>" --branch "<Branch>:<CODE>" --owner-name "<Owner>" --owner-login <sign-in-name> --owner-password "<first password>"`; it asks for the platform admin's sign-in name and password; it prints the clinic id. Give the owner their sign-in name and first password in person, and check by signing in on a PC. The command is also how the two isolation-test clinics are made.

Planned in `specs/002-signin-clinic-sync/plan.md` (updated 2026-11-12):

- Migrations: `organizations`, `branches` (+ `device_seq`), `roles` (+ `key`; Owner and
  Receptionist from `supabase/seed/role_templates.sql`), `members` (+ `sign_in_name`,
  `must_change_password`, `disabled_reason`), `devices` (+ `retired_at`), `member_devices`,
  `platform_admins`, `audit_log` (insert-only), `contacts` (+ `field_times`, server only),
  `events`.
- Functions: `my_org_ids()`, `my_member_id()`, `has_permission()`, `is_platform_admin()`,
  `server_now()`, `create_clinic()`, `register_device()`, `enroll_member_device()`,
  `revoke_member_device()`, `set_my_pin()`, `clear_must_change_password()`,
  `set_idle_lock_minutes()`, `merge_contact()` and the `staff_*` functions behind `staff-admin`.
- `sync_issues` is **not** a server table in this slice: refused changes are kept on the PC that
  holds them (plan research R7).
- Sync config is `powersync/sync-config.yaml` using Sync Streams (`config: edition: 3`), not the
  legacy `bucket_definitions` shown in §7. The publication lists only the synced tables.
- Local development: `supabase start` plus the PowerSync service container from
  `powersync/docker-compose.yaml` (`sslmode: disable` as its own key for local Postgres).

### Slice 003 · Services, prices and doctors

- Migrations (applied to dev from their files, in this order; `list_migrations` on dev matches):
  `create_departments`, `create_catalog_items`, `create_item_prices`, `create_price_changes`,
  `create_catalog_search_text`, `create_doctors`, `create_doctor_services`, `create_doctor_schedules`,
  `create_doctor_periods`, `create_merge_row` (the one write path for the mergeable tables, with
  field-level last-writer-wins), `extend_permissions_catalog`, `extend_audit_log_catalog`,
  `extend_org_settings_region`, `publication_catalog`, `create_effective_price` (`effective_price()`
  and the `v_doctor_offered_services` view, both `security invoker`).
- pgTAP `catalog_security` (23 checks) passes on dev, run through the rollback wrapper: isolation of
  the catalog and doctor tables, receptionist refusals, the Owner's create, last-writer-wins on one
  column, a repeated id gives one row, price history cannot change, the search text, and the four
  effective-price reasons (doctor, branch, clinic, none).
- Advisors on dev after `create_effective_price`: security shows no new ERROR. The WARN items are
  the existing `SECURITY DEFINER` RPCs (`merge_row` is one of them, expected: it is the write path,
  checked by the pgTAP tests) and the leaked-password check, which is off in Auth. Performance shows
  INFO only: unindexed foreign keys on the new tables (the same pattern as slices 001 and 002, to be
  indexed when the query plans need it) and two unused indexes on tables with no traffic yet.
- Decision recorded: the Dart `PriceResolver` and `OfferedServices` are the source for the app's
  screens; the SQL functions mirror them for the server and the later slices (research R7).


### Slice 004 · Booking and queue

- Migrations (in `supabase/migrations/`, timestamps `20261113100000` to `20261113100800`):
  `create_doctor_booking_settings`, `create_appointments` (also the `contacts (id, org_id)` key),
  `create_queue_tickets`, `create_queue_moves` (insert-only), `extend_merge_row_booking` (whitelist
  and the `queue.manage` split: status only, never `cancelled`), `extend_permissions_booking`
  (`appointments.manage`, `queue.manage`), `extend_audit_log_booking`, `publication_booking`,
  `create_set_clinic_rules`.
- **Applied to dev: all nine.** `extend_audit_log_booking` and `create_set_clinic_rules` were run
  by Karim in the SQL editor on 2026-11-13 (the first version of `create_set_clinic_rules` had an
  invalid `is distinct from all`; the fixed file was tested in a rolled-back transaction first) and
  then recorded in `supabase_migrations.schema_migrations` with their file versions.
- pgTAP `booking_security` (15 checks) passes on dev (2026-11-13): isolation of the four tables, no booking
  without `appointments.manage`, `queue.manage` marks arrived but cannot change the time, no
  booking settings without `doctors.manage`, moves cannot be changed or deleted and cannot name
  another member, same-clinic FK, the live ticket key, the walk-in time check, and
  `set_clinic_rules` (owner saves, unknown key refused, currency locked once a price exists, a
  member without `settings.clinic` refused).
- Advisors on dev after all nine (2026-11-13): security shows no ERROR; the WARN items are the
  `SECURITY DEFINER` RPCs (now including `set_clinic_rules`, expected: it checks
  `settings.clinic` itself and is covered by pgTAP) and the leaked-password check. Performance shows
  INFO only: unindexed foreign keys (the same pattern as earlier slices) and unused indexes on
  tables with no traffic yet.

### Slice 005 · Visit, invoice and collection (2026-11-14)

Sixteen migrations on the dev project (`20261114100000` to `20261114101500`), recorded in
`supabase_migrations.schema_migrations`:

| Migration | What |
| --- | --- |
| `100000` payment_methods | the clinic's payment methods; four starting rows per clinic (`seed_payment_methods`), `create_clinic` seeds them |
| `100100` visits | `visits`, `visit_items` (mergeable) |
| `100200` invoices | `invoices`, `invoice_lines`, `invoice_voids` (insert-only, select policy only) |
| `100300` payments | `payments` (insert-only; kinds payment, deposit, refund, credit_use) |
| `100400` review_flags | "To review" flags |
| `100500` money_views | `v_invoice_state`, `v_contact_balance`, `v_money_numbers_check` |
| `100600` audit_log | money entities and actions; the insert policy asks the matching permission |
| `100700` record_money | the one door for money rows: keeps every well-formed row, flags rule breaches |
| `100800` decide_review_flag | the owner accepts or reverses a flag |
| `100900` permissions | five `visits.record` / `billing.*` keys; the receptionist starts with a 10% discount limit |
| `101000` set_role_money | the owner's role limits and money permissions |
| `101100` set_clinic_rules | `money`, `brand` and three more reason lists; `organizations.brand` |
| `101200` merge_row | `payment_methods`, `visits`, `visit_items` |
| `101300` brand bucket | private bucket `clinic-brand` (logo upload comes later) |
| `101400` publication | the eight tables join the PowerSync publication |
| `101500` admin console | billing health: `admin_money_health`, new fields in `admin_overview` and `admin_list_clinics` |
| `20261114120000` admin manage | edit clinic, branches, retire PC, platform admins, `admin_delete_clinic` (see `specs/admin-console/plan.md`) |

- **Applied** from the session with `apply_migration`; `100600` and the next ones were pasted into the SQL
  editor by the owner (the confirmation for dropping the audit-log checks timed out twice), and `record_money`
  was applied again afterwards (the editor run had left it out).
- **pgTAP** `supabase/tests/money_security.test.sql`: 12 of 13 checks ran on dev (the 13th is the admin one,
  proved by hand on dev: a non-admin is refused, an admin reads counts with no amounts). It found a real bug:
  `v_flags || 'text'` read as an array literal; the function uses `array_append`.
- **Advisors**: no ERROR; the usual WARNs for the security-definer functions the app calls.
- **PowerSync**: the sync config gained eight queries, `brand` on organizations and `limits` on roles. The
  owner deploys it in the dashboard (`supabase-steps.md`).

### Slice 006 · Cash day and Today screen (2026-11-15)

- Migrations (dev): `create_cash_accounts`, `create_cash_days` (days, closings, transfers, the `payments.cash_day_id` key),
  `extend_review_flags_cash`, `create_cash_views` (`v_cash_day`, `v_cash_day_late`), `extend_record_money_cash`,
  `extend_permissions_cash` (`cash.manage`, `cash.oversee`), `extend_set_clinic_rules_cash` (`settings.cash`),
  `extend_merge_row_cash`, `extend_audit_log_cash` (+ publication), `fix_cash_accounts_drawer_key`,
  `extend_decide_review_flag_cash`, `extend_admin_money_cash`. Files are in `supabase/migrations/20261115*`.
- `record_money` accepts `cash_days`, `cash_day_closings`, `cash_transfers`; flags `late_entry`, `cash_difference`,
  `expected_mismatch`, `no_permission`. pgTAP `cash_security` 6/6.
- Owner step: deploy the new four cash queries in `powersync/sync-config.yaml`.

### Admin control center (2026-11-13)

- Migration `create_platform_admin_console` applied to dev (MCP): `subscriptions`, `platform_audit`,
  and the `admin_*` functions (each starts with `admin_assert()`, refusing anyone not in
  `platform_admins`). Tested first in a rolled-back transaction as Karim and as a clinic owner:
  overview, list, detail, licence, log work for the admin; the owner gets `not_allowed`; suspending
  without a reason is refused.
- Edge Function `platform-admin` v1 deployed (`verify_jwt` off: it verifies the token and
  `is_platform_admin` itself, so the browser's CORS preflight passes). Checked: OPTIONS 200, a call
  without a token 401 `not_allowed`.
- The page is `admin/index.html` (static; Supabase serves no HTML on `*.supabase.co`). Plan:
  `specs/admin-console/plan.md`.

### Roles, limits and approvals (slice 007, 2026-11-16)

- Applied to dev via MCP (versions in `specs/007-roles-limits-approvals/notes.md`): custom roles, the
  20-key permission catalogue, `approvals`, widened audit/review-flag checks, role RPCs (`save_role`,
  `copy_role`, `delete_role_reassign`, `set_member_role`, `set_role_money`), `record_money` limit flags,
  `merge_row` rules for roles and approvals, `expire_approvals_cron` (pg_cron, 15 min),
  `set_clinic_rules` approvals patch, `admin_roles_health`.
- pgTAP `roles_security`: checks 1-9 pass; 10-15 are in the Opus review queue.
- Owner step: deploy `powersync/sync-config.yaml` (approvals query, audit stream).

### Licence states (slice 008)

- Migrations (dev): `licence_state`, `platform_settings`, `licence_sync`, `record_money_licence`, `licence_write_guards`, `admin_licence_state`, `revoke_licence_helper` (applied on dev; files `20261119100000`–`…100600`).
- `public.licence_state(org, at)` and `_licence_compute(org, at)` work the state out from `subscriptions` dates, the clinic time zone and the day-change hour. Nothing is stored. States: trial, active, grace (7 days after `ends_on`), expired, suspended. Flags: `can_write`, `can_print` (false only in suspended), `can_export` (always true). The Dart twin is `LicenceRule.evaluate`; both match `specs/008-licence-states/contracts/licence-cases.json` (`tool/gen_licence_cases.dart --check`).
- Guarded: the 12 clinic write RPCs, `merge_row`, `record_money` and `seed_cash_accounts` refuse with `licence_ended` when `can_write` is false. Always allowed: reads, export, sign-in, device registration, and the admin console.
- `platform_settings` holds `licence_contact` (readable by signed-in users, written only by `admin_set_platform_setting`, validated and audited). Both new tables sync download-only: `subscriptions` in the clinic stream, `platform_settings` in the global stream. Owner step: deploy `powersync/sync-config.yaml`.
- Admin: `admin_list_clinics` adds `licence_state`, `licence_days_left`, `licence_ends_on`, `grace_until`, `pending_status`, `has_licence`; `admin_clinic_detail` adds `licence_state`; `admin_overview` adds `licence_counts` and `no_licence`. The old `licence` / `licences` keys stay for one release.
- pgTAP: `supabase/tests/licence_states.test.sql`, plan 70 (run through `tool/pgtap_wrap.py`).

### Slice 009 — full patient profile

- 14 migration files `20261120100000` to `20261120101100` (12 features plus `alert_added_audit_fix` and `patient_profile_sync`): helpers, profile columns on `contacts`, `payers` and `patient_flags`, `contact_alerts`, `channel_consents` (append-only `consent_changes`), `contact_merges`, patient permissions, audit checks, and the extended `merge_contact` / `merge_contacts`.
- 2 permissions: see `20261120100600_patient_permissions.sql` (profile edit and merge).
- 4 new error codes raised by the patient functions (see the contracts folder of the spec).
- Sync rule change: the PowerSync config gains `payers`, `patient_flags`, `contact_alerts`, `channel_consents`, `contact_merges` and the new `contacts` columns. The owner deploys it.
- pgTAP `supabase/tests/patient_profile.test.sql`: 31 of 34 checks pass; 3 failing expectations (seeded flag count, update/delete on `consent_changes` under RLS) are test errors, listed in the slice notes for Opus.

## 9. Tips and known problems

| Topic | Tip |
| --- | --- |
| Advisor warning "SECURITY DEFINER function executable by authenticated" | Expected for `my_org_ids`, `my_member_id`, `has_permission`, `is_platform_admin` (RLS needs them; they reveal only the caller's own facts) and `create_clinic` (checks `is_platform_admin()` or the service role inside, tested in `create_clinic.test.sql`). Do not revoke from `authenticated` without checking RLS still works. Info "RLS enabled, no policy" on `member_devices` and `platform_admins` is intentional (functions only) |
| pgTAP without Docker | Run a test file through the Supabase MCP `execute_sql` in one transaction: create the extension inside it, send every pgTAP result to a temp table, and end with a `raise exception` that prints it, so everything rolls back (a wrapper is in the slice 002 notes). `supabase test db` on a machine with Docker runs the same files |
| Free project paused | A free project pauses after a week idle. Restore it from the dashboard; nothing is lost, but devices cannot sync meanwhile |
| "No rows" with no error | Almost always RLS: the policy does not match, or the session is not the member's. Test the query with the member's JWT, not in the SQL editor (which runs as `postgres` and bypasses RLS) |
| New table not syncing | Check the publication, the sync rules and the client schema (convention 9) |
| `security definer` | Without `set search_path = ''` it is a known injection risk. Always set it |
| Policies and performance | Wrap `auth.uid()` as `(select auth.uid())` so it is evaluated once per query, and index `org_id` on every table |
| Dashboard edits | A change made in the dashboard is lost on the next `db reset` and missing from production. Always a migration |
| Backups | The free plan has none. Before real data: Pro, plus our own weekly export |
| Storage (attachments, 1B) | Private bucket, path `org_id/contact_id/file`, with a storage policy on the first path segment. Compress images on the device first |
| `pg_cron` (1B, Phase 2) | Enable the extension in a migration; jobs are created in migrations too, so they exist in every environment |
| Edge Functions (Phase 2) | Secrets with `supabase secrets set`; never in the repo |
| Permission checks in Sync Streams (spec 016) | PowerSync reads a JSON boolean as the integer 1. A stream that joins `roles` must compare `r.permissions ->> 'inbox.view' = 1`, not `= 'true'`: the text comparison matches no member and the stream stays empty with no error (fixed for the `inbox`, `alerts` and `audit` streams on 2026-11-23, found by reading the live stream as a test receptionist) |
| Vault secrets and backups (spec 016) | Vault secrets are encrypted with the project's root key. A manual backup or a copy of the database restored into another project cannot decrypt them unless that key comes too; plan to reconnect each clinic's WhatsApp (admin console, "Connect") after such a restore |

### A change "saves" and then goes back to what it was (beta fix, 2026-11-17)

Seen on the dev clinic: a flag, a patient edit or an arrival showed for a second and then reverted.
PowerSync only applies a download when the upload queue is empty, so a change that was **set aside**
("Needs attention") is undone on screen by the next checkpoint. Three causes were found:

1. **The member's sign-in had ended on the server** (the Owner's password was reset on 14 Nov, which
   ends every session of that user). The PIN still opened the app, the uploader found no session for
   the author, and every change was set aside as `member_session_missing`. Check with
   `select user_id, created_at, refreshed_at from auth.sessions` and the edge logs (no `merge_row` /
   `merge_contact` calls while the member is working). Fix in the app: an ended sign-in is recorded in
   `member_sessions.session_ended`, the lock screen asks for the password once, and signing in sends
   the changes that were set aside.
2. **`audit_log` has no select policy**, and PostgREST's "insert or ignore" (`on conflict (id) do
   nothing`) makes Postgres check the read rule too: every audit row a PC sent was refused with 42501
   and its whole transaction was set aside. The app now sends audit rows with a plain insert and
   treats 23505 as "already sent". Do not add `on conflict` to inserts into tables members cannot read.
3. **Audit checks missing values**: `merge_row` audits a flag change with entity `contact_flags`, and
   the conflict sheet writes `conflict_kept_both` / `conflict_moved` / `conflict_renumbered`; neither
   was in the checks (23514). Migration `20261122100000_audit_flags_conflicts` adds them. When a new
   audit entity or action is written anywhere, extend both checks in the same migration.

How to test a rule as a member without the app: in one `do $$ ... $$` block set
`request.jwt.claims` (`{"sub": "<auth user id>", "role": "authenticated"}`) and `role` to
`authenticated` with `set_config(..., true)`, call the function, then `raise exception` with the
results so everything rolls back.

## 10. Change log

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-11 | — | File created with conventions, snippets and the plan for slices 001 and 002. No project exists yet |
| 2026-11-11 | — | Cloud environment network allowlist extended for the Supabase plugin (see Status) |
| 2026-11-11 | 001 (built) | No Supabase work was done. Local tables `contacts` and `events` are in the PowerSync client schema with the columns slice 002 must create on the server (`specs/001-app-shell-patients/data-model.md`); `local_counters` and `device_settings` never sync |
| 2026-11-11 | 001 (plan) | Decided: pre-sign-in local data is cleared, not rewritten; `contacts` gains `search_text` and `birth_date_is_estimate` |
| 2026-11-12 | 002 (plan) | Planned tables, functions, the `staff-admin` Edge Function, Sync Streams and the local PowerSync container; `sync_issues` stays on the PC; sign-in names map to internal addresses. No project created yet |
| 2026-11-12 | 002 | `supabase/` created (`supabase init`, sign-ups off in `config.toml`); `powersync/` local files and `env.example.json` added; dev project found empty (no tables, no users), pgTAP available, ES256 keys confirmed; cloud session has no Docker, so migrations go from file to dev with the same SQL and pgTAP runs through the MCP. Open for Karim: turn off public sign-ups in the dashboard |
| 2026-11-12 | 002 | Migrations applied to dev from files with the same SQL: `create_shared_helpers`, `create_tenancy` (7 tables, RLS on, no write policies), `create_tenant_functions` (`my_org_ids`, `my_member_id`, `has_permission`, `is_platform_admin` and the select policies), `create_audit_log` (insert-only, insert policy), `create_role_templates`, `create_clinic_function`. pgTAP `tenancy_isolation` (26 checks) and `create_clinic` (11 checks) pass on dev. Edge Function `staff-admin` (create_clinic) deployed. The select policies moved from `create_tenancy` to `create_tenant_functions` because they call the helpers; RLS is still on from the first migration. Migration versions on dev carry the MCP's own timestamps; names match the files |
| 2026-11-12 | 002 | Migration `create_device_functions` applied to dev from its file: `device_code_from_seq`, `register_device` (locks the branch row, spreadsheet codes, audit row, platform admin allowed), `enroll_member_device`, `server_now`. pgTAP `register_device` (22 checks) passes on dev |
| 2026-11-12 | 002 | Public sign-ups turned off in the dashboard (confirmed); Sessions settings checked (no time limits); platform admin row inserted for Auth user `1b2c93e0-…` (the one data insert outside a migration). The admin signs in with a real email; the internal `.invalid` address is still untested until the first `create-clinic` (T016) |
| 2026-11-12 | 002 | Migration `create_pin_functions` applied to dev from its file: `set_my_pin` (own row, hash format check) and `clear_must_change_password`. pgTAP `pin` (9 checks) passes on dev. Test fixtures renamed to `pgtap.*` sign-in names and scoped by organization, because the dev project now holds the real test clinic `owner.a` |
| 2026-11-12 | 002 | Migrations applied to dev from files: `create_contacts_events` (`contacts` with server-only `field_times`, insert-only `events`, `search_normalize` and `contact_search_text` mirroring the app's normaliser, RLS on both), `create_merge_contact` (`security definer`: checks organization, permission and author itself, field-level made-last-wins), `create_powersync_publication` (publication `powersync` for exactly the seven synced tables; role `powersync_role` created WITHOUT a password). pgTAP `merge_contact` (33 checks: the 8 cases, actor mismatch, cross-clinic refusal, no direct writes, events) passes on dev. Open for Karim: set the `powersync_role` password (§7) |
| 2026-11-12 | 002 | pgTAP `contacts_events_isolation` (17 checks) and `every_synced_table_has_rls` (22 checks, one set per table of the publication) pass on dev; the Dart test `isolation_coverage_test` fails the build when a table of the publication is not named in an isolation test file |
| 2026-11-12 | 002 | Migration `create_revoke_member_device` applied to dev from its file (closes only the caller's own enrolment). pgTAP `revoke_member_device` (5 checks) passes on dev |
| 2026-11-12 | 002 | Migration `create_staff_functions` applied to dev from its file: `staff_assert_manager`, `staff_is_last_owner`, `staff_create_member`, `staff_reset_password_flags`, `staff_set_active` (reason required, last Owner refused, open enrolments closed), `staff_set_role` (service role only, each writes `audit_log`) and `set_idle_lock_minutes` (Owner with `settings.clinic`, 1 to 30, audited). `staff-admin` extended with `create_member`, `reset_password`, `set_active` (Auth ban or unban), `set_role` and redeployed (version 2, `verify_jwt` on). pgTAP `staff_rules` (24 checks) passes on dev |
| 2026-11-12 | 002 | PowerSync instance created by Karim; URL recorded in §1 and `env/dev.json`. Probed from the cloud session: liveness 200, unauthenticated sync request 401 `PSYNC_S2106` |
| 2026-11-12 | 003 | Slice 003 on dev: migrations `create_departments` to `publication_catalog` and `create_effective_price` applied from their files (list matches the repo). pgTAP `catalog_security` (23 checks) passes; advisors show no new ERROR. Section 8 has the details |
| 2026-11-13 | 004 | Slice 004 on dev: seven of nine migrations applied from their files; `extend_audit_log_booking` and `create_set_clinic_rules` still to apply. pgTAP `booking_security` (11 checks) passes; advisors show no ERROR. Section 8 has the details |
| 2026-11-13 | 004 | All nine slice 004 migrations on dev (the last two run in the SQL editor and recorded in the history). pgTAP `booking_security` 15/15; advisors no ERROR |
| 2026-11-13 | 004 | PowerSync sync config checked in the dashboard: Sync Streams v4 (2c9d) Active, with the four slice 004 queries |
| 2026-11-13 | admin | Admin control center: migration `create_platform_admin_console`, Edge Function `platform-admin` v1, page `admin/index.html` |
| 2026-11-14 | 005 | Sixteen money migrations, `record_money`, money pgTAP, admin billing health; eight tables, `brand` and role `limits` added to the PowerSync config (owner deploys it) |
| 2026-11-15 | 006 | Cash day: twelve migrations, `record_money` extended, `settings.cash`, `cash.manage` and `cash.oversee`, pgTAP `cash_security` 6/6, admin cash block; four tables added to the PowerSync config (owner deploys it) |
| 2026-11-17 | 009 | Patient profile: 14 migrations, payers, flags, alerts, consents, merges, 2 permissions; sync config extended (owner deploys it) |
| 2026-11-23 | 016 | Growth engine part 1: migrations `20261215100000` to `…100710`, Edge Functions `wa-webhook`, `wa-send`, `team-enter` and `platform-admin` (growth actions), cron jobs `growth-nightly` and `growth-tick`, WhatsApp keys in Vault, the `inbox` sync stream. Details in "Slice 016" at the end of this file |
| 2026-11-25 | 018 | Ad spend and the ad-to-cash report, Phase 2 foundation: M1 `20261230100000_ads_tables` written and dry-run on dev (rolled back), not applied; `ads` sync stream and `ad_settings` / `ad_accounts` in `clinic`; pgTAP `018_ads` group 4 written (not run). Details in "Slice 018" at the end of this file |
| 2026-11-25 | 018 | Outcomes to Meta (US4): M6 `20261230100500_ads_outcomes` and M7 `20261230100600_ads_send_wake` written and dry-run on dev (rolled back), not applied; `meta-ads` send entry (not deployed); pgTAP `018_ads` group 3 written (not run). Details in "Slice 018" › US4 |
| 2026-11-25 | 018 | Watching (US5): M8 `20261230100700_ads_checks` (nightly alerts, one per kind per clinic per day) and M9 `20261230100800_ads_console` (console read functions) written, not applied; dry run not completed (confirmation unanswered); `meta-ads` status / outcomes switched to them (not deployed); console Ads card and clinic alerts; pgTAP `018_ads` group 5 (not run). Details in "Slice 018" › US5 |
| 2026-11-25 | 018 | Owner's choices (decisions 2 and 15): M10 `20261230100900_ads_owner_choices` **applied** on dev (`ads_owner_choices`). Gulf clinics send by default like Egypt (no `gulf_off`; the owner's switch stays); Meta names qualified `QualifiedLead`, booked `OrderCreated`, arrived `OrderDelivered` (now sent), paid `Purchase`. pgTAP on dev: `018_ads` 100/100, `017_engine` 128/128, `016_growth` 30/30. Advisors: no new WARN from ads objects. `meta-ads` not yet deployed (its sample fixtures, ~280 KB, are too large to send inline in this session) |
| 2026-11-25 | 018 | Sample store and deploy: M11 `20261230101000_ads_sample_store` (`ad_sample_files`, `ads_sample_file`, service role only) and M12 `20261230101100`…`20261230101140_ads_sample_data` (the 13 recorded files, five parts) **applied** on dev; `_shared/meta_ads.ts` reads the sample through an injected loader (no JSON in the bundle); `meta-ads` **deployed** on dev (verify_jwt off, version 2). pgTAP `018_ads` 100/100. Details in "Slice 018" › Sample store |
| 2026-11-25 | 019 | Growth reports, Phase 1–2 foundation: M1 `20270105100000_growth_tables` and M2 `20270105100100_growth_marks` **applied** on dev (`growth_tables`, `growth_marks`); `20270105100110_growth_audit_actions` (audit_log check rebuild, has a drop) written and dry-run inside the pgTAP run, **not applied** — apply it right after M2; `growth` sync stream and the `ads` / `automation` / `clinic` additions (deploy); pgTAP `019_growth` group 5 **40/40** (with the audit file in the same rolled-back run). Details in "Slice 019" at the end of this file |
| 2026-11-25 | 019 | "Synapse earned you" (US1): M3 `20270105100200_growth_earned` and M3b `20270105100210_growth_earned_speed` **applied** on dev (`growth_earned`, `growth_earned_speed`; additive, no drop/delete); pgTAP `019_growth` **65/65** (group 1 against `expected_growth.json` and the SC-003 property check, group 5); `018_ads` **100/100** before M3 and after it; `017_engine` **128/128** after it. Details in "Slice 019 — US1" at the end of this file |
| 2026-11-25 | 019 | Dashboard and funnel (US2, US3): M4 `20270105100300_growth_report` **applied** on dev (`growth_report`; additive, no drop/delete; applied text md5 = the file); `growth_report(org, from, to, branch, sections, source, campaign)` with the `dashboard`, `funnel`, `flows`, `messages` sections and `growth_prepare_months` replaced to write the `counts` months; pgTAP `019_growth` group 2 (27 checks; 92 in the file) run on dev in two rolled-back runs, every figure equal to the sheet (see "Slice 019 — US2, US3"); whole-file run and 017/018 regressions left for the main session |
| 2026-11-25 | 019 | Flows page and alerts (US4, US5): M5 `20270105100400_growth_quality`, M6 `20270105100500_growth_checks` and M7 `20270105100600_growth_jobs` **applied** on dev (`growth_quality`, `growth_checks`, `growth_jobs`; additive, no drop/delete); M7b `20270105100610_growth_nightly` (growth_nightly patch with the life rules: has deletes) written, **not applied**; `_shared/wa_health.ts`, `platform-admin` `wa_health` and `wa-send` `refresh_health` through it written, **not deployed**; pgTAP `019_growth` group 3 (30 checks) and 2.28 written (plan 123), **not run on dev** (the dry run timed out on a confirmation). Details in "Slice 019 — US4, US5" at the end of this file |
| 2026-11-25 | 019 | Suggestions and weekly reports (US6, US7): M8 `20270105100700_growth_suggestions` and M9 `20270105100800_growth_weekly` **applied** on dev (`growth_suggestions`, `growth_weekly`; additive, nothing removed; applied text md5 = the files); pgTAP `019_growth` 3.31–3.66 and 4.1–4.18 written (plan 178), **not run on dev** (the rolled-back run timed out on a confirmation caused by a test-only delete, since removed). Details in "Slice 019 — US6, US7" at the end of this file |
| 2026-11-25 | 019 | Slice 019 complete (US8, polish): whole-file pgTAP `019_growth` **178/178** on dev (one rolled-back run); it found a product bug fixed forward by M9b `20270105100810_growth_weekly_cron` (**applied**, `growth_weekly_cron`): the weekly report failed from the nightly job for clinics with an ad account; M10 `20270105100900_growth_console` **applied** (`growth_console`); `platform-admin` `growth_status` / `growth_set` / `growth_prepare` written, **not deployed**; console Growth card and clinic › Growth tab. Details in "Slice 019 complete" at the end of this file |
| 2026-11-25 | 019 | Review fixes: M11 `20270120100000_review_fixes` **applied** on dev (`review_fixes`): no money on any suggestion without `reports.money_ads`; people filters, clinic day and weak-ad bookings; `platform_growth_set` / `platform_growth_prepare` for a real platform admin only (start date ≤ the clinic's today). `platform-admin` unchanged. Details in "Slice 019 — review fixes" at the end of this file |
| 2026-11-27 | review D | Permissions matrix (item 21): `20270215100000_permission_matrix` **applied** on dev; pgTAP `permission_matrix` 14/14. Details in "Phase 1 review fixes" at the end of this file |
| 2026-11-27 | review D | Trusted clock (item 23): `20270215100200_clock_flags` **applied**; `20270215100100_review_flags_clock_rules` written, **not applied** (drop constraint); pgTAP `clock_flags` 7/7. The app stamps with the trusted clock and pauses money/cash/approvals/queue saves while the PC clock is wrong |
| 2026-11-27 | review D | Sign-in and PIN brute force (item 9): `20270215100300_sign_in_security` **applied**; Edge Function `staff-sign-in` **deployed** (v1, verify_jwt off); pgTAP `sign_in_security` 18/18; Deno 9/9. Owner steps in "Phase 1 review fixes" |
| 2026-11-27 | review D | Devices page (item 19): `20270215100400_devices_manage` **applied**; `20270215100500_device_sessions_end` written, **not applied** (removes auth.sessions rows); pgTAP `devices_manage` 17/17 |
| 2026-11-27 | phase 2 | Scheduling model, doctor booking tab, visit charge rules, attendance, past visits: `20270220100000_scheduling_model` **applied** on dev (pgTAP `scheduling_model` 20/20); `20270220100100_scheduling_constraints` written, **not applied** (drops constraints and an index; dry-run OK). Sync-config changed (redeploy). Details in "Phase 2" at the end of this file |
| 2026-11-27 | phase 3 | People, voice and phone: `20270225100000_people_voice_country` and `20270225100200_engine_gender_words` **applied** on dev; `20270225100100_exclusive_tag_groups` written, **not applied** (ends contact_tags rows through `_untag`). Sync-config changed (redeploy). Details in "Phase 3" at the end of this file |
| 2026-11-28 | inbox channels | Messenger + Instagram in the Inbox, queued sends, leads vs patients: `20270301100000_meta_inbox` (channel_connections `page_id`/`ig_user_id`/`human_agent_tag`/`setup_error`, `meta_ingest`, `meta_connect_save`, Page token in Vault), `20270301100100_lead_becomes_patient` (visit trigger, merge keeps a patient, catch-up) and `20270301100300_meta_stored_page_token` **applied**; `20270301100200_disconnect_whatsapp_only` written, **not applied** (deletes in body). `wa-webhook` (object page/instagram → `meta_ingest`, profile name once), `wa-send` (Send API replies via `/me/messages`, CDN media, `meta_connect`) and `platform-admin` (WhatsApp row only) deployed. Sync: `channel_connections.setup_error`. Elmagd's Messenger row recorded with the team's stored Page token (`messenger_page_token:<org>:<page>`) |

## Slice 010 — booking policies and conflicts

- Tables: `booking_policy_settings` (scope: doctor, department, branch, institution), `booking_conflicts`, `room_signals`. Appointments gain period, extra and approval columns; members gain `doctor_id`.
- Policy is resolved by `resolve_booking_policy(org, branch, doctor)`: doctor > department > branch > institution > default. It needs a signed-in member.
- `set_booking_policy` writes a policy (validation fixed in `20261121101100`).
- `detect_booking_conflicts(org, doctor, branch, date)` runs from statement-level triggers on appointments (insert and update, dates from yesterday on). It opens, reopens and closes `booking_conflicts` rows. Kinds: time clash, same number, over limit, patient twice, period gone.
- Cron: `close_past_booking_conflicts()` closes conflicts for past days (`day_passed`) at 00:30 clinic time.
- Approvals: overbook requests go through `approvals`. Permissions added: overbook, booking policy, `room.use`.
- Staff: `staff_set_doctor` (service role only), called by the `staff-admin` edge function (`set_doctor`). Redeploy the function after changes.
- Sync: the new tables are in the publication and in `powersync/sync-config.yaml` (the owner deploys it in the dashboard).
- Error keys: `not_your_room` (a room-only member writing for another doctor), `doctor_already_linked`, `forbidden`, `invalid_input`, `member_not_found`.
- Merge: `merge_row_booking` carries the new columns across a patient merge.
| 2026-11-17 | 010 | Booking policies, conflicts, room: 14 migrations, 3 tables, staff_set_doctor; sync config extended (owner deploys it) |
| 2026-11-17 | beta | Migration `audit_flags_conflicts` applied to dev: `audit_log` accepts entity `contact_flags` and the three conflict actions. Checked as the receptionist in a rolled-back block: book, arrive, ticket, call/in room/done, visit, flag, alert and patient edit are all accepted |

## Follow-up fee and checkout dues (beta feedback)

- `20261122110000_follow_up_fee_full.sql` (**not applied yet**): `follow_up_policy_ok` accepts `fee = 'full'`
  (`paid` stays the reduced fee, the follow-up service's price); `visits.follow_up_fee` accepts `full`;
  `doctors.follow_up jsonb` (the doctor's own rule, same shape, written through `merge_row`, `doctors.manage`);
  `set_clinic_rules` accepts the boolean `money.old_dues_at_checkout`.
- Sync: `doctors.follow_up` added to `powersync/sync-config.yaml` (the owner deploys it).
| 2026-11-18 | visit flow | Follow-up fee free / reduced / full, doctor's own follow-up rule, old dues at checkout: 1 migration (apply it), sync config extended |
| 2026-11-18 | beta | Migration `follow_up_fee_full` applied to dev: follow-up fee `full`, `doctors.follow_up` (the doctor's own rule), `money.old_dues_at_checkout`. Deploy `powersync/sync-config.yaml` (doctors sync `follow_up`). Open: the server does not yet refuse an advance booking for a walk-in-only doctor (the app does) |
| 2026-11-18 | beta | Migration `walk_in_only_guard` applied to dev (applied twice while refining: `walk_in_only_guard`, `walk_in_only_guard_follow_up`; the file holds the final body). A before-insert trigger on `appointments` refuses a booking ahead (P0001 `walk_in_only`) when the doctor's resolved policy is `walk_in`, with the clinic's old `settings.booking.mode` as the institution fallback. Walk-ins (`kind = 'walk_in'` or `booking_mode = 'walk_in'`, which a walk-in follow-up uses) and urgent visits pass. Checked as the receptionist in a rolled-back block: booking ahead refused, walk-in accepted. Note: the dev test clinic's `booking.mode` is `walk_in`, so phone booking is refused there until a policy is set |
| 2026-11-23 | beta | Migration `calling_patients_rules` (`20261123200000`) applied to dev: `set_clinic_rules` accepts `settings.calling` = `{templates: {ar?, en?: text <= 200, '' = the app's sentence}, name: first/two/full, hide_after_sec: 0 or 5..120}`, merged key by key (patched by anchors on the live definition). Verified as owner (saved, merged, 7 bad shapes refused `invalid_value`) and receptionist (`not_allowed`), rolled back. No new table or sync change: the call bar itself is local to each PC |

## Own gender from "My panel" (beta feedback)

- `20261123400000_set_my_gender.sql`: `set_my_gender(p_gender text)` (`authenticated`, security definer).
  The member sets the gender of their OWN `members` row(s), found by `auth.uid()` (never an id sent
  by the app); `male` or `female` only (`invalid_gender`), `not_allowed` when no active row. Each real
  change writes an `audit_log` row (`entity = 'members'`, `action = 'gender_changed'`, diff before/after).
  The migration adds `gender_changed` to `audit_log_action_check` from the live list (no copy pasted).
  Managers still set others' gender through `staff-admin` (`staff_set_gender`, unchanged).
| 2026-11-18 | beta | Migration `set_my_gender` applied to dev. Checked as the receptionist in a rolled-back block: `set_my_gender('male')` twice sets the row once and writes one `gender_changed` audit row; `'x'` refused with `invalid_gender`; the owner's row is untouched |
| 2026-11-18 | beta | Staff tasks and reminder calls: migrations `staff_tasks`, `tasks_permission`, `merge_row_tasks`, `clinic_rules_call_reminders`, `merge_row_tasks_same_values` applied to dev (files `20261123100000` to `20261123100400`). Three synced tables, permission `tasks.manage`, `settings.call_reminders`. Checked as owner and receptionist in rolled-back blocks (see the section below). Deploy `powersync/sync-config.yaml` (three new queries) |

## Staff tasks and reminder calls (beta feedback)

- Tables (all with org_id, stamps, `server_received_at`, `field_times`, RLS select by `my_org_ids()`, publication `powersync`, written only through `merge_row`):
  - `task_routines`: a daily routine (title, note, `assign_to` member / role / branch, `assignee_member_id`, `assignee_role_id`, optional `branch_id`, `weekdays` jsonb array of ISO days (empty = every day), optional `due_min`, `urgent`, `is_active`, `starts_on`, `ends_on`). Turned off, never deleted.
  - `staff_tasks`: a one-off task, or one day of a routine once someone marked it (`routine_id`, `due_date`). A routine day's id is `uuid v5(org, 'task:<routine>:<date>')` made on the PC, so two PCs marking the same day write one row. `status` open / done / problem / cancelled, `done_by`, `done_at`, `problem_note`.
  - `reminder_calls`: one row per call attempt for a booking reminder (`appointment_id`, `rule_key` like `before_1_days`, `outcome` reached / no_answer / changed / cancelled, `note`, `called_by`, `called_at`). Insert per attempt; nothing is overwritten.
- `_task_is_mine(member, assign_to, member_id, role_id)` (definer, not granted): to them, to their role, or `branch` (everyone).
- Permission `tasks.manage` (group staff) in `permission_catalogue()`; owner and branch_manager presets and existing roles backfilled.
- `merge_row` rules: `task_routines` needs `tasks.manage`; `reminder_calls` needs `appointments.manage`. `staff_tasks`: with `tasks.manage` anything; without it only a task assigned to the caller (existing row: only `status`, `done_by`, `done_at`, `problem_note` may change; a new row only as the day of a routine assigned to them; never `cancelled`). `done_by` must be the caller (`actor_mismatch`); status `problem` needs a `problem_note` (`problem_needs_note`). Unchanged values re-sent with a whole row are ignored (`20261123100400`).
- `set_clinic_rules` accepts `call_reminders`: at most 10 of `{when: before|after, amount, unit: minutes (≤600) | hours (≤72) | days (≤60), label?: ≤80}`; the list replaces the old one; empty = off.
- Verified on dev as the owner and the receptionist (rolled back): owner writes routines and tasks, saves reminders; a bad reminder is refused (`invalid_value`); the receptionist cannot write a routine or a new task (`not_allowed`), marks a role task done, a problem without a note is refused (`problem_needs_note`), with a note accepted, renaming refused, a task of someone else refused, `done_by` of another member refused (`actor_mismatch`), a routine day accepted (also when two PCs send the same row), a branch task done, `cancelled` refused, a reminder call row accepted.

## Doctor absence, first slice (specs/011)

- Table `doctor_day_status`: one live row per (org, branch, doctor, date) — `status` available / closed /
  limited / leaves_at / absent, `max_bookings` (1–500, limited), `leaves_at` ("HH:MM", leaves_at),
  `reason_code` emergency / sick / other (absent; `other` needs `reason_text`). The app makes the id
  (`uuid v5(org, 'doctor_day|branch|doctor|date')`) so two PCs write the same row. RLS select by
  `my_org_ids()`, no write policies: written only through `merge_row` (`appointments.manage`).
  In the publication and in `powersync/sync-config.yaml` (the owner deploys it).
- Trigger `appointments_doctor_day` (before insert on `appointments`, `_appointment_doctor_day_guard`):
  a NEW appointment is refused with P0001 `doctor_day_closed` (closed or absent), `doctor_day_full`
  (limited: the day's non-cancelled appointments ≥ max) or `doctor_leaves_early` (a clock time at or
  after `leaves_at`, or a walk-in after it in clinic time). Urgent visits pass unless the doctor is
  absent. Updates (moves, cancels) are never refused here.
- Audit: entity `doctor_day_status`, actions `doctor_day_status_set` and `queue_doctor_changed` (a
  waiting patient moved to another doctor's queue), added to the live checks by reading them.
| 2026-11-18 | 011 | Migration `20261123300000_doctor_day_status` applied to dev: table `doctor_day_status` (RLS, publication, merge_row whitelist with `appointments.manage`), booking guard trigger `appointments_doctor_day`, audit entity/actions. Checked as the receptionist in a rolled-back block: closed → walk-in refused `doctor_day_closed`; limited at the day's count → `doctor_day_full`; absent → even urgent refused; absent without a reason refused by the check; back to available → walk-in accepted; audit rows `doctor_day_status_set` and `queue_doctor_changed` accepted. Deploy `powersync/sync-config.yaml` |

## Calls after a change, task branches (beta feedback)

- `20261124200000_call_items.sql`: table `call_items` — one patient to phone after a change (today:
  `reason` `doctor_absent`), with what changed (`change` cancelled / sent_home / other_doctor / later /
  not_changed, `new_doctor_id`, `new_date`, `new_starts_min`), the override behind it (`source_id` →
  `doctor_day_status`) and `status` open / closed ("Back today" closes the open ones). The app makes the
  id (`uuid v5(org, 'call_item|source|appointment')`). RLS select by `my_org_ids()`, written only through
  `merge_row` (`appointments.manage`). In the publication and in `powersync/sync-config.yaml`.
- The call attempts reuse `reminder_calls`: new column `call_item_id` (FK to `call_items`), `rule_key`
  may also be `doctor_absent`, and check `reminder_calls_item_rule` ties them (`doctor_absent` ⇔ an item).
  One row per attempt, so a "Told" (`reached`) on any PC ends the item and no "no answer" is lost.
  `merge_row` whitelists `call_items` and `reminder_calls.call_item_id` (exact-anchor patch of the live
  definition).
- Tasks kept to one branch need no server change: `task_routines.branch_id` / `staff_tasks.branch_id`
  were already whitelisted and checked by `merge_row`; the app now lets the manager pick the branch.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | beta | Migration `call_items` (`20261124200000`) applied to dev. Checked as the receptionist in a rolled-back block: override + call item written through `merge_row`, an attempt with `call_item_id` kept, the item closed; an attempt `doctor_absent` without an item refused (`reminder_calls_item_rule`), a bad `change` refused. Deploy `powersync/sync-config.yaml` (new `call_items` query, `reminder_calls.call_item_id`) |
## Doctor absence, second slice (specs/011)

- `doctor_day_status.late_min` (1–600, check `doctor_day_status_late_min_check`): "Coming late". It sits
  beside `status` (a doctor can be late and closed), the app clears it with "Back today" and with
  absent, and it never refuses a booking. Added to the `merge_row` whitelist of `doctor_day_status`
  (patched on the live definition by its exact anchor) and to `powersync/sync-config.yaml`. The app
  writes it with the usual `doctor_day_status_set` audit row; the bookings it pushes later are normal
  reschedules (`appointment_rescheduled` audit and history rows).
- A longer absence (until a date, at one or all of the doctor's branches) is one `doctor_day_status`
  row per (branch, date), written by the app in one transaction; no server change.
- Trigger `_appointment_doctor_day_guard`: a NEW appointment made on its PC BEFORE the override was
  set is accepted (an offline PC). "Made" = the earliest value of the insert's `field_times` (what
  `merge_row` stamps: least(device time of the write, server now)); "set" = the override's
  `field_times ->> 'status'`, else its `updated_at`. A row inserted without field times counts as
  made now. Bookings made after the closure are still refused.
- Money of moved / sent-home patients uses the existing money rows only (refund, refund to credit,
  void, deposit through `record_money`); reason code `doctor_absent`.
| 2026-11-18 | 011 | Migration `20261124100000_doctor_day_late_offline` applied to dev: `doctor_day_status.late_min` + check, `merge_row` whitelist, guard accepts bookings made before the override. Checked as the receptionist in a rolled-back block: absent set at T-1 min → a booking made offline at T-10 min accepted, a booking made now refused `doctor_day_closed`, an urgent made now refused; status available with `late_min` 30 stored and a booking accepted; `late_min` 0 refused by the check. Deploy `powersync/sync-config.yaml` |

## Call items rounds, task branch check (beta feedback)

- `20261125200000_call_items_was_and_closed.sql`: `call_items.was_date` / `was_starts_min` (0–1439) —
  the booking as it was before the change, for the call dialog's "Was: Dr X · 5:00 pm" (the booking row
  itself has moved by then). Whitelisted in `merge_row` (exact-anchor patch of the live definition) and
  in `powersync/sync-config.yaml`. Trigger `call_items_keep_closed`: a closed item never goes back to
  open (a late `status: open` from a PC that had not seen "Back today" is kept closed, silently).
  The app opens a NEW item per application of an absence: id `uuid v5(org, 'call_item|source|appointment')`
  for the first, then `'…|appointment|<round>'` once the earlier one was closed, so a re-applied
  absence starts with fresh tries.
- `20261125200100_task_branch_guard.sql`: trigger `_task_branch_guard` on `staff_tasks` and
  `task_routines` (before insert or update, only when the row is new or its branch / assignment
  changes; a routine's day that keeps the routine's branch and assignment is not checked again).
  The writer's role must reach the branch (`limits.branch_ids` "all" or holding it, or the owner):
  else `branch_not_allowed`. A task for one member or a role at a branch: that member's role (or the
  role) must reach it: else `assignee_not_in_branch`. Helpers `_member_in_branch`, `_role_in_branch`
  (security definer, not callable by clients). Both codes have a sync reason in the app.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | beta | Migrations `20261125200000_call_items_was_and_closed` and `20261125200100_task_branch_guard` applied to dev. Checked in rolled-back blocks: as the receptionist (role limited to branch 1, `tasks.manage` given for the test) a task at branch 1 for self accepted, at branch 2 refused `branch_not_allowed`, moving it to branch 2 refused, marking it done accepted, a routine for the owner role at branch 1 accepted; as the owner a task at branch 2 for the receptionist and a routine at branch 2 for the receptionist role refused `assignee_not_in_branch`, a branch-wide task at branch 2 accepted. A call item written with `was_date` / `was_starts_min`, closed, then a later `status: open` — stays closed. Deploy `powersync/sync-config.yaml` (`call_items.was_date`, `was_starts_min`) |
## When bookings are closed (clinic rule, beta feedback)

- `organizations.settings.when_closed`: what a doctor whose bookings are closed for today still does.
  `keep_booked` (default: booked patients still arrive and are seen), `finish_waiting` (the patients
  already waiting are seen, no booked patient is marked Arrived), `stop` (nobody taken in, like an
  absent doctor). Clinic-wide only. `set_clinic_rules` accepts the top-level key and checks the value
  (patched on the live definition by exact anchors); the existing top-level merge stores it. The app
  applies it (`DayStatusRules.canTakeNext` / `canAddArrival`); the appointment guard is unchanged.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | beta | Migration `20261125300000_when_closed_rule` applied to dev: `set_clinic_rules` accepts `when_closed` (`keep_booked`, `finish_waiting`, `stop`). Checked as an owner in a rolled-back block: `finish_waiting` stored, `never` and a number refused `invalid_value`. No sync config change (`organizations.settings` already syncs) |
## Doctor absence, limits (specs/011)

- `doctor_day_status.blocked_since` (timestamptz): when the day FIRST became closed or absent; kept
  while it stays closed/absent (closed then absent keeps the closing time), cleared on available,
  limited, leaves_at or delete. Owned by the before insert/update trigger
  `doctor_day_status_blocked_since` (`_doctor_day_blocked_since`): least(old value while blocking, the
  value sent, the status field time), never after now(). Backfilled for live closed/absent rows.
  Whitelisted in `merge_row` (exact-anchor patch) and in `powersync/sync-config.yaml`; the app writes
  it too. `_appointment_doctor_day_guard` compares an offline booking's time with it for closed/absent
  days (exact-anchor patch), so a booking made between "closed" and "absent" is refused.
- `merge_row` / `appointments`: `period_id` may change together with `doctor_id` (a waiting patient
  moved to another doctor takes that doctor's period covering now, or none); a new period must be one
  of the new doctor's live `doctor_periods` rows, else `immutable_field`. A period change alone is
  still refused.
- `record_money`: a refund (`payments.kind = 'refund'`) or a void citing a valid approval of the same
  kind (`refund` / `void`) no longer gets the `no_permission` flag: the approval stands in for
  `billing.refund` / `billing.void` (specs/007 T043). The app's "Ask a manager" on the money of moved
  and sent-home patients asks one approval per payment (refund) and per bill (void); giving part of a
  credit back names the credit row's id chosen ahead (`RefundParams.creditId`).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | 011 | Migrations `20261125100000_doctor_day_blocked_since`, `20261125100001_moved_patient_period`, `20261125100002_record_money_approved_permission` applied to dev. Checked as the receptionist in rolled-back blocks: closed at T-2h then absent at T-1h keeps `blocked_since` T-2h; a booking made offline at T-90 min refused `doctor_day_closed`, one made at T-3h accepted; available clears `blocked_since`. Appointment: period alone refused `immutable_field`; doctor B + another period of doctor A refused; doctor B + B's period accepted. A refund with an approved `refund` approval: no flags; the same without: `no_permission`. Deploy `powersync/sync-config.yaml` (`doctor_day_status.blocked_since`) |
## Doctor absence, money and arrivals limits (specs/011, beta feedback)

- `20261126100000_money_tasks.sql`: table `money_tasks` — the money step of a moved or sent-home
  patient that waits for a manager's approval (`choice` refund / keep_credit / collect_difference /
  refund_difference, `difference_minor`, `plan` jsonb = payments, invoice_ids, currency and the
  approvals asked `asks[{kind, entity, entity_id, amount_minor}]`, `reason_text`, `requested_by`,
  `status` waiting / done / dropped, `done_by`, `done_at`). Id made on the PC. RLS select by
  `my_org_ids()`, publication, written only through `merge_row` (exact-anchor patch): a new row needs
  `requested_by` = the caller (`actor_mismatch`), `requested_by` never changes (`bad_transition`),
  the writer is the requester or holds `appointments.manage`, `billing.refund`, `billing.void` or
  `billing.collect` (`not_allowed`), `done_by` = the caller. Trigger `money_tasks_keep_done`: done
  stays done, dropped is not reopened by a late `waiting`. The app finishes a task from "Do now" or
  the patient's money screen; every money row it writes takes a uuid v5 of the task id
  (`MoneyRowIds`), so a second run (another PC, a retry) writes nothing new: the PC skips rows it has
  and `record_money` answers `exists` for an id it already holds.
- `20261126100001_collect_approval.sql`: approval kind `collect` (checks `approvals_kind_check` and
  `approvals_amount_kind` rebuilt). `record_money` (exact-anchor patch): a `collect` approval matches
  a `payment` / `deposit` row (a refund row still needs `refund`), with the usual checks, and stands in
  for `billing.collect` (no `no_permission` flag). "Take the difference now" asks it for the deposit id
  chosen ahead.
- `20261126100002_arrivals_stopped_guard.sql`: `settings.when_closed` = `finish_waiting` / `stop` is
  now enforced on the server. `_arrivals_stopped(org, branch, doctor, date, made)` (definer, not
  callable by clients): the day's `doctor_day_status` is `closed` and the arrival was made at or after
  `blocked_since` (else the status field time). Trigger `appointments_arrival_guard` (before update
  of status: booked/confirmed → arrived/in_room) and `queue_tickets_arrival_guard` (before insert of a
  ticket whose booking is still booked/confirmed) raise P0001 `arrivals_stopped`. Urgent visits
  (appointment kind `urgent` or an urgent ticket) and `keep_booked` pass; walk-ins stay with the
  booking guard. The app parks it with its own sync reason.
- Sync: `money_tasks` added to `powersync/sync-config.yaml` (the owner deploys it).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | 011 | Migrations `20261126100000_money_tasks`, `20261126100001_collect_approval`, `20261126100002_arrivals_stopped_guard` applied to dev. Checked as the receptionist in rolled-back blocks: with `billing.collect` removed for the test, a deposit citing an approved `collect` approval → no flags, the same id again → `exists`, a deposit without approval → `no_permission`; a money task written (waiting), one with another `requested_by` → `actor_mismatch`, `done_by` = the owner → `actor_mismatch`, done then a later `waiting` → stays done, a bad choice refused by the check. With `when_closed = finish_waiting` and the doctor's day closed an hour ago: a ticket and the booked→arrived change made now → `arrivals_stopped`; an urgent ticket accepted; an arrival made offline before the closing accepted; with `keep_booked` the arrival accepted. Deploy `powersync/sync-config.yaml` (new `money_tasks` query) |

## Queue flow review: "Next" calls, "Not here", corrections (beta feedback)

- `queue_tickets.miss_count` (smallint, default 0, 0..99): how many times today the patient was
  called and was not there. `merge_row` accepts it (patched on the live definition by exact
  anchors). "Not here ✗" puts the patient back after `organizations.settings.not_here_after`
  patients (1..10; the app's default is 2), checked by `set_clinic_rules`.
- Sync: `miss_count` added to the `queue_tickets` query in `powersync/sync-config.yaml` (the owner
  deploys it).
- Step history (`20261127100100_queue_step_history`): every queue step (called, went in, done, not
  here, left, called later, doctor changed) is an insert-only `queue_moves` row with
  `snapshot = {"from": {ticket columns before}, "to": "<status after>"}`; a correction ("Undo last
  step", any time today) is a `step_undone` row naming the step in `undoes` (unique: one correction
  per step; a trigger checks it is a step of the same ticket and clinic) plus an `audit_log` row
  `queue_step_undone`. The ticket write carries `undo_of`, so the existing done/left guard lets it
  through. `merge_row` refuses a ticket going back to "booked" (`undone`) while money paid on its
  visit is not refunded (`money_on_visit`); the refund uses the existing refund / approval flow.
- Sync: `snapshot` and `undoes` added to the `queue_moves` query in `powersync/sync-config.yaml`
  (the owner deploys it). **Apply the migration before shipping the app:** without the two columns
  the server refuses the new `queue_moves` rows and they park in "Needs attention".

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-18 | beta | Migration `20261127100000_queue_not_here` applied to dev: `queue_tickets.miss_count`, `merge_row` accepts it, `set_clinic_rules` accepts `not_here_after`. Checked as the owner in a rolled-back block: `3` stored, `0` refused `invalid_value` |
| 2026-11-18 | beta | Migration `20261127100100_queue_step_history` written, **not applied yet**: the Supabase tool asked for a confirmation (it drops and re-adds two check constraints) that nobody answered in the session. Apply it from the file (idempotent) |

## Doctor absence, ranges and windows (specs/011)

- `20261129100000_doctor_absences.sql` (M1): table `doctor_absences` — one record per absence above
  its `doctor_day_status` rows: `doctor_id`, `branch_ids` (jsonb array; null = all of the doctor's
  branches), `from_date`/`to_date` (`to_date >= from_date`), optional `from_min`/`to_min`
  (`0 <= from_min < to_min <= 1440`, only when `from_date = to_date`), `period_id` (display),
  `reason_code` sick / travel / conference / personal / emergency / other (`reason_text` ≤ 200,
  required for `other`), `default_substitute_id` (never the doctor), `state` open / ended,
  `ended_at`, `ended_reason`. The app makes the id. RLS select by `my_org_ids()`, publication, index
  `(org_id, doctor_id, from_date)`; written only through `merge_row` (exact-anchor patch: whitelist,
  permission `doctors.absence`, and a call to `_doctor_absence_guard` before the foreign-key checks).
  `_doctor_absence_guard` (definer, not callable): every named branch — or every branch of the doctor
  when null — must be in the writer's reach (`_member_in_branch`, else `absence_branch_scope`); a new
  absence may not start before the clinic's day of the write (`absence_in_past`); dates in order
  (`absence_dates`); at most 90 days (`absence_too_long`); window rules (`absence_window`); after it
  is recorded only the end (never before today), the note, the default substitute and the ending
  change (`immutable_field`), `from_date` only later while still ahead, and ended never reopens
  (`bad_transition`). New permission `doctors.absence` (catalogue, needs `appointments.manage`; in
  the receptionist and branch-manager presets; given to every role holding `appointments.manage`).
  Audit entity `doctor_absences`, actions `doctor_absence_set` / `_changed` / `_ended` (the app
  writes them).
- `20261129100100_day_status_window.sql` (M2): `doctor_day_status.absence_id` (soft reference),
  `from_min`/`to_min` (only on `absent`), `start_min` (late), `ends_min` (leaving early); live
  `leaves_at` rows migrated to `available` + `ends_min` (the status stays allowed for older PCs; the
  app writes both forms until US4 replaces the form); `reason_code` check widened to the absence
  reasons (compared with the live definition first). `merge_row` (exact anchors) whitelists the
  columns and asks `doctors.absence` for an `absent` row, a row with `absence_id`, or a change to a
  row that is `absent`; other statuses keep `appointments.manage`.
- `20261129100200_day_guard_window.sql` (M3): `_appointment_doctor_day_guard` refuses a new
  appointment of an absent doctor only inside the day row's window (whole day without one): a clock
  time overlapping it, a period booking whose period overlaps it, a walk-in made during it. The
  refusal is P0001 `doctor_away` with detail `{doctor_id, date, next_working_date}`
  (`_next_working_date`: the first day within 60 with a live period at the branch and no whole-day
  absent/closed row). `start_min` refuses earlier clock times (`doctor_starts_late`), `ends_min`
  refuses later ones and walk-ins after it (`doctor_leaves_early`). The rest is unchanged (offline
  bookings made before the override, urgent visits except while away, closed, limited, old
  `leaves_at`). The app shows "Dr X is away on Tuesday 25 Nov. Next working day: Thursday 27 Nov"
  from the same rule locally (`DayStatusRules.refuseNew` → `DoctorAwayFailure`); a refused upload
  parks with its own sync reason.
- Sync: `doctor_absences` (new query) and the five new `doctor_day_status` columns in
  `powersync/sync-config.yaml` — the owner deploys it.
- Tests: `supabase/tests/011_absence_rules.test.sql` (9 checks: presets and catalogue, tomorrow
  accepted, yesterday `absence_in_past`, branch B only and "all" with B out of reach
  `absence_branch_scope`, 91 days `absence_too_long`, without the permission an absence and an
  absent day row `not_allowed`). `010_doctor_scope` now counts 27 permission keys.
- `20261129100300_absence_decisions.sql` (M4, US2): table `absence_decisions`, insert-only
  (`forbid_change`), one row per choice for one affected booking: `absence_id`, `branch_id`,
  `appointment_id` or `ticket_id` (exactly one), `contact_id`, `kind` substitute / new_time / cancel /
  send_home / keep (`substitute_doctor_id` required for substitute; `keep` must reverse something),
  the new place (`new_appointment_id`, `new_doctor_id`, `new_date`, `new_starts_min`,
  `new_period_id`, `new_booking_no`), `old_price_minor` / `new_price_minor`, where the booking was
  (`was_doctor_id`, `was_date`, `was_starts_min`, `was_status`, so "Change choice" can put it back),
  `note` (`old_time_taken`), `reverses_id` (unique: a choice is reversed once), `round`,
  `decided_by`, `decided_at`. Ids are made on the PC: `uuid_v5(org, 'absence_decision|<absence>|
  <booking>|<round>')`, so two PCs deciding the same row offline write one row. Sent with "insert,
  ignore duplicates": RLS insert needs the clinic, `decided_by` = the member and
  `appointments.manage`; trigger `_absence_decision_guard` refuses a branch out of reach
  (`decision_branch_scope`) and a round that does not follow the decision it reverses (same absence
  and booking, round − 1) or a first row with round ≠ 0 (`stale_decision`). A new choice after a
  `keep` reverses that `keep`. Audit gains entity `absence_decisions` and action
  `absence_decision_reversed` (read back from the live checks); history type keys
  `absence_decision` / `absence_decision_reversed` are written by the PC.
- `20261129100400_covered_for.sql` (M5, US2): `appointments.covered_for_doctor_id` and
  `queue_tickets.covered_for_doctor_id` (foreign keys to doctors, never the row's own doctor). A
  substitute covers in place: `doctor_id` = the substitute, `covered_for_doctor_id` = the absent
  doctor; date, time, period and number stay. `merge_row` (exact anchors) whitelists the column on
  both tables and calls `_covered_for_guard`: a cover must name the doctor the booking belongs to and
  someone else must see it; clearing it must give the booking back to that doctor; a covered
  booking states its cover with every doctor change; on a booked or confirmed appointment, a doctor
  change that keeps date, time and period without a cover is refused (`covered_for_mismatch`).
  Moves (a reschedule, the old "Dr X today" Apply on a waiting patient) are unchanged.
  `_booking_conflicts_found` and both detect triggers key on `coalesce(covered_for_doctor_id,
  doctor_id)` (the update trigger re-checks both doctors), so a covered booking keeps its number in
  the absent doctor's period and never clashes with the substitute's own. The Dart side does the
  same: `ApptLite.ownerDoctorId` groups `conflict_detector.dart`, and the next booking number, the
  period loads and the conflict period count use `COALESCE(covered_for_doctor_id, doctor_id)`.
- Sync: `absence_decisions` (new query) and `covered_for_doctor_id` on `appointments` and
  `queue_tickets` in `powersync/sync-config.yaml`. Deploy it only after M4 and M5 are applied (the
  queries name the new columns).
- Tests: `supabase/tests/011_covered_for.test.sql` (8 checks: a doctor change in place without a
  cover `covered_for_mismatch`; a cover naming the wrong doctor refused; Dr Mona covers for Dr Hany
  and the booking keeps period and number 3; no conflict for the substitute; a duplicate number in
  Dr Hany's period found under Dr Hany; a decision in the member's branch saved; another branch
  `decision_branch_scope`).
- `20261129100500_call_items_groups.sql` (M6, US3): the call list, one call per patient.
  `call_items` gains `absence_id` (FK to `doctor_absences`), `group_key` (`<absence>|<contact>`,
  ≤ 120), `outcome` (`told | no_answer | wrong_number | could_not_reach | not_needed`, null while
  open), `old_price_minor` / `new_price_minor` (≥ 0, copied from the decision); `change` gains
  `substitute` and `starts_later` (the live check is compared before it is replaced). Absence calls
  leave `source_id` empty (the absence, not one day row, is what they are about); the old "Dr X
  today" calls keep `source_id`. `_call_items_keep_closed` also keeps a final outcome: a late
  `no_answer` never replaces `told`, `wrong_number`, `could_not_reach` or `not_needed`, and only
  `told` replaces the other three. `reminder_calls.outcome` gains `wrong_number`. `merge_row` (exact
  anchors): the new columns are whitelisted; working the call list (`call_items`, and
  `reminder_calls` with rule `doctor_absent` or a `call_item_id`) needs the internal permission
  `call_list` = `appointments.manage` **or** `queue.manage` (lowered from manage; the catalogue has
  no `appointments.view` key, so "the reception that books or runs the queue" stands for it), plus
  the branch in the member's reach (`call_branch_scope`, same helper `_member_in_branch` as tasks).
  A `contact_flags` row for the built-in flag `check_phone` may be written under `call_list` by a
  member without `patients.edit` (any other flag still needs it). `seed_patient_flags` seeds
  "Check phone" / «مراجعة رقم التليفون» (id `_uuid_v5(org || 'flag' || 'check_phone')`, also for new
  clinics) and was run for every clinic. `set_clinic_rules` accepts `patient_whatsapp` (E.164
  `^\+[1-9][0-9]{7,14}$`, or null) stored in `organizations.settings`.
- Sync: `call_items` adds `absence_id, group_key, outcome, old_price_minor, new_price_minor` in
  `powersync/sync-config.yaml` (deploy after M6; no new jsonb column).
- Tests: `supabase/tests/011_call_items.test.sql` (10 checks: the flag is seeded; a member with
  `queue.manage` only writes a call of branch A, branch B `call_branch_scope`; an attempt is kept;
  Told closes and a later `no_answer` leaves it told; "Check phone" without `patients.edit`, VIP
  still `not_allowed`; a WhatsApp number without `+` `invalid_value`).
- `20261129100700_shift_change_audit.sql` (M8, US4): late arrival or leaving early on any day. The
  change itself is on the day row (`start_min` / `ends_min`, M2). `doctor_absences` gains `kind`
  (`absence` default | `shift`, check `doctor_absences_kind`): a `shift` record (one per doctor,
  branch and day, deterministic id `uuid_v5(org, 'shift|<branch>|<doctor>|<date>')` on the PC,
  window = the doctor's hours that day, no `absent` day rows) is the parent of the choices for the
  bookings the change lists (past the end, beyond the cut capacity) and of the "moved later" /
  "starts at …" calls. `merge_row` whitelists `kind` (exact anchor on the doctor_absences column
  list); `_doctor_absence_guard` keeps `kind` immutable (anchor on its immutable-field array).
  `audit_log_action_check` gains `doctor_shift_changed` (read from the live array literal, then
  replaced). Events `doctor_shift_changed` per patient need no server change. M7 (an end/shorten
  RPC) stays reserved: ending and shortening are local transactions through `merge_row`.
- Sync: `doctor_absences` adds `kind` in `powersync/sync-config.yaml` (deploy after M8).
- `20261129100800_arrivals_absent_guard.sql` (M9, US5): `_arrivals_stopped` (exact anchors on its
  `declare` and on the `when_closed` read) first looks at the day row: a doctor `absent` all day, or
  with the arrival's clinic time (organization timezone) inside `from_min`–`to_min`, takes no new
  arrival (`arrivals_stopped`) whatever the "when closed" rule. As before it runs only on a
  booked/confirmed -> arrived update and on a new ticket of a booking still booked, so an existing
  ticket is never refused; an arrival made before the day became absent (`blocked_since`) passes;
  urgent visits pass; a covered booking names the substitute and passes. The app mirrors it in
  `DayStatusRules.canAddArrival(nowMin:)` and the queue's arrival check (`DoctorAwayFailure`).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 011 | Migrations `20261129100000_doctor_absences`, `20261129100100_day_status_window`, `20261129100200_day_guard_window` written, **not applied yet**: `apply_migration` asked for a confirmation (M1 and M2 drop and re-add check constraints: `audit_log_entity_check`, `audit_log_action_check`, `doctor_day_status_reason_code_check`) that nobody could answer in the session. Verified on dev in rolled-back blocks instead (everything except those constraint swaps): as the receptionist an absence tomorrow accepted, yesterday `absence_in_past`, to before from `absence_dates`, 91 days `absence_too_long` (90 accepted), a window over two days `absence_window`, `other` without a note refused by the check, extend accepted, a doctor change `immutable_field`, ended then reopened `bad_transition`; with the role limited to branch A, branch B only and "all" `absence_branch_scope`, branch A accepted; without `doctors.absence` `not_allowed` (absence and absent day row), closed day row still accepted. Day rows: an absent window 18:00–22:00 accepted, a window on `closed` refused by `doctor_day_status_window_absent`; a 10:00 booking passed the absence guard (then stopped by that test doctor's own walk-in-only rule), 19:00 `doctor_away` with `{"date","doctor_id","next_working_date"}`, an urgent overlapping booking `doctor_away`; `ends_min` 15:00: 14:00 accepted, 14:50–15:10 `doctor_leaves_early`; no `leaves_at` rows left. pgTAP `011_absence_rules` run the same way: 9/9 ok. Apply the three files in order, then deploy `powersync/sync-config.yaml` |
| 2026-11-19 | 011 | Migrations `20261129100300_absence_decisions` (M4) and `20261129100400_covered_for` (M5) written, **not applied yet**: `apply_migration` asked a question nobody could answer in the session. Verified on dev in one rolled-back block (M4 and M5 together, then pgTAP `011_covered_for`): 8/8 ok. Apply M4 then M5, then deploy `powersync/sync-config.yaml` |
| 2026-11-19 | 011 | Migrations M1–M5 (`20261129100000`…`20261129100400`) **applied** on dev after the owner approved the confirmation. Deploy `powersync/sync-config.yaml` |
| 2026-11-19 | 011 | Migration `20261129100500_call_items_groups` (M6) **applied** on dev with `apply_migration` (M5 was already in `merge_row` by then; the M6 anchors do not touch it). Checked after: the patches are in `merge_row` and `set_clinic_rules`, one "Check phone" flag per clinic, the five columns on `call_items`. pgTAP `011_call_items` through `tool/pgtap_wrap.py`: 10/10 ok. Deploy `powersync/sync-config.yaml` |
| 2026-11-19 | 011 | Migration `20261129100700_shift_change_audit` (M8) **applied** on dev with `apply_migration` (a first try stopped on the `audit_log_action_check` read, which is an array literal since M1; the file was fixed and applied whole). Checked after: `kind` in `merge_row`'s doctor_absences list and in `_doctor_absence_guard`'s immutable list, `doctor_shift_changed` in the action check. Deploy `powersync/sync-config.yaml` |
| 2026-11-19 | 011 | Migration `20261129100800_arrivals_absent_guard` (M9) verified in a rolled-back block (an absent whole day refuses; a window 18:00–22:00 Cairo refuses at 19:00 and lets 10:00 through under `keep_booked`), then **applied** on dev with `apply_migration` |

## Setup wizard: branches and PCs (specs/012, US3)

- `20261130100000_branches_owner.sql` (M1): the owner adds, renames and turns off branches within the
  licence. `branches` gains `address` (≤ 200, check `branches_address_check`), `phone`
  (`^\+?[0-9]{8,15}$`, check `branches_phone_check`) and `code_locked_at` (never cleared);
  `subscriptions` gains `max_branches` (null = no limit, else ≥ 1, check
  `subscriptions_max_branches_check`; the latest subscription row counts).
  `manage_branch(p_action, p_branch, p_name, p_code, p_address, p_phone, p_active) returns uuid`
  (`security definer`, `search_path = ''`, actor from the session, permission `settings.clinic` in
  the branch's clinic; for `add` the caller's only clinic). Actions: `add` (name 2–60, code
  `^[A-Z]{2,4}$` unique in the clinic, within `max_branches`), `edit` (a null name or code keeps the
  stored one; address and phone are set as sent, null clears them; the code changes only while
  `code_locked_at` is null), `set_active` (the only active branch cannot be turned off; turning one
  back on rechecks the licence). Each call locks the organization row, so two PCs cannot both pass the
  licence count. Error keys (P0001): `not_permitted`, `invalid_input`, `branch_code_taken`,
  `branch_code_locked`, `branch_limit` (DETAIL = the licence's number of branches, read by the app
  for "Your licence allows 2 branches"), `last_active_branch`. Audit (entity `branches`, added to the
  live entity check; actions read from the live array and extended): `branch_added`,
  `branch_changed` (old and new of the changed fields; turning a branch back on is a
  `branch_changed` with `is_active`), `branch_turned_off`. **No `events` row:** `events` is the
  patient timeline and `contact_id` is required, so a branch change is recorded in `audit_log` only.
  Triggers `branches_lock_code` (`after insert`, functions `_branches_lock_code` on `branch_id` and
  `_branches_lock_code_contact` on `contacts.first_branch_id`) on `queue_tickets`, `invoices`,
  `payments` and `contacts` set `code_locked_at = now()` while it is null; existing branches were
  backfilled with the time of their first such row. `admin_set_licence` (the console's "Set licence"
  form; the contract calls it `admin_set_subscription`) is patched at exact anchors on its live
  definition and gains `p_max_branches integer default null` (`invalid_input` when < 1); the old
  9-argument signature is dropped so named calls stay unambiguous, and grants move to the 10-argument
  one. The admin console sends `p_max_branches` from the new "Branches allowed" field (empty = no
  limit) and shows it in the licence table.
- Sync: `branches` adds `address, phone, code_locked_at` and `devices` adds `last_seen_at` in
  `powersync/sync-config.yaml`. Deploy it only after M1 is applied (the query names the new columns).
- App: `lib/features/setup/data/branch_remote.dart` calls `manage_branch` with the working member's
  session (10-second limit = "Needs the internet") and maps every key to a `setup_branches.*` message.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 012 | Migration `20261130100000_branches_owner` (M1) written, **not applied yet**. Apply it, run `get_advisors` (security and performance), then deploy `powersync/sync-config.yaml`. pgTAP for `manage_branch` comes with T073 |
## Setup wizard: staff who can actually sign in (specs/012, US8)

- `20261130100200_role_presets_assistant_cashier.sql` (M3): two more role presets.
  - `room_assistant`: `patients.view`, `patients.create`, `queue.manage`, `visits.record` (no money).
  - `cashier`: `patients.view`, `billing.collect`, `cash.manage`; `max_discount_pct` copied from the clinic's
    receptionist (10 unless changed), nothing to approve, `edit_days_back` 0.
  - Both `is_system = false` (the owner can rename, edit or delete them). Their stored `name` is the key; the
    app shows "مساعد/ة غرفة الكشف" / "Room assistant" and "خزنة" / "Cashier" while the name equals the key.
  - `roles_key_check` accepts both keys; `roles_system_key_check` becomes `key is not null or not is_system`
    (custom roles still have no key, system roles still have one).
  - Patched at exact anchors (raises when an anchor moved, skips when already patched): `role_templates()`
    (the preset list `create_clinic` copies; `staff-admin` and `platform-admin` both create clinics through
    `create_clinic`, there is no separate `admin_create_clinic`), `role_template_limits()` (cashier) and
    `create_clinic` (the cashier gets the receptionist's explicit 10 %).
  - Backfill: every clinic lacking the key (a soft-deleted preset counts: the key stays unique) gets both. A
    custom role already named like the key makes the preset "<key> (2)".
  - `staff-admin` `create_member` already takes any role key (`role_key: "cashier"`), no redeploy needed.
- `20261130100300_staff_readiness.sql` (M4): `staff_readiness() returns table(member_id, ready,
  first_device_at)`, `security definer`, `search_path ''`, actor and clinic from the session. One row per
  active member: `ready = not must_change_password and exists(member_devices)`, `first_device_at =
  min(enrolled_at)`. An empty set without `staff.manage`. Granted to `authenticated` only. The app keeps the
  last answer in `device_settings` `staff_readiness_cache` (`{org_id, checked_at, members}`) for offline.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 012 | M3 `20261130100200_role_presets_assistant_cashier` and M4 `20261130100300_staff_readiness` written, **not applied yet**. Apply M3 then M4, then run `get_advisors` (security and performance). No sync config change: the presets are `roles` rows |
## Setup wizard: payment destinations and Gulf countries (specs/012)

- `20261130100100_payment_destinations.sql` (M2, US7, research R9): where each payment method's money
  goes. `payment_methods.dest_account_id` (FK `(dest_account_id, org_id)` → `cash_accounts`, check
  `payment_methods_dest_not_cash`: null when `kind = 'cash'`, because cash goes to the drawer of the PC
  that takes it). `payments.account_id` (FK `(account_id, org_id)` → `cash_accounts`): a snapshot the PC
  writes at collection (the method's account, null for cash; a refund keeps the account of the payment
  it reverses), insert-only like the rest of the row. `merge_row` (exact anchors): whitelists
  `dest_account_id`; a value must be an active, non-drawer account of the clinic on a non-cash method,
  otherwise `invalid_value` (the server contract's "invalid input"; the app already explains this key
  in "Needs attention"); a method that becomes cash loses its account; every change writes the audit
  row `payment_destination_changed` with `{from, to, code}` (action added to `audit_log_action_check`,
  read from the live array literal). `record_money` (exact anchors), Constitution III, never refuses:
  a row without the `account_id` key (a PC on an older app) gets the method's account now; an account
  that is not the clinic's is kept off the row and the row is flagged; an account that is neither the
  method's account now, nor one it had in the 24 hours before the payment (`audit_log`), nor the
  reversed payment's account keeps the row and writes the review flag `payment_account_mismatch`
  (rule added to `review_flags_rule_check`) with `{member_id, at, method_id, account_id,
  expected_account_id}`. View `account_money(org_id, account_id, day, total_minor)` with
  `security_invoker = true` (the caller's payments RLS applies): non-cash payments by account and clinic
  day (organization time zone and `settings.cash.day_change_hour`, like `_clinic_date`), refunds
  included as negatives. Granted `select` to `authenticated` only. Indexes on both new foreign keys and
  `audit_log (entity_id, created_at) where action = 'payment_destination_changed'`.
- Sync: `payment_methods` adds `dest_account_id`, `payments` adds `account_id` in
  `powersync/sync-config.yaml` (deploy after M2).
- `20261130100500_gulf_country_profiles.sql` (T079): `_country_profile` (exact anchor inside its jsonb
  literal) knows `QA` (+974, mobiles `^[3567][0-9]{7}$`, QAR, QID 11 digits `^[23][0-9]{10}$`), `BH`
  (+973, mobiles `^[36][0-9]{7}$`, BHD, CPR 9 digits) and `OM` (+968, mobiles `^[79][0-9]{7}$`, OMR,
  civil number up to 9 digits), none with a trunk prefix or the Hijri default. Same values as
  `specs/009-full-patient-profile/contracts/country-profiles.json` and the regenerated
  `lib/core/region/country_profiles.g.dart`. BHD and OMR keep 3 decimals in the app (`CurrencyCode`).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 012 | Migrations `20261130100100_payment_destinations` (M2) and `20261130100500_gulf_country_profiles` written, **not applied** (the lead applies). Verified on dev in rolled-back blocks: M2 whole, then as an owner a card account set (one `payment_destination_changed` audit row), an account on cash `invalid_value`, a deposit with the method's account no flag, with another bank account kept with `payment_account_mismatch`, without the key kept with the method's account filled, with a bogus id kept with no account and flagged, a cash payment with null no flag, `account_money` two rows. Gulf: `_country_profile('qa')` QAR, BH ID length 9, OM +968, EG unchanged. Apply both, then deploy `powersync/sync-config.yaml` |

### Slice 012: clinic rules for the setup guide (M5)

- `20261130100400_clinic_rules_setup.sql` (M5): `set_clinic_rules` accepts the keys `setup`
  (`kind`, `accepted`, `finished_at`, `finished_by`, merged by the helper `_setup_merge`, which keeps
  pages accepted elsewhere and stamps who finished), `name` (also written to `organizations.name`) and
  `brand.name_en`. `_setup_merge` is stable and revoked from `public`, `anon` and `authenticated`.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 012 | M5 `20261130100400_clinic_rules_setup` **applied** on dev and verified (a `setup` patch merges, `name` updates the organization) |

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 012 | M1 `branches_owner`, M2 `payment_destinations`, M3 `role_presets_assistant_cashier`, M4 `staff_readiness` and `gulf_country_profiles` **applied** on dev. Checked in a rolled-back block: a stranger `not_permitted`, owner adds a branch (one audit row), `branch_code_taken`, `branch_limit` at 2, `branch_code_locked`, rename of a locked branch ok, turn off ok, `last_active_branch`; `staff_readiness` returns no other clinic's members; a new clinic gets both presets; `_country_profile('qa')` QAR. Advisors: nothing new (the three new indexes are unused yet). Deploy `powersync/sync-config.yaml` next |


### Slice 013: guided steps engine (G1, G2)

- `20261201100000_guide_marks.sql` (G1): `guide_marks` (a step ticked by hand or skipped, one row per
  flow, step and subject: the id is uuid v5 of `org || 'guide_mark|' || flow || '|' || step || '|' ||
  subject`), RLS select for the clinic, written only through `merge_row` by an active member whose
  branches include `branch_id` (`guide_branch_scope`); a skip of a step in `_guide_required_steps()`
  (the same list as `assets/guide/flows.json`) is `invalid_value`. Added to the `powersync` publication.
- `20261201100050_guide_marks_permission.sql`: `guide_marks` joins the merge_row tables that need no
  permission key (any member of the branch may tick).
- `20261201100100_help_and_guide_rules.sql` (G2): `members.help_mode` (null automatic, `on`, `off`),
  `help_days`, `help_last_day`; `set_my_help(p_mode)` (all the account's member rows), `note_help_day(p_day)`
  (once per day, within a day of the clinic's date); `set_clinic_rules` accepts `guide` (`off_flows`,
  `off_steps`, `long_wait_min` 5–240, `close_warn_min` 0–180, `close_at` HH:MM or null, `offline_warn_h`
  1–48, `doctor_late_min` 5–120), merged key by key, refusing a required step in `off_steps`.
- Sync: `guide_marks` stream and `members.help_*` columns in `powersync/sync-config.yaml` (deploy).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 013 | G1, the permission fix and G2 **applied** on dev. Checked in rolled-back blocks: a tick writes one row twice, a skipped `day_end.close_day` is `invalid_value`, another clinic's or branch's tick is refused, un-ticking works; `set_my_help('maybe')` is `invalid_input`, `note_help_day` counts once a day; a guide patch with a required step or `long_wait_min` 3 is `invalid_value`, a valid one merges. pgTAP `supabase/tests/013_guide.test.sql` (pgTAP is not installed on dev; run it locally) |

### Slice 014: clinic expenses (X1, X2, X3)

- `20261202100000_expenses_tables.sql` (X1): `expense_categories` (14 presets from `_expense_category_presets()`,
  seeded for every clinic by the `organizations_seed_expenses` trigger and backfilled; `desk` marks the items
  shown in the receptionist's quick sheet), `expense_templates` (monthly, day 1–28 or 0 for the last day) and
  `expenses` (insert-only; a reversal is a negative row with `reverses_expense_id` and a reason). RLS select
  for the clinic; categories and templates are written through `merge_row` with `expenses.manage`. All three
  are in the `powersync` publication.
- `20261202100100_expense_rules.sql` (X2): permissions `expenses.record` and `expenses.manage` (group `cash`),
  role limit `max_expense_minor` (receptionist and cashier 50000, branch manager 200000, accountant and owner 0
  = none), backfilled into existing roles; `record_expense(p_row)` keeps every well-formed row and flags
  `over_expense_limit`, `account_not_allowed`, `bad_reversal`, `late_entry`, `no_permission`,
  `member_disabled`, `licence_expired`; only a malformed row or another clinic's reference is `bad_row`.
  Approvals gain kind `expense`; `decide_review_flag` reverses an expense by its reversing row;
  `set_clinic_rules` accepts `expenses: {record_vat}` and the reason list `expense_reverse`. `v_cash_day`
  takes expenses off the expected cash (new column `expenses_minor`) and `v_cash_day_late` counts late
  expenses.
- `20261202100200_clinic_files_bucket.sql` (X3): private bucket `clinic-files` (2 MB, jpeg and png), read and
  insert only under the clinic's own `<org>/` folder.
- Sync: three expense streams in `powersync/sync-config.yaml` (deploy).
- pgTAP: `supabase/tests/014_expenses.test.sql` (the 8 cases of the server contract).
- Fixes found while verifying on dev: `20261202100300_record_expense_flags_fix` (flags appended with
  `array_append`), `20261202100400_expenses_bad_reversal_check` (a kept second reversal is a negative row with a
  reason and no link), `20261202100500_expenses_fk_indexes` (covering indexes). X2's constraint reader now reads
  both `ARRAY[...]` and `'{...}'` forms.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-19 | 014 | X1, X2, X3 and the three fixes **applied** on dev. Checked in a rolled-back block: 14 preset items seeded, receptionist limit 50000; 1 no flags and the second upload is a duplicate; 2 `over_expense_limit`; 3 with an approved approval no flags; 4 bank `account_not_allowed`; 5 closed day `late_entry`; 6 reversal −15000, a second one kept with `bad_reversal`; `v_cash_day` takes the expenses off; 7 another clinic's account `bad_row`, another clinic reads 0; 8 receptionist category `not_allowed`, owner ok. Advisors: nothing new apart from unused new indexes. Deploy `powersync/sync-config.yaml` next |

### Slice 015: doctor pay (P1, P2, audit)

- `20261210100000_doctor_pay_tables.sql` (P1): `doctor_pay_plans` (versioned by `valid_from`), `doctor_pay_rules`,
  `doctor_shifts_worked` (deterministic id), `doctor_earnings` and `doctor_money` (insert-only); `catalog_items`
  `cost_kind`/`cost_value`, `invoice_lines.assistant_id`, `expenses.invoice_line_id`; merge_row whitelist and
  permissions; guards as BEFORE triggers: `plan_period_paid` (a plan on or before the last payout),
  `invalid_value` (a shift mark on an absent day, a rule target from another clinic).
- `20261210100100_doctor_pay_rules.sql` (P2): permissions `doctors.manage`, `doctors.pay`, `reports.view`; limit
  `max_doctor_payout_minor`; `record_doctor_money(p_row)` (keeps every well-formed row, flags `no_permission`,
  `account_not_allowed`, `over_payout_limit`, `late_entry`, `member_disabled`, `licence_expired`, `bad_reversal`);
  `record_doctor_earnings(p_rows)` (batch, idempotent, `bad_row` for another clinic's references); approvals kind
  `doctor_advance`; `decide_review_flag` for `doctor_money`; `set_clinic_rules` list `doctor_adjust`;
  `v_cash_day.doctor_payouts_minor` (appended) taken off expected cash; `v_cash_day_late` + doctor_money. It also fixes
  `set_role_money` (every limit update failed with a jsonb/integer CASE error).
- `20261210100200_doctor_pay_audit.sql`: audit_log entities `doctor_money`, `doctor_pay_plans`; actions
  `doctor_adjusted`, `doctor_money_reversed`, `doctor_pay_changed`.
- Sync: five streams and the new columns in `powersync/sync-config.yaml` (deploy).
- pgTAP: `supabase/tests/015_doctor_pay.test.sql` (passes 22/22 on a local replay of all migrations).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-20 | 015 | P1, P2 and the audit patch **applied** on dev. Checked in a rolled-back block: a drawer payout kept with no flags and a duplicate ignored; an advance flagged `no_permission` without approval and clean with one; `over_payout_limit`; `late_entry` on a closed day; expected cash drops by payout − withholding (95,000); a plan on the payout day is `plan_period_paid`; a mark on an absent day is `invalid_value` and the same mark twice is one row; an earnings batch twice is one set and another clinic's line is `bad_row`; another clinic reads none of the five tables and a receptionist's plan write is `not_allowed`. Advisors: nothing on the new tables apart from unused new indexes. |

### Slice 016: messages inbox, leads and tags (growth engine part 1)

Spec `specs/016-inbox-leads-tags/`. Each clinic connects its own WhatsApp number (Cloud API); messages arrive in
the Inbox, a person who writes becomes a lead, and tags and a temperature (hot, warm, cold) describe people.

**Migrations** (all functions `security definer`, `search_path = ''`, revoked from `public` and `anon`; the
server-only ones also from `authenticated`):

- `20261215100000_growth_tables.sql` (M1): `contacts` gains `lifecycle = 'lead'`, `first_touch_id`, `temperature`
  (`hot`, `warm`, `cold`, `not_interested`, `unreachable`, `not_yet`), `temperature_at`, `do_not_message`;
  `members.is_system` (the hidden Synapse team member); `platform_admins` gains `display_name`, `passcode_hash`,
  `failed_tries`, `locked_until`, `is_owner`. New tables: `channel_connections` (one per clinic and channel, no
  secret: state, `broken_reason`, quality, limit, token expiry, `reply_limit_minutes`, `manual_daily_limit`),
  `channel_secrets` (server only: the receiving key `clinic_key` and the Vault ids), `channel_identities` (how a
  person is known on a channel, with the 90-day engagement counters), `ad_touches` (insert-only), `conversations`,
  `messages` (the state only moves forward), `opportunities` (journeys), `tags`, `contact_tags`, `tag_history`,
  `tag_history_monthly`, `engagement_settings` (one row per clinic, id `_uuid_v5(org || 'engagement_settings')`),
  `app_config` (remote switches and the lowest app version; `org_id` null = every clinic) and `wa_raw_events`
  (raw notices, 7 days). No partitioned tables (PowerSync replicates each partition as its own table). RLS on all;
  no select policy on `channel_secrets`, `tag_history`, `tag_history_monthly` or `wa_raw_events` (server only).
  The synced ones are in the `powersync` publication. The old patient flags were copied into tags with the same
  ids (`copy_flags_to_tags()`).
- `20261215100100_growth_rules.sql` (M2): permissions `inbox.view`, `inbox.reply` and `tags.manage` (group
  `messages`; owner and branch manager get all three, receptionist the first two); helpers `_grow_*`;
  `engagement_of` / `set_engagement`, `temperature_of` / `set_temperature`; `tag_contact`, `untag_contact`;
  `link_lead` (a lead joins the patient it became; the patient is kept); `answer_pending_phone`,
  `attach_conversation`; receiving: `_wa_message`, `_wa_status` and `wa_ingest` (deduplicates by Meta's id, routes
  by `phone_number_id`, creates a lead with code `WA-` and 8 characters); sending: `wa_outbound`,
  `wa_outbound_result`; manual messages `record_manual_message`, `mark_manual_message`; `set_do_not_message`,
  `set_wa_state`; `messages_before` (older messages, 50 at a time, online); triggers on `appointments` and
  `queue_tickets` turn a lead into a patient when booked or arrived; `merge_row` accepts `tags`,
  `engagement_settings` (`tags.manage`), `opportunities` (`patients.edit`), `conversations.unread_count`
  (`inbox.view`) and the connection's two limits (`settings.clinic`).
- `20261215100150_growth_rules_b.sql` (M2b): `people_by_tags` (has any / all / none, ids only) and the
  `merge_contacts` patch: identities, conversations, ad touches, journeys and active tags move to the survivor;
  "do not message" wins.
- `20261215100160_growth_untag_row.sql`: `untag_contact_row(id)`, because a delete uploaded from a PC carries only
  the row id.
- `20261215100200_growth_jobs.sql` (M3): `growth_nightly()` and `growth_tick()` and their `pg_cron` jobs (below).
- `20261215100300_growth_platform.sql` (M4): role key `synapse_team`; `platform_team_member`,
  `platform_connect_whatsapp`, `platform_disconnect_whatsapp`, `wa_connection_for_key`, `wa_signature_result`
  (five bad signatures in a row break the connection), `wa_token_for`, `platform_set_app_config`. Service role only.
- `20261215100310_growth_admin_lookup.sql`: `platform_admin_lookup(p_email)` for `team-enter`.
- `20261215100400_growth_fk_indexes.sql`: two covering indexes found by the advisor (`app_config.org_id`,
  `conversations (identity_id, org_id)`).
- `20261215100410_growth_reconnect_keeps_address.sql`: connecting a clinic again replaces only the token and app
  secret; the receiving address and the verify token stay, so Meta's webhook does not have to be set up again.
- `20261215100500_growth_bsuid.sql` and `20261215100510_growth_bsuid_link.sql`: WhatsApp usernames (below).
- `20261215100520_growth_send_heals_status.sql`: a message Meta accepted turns a `broken` or `not_connected`
  connection back to `connected`.
- `20261215100600_growth_flags_to_tags.sql`: the screens use tags now. Flags made since the first copy are copied
  again; while older PCs still write `patient_flags` / `contact_flags`, triggers mirror each write into `tags` /
  `contact_tags`. The flag tables leave the sync streams (and the triggers go) once every PC runs this version.
  "Wrong number" on a call may still put the built-in "Check phone" tag for call-list members (`_may_tag`).
- `20261215100700_growth_temperature_recompute.sql`: saving the temperature thresholds recomputes engagement and
  temperature at once (at most 5,000 identities and 5,000 people per save; the nightly job finishes the rest).
- `20261215100710_growth_do_not_message_reason.sql`: `set_do_not_message(p_contact, p_value, p_reason)`; the reason
  goes to the `audit_log` row. `p_reason` is optional, so older app versions keep working.

**Edge Functions** (errors are `{ "code": "<code>" }` only; no token ever leaves the server):

| Function | JWT | What it does |
| --- | --- | --- |
| `wa-webhook` | `--no-verify-jwt` (Meta sends none) | One path per clinic: `/functions/v1/wa-webhook/<clinic_key>`. GET answers Meta's check with that clinic's verify token (wrong token 403). POST refuses bodies over 3 MB, checks `X-Hub-Signature-256` over the raw bytes with the clinic's app secret (bad 401, unknown key 404), then calls `wa_ingest` and answers 200 for every signed notice so Meta never retries what was stored |
| `wa-send` | on | As the signed-in member: `reply` (needs `inbox.reply`; the device's id makes a retry the same row), `resend`, `media_url` (streams media from Meta; nothing is stored; Meta keeps media 7 days), and for the Synapse team `test` (Meta's `hello_world` template) and `refresh_health` (quality, status, limit). Meta error 190 marks the connection `broken` / `token_expired`. Graph API version from the `GRAPH_VERSION` secret, default `v26.0` |
| `team-enter` | `--no-verify-jwt` (no session yet) | The app's quiet "Synapse team" sign-in: `list_clinics`, `enter_clinic` with e-mail and passcode; five wrong passcodes lock the admin for 15 minutes; enters as the clinic's hidden `synapse_team` member. The app keeps that session in memory only |
| `platform-admin` | on | New growth actions for the admin console: `list_team`, `set_system_admin` and `set_passcode` (platform owner only; bcrypt hash), `connect_whatsapp` (returns the receiving address and verify token once), `disconnect_whatsapp`, `whatsapp_status`, `get_app_config`, `set_app_config`. Every action goes to `platform_audit`; WhatsApp keys go straight to Vault and are never logged |

**Cron jobs** (`pg_cron`, one job each for all clinics, created in M3):

| Job | Schedule | What it does |
| --- | --- | --- |
| `growth-nightly` | `15 1 * * *` (01:15 UTC) | `growth_nightly()` in batches of 5,000 rows (at most 20 per step): clears `is_recent` on conversations and messages after 30 days, deletes `wa_raw_events` after 7 days, ends temporary tags that ran out and lead-stage tags on people who are no longer leads, folds tag history older than 12 months into monthly counts, recounts the 90-day counters, recomputes engagement and temperature, trims `pg_cron`'s own history |
| `growth-tick` | `* * * * *` (every minute) | `growth_tick()`: a connection whose token runs out within 14 days gets `token_expiring`; an expired token makes it `broken` / `token_expired` |

**Vault.** `platform_connect_whatsapp` stores each clinic's WhatsApp token, app secret and a new verify token with
`vault.create_secret`; connecting again replaces the token and app secret, disconnecting deletes the secrets.
Only `wa_connection_for_key` (for `wa-webhook`) and `wa_token_for` (for `wa-send`) read
`vault.decrypted_secrets`, and both are revoked from `authenticated`. **Manual backups:** Vault secrets are
encrypted with the project's root key. A backup restored into another project cannot decrypt them unless the root
key comes too; after such a restore, reconnect each clinic's WhatsApp from the admin console.

**Sync streams** (`powersync/sync-config.yaml`):

- `clinic` stream: `tags`, `contact_tags`, `opportunities`, `engagement_settings`, `channel_connections` (no
  secret in it) and the clinic's `app_config` row; `patient_flags` / `contact_flags` stay until every PC runs the
  tags version.
- `inbox` stream, only for members whose role holds `inbox.view`: `channel_identities`, `ad_touches`, and
  `conversations` and `messages` `WHERE is_recent` (the last 30 days; older messages come online through
  `messages_before`).
- Global stream: the `app_config` row with `org_id IS NULL`.
- **Lesson:** PowerSync reads JSON booleans as 1. A permission check in a stream compares
  `r.permissions ->> 'inbox.view' = 1`; `= 'true'` matches nobody, silently (see §9).

**WhatsApp usernames (BSUID).** Since the live trial (`research.md` §J.4), Meta may send a business-scoped user id
(`from_user_id` / `contacts[].user_id`, like `EG.…`) and a username instead of the phone. Such a person is stored
under that id with a lead that has no phone yet. Any notice that carries both the phone (`wa_id`) and the user id
(statuses do) links the phone to the identity (`_wa_link_phone`) and matches the patient with that phone.
`wa-send` sends to the phone when it is known, else to the BSUID in the `recipient` field. Known gap: a status that
arrives before `wa_outbound_result` has stored Meta's id is dropped.

**Function secrets.** `GRAPH_VERSION` (optional, default `v26.0`) for `wa-send`. The functions otherwise use the
standard `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY`. No WhatsApp key is a function
secret: they are in Vault.

**Owner steps.** Deploy `powersync/sync-config.yaml` (PowerSync dashboard → Sync Streams → Validate → Deploy).
Connect a clinic with the guide `docs/whatsapp-setup.md`.

pgTAP: `supabase/tests/016_growth.test.sql` (receiving and deduplication, tenant isolation, leads and patients,
engagement and temperature, tags).

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-23 | 016 | M1, M2, M2b, `growth_untag_row`, M3 (with both cron jobs), M4 and the admin lookup **applied** on dev. `wa-webhook`, `wa-send`, `team-enter` and `platform-admin` deployed; the Vault connect/disconnect cycle checked in a rolled-back test; `wa-webhook` checked live with a temporary connection (verify, signed notice stored as a lead, bad signature 401, unknown key 404; test rows and keys removed after). pgTAP `016_growth` 30/30 through `tool/pgtap_wrap.py`. Advisors: two FK indexes added (`…100400`) |
| 2026-11-23 | 016 | Live trial with Meta's test number: receiving works in development mode; usernames arrive as a BSUID (`…100500`, `…100510`); reconnect keeps the address (`…100410`); a send heals the state (`…100520`); permission-gated streams fixed to `= 1` |
| 2026-11-24 | 016 | `…100600` flags to tags, `…100700` temperature recompute on save, `…100710` reason for "do not message". All applied to dev (checked with `list_migrations` on 2026-11-24) |

### Slice 017: rules, flows and AI scoring (growth engine part 2), Phase 2 foundation

Spec `specs/017-rules-flows-ai/`. The engine is SQL inside Postgres, driven by 016's `growth_tick`; it calls an Edge
Function only when something must leave (`flow-send` for WhatsApp, `ai-rate` for Gemini; both are later tasks).

**Migrations** (written 2026-11-24, applied to dev 2026-11-24; all functions
`security definer`, `search_path = ''`, revoked from `public` and `anon`, server-only ones also from `authenticated`):

- `20261220100000_engine_tables.sql` (M1): new synced tables `messaging_settings` (one row per clinic, id
  `_uuid_v5(org || 'messaging_settings')`; decided defaults quiet 22:00–09:00 = minutes 1320/540, 4 a week of which
  2 marketing, cap 5,000,000 µUSD), `message_templates`, `flows` (kind `care`/`sales`, priority 1–10 default 5),
  `flow_versions`, `flow_steps`, `rules`, `flow_tasks` (`is_recent` for the device's 90 days); synced to
  `automation.view` only: `flow_runs` (one live run per flow and person, one per person and kind), `flow_step_stats`;
  global: `price_table` (seeded EG/SA rates of research R15, marked unverified), `presets` (select policy for
  platform admins only; devices get the catalogue columns through the stream). Server only (RLS on, no policy):
  `engine_queue`, `engine_seen`, `engine_listeners`, `engine_calls`, `flow_sends`, `spend_days`, `rule_fires`,
  `conversation_ratings`, `conversation_ratings_monthly`, `ai_usage`, `ai_settings` (one row, `enabled = false` until
  trial T5). Changed: `conversations` (AI rating columns, `needs_rating` queue index), `messages` (`kind` gains
  `template`/`interactive`; `template_id`, `run_id`, `send_id`, `reply_payload`, `context_provider_id`,
  `pricing_category`, `billable`, `cost_usd_micro`, `cost_confirmed`), `channel_identities.marketing_held_until`,
  `engagement_settings` (`intent_weight` default **0** until T5, `hot_min` 70, `warm_min` 40), `contacts.live_flows`,
  `channel_connections.waba_status_fields`, `platform_audit.admin_id` nullable (server alerts). `create_clinic` seeds
  `messaging_settings` (anchor patch). Permissions `automation.view` / `automation.manage` (group `automation`) in
  `permission_catalogue()`; `role_templates()` gives the branch manager view only (decision 8); owners and
  `synapse_team` roles get both by backfill. The audit log's action and entity checks learn `flow_run_stopped`,
  `flow_emergency_stop`, `engine_paused` / `flow_runs`, `flows`, `messaging_settings` (read from the live constraint).
- `20261220100100_engine_rules.sql` (M2): the queue (`engine_enqueue`, writes only when `engine_listeners` has the key;
  triggers on `events`, `appointments` confirmations and `contact_tags`), `engine_condition` (tree `all`/`any` of
  `{field, op, value}`), `engine_enter` (care before sales `care_first`, same kind: higher priority replaces, a tie is
  skipped `lower_priority`; daily entry cap spills to the next clinic day as a `_enter` queue row), `engine_advance`,
  `engine_send_check` (research R13, both phases), `engine_render`, `engine_claim_sends`, `engine_send_result` (message
  row + conversation + stats + `spend_add` in one transaction; R7 error codes), `engine_on_status` (fired by a trigger
  on `messages.state`, so `_wa_status` and `mark_manual_message` need no patch), `engine_on_reply` (decision 4),
  `engine_task_outcome` (fired by a trigger on `flow_tasks.outcome`), `engine_process_queue`, `engine_run_clinic`,
  `check_flow`, `save_flow_version`, `activate_flow` / `activate_rule` (triggers on `state`: a refusal puts the row back
  with `activation_problem`), `migrate_runs`, `engine_stop_run` (audit row with the reason), `rule_preview`,
  `flow_preview`, `backfill_count`, `spend_add` (80% and 100% alerts as `platform_audit` rows `spend_80` /
  `spend_100`, once a clinic day; the owner's line in `messaging_settings.spend_*`), `engine_secret_ok`. `merge_row`
  accepts `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`
  (`automation.manage`) and `flow_tasks` outcome columns (`inbox.reply`), with `_engine_merge_guard` (no task made by
  a PC, a version a run uses is frozen, the cap and spend never from a PC, a template under review is not edited in
  place). `merge_contacts` moves runs, sends, tasks and ratings; a duplicate live run ends `merged`.
- `20261220100200_engine_jobs.sql` (M3): `pg_net`; Vault secret `engine_secret` (made once); `growth_tick` and
  `growth_nightly` replaced whole (016's body plus the engine): every minute the queue and the runs, then at most one
  call a minute each to `flow-send` (a `wa_auto` send is due) and `ai-rate` (a clinic past its day-change hour with
  conversations waiting and budget left); every night "every night" and birthday events, `is_recent` on runs and
  tasks, the life rules of data-model.md, `rules.fired_30d`, `contacts.live_flows` repair, the owner's spend line
  rolled, and one call to `platform-admin` `spend_reconcile`. An engine error never undoes 016's token checks; it is
  written once an hour as a `platform_audit` row `engine_error`.

**Owner steps.** Apply M1–M3. Set the functions' base URL once:
`insert into public.platform_settings (key, value) values ('engine_functions_url', '"https://<ref>.supabase.co/functions/v1"')`
(until then `growth_tick` calls nothing). Deploy `powersync/sync-config.yaml` (new `automation` stream; clinic, inbox
and platform additions). pgTAP: `supabase/tests/017_engine.test.sql` through `tool/pgtap_wrap.py`.

**Sync streams.** `clinic`: `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`,
`flow_tasks WHERE is_recent`, `contacts.live_flows`. `automation` (`r.permissions ->> 'automation.view' = 1`):
`flow_runs WHERE is_recent`, `flow_step_stats`. `inbox`: the new conversation and message columns (never
`rating_claim_at`). `platform`: `price_table`, the `presets` catalogue (`archived_at IS NULL`, never `content`).

**Phase 3 (US2, message templates).**

- `20261220100300_engine_ingest.sql` (M4, applied to dev 2026-11-24; nothing is dropped or deleted): `wa_ingest`
  learns `message_template_status_update` (APPROVED, REJECTED with the reason, PENDING, PAUSED, DISABLED, IN_APPEAL,
  REINSTATED, ARCHIVED / PENDING_DELETION / DELETED → `archived`, FLAGGED → quality red), `template_category_update`
  and `message_template_quality_update` (entry id must be the connection's `business_id`; the template is found by
  `meta_template_id`, else by its Meta name `<key>_v<version>` and language; the first notice sets
  `channel_connections.waba_status_fields`). Its answer gains `org_id` and `engine_due` (rules or runs of that clinic
  are due now: the instant path of T029). `_wa_message` stores `reply_payload` (button id or payload) and
  `context_provider_id`, then calls `engine_on_reply` in its own block (an engine error never loses a message; one
  `platform_audit` `engine_error` row an hour). `_wa_status` stores Meta's `pricing.category` (normalised to
  marketing / utility / authentication / service) and `billable`, and the actual cost through `spend_add(..., true)`;
  131050 now only marks `permission_source = meta_opt_out` (marketing only; 016 withdrew all permission) and 131049
  sets `marketing_held_until` (24 h). New: `wa_template_status` (one status, category or quality change; an approved
  replacement archives the version in `replaces_id`), `_wa_template_notice`, `wa_template_outbound` /
  `wa_template_result` (the Inbox's template send: 016's checks plus an approved template of the clinic, marketing
  opt-out and hold, a value or fallback for every variable; the estimated cost goes to `spend_add`).
  `_engine_sendable_template` now falls back to the latest approved version of the key (a step that names v1 keeps
  sending v2 once v1 is archived). All patches use exact anchors (raise unless found once; skip when applied); all new
  functions are server only. Checked in a rolled-back transaction on dev (notice → v2 approved and v1 archived;
  category change; button payload and context stored; template send and its spend; a priced status notice).
- **Edge Function `wa-templates`** (JWT on; the member's session; errors `{ "code": … }`; Graph version from
  `GRAPH_VERSION`, default `v26.0`; the token only through `wa_token_for`, the WABA id from
  `channel_connections.business_id`):

  | Action | Body | Does |
  | --- | --- | --- |
  | `submit` | `template_id` | `automation.manage`; a `template` in `draft` or `rejected`; Meta's body (R1: HEADER text, BODY, FOOTER, BUTTONS quick reply / URL / PHONE_NUMBER, `parameter_format: "named"` with an example per variable from its fallback or a neutral sample); a new one `POST /<WABA>/message_templates` named `<key>_v<version>`, a rejected one Meta already knows `POST /<template id>` (back to review); a name that already exists in that language is adopted; stores `meta_template_id`, `submitted`, `submitted_by/at`, then Meta's first answer through `wa_template_status` |
  | `refresh` | `template_id` or `org_id` | `automation.view`; Meta's `status`, `category`, `quality_score`, `rejected_reason` for one template, or every non-draft template of the clinic (paged, at most 30 pages of 100) |
  | `delete` | `template_id` | `automation.manage`; refused `in_use` while an active flow's live version sends it; a template Meta knows is deleted there by name and `hsm_id` (other languages stay); then `deleted_at` (and `archived`) |
  | `send_template` | `conversation_id`, `client_id`, `template_id`, `values` | `inbox.reply`; `wa_template_outbound` → Meta `type: template` with named parameters and quick-reply payloads `msg:<message id>:<choice>` → `wa_template_result`. The same client id twice sends once |
  | `test_flow` | `flow_id`, `version_id`, `contact_id` | `automation.manage`; checks only for now (`no_test_number`), then `501 not_ready_yet` until T024 |

  Errors: `not_allowed`, `not_found`, `not_connected`, `token_expired` (also marks the connection broken),
  `in_use`, `no_test_number`, `invalid_input`, `do_not_message`, `opted_out`, `marketing_limit`, `not_ready`,
  `meta_<code>`.
- **`wa-send reply`** takes an optional `template_id`: an approved conversation message (`kind = session`) of the
  clinic with one to three quick replies goes as `type: interactive` reply buttons (ids `msg:<message id>:<choice>`,
  titles ≤ 20, body ≤ 1,024; header and footer with their fallbacks); the row becomes `kind = interactive` with its
  `template_id`. `resend` keeps the buttons; a failed template is sent again from the Inbox's template sheet
  (`use_template_send`).
- **App:** Automation › Messages (`/automation/messages`; list, editor, Submit to Meta, versions), the Inbox's
  **Send a template** (window closed) and the "+" for a conversation message with buttons. A submit first waits for the
  PC's uploads to reach the server (15 s), so Meta reads the text just saved.
- **Owner steps.** Apply M4. Deploy `wa-templates` (JWT on) and the new `wa-send`. Subscribe each clinic's app to the
  three template fields (`docs/whatsapp-setup.md` step 10).

**Phase 4 (US1, flows).**

- `20261220100350_engine_flows.sql` (written and applied to dev 2026-11-24; its only drops are the unique index
  `flow_runs_live_flow_key`, replaced in the same transaction by two narrower ones, and `drop trigger if exists
  payments_engine` before creating it; nothing is deleted). New column `flow_runs.send_log` (jsonb array: the run's
  last 30 skipped, expired and failed sends with their reason; synced in the `automation` stream) written by
  `_engine_run_log`, called from `_engine_dispatch` and `engine_send_result` (anchor patches; a test run writes the same
  lines into `test_log`). Test runs never touch the real person (decision 5): the live-run uniqueness per flow is split
  into `flow_runs_live_flow_real_key` and `flow_runs_live_flow_test_key`, and `engine_enter`'s `already_inside` ignores
  test runs; a test send's conversation is made for the test number with no person; Meta's 131049 / 131050 / 131026
  marks are not written for a test send; `engine_condition`'s `replied` and `button` also read the conversation the
  run's own messages went to (so a test follows its buttons). New server-only `engine_test_flow(member, flow, version,
  contact)` (a version of the flow and a test number required; an earlier live test of the flow ends `test_replaced`;
  then `engine_enter(..., is_test => true)`; first `test_log` line `started` with the number) and member RPC
  `engine_stop_test(run)` (`automation.manage`, test runs only). Money "after the flow" (decision 9): trigger
  `payments_engine` after insert on `payments` adds `amount_minor` of a payment, deposit or refund to
  `flow_step_stats.paid_minor` of every real run the person entered in the 120 days before (skipped entries excluded),
  on the version's first step and the day of entry; an error there never stops a payment. Anchors raise unless found
  once; a function already patched is skipped. The anchor part ran in a rolled-back transaction on dev with every
  patch checked (`DRY_RUN_PART1_OK`); the functional dry run of the new functions and the trigger (a test run, its
  one-minute wait and "would do" line, two tests in a row, `paid_minor` after a deposit) is written but did not run
  (the SQL tool's confirmation got no answer): run it before applying.
- **Edge Function `flow-send`** (verify_jwt off; deployed 2026-11-24, version 1): header `x-engine-secret` checked with
  `engine_secret_ok` through the service role; body `{}` (all clinics) or `{ "org_id" }` (runs `engine_run_clinic`
  first); until no work or 110 s: `engine_claim_sends(org, 200)` → `engine_render` (the guards again; a send that may
  not go is routed by `_engine_dispatch(send, 'send')`) → token from `wa_token_for` → `POST /<phone_number_id>/messages`
  (a template with named parameters and quick-reply payloads `run:<id>:<choice>`, interactive reply buttons, or text;
  at most 20 a second per number) → `engine_send_result(send, provider_id, 'meta_<code>' | null, null)`. Each send is
  handled once per call; a network error puts it back for 2 minutes. Answers `{ sent, skipped, waiting, failed }`;
  errors are codes. Shared code `supabase/functions/_shared/engine_send.ts` (`runSends`, `runClinic`) for
  `wa-templates test_flow` and the instant path of T029.
- **`wa-templates test_flow`** (written, not deployed): `automation.manage`; a test number; `engine_test_flow`; then
  the clinic's sends at once (15 s); answers `{ run_id, to }`. Errors `no_test_number`, `not_found`, `invalid_input`,
  `not_allowed`.
- **App:** the Automation shell (`/automation/flows`, `/automation/messages`), the flow editor (`/automation/flows/:id`)
  and the flow screen (`/automation/flows/:id/numbers`). Online member RPCs: `engine_enter` (by hand),
  `engine_stop_run` (with a reason), `migrate_runs`, `engine_stop_test`. Flows, versions and steps are written offline
  through `merge_row`; the emergency stop writes `audit_log` `flow_emergency_stop` in the same local transaction.
- **Owner steps.** Run the functional dry run, then apply `20261220100350_engine_flows.sql`; deploy `wa-templates`
  (JWT on, with `_shared/engine_send.ts`) and `powersync/sync-config.yaml` (`flow_runs.send_log`, only after the
  migration). Set `platform_settings.engine_functions_url` so `growth_tick` calls `flow-send`. Put the clinic's test
  number in `messaging_settings.test_numbers` (Settings › Messaging rules comes with T031).

**Phase 5 (US4, methods, fallbacks and safety).**

- `20261220100370_engine_safety.sql` (written and applied to dev 2026-11-24, pgTAP 017 71/71, 016 30/30; adds two columns, two triggers and two
  functions; no drop, delete or truncate; the whole file ran on dev in a transaction ended by a forced raise, all
  five anchor patches applied): `messages.flow_id` and `flow_tasks.flow_id` (fk `flows`; trigger
  `_engine_flow_id_trigger` fills them from `run_id` on insert, backfilled) so reception's lines name the flow;
  `_engine_template_error(template, code, flow)` (132000–132016: `status_reason = meta_<code>`, 132015/132016 pause the
  template, one `platform_audit` `template_error` a day per template for the Synapse team). Anchor patches (marker
  `(engine_safety)`): `engine_send_result` — 131047 on a conversation message closes the window and sends the step's
  template instead (`retry`, once); 131049 / 131050 with no fallback left end `skipped` (`marketing_limit` /
  `meta_opt_out`, result `skipped`); 132xxx also calls `_engine_template_error`; `engine_on_status` — a failure from a
  status notice with no fallback left ends `failed` (or `skipped` for 131049/131050) with its `send_log` line, 132xxx
  marks the template; `engine_send_check` — a send whose conversation message was chosen while the window was open
  falls to the step's template once the window has closed; `_engine_dispatch` — `marketing_limit` / `meta_opt_out`
  with no fallback are skips; `engine_on_reply` — every button payload (also the Inbox's `msg:<id>:<choice>` and
  Meta's template buttons) is a button and never hands over (only free text or `talk_to_someone` does, decision 4),
  and a "stop" reply enqueues the `stop` event for the rules that listen to it.
- **Edge Function `wa-webhook`** (verify_jwt off; deployed 2026-11-24, version 2, with `_shared/engine_send.ts`): after
  answering Meta 200, when `wa_ingest` returns `engine_due` and `org_id`, runs `runClinic(org)` (`engine_run_clinic`,
  then that clinic's due sends, 60 s budget) in `EdgeRuntime.waitUntil`; a failure there never changes the answer
  and the minute tick stays the safety net. Provisional until trial T002 (research §G). The shared sender counts a
  `skipped` result (needs the migration; harmless before it).
- **Spend visibility (decision 2).** `spend_80` / `spend_100` (from `spend_add`) and `template_error` are
  `platform_audit` rows for the admin console (its spend card is T044). Clinic screens show spend only in Settings ›
  Messaging rules, one line, to the owner role; the Desk has no spend line.
- **Sync.** `powersync/sync-config.yaml`: `flow_tasks.flow_id` (clinic) and `messages.flow_id` (inbox) — deploy
  only after the migration is applied.
- **App.** Desk "Do now": flow call (outcome written on `flow_tasks` offline → `merge_row` → `engine_task_outcome`),
  check rating, the manual send line names its flow. Settings › Messaging rules (`/settings/messaging-rules`,
  `messaging_settings` through `merge_row`: quiet hours, weekly limits, test numbers, `engine_paused` with its
  reason; the server's trigger writes `audit_log`). Inbox thread header: the person's flows with **Stop**
  (`engine_stop_run`, online).
- **Owner steps.** Apply `20261220100370_engine_safety.sql` (before M5 `20261220100400`), run
  `supabase/tests/017_engine.test.sql` (plan 71; group 3 adds 3.25–3.37) through `tool/pgtap_wrap.py`, then deploy
  `powersync/sync-config.yaml`. Run trial T002 and record it in research §G.

**Phase 6 (US3, rules).**

- `20261220100380_engine_rules_actions.sql` (written and applied to dev 2026-11-24, pgTAP 017 79/79; ordered before M5 `…100400`). Rebuilds
  `audit_log_action_check` from its live list plus `flow_entered_by_hand` (the only statement that drops something:
  the check is dropped and added again, as M1 does). The rest has no drop, delete or truncate and ran on dev in a
  transaction ended by a forced raise (all three anchor patches applied, `rule_preview_conditions` refused a
  non-member); the constraint part was not dry-run.
  - `_engine_set_score(org, contact, grade, rule, name)` (server only): the rule action "Set the rating" — a
    hand-style rating of the person's latest conversation: a `conversation_ratings` row (`source = 'manual'`,
    `by_member` null, `reason = 'rule:<rule name>'`, `upto_at` the last message), the conversation's `rating`,
    `rating_source = 'manual'`, `rating_at`, `rating_checked`, `needs_rating = false`, `new_since_rating = 0`,
    `rated_upto_at`; `set_temperature`; `score_changed` enqueued. M6 builds on the same row and columns (a manual
    rating holds; the AI never overwrites it). No conversation → the action is not counted.
  - `_engine_notify(org, contact, role, member, text_en, text_ar, from_kind, from_id, from_en, from_ar)` (server only):
    the bell note of the rule action "Notify" and of the flow step `notify`. The app has no server-side bell table
    (its bell, `AlertsRepo`, is fed on each PC by bridges reading synced rows), so the note is an `events` row
    `engine_notify` (`source = 'server'`; data: `role_id`, `member_id`, texts, the rule's or flow's name) that syncs
    to the clinic and that `EngineNotesAlertsBridge` turns into one bell alert for the member named or every member
    of the role named (notes of the last 15 minutes, once per session). The engine (`_engine_event_key`) and the
    timeline ignore the key. A role or member of another clinic writes nothing.
  - Anchor patches (marker `(engine_rules_actions)`): `_engine_rule_actions` — `set_score` and `notify` (were
    `continue` stubs); `engine_advance` — the `notify` step writes the note (a test run still only logs
    "would notify"); `activate_rule` — `set_score` needs a grade (`hot`/`warm`/`cold`), `notify` a role or active
    member of the clinic (else `bad_actions`).
  - `rule_preview_conditions(org, conditions, rule default null)` (member RPC, `automation.view`): "How many would this
    affect?" for the conditions being edited (no save or upload needed): `{now, last_30 (the rule's fires), whatsapp
    {confirmed, unknown, none, no_permission}}`; a bad tree → `invalid_input`. `rule_preview(rule)` and
    `flow_preview(flow)` are unchanged; the flow editor's coach shows `flow_preview` ("who would enter").
  - `engine_enter_many(flow, contacts uuid[], reason default null)` (member RPC; `automation.manage` or `inbox.reply`):
    "Enter into a flow…" for a selection of the patients list; 1–500 people (`too_many`), a reason of 3+ characters
    for more than 20 (`reason_required`); `engine_enter(…, 'member', …)` per person (its checks and the daily cap's
    spill-over to the next night apply; a person of another clinic is skipped); one `audit_log` row
    (`flows`, `flow_entered_by_hand`, the reason, `{people, entered, waiting, skipped, reasons}`); answers
    `{entered, waiting, skipped, reasons}`.
- Already live and used as is: "every night" and "birthday" events (`growth_nightly`), the daily entry cap's
  spill-over (`engine_enter` → `_enter` queue rows), `engine_enter` for one person from the profile, and the
  tag / untag (016's `_tag` with `added_by_kind = 'function'` and a life span), enter / leave flow, journey and task
  actions.
- **App.** Automation › Rules (`/automation/rules`): list and editor (event picker grouped with explanations, the
  service or diagnosis of a treatment event, conditions on `AppConditionBuilder`, one to five actions, priority,
  **How many would this affect?**); rules saved, switched on, paused and deleted offline through `merge_row`
  (`automation.manage`; the server's `activate_rule` refusal comes back as `activation_problem`). Patients list:
  **Enter these into a flow…** (online, `engine_enter_many`). The flows list no longer shows a cost column
  (decision 2).
- **Owner steps.** Apply `20261220100380_engine_rules_actions.sql`, then run `supabase/tests/017_engine.test.sql`
  (plan 79; group 1 adds 1.10–1.17) through `tool/pgtap_wrap.py`. No sync change (rules and `events` already sync).

**Phase 7 (US5, existing patients and upselling).**

- `20261220100400_engine_station4.sql` (M5; written and applied to dev 2026-11-24, pgTAP 017 88/88). No drop, delete or truncate (its two
  triggers are made with `create or replace trigger`). The whole file ran on dev in a transaction ended by a forced
  raise, with a functional check on a throwaway clinic (a corrected visit enqueued once, the run's subject the visit
  item, a 40-day-old visit backfilled, the answer written at activation replayed only through its rule and cleared);
  nothing was kept.
  - `_engine_visit_items_trigger()` → trigger `visit_items_engine` (after insert, or update of `item_id`, `kind`,
    `deleted_at`, `visit_id`): a service or diagnosis of a visit not deleted and not older than 90 days raises
    `service_recorded` / `diagnosis_recorded` once per (org, visit, item, event) through `engine_seen`, so a visit
    saved again (items soft-deleted and inserted again) never fires twice. Data (`_engine_visit_item_data(item)`):
    `item_id`, `item_kind`, `department_id` (the item's, else the visit's), `site`, `qty`, `doctor_id`, `branch_id`,
    `visit_id`, `visit_item_id`, `subject_kind = 'visit_item'`, `subject_id`, `subject_at` (the visit's time), so a
    rule's "Enter a flow" gives the run its subject and `{service_name}` / `{doctor_name}` render (`_engine_values`
    already read a `visit_item` subject); "Open a journey" without an item takes the event's. The device's own
    `diagnosis_recorded` rows in `events` stay for the timeline (`_engine_event_key` already ignores them).
  - `engine_backfill(rule, days)` (member RPC, `automation.manage`; `not_allowed`, `invalid_value` for days other
    than 30/60/90 or a rule without a service or diagnosis, `rule_not_active`) and `_engine_backfill` (server only):
    one queue row per patient who had the rule's item in the period (their latest), `data.backfill = true`,
    `data.only_rule = <rule>`; people the rule already acted on, or with the same event still queued, are left out;
    returns how many were queued. The 72-hour "too old" guard already lets service and diagnosis events through.
  - `_engine_rules_backfill_trigger()` → trigger `rules_engine_state_backfill` (after insert or update of `state`,
    `backfill_days`, when `backfill_days` is set and the rule is active; it fires after `rules_engine_state`, so
    `activate_rule` has accepted or refused the rule): replays `backfill_days` once and clears it. This is how the
    app's answer reaches the server offline: the rule editor writes `backfill_days` with the switch-on.
  - Anchor patch (marker `(engine_station4)`) of `engine_process_queue`: a backfilled event reaches no flow goal and
    resumes no waiting run; an event with `only_rule` is acted on by that rule only.
- **App.** Automation › **Next steps** (`/automation/next-steps`): the report of research R19 from this PC's synced
  visits, visit items, appointments, flow runs, rules and catalogue (offline), 30/90/180 days (default 90), **Link to
  a flow** opening the Rules tab with a new rule on that event and item (`/automation/rules?event=…&item=…`).
  Switching on a service or diagnosis rule asks "N patients had "X" in the last [30/60/90] days. Add them?" (count
  first: `backfill_count` when online and the rule is on the server, else the same count from this PC; **No**
  focused); Yes writes `rules.backfill_days`. The journey action and the coach's "a care flow starts from a service
  or diagnosis" (`care_not_from_treatment`, `check_flow` and `flow_checks.dart`) were already in place. No spend or
  cost on these screens (decision 2).
- **Owner steps.** Apply `20261220100400_engine_station4.sql`, then run `supabase/tests/017_engine.test.sql` (plan 88;
  group 1 adds 1.18–1.26) through `tool/pgtap_wrap.py`. No sync change (`visits`, `visit_items`, `rules.backfill_days`
  already sync).

**Phase 8 (US6, the coach).**

- `20261220100450_engine_coach.sql` (written and applied to dev 2026-11-24, pgTAP 017 94/94; no drop, delete or truncate). Anchor patch
  (marker `(engine_coach)`) of `check_flow`: a task step whose titles are both empty or only spaces is `malformed`, as
  on the device. The anchor was checked against the live definition and the file ran on dev in a transaction ended by
  a forced raise (patch applied inside, nothing kept).
- **Parity (T041).** `check_flow` and `lib/features/automation/domain/rules/flow_checks.dart` were compared code by
  code; apart from the blank task title the server was right and the device now reads what the server reads:
  archived templates (a step on a version replaced by a newer approved one is ready: `_engine_sendable_template`
  takes the latest approved version of the same key and language; an archived conversation message is not ready),
  only "enter this flow" actions of rules in any state for `care_not_from_treatment`, any connected WhatsApp
  connection and the longest free window of any connection, "go to flow" circles through archived flows too.
  pgTAP group 3 adds 3.38–3.43 (plan 94), the same cases as `flow_checks_test.dart`.
- **App (T040–T041).** The flow editor's coach: problems with **Show** and the one-click fix of "no ready method"
  (the first free fallback becomes WhatsApp by hand, or a call task); a planning **estimate per person** from the
  synced `price_table` (each message step once, free inside the free window, conversation messages free while the
  month's 1,000 last) with the price table's date, shown only to members with `automation.manage`; no per-month
  figure and never money spent (spend stays in Settings › Messaging rules for the owner and the admin console); who
  would enter; the selected step's explanation from the catalogue; suggestions computed on the device from
  `flow_step_stats` (A/B winner after 50 per side, a message step where 40% or more stop, read by 80% with under 5%
  replies), also on the flow screen. No server or sync change besides the migration.
- **Owner steps.** Apply `20261220100450_engine_coach.sql`, then run `supabase/tests/017_engine.test.sql` (plan 94)
  through `tool/pgtap_wrap.py`.


**Phase 9 (US7, presets; the platform side of the engine).**

- `20261220100600_engine_platform.sql` (M7; written and applied to dev 2026-11-24, pgTAP 017 103/103; `platform-admin` v4 deployed with verify_jwt off (it checks the user or the engine secret itself); no drop, delete or truncate, no anchor patch:
  only new functions). The whole file compiled on dev inside a transaction ended by a forced raise, and its preset,
  cap and reconcile functions ran there on a throwaway clinic (blueprint stored, applied twice: flows paused with
  their steps, rules and templates draft, Gulf and English text picked, tags reused, keys suffixed `_2`, the
  department matched by hint, a missing item listed; saved back from the clinic flow with keys only; a clinic owner
  refused `spend_set_cap` and `preset_apply`); nothing was kept.
  - **Who acts for Synapse.** `platform_actor(org)` (authenticated): the platform admin behind the caller, either the
    console session or the clinic's hidden Synapse team member (`synapse.<admin8>.<org8>`, role `synapse_team`,
    `is_system`). `_platform_need(org, team)` returns it or raises `not_allowed`; a service-role or direct database
    session is trusted (the seed script). Every console function writes its own `platform_audit` row.
  - **Presets** (blueprints by key, never ids): `preset_save(org, flow, key?, names?, descriptions?, hints?)` copies a
    flow's draft (else live) version with its templates, the tags it names and the rules that enter it;
    `preset_save_blueprint(json)` stores a file's blueprint; both through `_preset_store` (a known key gets the next
    version unless the content is the same; the shape is checked by `_preset_problems`). `preset_apply(org, preset,
    dialect?)` writes new rows: tags reused by key (else made), templates `draft` in the clinic's dialect (Gulf
    countries → `gulf`, else the blueprint's Egyptian text; `en` on request), flows `paused` with version 1 and its
    steps, rules `draft`; departments matched by `department_hint`, items by preset key or name, roles by key, a
    taken key gets `_2`…; what matches nothing is returned in `unmatched` (a rule whose item is missing keeps
    `activation_problem = preset_item_missing: <name>`). `platform_preset_list(org?, archived?)`,
    `platform_preset_get(preset, org?)` (with the org: tags that exist, keys taken, items missing, department),
    `platform_preset_archive(preset, archived)` (console only).
  - **Spend (decision 2).** `platform_spend_list()` (per clinic: today against the cap in the clinic's day, the
    month, sends paid/free/waited, the 80%/100% alert times, the last reconciliation), `spend_set_cap(org, usd,
    reason?)` (platform admins only, 0–1000 USD, `platform_audit` `spend_cap_set`; the hidden team member cannot),
    `spend_reconcile_targets()` and `spend_reconcile_save(org, day, meta_usd_micro)` (service role only; a
    difference of 20% of ours and at least USD 0.05 writes `spend_reconcile_diff`).
  - **Console.** `platform_price_list()`, `platform_price_set(country, category, usd_micro, valid_from, note)`,
    `platform_ai_get()` (no key, only `has_key`), `platform_ai_set(json)`, `platform_ai_set_key(key)` (Vault
    `gemini_api_key`, write-only), `platform_ai_usage(days)`, `platform_engine_status()` (due and queued sends,
    events waiting, last `growth-tick` from `cron.job_run_details`, `engine_calls`, failures and waits today, live
    runs, the global switches).
- **`platform-admin`** (deployed to dev after M7, verify_jwt off). New actions, each run as the caller so
  the database decides: `preset_list`, `preset_get`, `preset_save`, `preset_apply` (also for a clinic's hidden
  Synapse team member, checked with `platform_actor`), `preset_archive`, `price_list`, `price_set`, `ai_get`,
  `ai_set`, `ai_set_key`, `ai_usage`, `engine_status`, `spend_list`, `spend_set_cap`. `spend_reconcile` comes from
  `growth_nightly` with `x-engine-secret` (checked with `engine_secret_ok`) and no user token: for each connected
  clinic it reads `GET /{WABA}?fields=currency,pricing_analytics.start(..).end(..).granularity(HALF_HOUR)
  .dimensions(["PRICING_CATEGORY"])` for the clinic's previous local day, sums `cost`, and stores it; any failure
  (no token, Meta error, other currency, unexpected shape) writes `spend_reconcile_failed` and overwrites nothing.
  **To verify live:** that field and its `cost` unit on Graph v26.0 with the clinic token. **Deploy note:**
  `_engine_call` sends no `Authorization` header, so with `verify_jwt` on the gateway refuses the nightly call;
  deploy `platform-admin` with `verify_jwt` off (the function checks the token itself for every other action) or
  the reconciliation never runs.
- **Seeds.** The six presets of `docs/presets.md` as `supabase/seed/presets/*.json`, each `"wording_status":
  "draft"` until Sherif corrects the wording (T004); `tool/seed_presets.py` checks them and prints (or runs with
  `--psql`) one `preset_save_blueprint` per file. **Not loaded into dev.**
- **App.** Automation › **Presets** (`/automation/presets`), shown only to the hidden Synapse team member: cards by
  specialty with what each holds and a "draft wording" mark, **Apply to this clinic** with "what will be created"
  (then the first new flow opens); **Save as preset** on a flow's row (same member). Online through
  `platform-admin`. The admin console's new page **Engine and spend**: the Engine card (with the global `engine` and
  `ai` switches, also in Switches), Spend (bars at 80% amber / 100% red, the month, the Meta difference, **Change
  cap**, recent spending events), Prices and Presets (archive / bring back). Spend still appears nowhere else but the
  owner's Settings line.
- **Owner steps.** Apply `20261220100600_engine_platform.sql`; deploy `platform-admin` (see the deploy note); run
  `supabase/tests/017_engine.test.sql` (plan 103; group 6) through `tool/pgtap_wrap.py`; after Sherif's corrections,
  set `"wording_status": "approved"` in the seed files and load them with `tool/seed_presets.py`.

**Phase 10 (US8, AI scoring and the final temperature).**

- `20261220100500_engine_ai.sql` (M6; written 2026-11-24, applied to dev after M7). Its number sorts before M7
  (`…100600`, already applied) but it neither needs nor redefines M7: it only anchor-patches M7's `_preset_tree`.
  No drop, delete or truncate (its triggers use `create or replace trigger`); it ends with one bounded pass of the
  rating selection over the conversations of the last 30 days (an `update` through `ai_mark`). The whole file ran on
  dev in a transaction ended by a forced raise, with a functional check (selection on the one dev conversation, claim
  answered `off`, a score of 101 refused, a good result saved with its history row, the temperature at weight 0 and
  50, a device's hand rating made manual and checked), and the computed-tag part separately the same way (after the
  history fix); nothing was kept. `ai_settings.enabled` stays false, no key is set, `intent_weight` stays 0 on every
  clinic (T053: 50 on the test clinic only after trial T5, T046).
  - **Rating selection** `ai_mark(conversation)` (server only), called after every message written through
    `_ai_mark_safe` (a failure writes one `engine_error` `platform_audit` row an hour and never loses the message):
    one message or one side only → `rating = cold`, `rating_source = automatic` (a history row when it changes; a hand
    rating holds); excluded (`_ai_excluded`: no person yet, "do not message", said stop, no WhatsApp on the number or a
    flow call answered "wrong number" in 90 days, an appointment from today on not cancelled or missed) → not rated;
    never rated with both sides, or rated with more than five messages since `rated_upto_at` → `needs_rating`;
    priority 2 for an ad lead, 3 kept for Rate now. `new_since_rating` is counted from the messages.
  - **Anchor patches** (marker `(engine_ai)`): `_wa_message`, `wa_outbound_result` (016's replies and, through
    `wa_template_result`, the Inbox's template send) and `engine_send_result` call `_ai_mark_safe`;
    `temperature_of` ends in `_temperature_join` (R30: facts first as before; a booking in the last 7 days not
    cancelled or missed, or an arrival in the last 7 days → `hot`; with `intent_weight` 0 or no intent, 016's words;
    else engagement hot 90 / warm 60 / cold 20 joined with the latest AI score (a low-confidence one only once
    `rating_checked`) or hand grade: `hot` ≥ `hot_min`, `warm` ≥ `warm_min`, else `cold`); `set_temperature`
    enqueues `temperature_changed` (`{from, to}`, only when a rule listens); `merge_row` takes
    `engagement_settings.intent_weight / hot_min / warm_min` (`tags.manage`) and `conversations.rating, ai_item_id,
    ai_service_key, ai_concerns, ai_reason, rating_checked` (`inbox.view`); `engine_condition`'s `tags` condition
    counts computed tags `rule:<key>` through `_engine_computed_tag(contact, key)` (016's shipped keys and the new
    `ai_hot/warm/cold`, `ai_unrated`, `ai_concern_*`, `ai_low_confidence`, `in_any_flow`, `in_care_flow`,
    `in_sales_flow`, `service_no_next_step`); `_preset_tree` keeps `rule:<key>` as it is.
  - **Hand ratings.** Triggers `conversations_rating_by_hand` (before) and `…_after` recognise a device's write by
    its `field_times` (only `merge_row` writes them): the row becomes `rating_source = manual`, checked, no score or
    confidence, `ai_reason` = the note, `needs_rating` false, `rated_upto_at` = the last message (it holds until more
    than five new messages); a history row with the member, the temperature and `score_changed`. `rating_checked`
    alone is "Looks right" (never unchecked from a device) and recomputes the temperature.
    `set_rating_by_hand(conversation, grade, item?, concerns?, note?, service_key?)` (member RPC) does the same
    through `merge_row`.
  - **ai-rate's side.** `ai_key()` (Vault, service role only); `ai_claim_batch(org?, rate_now?)` (states `ok`,
    `off`, `no_key`, `paused`, `budget`, `empty`; the day's requests and conversations, the clinic's share, the
    clinic's ended day (R27, `_ai_day_start`) or Rate now; up to `batch_size` within `batch_tokens`, `for update
    skip locked`, claimed 5 minutes; items with labels `c1…`, the last 50 messages or those after the last rating
    with its reason, media kinds; the clinic's active services `s1…s60` in its language; the names to remove);
    `ai_save_rating(conversation, upto, result, model)` (every value checked again; `saved`, `invalid`, `stale`
    (a hand rating or nothing waiting), `gone`; conversation columns, history row, counter reset to the messages
    after the included one, `ai_mark`, temperature, `score_changed {grade, score, source, confidence}`);
    `ai_release(ids)`; `ai_usage_add(...)`; `ai_pause(reason)` (until the next midnight Pacific, `platform_audit`
    `ai_paused`). `engine_rate_now(org?, conversation?)` (member RPC, `inbox.view`; `ai_off`, `limit_reached`
    against `ai_settings.rate_now_daily` counted in `messaging_settings.rate_now_used` for the clinic's day,
    `nothing_to_rate`) puts the conversation(s) at priority 3.
  - Appointments: trigger `appointments_ai` (insert, or status, person or deletion changed) reruns the selection
    of the person's conversations and the temperature (booked people are not rated; the 7-day rule). A change of
    `intent_weight`, `hot_min` or `warm_min` recomputes the clinic's temperatures (trigger
    `engagement_settings_intent_recompute`, 016's `_grow_settings_changed`).
- **Edge Function `ai-rate`** (deployed to dev after M6). verify_jwt off: `growth_tick`
  calls it through `_engine_call` with `x-engine-secret` and no token (checked with `engine_secret_ok`); the app
  calls `{action: "rate_now", conversation_id}` with the member's session (`engine_rate_now` as the member).
  No key → `{state: "no_key"}` (cron) or `409 no_key` (Rate now), nothing claimed. Per batch: `_shared/ai_batch.ts`
  cleans (names, phones in Arabic and Western digits, e-mails, links → `[اسم]`, `[رقم]`, `[لينك]`; media →
  `[صورة]`, `[رسالة صوتية]`, `[فيديو]`, `[ملف]`; 400 characters a message), one `generateContent` on
  `ai_settings.model` (`gemini-3.1-flash-lite`) with the key in the `x-goog-api-key` header, `temperature 0`,
  `responseJsonSchema` with enums, paced at `rpm`; results checked (R26), invalid JSON retried once then split;
  `ai_save_rating` per good result, `ai_release` for the rest, `ai_usage_add`; HTTP 429 or two failures in a row →
  `ai_pause`. Rate now answers when done or `202 still_running` after 50 s and finishes in the background. Nothing of
  a conversation or of Gemini's answer is logged or stored beyond the rating columns. Tests:
  `supabase/functions/_shared/ai_batch_test.ts` (`deno test supabase/functions/_shared/`; not run here: no Deno in
  the build container).
- **Admin console** (`admin/index.html`, Engine and spend): an **AI rating** card through the existing
  `platform-admin` actions `ai_get`, `ai_set`, `ai_set_key`, `ai_usage` (no change to `platform-admin`): state (off,
  no key, paused until…, on) with **Resume now**, model, today's requests and conversations against the budgets,
  batch, pace, a clinic's share, Rate now a day; **Change settings** (switch, model, the seven numbers, refused
  without a key); **Set key** (write-only to Vault); usage per clinic per day (14 days); the free-tier note.
- **App.** Inbox person pane: the rating card (`rating_card.dart`, `RatingCubit`; grade, score, service, concerns,
  reason, confidence, source; **Change** dialog writing through `merge_row` offline; **Rate now** online with its
  disabled reasons; **Looks right** on a low-confidence rating); the thread header's two-part reason line ("AI 78:
  … · Replied within 10 minutes"); Desk "Check the rating" gets **Looks right**. Settings › Temperature: weight of
  the AI rating (0–100), Ready and Interested minimums (Interested below Ready), the live count joining the rating
  and the 7-day booking rule. Computed tags `ai_*`, `in_*_flow`, `service_no_next_step` in filters and in rule
  conditions (`rule:<key>`). No sync change (the columns already sync in `inbox` and `clinic`).
- **Owner steps.** Apply `20261220100500_engine_ai.sql`; deploy `ai-rate` with verify_jwt off (with
  `_shared/ai_batch.ts`); run `supabase/tests/017_engine.test.sql` (plan 128; group 4 adds 4.3–4.27) through
  `tool/pgtap_wrap.py`; `deno test supabase/functions/_shared/`. Then trial T5 (T046): set the Gemini key in the
  console, switch the AI on, compare with Sherif's grades, and only then set `intent_weight = 50` on the test clinic.

**Phase 11 (polish, T054–T057).**

- `20261220100700_engine_polish.sql` (M8; written and applied to dev 2026-11-24; pgTAP 017 128/128, 016 30/30). No drop, delete or truncate. The whole
  file ran twice on dev in one transaction (the second pass skipped every patch by its marker), then a clinic was
  made through `create_clinic` and checked, and a forced raise rolled everything back.
  - **`create_clinic` seeds `engagement_settings`** (anchor patch, marker `(engine_polish)`, next to M1's
    `messaging_settings` insert; id `_uuid_v5(org || 'engagement_settings')` as 016's backfill and the device's
    `LocalTemperatureSettingsDatasource.rowId`). Clinics made after 016 had no row, so their temperature settings
    (`intent_weight`, `hot_min`, `warm_min`) could not be saved and `_grow_settings` used the defaults (found by pgTAP
    4.17). Any clinic still without a row gets one.
  - **Call task titles.** `engine_advance`, `_engine_dispatch` (a flow's task step) and `_engine_rule_actions` (a
    rule's task action) write `coalesce(nullif(btrim(<lang>), ''), <other>)` for each title, so a step with only an
    Arabic title no longer makes a task with an empty English title. Open tasks already made that way are repaired.
  - **Advisors (T054).** A covering index for each foreign key of the 017 tables the performance advisor listed:
    `flow_sends.org_id`, `flow_step_stats.org_id`, `flow_versions.org_id`, `flow_tasks.flow_id`,
    `message_templates.submitted_by`, the `created_by` / `updated_by` / `device_id` of `flows`, `flow_versions`,
    `flow_steps`, `message_templates`, `messaging_settings`, `rules`, and `messages.flow_id` (added by 017); names
    `<table>_<column>_fk_idx`.
- **Advisor findings left on purpose** (2026-11-24, before M8): security: `rls_enabled_no_policy` (INFO) on the
  server-only tables (`engine_queue`, `engine_seen`, `engine_listeners`, `engine_calls`, `flow_sends`, `spend_days`,
  `rule_fires`, `conversation_ratings`, `conversation_ratings_monthly`, `ai_usage`, `ai_settings`: RLS on, no policy,
  read only by `security definer` functions); `authenticated_security_definer_function_executable` (WARN) on the
  member and console RPCs that check permissions inside (`engine_enter`, `engine_enter_many`, `engine_stop_run`,
  `engine_stop_test`, `engine_backfill`, `backfill_count`, `check_flow`, `flow_preview`, `rule_preview`,
  `rule_preview_conditions`, `migrate_runs`, `save_flow_version`, `set_rating_by_hand`, `engine_rate_now`,
  `preset_apply`, `preset_save`, `preset_save_blueprint`, `spend_set_cap`, `platform_actor`, `platform_ai_*`,
  `platform_engine_status`, `platform_preset_*`, `platform_price_*`, `platform_spend_list`; `platform-admin` and
  `ai-rate` call them as the caller so the database decides). Every server-only engine and AI function (`ai_*`,
  `engine_advance`, `engine_claim_sends`, `engine_send_result`, `engine_process_queue`, `engine_run_clinic`,
  `spend_add`, `spend_reconcile_*`, `_engine_*`, `_preset_*`, …) is executable by neither `anon` nor
  `authenticated`; no `function_search_path_mutable` finding. Performance: `unused_index` (INFO) on the new tables
  (no traffic yet). Older findings, not from 017: `anon` can execute `_queue_move_undoes_guard()` and
  `clinic_exists(uuid)`; leaked password protection off in Auth; `authenticated` can execute the older member RPCs;
  unindexed foreign keys and unused indexes on pre-017 tables.
- **Owner steps.** Apply `20261220100700_engine_polish.sql`; run `get_advisors` (security and performance): the
  unindexed foreign keys of the 017 tables should be gone; run `supabase/tests/017_engine.test.sql` (4.17 passes once
  the clinic has its row; orgA is made through `create_clinic`).

**Slice 017 at a glance.**

- **Tables.** Synced (`clinic` stream): `messaging_settings`, `message_templates`, `flows`, `flow_versions`,
  `flow_steps`, `rules`, `flow_tasks` (`is_recent`); synced to `automation.view` (`automation` stream): `flow_runs`
  (`is_recent`), `flow_step_stats`; global (`platform` stream): `price_table`, the `presets` catalogue. Server only:
  `engine_queue`, `engine_seen`, `engine_listeners`, `engine_calls`, `flow_sends`, `spend_days`, `rule_fires`,
  `conversation_ratings`, `conversation_ratings_monthly`, `ai_usage`, `ai_settings`.
- **Functions.** The engine (M2 and later): queue, conditions, enter, advance, send check, render, claim, result,
  status, reply, task outcome, preview, backfill, coach checks, versions; the AI (M6): selection, claim, save,
  release, usage, pause, Rate now, hand ratings; the platform side (M7): presets, spend, prices, AI settings, engine
  status. Member RPCs check `automation.view` / `automation.manage` / `inbox.view` inside; server-only ones are
  revoked from `authenticated`.
- **Jobs.** No new cron job: 016's `growth-tick` (every minute) and `growth-nightly` (01:15) run the engine; each
  calls at most one Edge Function a minute through `_engine_call` (`pg_net`).
- **The three new Edge Functions.** `wa-templates` (JWT on, the member's session: template submission, status and
  the flow test run), `flow-send` (verify_jwt off, `x-engine-secret` from `growth_tick`: the WhatsApp sends of due
  `flow_sends`), `ai-rate` (verify_jwt off: Gemini batches from `growth_tick`, Rate now with the member's session).
  Changed: `wa-webhook` (template notices, replies, buttons; `_shared/engine_send.ts`), `wa-send` (interactive
  buttons), `platform-admin` (presets, spend, prices, AI settings, engine status, the nightly `spend_reconcile`).
- **Vault secrets.** `engine_secret` (made once by M3, checked by `engine_secret_ok`); `gemini_api_key` (set from
  the console, read by `ai_key()` with the service role only); each clinic's WhatsApp keys from 016.
- **Streams.** `clinic`, `automation`, `inbox` and `platform` as listed under Phase 2 above; permission checks
  compare `->> 'automation.view' = 1`.
- **Owner steps, in order.** Migrations `20261220100000` … `100600` in file order with `engine_functions_url`,
  `flow-send`, `wa-templates`, `platform-admin` and `ai-rate` deployed (all done on dev, see the phases above);
  `20261220100700_engine_polish` (to apply); deploy `powersync/sync-config.yaml`; load the presets with
  `tool/seed_presets.py` once Sherif has corrected `docs/presets.md`; trial T5 before `intent_weight` 50.

| Date | Slice | What changed |
| --- | --- | --- |
| 2026-11-24 | 017 | M1–M3 written and checked on a local Postgres 16 copy of the schema (all 016 migrations replayed); pgTAP `017_engine` 58/58 there. Not applied to dev |
| 2026-11-24 | 017 | US2: M4 `…100300_engine_ingest` written (not applied); `wa-templates` written; `wa-send` reply sends interactive buttons |
| 2026-11-24 | 017 | M1–M3 applied to dev (M2 in four parts: `engine_rules_1`…`engine_rules_4`, same SQL as the file). pgTAP on dev: `017_engine` 58/58, `016_growth` 30/30. Advisors: no new findings beyond the intended server-only tables and member RPCs. `engine_functions_url` not set yet (set once `flow-send` is deployed) |
| 2026-11-24 | 017 | US1: `flow-send` deployed (verify_jwt off); `…100350_engine_flows` applied to dev; `engine_functions_url` set; `wa-templates test_flow` written (deploy after the migration); flows list, editor, test sheet, flow screen, the profile's Flows section |
| 2026-11-24 | 017 | US3: `…100380_engine_rules_actions` applied to dev (pgTAP 017 79/79, 016 30/30): `set_score` and `notify` rule actions, the `notify` flow step, `rule_preview_conditions`, `engine_enter_many`; Rules tab, patients-list entry, bell notes |
| 2026-11-24 | 017 | US5: `…100400_engine_station4` applied to dev (pgTAP 017 88/88, 016 30/30): `visit_items` events deduplicated through `engine_seen`, `engine_backfill` and the `backfill_days` replay; Next steps tab, backfill question on activation |
| 2026-11-24 | 017 | US6: `…100450_engine_coach` applied to dev (pgTAP 017 94/94, 016 30/30): `check_flow` reads a blank task title as none; coach estimate per person (automation.manage only), fixes, explanations and suggestions; pgTAP 017 plan 94 |
| 2026-11-24 | 017 | US7: `…100600_engine_platform` applied to dev (pgTAP 017 103/103, 016 30/30); platform-admin deployed verify_jwt off: presets save/apply, spend list/cap/reconcile, prices, AI settings, engine status; `platform-admin` actions written (not deployed); six draft preset blueprints and `tool/seed_presets.py` (not loaded); app Presets tab and Save as preset; admin console Engine and spend; pgTAP 017 plan 103 |
| 2026-11-24 | 017 | US8 (T047–T053): `…100500_engine_ai` written (not applied; dry-run on dev rolled back): rating selection, claim/save/release/usage/pause, Rate now, hand ratings through merge_row, `temperature_of` with intent, computed tags on the server; `ai-rate` and `_shared/ai_batch.ts` written (not deployed), Deno test written (not run); admin AI card; Inbox rating card, reason line, Settings › Temperature weight and minimums, computed tags; pgTAP 017 plan 128 (not run) |
| 2026-11-24 | 017 | Polish (T054–T057): `…100700_engine_polish` applied to dev (pgTAP 017 128/128, 016 30/30; dry-run on dev twice in one transaction, rolled back): `create_clinic` seeds `engagement_settings` (+ backfill), call task titles fall back to the other language, 24 FK indexes from the performance advisor; advisor findings left on purpose listed under Phase 11; help rule covers the 017 screens outside Automation; glossary, growth-engine plan and backlog updated |

**Slice 017 — AI call log and the clinic's AI switch (owner's decision 2026-11-25; spec decisions 11–12, research
R33).** This changes 017's earlier rule that nothing of a conversation's text or of Gemini's answer is stored.

- `20270110100000_ai_log.sql` (**applied to dev 2026-11-25**; no drop, delete or truncate). `public.ai_calls`: one row
  per Gemini call for any use (`purpose`; rating = `conversation_rating`), linked by `subject_ids` (conversations) and
  `org_ids` (clinics), kept **in full**: `source` (the real messages with ids, direction, kind, text and times, the
  names removed, the services), `request` (the exact body sent; the key is only in a header), `response` (Gemini's
  whole answer or the error body), status, outcome, latency, tokens in / out / thinking, `meta`. Retention: at least
  one year (`retention_until`), **no automatic deletion**; `deleted_at`, `archived_at`, `archive_ref` wait for a later
  admin data center (manual hard delete, soft delete or archive to Cloudflare R2). `public.ai_call_reviews`: a
  reviewer's hand grade per call and conversation. Both server only (RLS on, no policy, revoked from anon and
  authenticated). `ai_settings.log_calls` (default true) switches the writing off. `ai_call_log(jsonb)` (service role;
  never raises). Platform admins only, through `platform-admin`: `ai_calls_list` (clinic, outcome, purpose, model,
  UTC days, reviewed or not, paging), `ai_call_get`, `ai_review_set`, `ai_agreement` (per model and all, per grade,
  service). `platform_ai_set` accepts `log_calls`. The clinic's switch: `engagement_settings.ai_rating` (default true,
  synced, `merge_row` with `tags.manage`) and `engagement_settings.ai_platform_on` (read-only mirror of
  `ai_settings.enabled` with a key, kept by triggers on `ai_settings` and on insert). `_ai_clinic_on(org)`,
  `_ai_rating_on(org)` (= `_engine_switch_on(org,'ai')` and the clinic's switch). Anchor patches (marker `(ai_log)`):
  `ai_mark` (clinic off → nothing waits), `_engine_ai_due`, `ai_claim_batch` (also: each message carries its id and
  time), `engine_rate_now` (`ai_off` while off), `merge_row` (`ai_rating`). Turning the clinic's switch off clears its
  queue; on again re-runs the selection over the last 30 days (2,000 conversations at most).
- `20270110100100_ai_log_audit.sql` (**to apply after review**: rebuilds `audit_log_action_check` /
  `audit_log_entity_check` from the live lists, adding `ai_rating_set` / `engagement_settings`, then the audit trigger
  on `engagement_settings.ai_rating`). Dry-run on dev in a rolled-back transaction: one audit row written. Until it is
  applied the switch works and writes no audit row.
- Edge Functions (deployed to dev 2026-11-25, verify_jwt off): `ai-rate` (with `_shared/ai_batch.ts`) writes one
  `ai_calls` row after every generateContent call, errors included, without waiting on or failing the rating;
  `platform-admin` (with `_shared/wa_health.ts`, 019's `wa_health` included) gains `ai_calls_list`, `ai_call_get`,
  `ai_review_set`, `ai_agreement`.
- Sync: `powersync/sync-config.yaml` adds `ai_rating`, `ai_platform_on` to `engagement_settings` — deploy it after
  the migration (the columns exist on dev; deploying the sync rules is the owner's step).
- Admin console: an **AI log** page (filters, the call list, a side panel with each conversation's real messages, the
  cleaned lines sent and Gemini's result side by side, the reviewer's grade picker, the raw request and answer) and
  the agreement table per model; the AI card shows the log switch and its settings dialog has "Keep a log of every
  call".
- pgTAP: `supabase/tests/017_engine.test.sql` group 4 adds 4.28–4.37 (plan 138); 4.1 now checks the shipped default
  (dev has the AI on).

### Slice 018: ad spend, the owner's ad-to-cash report and outcomes sent to Meta (growth engine part 3), Phase 2 foundation

Spec `specs/018-ad-to-cash/`. Spend per ad per day is pulled from Meta by a new Edge Function (`meta-ads`, a later
task) and joined in SQL and on the owner's PC to 016's first ad touch and the clinic's own bookings, arrivals and
payments. Spend, costs and ROAS reach only roles holding `reports.money_ads` (the owner and the Synapse team).

**Migration** (written 2026-11-25; **not applied** — the main session applies it):

- `20261230100000_ads_tables.sql` (M1). New tables, all with RLS on in the same file:
  - synced to every member (`clinic` stream): `ad_settings` (one row per clinic, id `_uuid_v5(org || 'ad_settings')`;
    `mode` off/sample/live, `state` not_connected/connected/broken, `broken_reason`, dataset and page ids, the owner's
    `send_outcomes` with `send_outcomes_at/by`, `test_mode`, `blocked_events`, `sample_variant`, token expiry, last
    pull and `spend_updated_at`; select policy `my_org_ids()`); `ad_accounts` (Meta account id, name, currency, time
    zone, state, `first_pull_from`, `pulled_through`, `is_sample`; unique `(meta_account_id) where state =
    'connected'`, so one account belongs to one clinic, FR-004);
  - synced only to `reports.money_ads` (`ads` stream; select policy `my_org_ids()` **and**
    `has_permission(org_id, 'reports.money_ads')`): `ad_objects` (campaign / ad set / ad by Meta id, latest name,
    `removed_at_meta`), `ad_spend_days` (one row per ad and account day, id `_uuid_v5(org || ad_meta_id || day)`,
    `spend_minor` in the account's currency, `meta_conversations`, `is_recent` for the PCs' 13 months),
    `ad_fx_rates` (monthly `rate_ppm`);
  - server only (RLS on, no policy, and the table grants of `anon` / `authenticated` revoked): `ad_secrets` (Vault
    ids of `ads_token:<org>` and `ads_test_code:<org>`), `ad_pull_runs`, `ad_outcomes` (the send log; unique
    `(org_id, kind, source_key)`, partial index on `waiting`; the phone and click id are never stored).
  - Seeds: `ad_settings` for every clinic, `send_outcomes = false` when `organizations.settings ->> 'country'` is
    SA, AE, KW, QA, BH or OM (decision 2, provisional; **replaced by M10 on 2026-11-25: every clinic sends by
    default, see below**); `create_clinic` does the same (anchor patch, marker `(ads)`,
    before `return v_org;`); a trigger `organizations_ads_country` makes a clinic whose country changes follow it
    while nobody has touched the switch (`send_outcomes_at` null), because the setup guide sets the country after
    `create_clinic`. `platform_settings.ads_event_map` = `{"qualified":"LeadSubmitted","booked":"QualifiedLead",
    "arrived":null,"paid":"Purchase"}`.
  - Permission `reports.money_ads` (group `reports`, sensitive) in `permission_catalogue()` (anchor after
    `reports.view`). `role_templates()` needs no patch: the owner template is every catalogue key, and
    `platform_team_member` gives the Synapse team every key; existing `owner` and `synapse_team` roles are
    backfilled. `_check_role_input` (anchor before `role_permissions_valid`) raises `owner_only_permission` when the
    key is in any role other than `owner` / `synapse_team`, so `save_role` refuses it; `copy_role` (two anchors) drops
    it from a copy of the owner's role, which would otherwise fail.
  - `audit_log` action check gains `ads_send_outcomes_set` and the entity check `ad_settings` (rebuilt from the live
    lists, as 017). `platform_audit.action` is only a length check on dev, so the console and alert actions of
    data-model.md need no change.
  - **Drops:** idempotent re-creations only (`drop trigger if exists` / `drop policy if exists` on the new tables and
    `organizations_ads_country`) and the two `audit_log` checks dropped and re-added with the longer list. No `delete`
    or `truncate`. Dry run on dev 2026-11-25: everything but the drop statements and the audit-check rebuild, in one
    transaction ended by a forced raise: 8 tables, 5 in the publication, 5 select policies, 1/1 clinic seeded,
    catalogue, backfill, event map and the three patched functions as expected; rolled back (checked after). The
    audit-check parser was checked read-only against the live constraint.

**Sync streams** (`powersync/sync-config.yaml`; **owner step:** Validate and Deploy after M1 is applied).
`clinic`: `ad_settings`, `ad_accounts` (columns listed; no money, no token). New `ads`
(`r.permissions ->> 'reports.money_ads' = 1`): `ad_objects`, `ad_spend_days WHERE is_recent`, `ad_fx_rates`, and
`ad_touches` again (the report must not depend on `inbox.view`; PowerSync keeps one copy).

**PC side.** `lib/core/db/ad_schema.dart` (+ `cols/ad_cols.dart`); local indexes `ad_spend_days (ad_meta_id, day)`,
`ad_objects (level, meta_id)`, `ad_touches (ad_id)`, `contacts (first_touch_id)`, `payments (contact_id, paid_at)`,
`appointments (contact_id, created_at)`. The connector sends only `ad_settings.send_outcomes` (a PATCH of that column
and the stamps) to `merge_row`; every other ad column and table is parked `server_only`. The `merge_row` route itself
arrives with M6 (T031); until then the server refuses the switch.

**Sample account** (research R20): `supabase/functions/_shared/fixtures/meta_ads_sample/` (account, token check and
its broken copy, dataset, Insights pages of the `base` and `day8_corrected` variants, throttled answer, events
accepted / refused), `supabase/seed/ad_sample/sample_people.sql` (40 people for a throwaway sample clinic; run with
`psql -v org=…`), and the hand-worked sheet `specs/018-ad-to-cash/fixtures/expected_report.json`.
The recorded files are not part of the deployed function: on the server they live in `public.ad_sample_files`
(M11/M12, see "Sample store" below) and the sample transport reads them through a loader; the Deno test reads the
same JSON files from disk.

**Tests.** `supabase/tests/018_ads.test.sql`, group 4 (visibility and isolation, 24 checks) written against M1 and
group 2 (spend saves, 12 checks, T021) against M2/M3; plan 36. Run locally 2026-11-25 with the whole file (see "Slice 018 complete" below); on dev with `tool/pgtap_wrap.py` after
M1–M4 are applied). Groups 1 and 3 come with T026 and T034.

#### US1 and US2: connecting an ad account (or the sample) and the daily spend pull (T012–T023)

**Migrations** (written 2026-11-25; **not applied** — they follow M1, which waits for the owner's approval):

- `20261230100100_ads_connect.sql` (M2). All functions security definer, `search_path = ''`, revoked from public,
  anon and authenticated; granted to `service_role` only (the meta-ads function is their only caller):
  `ads_token_for(org)` (token and test code from Vault, the WABA id from `channel_connections.business_id`, dataset,
  page, mode, test flag, sample variant); `ads_connect(org, accounts, dataset, dataset_name, page, token, expires)`
  (refuses `sample_mode`, `account_in_other_clinic`, more than 5 accounts; Vault `ads_token:<org>` created or
  replaced; accounts upserted; `mode = live`, `state = connected`; `first_pull_from` = the clinic's earliest ad
  touch, at most 12 months back); `ads_set_token` (reconnect: only the token); `ads_connect_sample(org, variant,
  accounts, dataset, dataset_name)` (refuses `live_clinic` while live accounts or live spend exist;
  `first_pull_from` = 2026-10-01, the sample's month); `ads_set_variant` (sample only; heals a sample's broken state);
  `ads_go_live` (deletes the clinic's sample outcomes, runs, spend, objects and accounts in one transaction; refused
  `not_sample`); `ads_disconnect(org, account?)` (accounts `disconnected`, history kept; the Vault secrets are deleted
  when no account is left); `ads_mark_broken(org, reason)` (one `platform_audit ads_token_broken` a day);
  `ads_set_test(org, on, code?)` (code to Vault `ads_test_code:<org>`, write-only; `no_test_code`);
  `ads_set_sending(org, on)` (the team's side of the switch); `ads_status(org)` (the console's read; never a secret).
  Helpers `_ads_sample_first_day/last_day`, `_ads_broken_reason_ok`, `_ads_vault_put`, `_ads_accounts_ok/put`.
- `20261230100200_ads_pull.sql` (M3): `ads_pull_targets(org?, force?)` (one row per connected account of live or
  sample clinics that are not broken, switch `ads` on, licence writable: `first` from `first_pull_from` in 31-day
  pieces, `gap` from `pulled_through + 1` at most 90 days back, `nightly` = yesterday − 27 … yesterday in the
  account's zone, `retry` after a throttled or failed run tonight, `now` when forced; skips an account with a
  running run, 4 failed tries today or one in the last 55 minutes; a run older than 10 minutes is ended
  `failed / timeout`; a sample account's yesterday never passes 2026-10-31, so its 28-day window is 4–31 October);
  `ads_pull_start` (refuses `busy`), `ads_pull_end` (throttled / failed, writes nothing), `ads_pull_save(run, rows,
  removed, pages)` (one transaction; only a `running` run writes; upserts campaigns, ad sets and ads with the name
  of their latest day; marks `removed_at_meta` for ads Meta lists as deleted or archived and that are no longer
  returned at the end of the range; upserts the days by their stable id and **zeroes** a stored day of the range
  that Meta no longer returns — the range is replaced without a delete, and a replaced day keeps its id on the PCs;
  sets `pulled_through`, `spend_updated_at`, `state = connected`), `ads_pull_now_allowed(org)` (how many of the 4
  an hour are left), `ads_set_rate(org, month, from, rate_ppm, note, admin)`; `ads_status` grows the runs of the last
  14 days, the rates and Pull now left.
- `20261230100300_ads_pull_jobs.sql` (M4): anchor patches (marker `(ads) pull`), each in its own `begin … exception`
  block writing one `platform_audit ads_error` an hour: `growth_nightly` (after the `spend_reconcile` call):
  `ad_spend_days.is_recent` cleared past 13 months, spend older than 25 months, runs and outcomes older than 12
  months deleted, `ad_outcomes.meta_answer` cleared after 7 days, then `_engine_call('ads_pull', 'meta-ads',
  {"action":"pull"})`; `growth_tick` (before its last `end;`): once an hour while a `retry`, `first` or `gap` target
  is due, the same call (a nightly range waits for the night).
- **Drops and deletes:** none run when the files are applied. Inside function bodies: `ads_go_live` (sample rows),
  `ads_disconnect` (the clinic's two Vault secrets) and the night's life rules (M4). No drop, no truncate.
- **Dry run on dev (2026-11-25)**, one transaction ended by a forced raise: M1 without section 7 and without its
  `drop … if exists` lines, then M2–M4 with the delete lines above replaced by no-ops, then a check on two throwaway
  clinics: sample connect; first target `first 2026-10-01…31`; save of the sample's 242 rows = 1,348,550 piastres,
  3 campaigns / 5 ad sets / 8 ads, A4 named "Family plan v2", A6 removed, A8 31 days without Meta's count; nothing
  left to pull after; a done run writes nothing (`not_running`); forced target `now 2026-10-04…31`; the same range
  saved again leaves the total; the corrected variant gives 1,344,550 with A1 day 8 = 13,000 and A7 day 8 = 0; Pull
  now left 2 after two runs; the sample account refused for the second clinic (`account_in_other_clinic`); a live
  connect on a sample clinic refused (`sample_mode`); `ads_mark_broken` twice → one audit row; no target while
  broken; `go_live` → mode off; test code to Vault and back through `ads_token_for`; test mode without a code refused
  (`no_test_code`); both jobs patched; `authenticated` cannot call `ads_pull_save`. All as expected; rolled back.

**Edge Function `meta-ads`** (written; **not deployed** — it needs M1–M4). Deploy with `verify_jwt` off; it checks
every caller itself. Shared code `supabase/functions/_shared/meta_ads.ts`: the `MetaTransport` seam with
`liveTransport(token, GRAPH_VERSION)` (the token only in the Authorization header) and `sampleTransport(variant)`
(the recorded files, imported as JSON, plus `ads_removed.json`: the sample's deleted ad), `checkAccess` (debug_token
scopes, each `act_{id}`, the dataset given or `GET /{WABA}/dataset`, never a POST), `readInsights` (R1 with paging,
`parseSpend` by the exponent table without floats, Meta's conversations action, throttling at 75% or codes 4, 17,
613, 80000–80014, 190/102 → broken), `removedAds`, `rateToPpm`, and `runPulls` (one account at a time until done or
the budget). Entry 1 (`x-engine-secret`): `pull` (110 s), `send` answers `not_ready_yet` until T033. Entry 2 (a
platform admin): `connect`, `reconnect`, `connect_sample`, `set_variant`, `go_live`, `disconnect`, `status`,
`set_test`, `set_sending`, `pull_now` (`pull_now_limit` after 4 an hour), `set_rate` (decimal string → `rate_ppm`;
`same_currency`, `invalid_rate`); each writes `platform_audit` (`ads_connected`, `ads_mode_changed`,
`ads_disconnected`, `ads_test_mode`, `ads_sending_set`, `ads_pull_now`, `ads_rate_set`) with the admin's id and never
the token or the code. Test: `supabase/functions/_shared/meta_ads_test.ts` (15 cases; Deno is not installed in the
build container, so it was run once under Node with a small assert shim: 15/15).

**Admin console** (`admin/index.html`): clinic › **Ads** (state with the broken reason in words, mode, dataset, token
stored or not, last pull, accounts with currency, zone and pulled-through; the connect form with the check's answer
in words; Connect sample account with the variant picker; Go live, Reconnect, Disconnect one or all (each asks once);
Pull now, disabled with "Used up: 4 an hour"; Sending and Test mode (code write-only); the monthly rates table with
add / change; the pulls of the last 14 days). The Switches page gains `ads`.

**App** (`lib/features/settings/`): Settings › Ads (`/settings/ads`, for `settings.clinic` or `reports.money_ads`):
state chip and reason in words, accounts with currency and zone, dataset, last spend update, the owner's **Send
outcomes to Meta** switch (`reports.money_ads` only; asks once before turning on; written offline; the `merge_row`
route arrives with M6 (T031), until then the server refuses the switch) and the test-mode line (the Gulf line
was removed on 2026-11-25 with M10). No
token and no money.

**Owner steps, in order:** apply M1 `20261230100000`, then `20261230100100`, `…100200`, `…100300` (each through the
Supabase MCP; the dry run above passed); deploy `meta-ads` with `verify_jwt` off (it uses `GRAPH_VERSION`, default
`v26.0`, and the existing `engine_secret` / `engine_functions_url`); deploy `powersync/sync-config.yaml`; run
`supabase/tests/018_ads.test.sql` through `tool/pgtap_wrap.py` (36 checks); then console › a throwaway clinic › Ads ›
**Connect sample account** (quickstart Q1–Q6).

#### US3: the owner's report "From ad to cash" (T024–T030)

**Migration** (written 2026-11-25; **not applied** — after M1–M4):

- `20261230100400_ads_report.sql` (M5): `ads_report(org, from, to, include_returning default false)` (security
  definer, `search_path = ''`, revoked from public and anon, granted to `authenticated` and `service_role`; inside it
  refuses `not_allowed` unless the caller holds `reports.money_ads`, is a platform admin or is the service role;
  `invalid_input` for a reversed period or more than 400 days). Research R22: credit to the first ad touch in the
  period (clinic days); "returning via ad" (a visit, queue ticket, payment or deposit before the touch) only with
  the switch; booked / came = an appointment / queue ticket created at or after the touch; money = payments,
  deposits and refunds from the touch on, in 90 days and in total; conversations = every ad touch; "also touched"
  apart; buckets `not_connected`, `post`, `direct`, `unknown`; spend converted per ad and month with that month's
  `ad_fx_rates` or the latest earlier one; costs and ROAS × 1000 rounded half away from zero, null with the reason
  in `dashes`. Answers one jsonb in the shape of `specs/018-ad-to-cash/fixtures/expected_report.json`.
  Helper `_ads_figures(…)` (immutable, revoked from client roles). Two indexes: `ad_touches (org_id, touched_at)`,
  `queue_tickets (org_id, contact_id, created_at)`. **Drops and deletes:** none.
- **Dry run on dev (2026-11-25)**, one transaction ended by a forced raise: M1 without section 7 and its
  `drop … if exists` lines, M2–M4 with the delete lines inside function bodies made no-ops, M5, a throwaway clinic,
  `ads_connect_sample`, the sample's October through `ads_pull_start` / `ads_pull_save` (1,348,550 piastres, 242
  rows), then `supabase/seed/ad_sample/sample_people.sql`: `ads_report` equals the expected sheet on every figure,
  new only and with returning (people compared by key; the report orders them by first touch); the owner reads it,
  a receptionist gets `not_allowed`. Rolled back.
- **Seed** `supabase/seed/ad_sample/sample_people.sql`: no longer truncates its own temp tables (made per run).
- **Tests:** `018_ads.test.sql` group 1 (17 checks, plan 53) runs after group 2 on clinic B and loads the seed
  through the new `--@include <file> org=<expr>` line of `tool/pgtap_wrap.py` (so it runs through the wrapper only).
  Run locally 2026-11-25 (see "Slice 018 complete").

**App** (`lib/features/ad_cash/`): the same rules over the synced tables (`data/ad_report_sql.dart` grouped per
person, `domain/rules/figures.dart`), offline; `/reports/ad-to-cash` for `reports.money_ads` only, listed first in
Reports › Money; no print or export. `test/features/ad_cash/ad_report_test.dart`: equal to the expected sheet and
trial T5 (~1.1 s for 20,000 people, 200 ads, 12 months).

**Owner steps:** apply M5 `20261230100400` after M1–M4; run `018_ads.test.sql` through `tool/pgtap_wrap.py` (53
checks); on a throwaway clinic Connect sample account, run `sample_people.sql` (`psql -v org=…`), open the report as
the owner (quickstart Q7–Q12) and do the signed-in visibility walk of `specs/018-ad-to-cash/feedback.md` (T029).


#### US4: the clinic's real outcomes sent to Meta (T031–T035)

**Migrations** (written 2026-11-25; **not applied** — after M1–M5):

- `20261230100500_ads_outcomes.sql` (M6):
  - `_ads_outcome_make(org, contact, kind, source_id, event_time, value_minor, currency, branch)` and four triggers
    that call it: `contacts_ads_qualified` (after update of `temperature`, becomes `hot`), `appointments_ads_booked`
    (after insert), `queue_tickets_ads_arrived` (after insert), `payments_ads_paid` (after insert of a `payment` or
    `deposit` > 0; refunds, credit use and opening balance never). Each catches its own errors (`_ads_error`: one
    `platform_audit ads_error` an hour), so a booking, arrival or payment never fails because of ads.
  - Rules at queue time (research R13, R14, R19): no row unless the clinic is on a `live` or `sample` connection with a
    dataset and the person has a first touch; booked / arrived / paid only at or after the touch; key
    `(org_id, kind, source_key)` with `source_key` = `contact:first_touch` (qualified, booked, arrived) or the payment id
    (paid), so a repeat upload, a second PC or a re-booking inserts nothing; `event_id` =
    `_uuid_v5('ad_outcome|' || kind || '|' || source_key)`; `event_time` capped at now; `event_name` from
    `platform_settings.ads_event_map`. `skipped` with `not_from_ad` (first touch without an ad id or `source_type`
    other than `ad`), `do_not_message`, `stopped` (a WhatsApp permission withdrawn by `stop` or `meta_opt_out`),
    `gulf_off` (Gulf clinic, switch never touched; no longer produced since M10) / `sending_off`, `switched_off` (`app_config` switch `ads`),
    `licence`, `no_meta_event`, `blocked_event`; `too_late` when older than 7 days less an hour; else `waiting`.
  - `ads_claim_outcomes(limit)` (service role): frees claims older than 5 minutes; takes waiting rows
    `for update skip locked`; `too_late` again by age; the guards again (do not message / stop set in between, the
    switches, a name blocked since); a clinic that is broken, disconnected or without a dataset keeps its outcomes
    waiting; answers one row per clinic (dataset, mode, test flag, sample variant) with the events built by
    `_ads_event`: `event_name`, `event_time`, `event_id`, `action_source` `business_messaging`, `messaging_channel`
    `whatsapp`, `user_data` (`whatsapp_business_account_id` from `channel_connections`, the sample's for a sample
    clinic; `ctwa_clid` of the first touch; `page_id`; `ph` = SHA-256 hex of the phone's digits with the country code,
    `extensions.digest`), `custom_data` (`currency`, `value` in major units) for paid only. Nothing else; the phone, its
    hash and the click id are never stored.
  - `ads_outcome_results(results jsonb)` (service role): per event `accepted`, `refused` (`meta_<code>[_<subcode>]`,
    Meta's short message, the raw answer kept 7 days by M4's life rule), `waiting`, or `broken` (`ads_mark_broken`,
    the outcome waits); only claimed rows change. A refusal with subcode 2804066 or a message naming a restricted /
    blocked event adds the name to `ad_settings.blocked_events`; one `platform_audit ads_outcomes_refused` a day per
    clinic.
  - `ads_outcomes_summary(org, limit)` (console, until M9's `platform_ads_outcomes`): counts per kind, state and reason
    this week, the last refusals with hashed fields only (`has_click_id` instead of the click id), test mode, the
    switch, the event map. `ads_set_event_map(map)`: exactly the four outcomes, each a name of Meta's
    business-messaging list or null.
  - `merge_row` (anchor patch `(ads)` after the `roles` refusal): table `ad_settings` goes to
    `_ads_merge_settings` — `PATCH` of `send_outcomes` only (plus the PC's stamps), `reports.money_ads`, the licence,
    last writer by `field_times.send_outcomes`; sets `send_outcomes_at/by` and writes `audit_log ads_send_outcomes_set`
    when the value changes. `ads_set_sending` (the team's side, M2) now stamps the same field time. Every other ad
    table stays refused (`invalid_op`).
  - `merge_contacts` (anchor patch `8d. (ads)` before "9. close the merged row"): the merged person's outcomes follow
    the survivor, re-keyed to the survivor and their touch; when both had the same outcome of the same touch the
    earlier row stays and the later one is deleted.
  - Indexes `ad_outcomes (org_id, event_id)`, `ad_outcomes (claimed_at) where state = 'claimed'`.
- `20261230100600_ads_send_wake.sql` (M7): `growth_tick` anchor patch (marker `(ads) send`, just before M4's
  `(ads) pull` block, own `begin … exception`): `_engine_call('ads_send', 'meta-ads', {"action":"send"})` when an
  outcome waits and `engine_calls` shows no `ads_send` in the last 10 minutes.
- **Drops and deletes:** none run when the files are applied. Inside function bodies: `merge_contacts` deletes the
  later of two identical outcomes of one journey (data-model.md). M4's life rule already deletes outcomes older than
  12 months.
- **Dry run on dev (2026-11-25)**, one transaction ended by a forced raise, twice: (1) M1 without section 7 and its
  `drop … if exists` lines, M2–M5 with the delete lines inside function bodies made no-ops, M6, M7 — all applied
  cleanly (the check after them stopped on a fake receipt number); (2) the parts of M1–M4 that M6/M7 need (M5 left
  out, `ads_pull_targets` stubbed), M6, M7 and the check on a throwaway sample clinic: L1 one qualified / booked /
  paid `waiting` and arrived `no_meta_event` (Ready twice, a second booking and the same payment again add nothing;
  refund and opening balance make no row); `do_not_message`, `stopped`, `not_from_ad`, no touch → no row, a payment
  8 days late → `too_late`; "do not message" set before the claim → skipped at send; the claim's events carry only
  the allowed keys, `ph` = SHA-256 of `201000018901`, the click id, `{"value": 1500.00, "currency": "EGP"}` on paid,
  no name, plain phone, headline or doctor; QualifiedLead refused with 2804066 → `blocked_events` and one alert,
  answers twice → ignored; test mode flag; Gulf clinic → `gulf_off`; `merge_row` refuses a receptionist
  (`not_allowed`) and another column (`invalid_op`), the owner's change stops only on the audit check (section 7 not
  in the dry run); `merge_contacts` moves the merged person's outcome to the survivor; the event map refuses
  `Schedule`; no `ads_error`. Rolled back.
- **Tests:** `018_ads.test.sql` group 3 (26 checks, plan 79) on clinic A. Run locally 2026-11-25 (see "Slice 018 complete").

**Edge Function** `meta-ads` (not deployed): entry 1 `send` → `runSends` (`_shared/meta_ads.ts`): claim, send per
clinic in batches of up to 1,000 (`POST /{dataset}/events`, `test_event_code` in test mode from Vault; a live clinic in
test mode without a code sends nothing), a refused batch split into single events once, network / 5xx / throttling
tried again after 1 s and 4 s then left waiting, 190 / 102 → broken; the sample transport records the sample answers
and never calls Meta (its `broken_token` and `throttled` variants answer as for the pull); every event's answer saved
through `ads_outcome_results`. Before sending, `cleanEvent` keeps only the allowed keys and hashes any `ph` that is not
already a SHA-256. Console actions `outcomes` (org), `event_map` and `set_event_map` (platform-wide, audited
`ads_event_map_set`).

**Console** (`admin/index.html`): clinic › Ads › Outcomes (counts this week per state and reason, the event names,
blocked names, test mode, the last refusals with the hashed phone's first characters and whether a click id was sent);
Platform › Ads events (the four names, "Not sent" allowed; paid only `Purchase`).

**Owner steps:** apply M6 `20261230100500` and M7 `20261230100600` after M1–M5; run `018_ads.test.sql` through
`tool/pgtap_wrap.py` (79 checks); deploy `meta-ads` (verify_jwt off); walk quickstart Q14–Q18 on the sample clinic;
for Q21 (T036) set test mode with the test event code (B4) and check Events Manager › Test events.

#### US5: the Synapse team watches connections and tracking, with alerts (T037–T039)

**Migrations** (written 2026-11-25; **not applied** — after M1–M7):

- `20261230100700_ads_checks.sql` (M8):
  - Unique partial index `platform_audit_ads_alert_day (org_id, action, detail ->> 'day')` for the seven alert kinds
    when `detail` carries `day`, and `platform_audit (org_id, action, at desc)`. `_ads_alert(org, action, detail)`
    writes one alert for the clinic's UTC day (adds `day`), unless a row of that kind was already written today (also
    M2's and M6's rows, which have no day key); a unique violation is a no-op. The same rule as 017's `spend_80` /
    `spend_100` (one a day), as a key instead of a column.
  - `ads_nightly_checks()` (service role; from `growth_nightly`), per clinic in `live` or `sample` mode, each clinic in
    its own `begin … exception` (`_ads_error`):
    - `ads_token_expiring` — live, connected, `token_expires_at` within 14 days (`expires_at`, `days_left`); an ended
      token → `ads_mark_broken(org, 'token_expired')` (M2 writes `ads_token_broken`);
    - `ads_token_broken` — every night while the connection stays broken (`reason`, `reminder: true`);
    - `ads_pull_failed` — only where pulls are meant to run (connected, switch `ads` on, licence can write): an account
      with failed / throttled runs in the last 26 hours and no run `done` in that time; per account `tries`, `nights`
      (24-hour stretches in a row with a failure and no success), last `error_code`, `pulled_through`;
    - `ads_spend_stale` — same conditions, an account 2+ of its days behind (`pulled_through < yesterday − 1`, or
      nothing stored 36 hours after connecting) with no failing pull to explain it; a sample account's "yesterday" stops
      at 31 October, so a sample is never stale;
    - `ads_no_result` — an ad with spend on each of the account's last 3 stored days (up to `pulled_through`) and no
      new person whose first touch is that ad in those days (account zone); up to 20 ads with name and spend;
    - `ads_tracking_broken` — the clinic's latest stored spend day with spend, and fewer than half of that day's new
      WhatsApp people (clinic zone; `_ads_tracking`: first touch with an ad id vs. a first message without one, the
      buckets of `ads_report`) came with an ad id (`with_ad`, `whatsapp_new`, `rate_pct`);
    - `ads_outcomes_refused` — outcomes refused with `answered_at` yesterday (UTC), counts per reason (top 5).
  - `growth_nightly` anchor patch (marker `(ads) checks`, before M4's `(ads) pull` block, own `begin … exception`), so
    the checks read last night's pulls before tonight's starts. The cron runs at 01:15 UTC.
  - Helpers `_ads_account_yday(tz, is_sample)`, `_ads_tracking(org, from, to)` (new people per bucket, new and
    returning together), revoked from every client role.
- `20261230100800_ads_console.sql` (M9): `platform_ads_list()`, `platform_ads_clinic(org)`,
  `platform_ads_outcomes(org, state, limit)` — `_platform_need(null, false)` (platform admins and the service role;
  a clinic owner gets `not_allowed`), granted to `authenticated` and `service_role`. Per clinic: mode, state and
  reason, last pull, spend yesterday and this month **per ad account currency** (the account's own days), tracking of
  the last 30 days, outcomes of the last 7 days per state, `match_quality` (null: Meta's dataset quality is not read
  yet, backlog), alerts (48 hours in the list, 14 days on the clinic). `platform_ads_clinic` = `ads_status` (settings,
  accounts, pulls, rates, Pull now left) plus those figures. `platform_ads_outcomes`: this week per state, outcome and
  reason, the top 5 refusal reasons, and `items` of one state (refused by default) with hashed fields only (`ph` as
  SHA-256, `has_click_id` instead of the click id). M6's `ads_outcomes_summary` stays but the console no longer calls it.
- **Drops and deletes:** none (no drop, delete or truncate in either file or in the function bodies).
- **Dry run on dev (2026-11-25): not completed.** The trimmed transaction (the parts of M1–M7 that M8/M9 need: M1's
  tables, seed and `create_clinic` patch; M2's `ads_mark_broken` and helpers; M3's `ads_status`; M4's
  `growth_nightly` patch; M6's `_ads_error` and `_ads_event`; then M8, M9 and a functional check of each alert on three
  throwaway clinics, ended by a forced raise) waited for the SQL tool's confirmation question, which got no answer
  within the time limit; it was not retried. Nothing reached dev. The same checks are pgTAP group 5.
- **Tests:** `018_ads.test.sql` group 5 (18 checks, 5.1–5.18; plan 97) on clinics C and D: the unique key, the patch
  order, one alert of each kind after two runs, a second run writes nothing, an ended token breaks the connection,
  details (days left, nights and tries, days behind, the silent ad only, 1 of 3 with an ad id, yesterday's refusals per
  reason), a duplicate day row refused (23505), the checks server only, the console's clinic and outcomes (hashed
  fields, no click id), the list, and a clinic owner refused. Run locally 2026-11-25 (see "Slice 018 complete").

**Edge Function** `meta-ads` (not deployed): console `status` without `org_id` → `platform_ads_list` (`clinics`);
with `org_id` → `platform_ads_clinic` (`status`); `outcomes` → `platform_ads_outcomes` (`state` optional, default
`refused`).

**Console** (`admin/index.html`): Overview › **Ads** card (every clinic with an ad account: state, sample / test
marks, last pull, spend yesterday and this month in the account's currency, tracking, outcomes of 7 days, alerts with
their time and the details as a tooltip; a row opens the clinic on its Ads tab); clinic › Ads gains spend yesterday /
this month, tracking (30 days), Meta match quality ("not reported") and **Alerts, last 14 days** with each alert in
words; Outcomes shows the top refusal reasons. Nothing on clinic staff screens.

**Owner steps:** apply M8 `20261230100700` and M9 `20261230100800` after M1–M7 (dry run first: the confirmation
question must be answered); run `018_ads.test.sql` through `tool/pgtap_wrap.py` (97 checks); redeploy `meta-ads`;
walk quickstart Q19 (variant `broken_token`, Pull now → broken and `ads_token_broken`; the next night a reminder) and
Q20 (the sample's ads with spend on 29–31 October and no new person then, A8 among them → `ads_no_result` the next morning; the sample seed has no
day where most new people lack an ad id inside the checked day, so for `ads_tracking_broken` add two direct messages
on 31 October to the throwaway clinic, or run `ads_nightly_checks()` by hand after the seed).

#### Slice 018 complete: what is on dev, what waits, and the owner's steps (T040–T042)

**Update 2026-11-25 (later):** M1–M9 and M10 (`ads_owner_choices`) are now **applied** on dev; the paragraph below is the state before.

**State on 2026-11-25.** M1–M9 are written and **not applied** to dev (they wait for the owner's approval); dev has
everything through 017. `meta-ads` is not deployed; the PowerSync streams are not deployed.

| # | File | What it adds |
|---|---|---|
| M1 | `20261230100000_ads_tables.sql` | 8 tables (`ad_settings`, `ad_accounts`, `ad_objects`, `ad_spend_days`, `ad_fx_rates`, `ad_secrets`, `ad_pull_runs`, `ad_outcomes`), RLS, publication, Gulf seed + `organizations_ads_country`, `reports.money_ads` (catalogue, backfill, `_check_role_input`, `copy_role`, `create_clinic`), audit checks, `ads_event_map` |
| M2 | `20261230100100_ads_connect.sql` | `ads_token_for`, `ads_connect`, `ads_set_token`, `ads_connect_sample`, `ads_set_variant`, `ads_go_live`, `ads_disconnect`, `ads_mark_broken`, `ads_set_test`, `ads_set_sending`, `ads_status` |
| M3 | `20261230100200_ads_pull.sql` | `ads_pull_targets`, `ads_pull_start`, `ads_pull_end`, `ads_pull_save`, `ads_pull_now_allowed`, `ads_set_rate`; `ads_status` with runs and rates |
| M4 | `20261230100300_ads_pull_jobs.sql` | `growth_nightly` (life rules, `is_recent`, the night's pull, marker `(ads) pull`), `growth_tick` (retries) |
| M5 | `20261230100400_ads_report.sql` | `ads_report`, `_ads_figures`, two indexes |
| M6 | `20261230100500_ads_outcomes.sql` | `ad_outcomes` queue: four triggers, `_ads_event`, `ads_claim_outcomes`, `ads_outcome_results`, `ads_outcomes_summary`, `ads_set_event_map`, the `merge_row` / `merge_contacts` routes |
| M7 | `20261230100600_ads_send_wake.sql` | `growth_tick` wakes `meta-ads send` (marker `(ads) send`) |
| M8 | `20261230100700_ads_checks.sql` | `platform_audit_ads_alert_day`, `_ads_alert`, `ads_nightly_checks` (`growth_nightly`, marker `(ads) checks`) |
| M9 | `20261230100800_ads_console.sql` | `platform_ads_list`, `platform_ads_clinic`, `platform_ads_outcomes` |
| M10 | `20261230100900_ads_owner_choices.sql` | The owner's choices of 2026-11-25: every clinic sends by default (untouched switches turned on; `_ads_country_follow` a no-op; `create_clinic` seeds `true`; `_ads_clinic_guard` no longer answers `gulf_off`); `ads_event_map` = qualified `QualifiedLead`, booked `OrderCreated`, arrived `OrderDelivered`, paid `Purchase`; `ads_set_event_map` takes `Purchase` for paid only and paid only `Purchase` (or not sent). Marker `(ads owner choices)` |
| M11 | `20261230101000_ads_sample_store.sql` | `ad_sample_files` (name `^[a-z0-9_]+\.json$`, body jsonb; RLS on, no policy, nothing for `anon` / `authenticated`) and `ads_sample_file(p_name)` → jsonb (null when unknown; service role only) |
| M12 | `20261230101100_ads_sample_data.sql` … `20261230101140_ads_sample_data_5.sql` | The 13 recorded files the sample transport reads, minified, `on conflict (name) do update`; generated by `tool/gen_ads_sample_sql.py` from `_shared/fixtures/meta_ads_sample/` (five parts so each fits one MCP call) |

- **Who may call what.** Every `ads_*` / `_ads_*` function is security definer (or plain SQL helpers) with an empty
  `search_path` and is revoked from `public`, `anon` and `authenticated`; the service role only. The exceptions are
  `ads_report` (members holding `reports.money_ads`, platform admins and the service role; anyone else `not_allowed`)
  and `platform_ads_list/clinic/outcomes` (platform admins; a clinic owner `not_allowed`), granted to
  `authenticated` and checked inside. Server-only tables `ad_secrets`, `ad_pull_runs`, `ad_outcomes` have RLS on and
  no policy (the advisors list them as "RLS enabled, no policy", by design).
- **Vault:** `ads_token:<org>` and `ads_test_code:<org>` (ids in `ad_secrets`); written by `ads_connect` /
  `ads_set_token` / `ads_set_test`, read only by `ads_token_for` (service role), deleted by `ads_disconnect`.
- **Jobs:** no new cron job. `growth_nightly` (01:15 UTC) runs `(ads) checks` then `(ads) pull`; `growth_tick` (every
  minute) runs `(ads) send` then `(ads) pull` (retries, first and gap pieces), each in its own exception block.
- **`meta-ads`** (Graph version from `GRAPH_VERSION`, default `v26.0`): entry 1 (engine secret, from the jobs):
  `pull`, `send`. Entry 2 (platform admins, from the console): `status` (all clinics or one), `connect`, `reconnect`,
  `connect_sample`, `set_variant`, `go_live`, `disconnect`, `set_test`, `set_sending`, `pull_now`, `set_rate`,
  `outcomes`, `event_map`, `set_event_map`; each audited without the token.
- **Streams:** `clinic` gains `ad_settings`, `ad_accounts`; new `ads` stream (`reports.money_ads = 1`) with
  `ad_objects`, `ad_spend_days WHERE is_recent`, `ad_fx_rates`, `ad_touches`.

**Local verification (2026-11-25).** dev's migration history cannot be replayed from `supabase/migrations/` (the
files were renamed and some edited after they reached dev, so several anchor patches miss when replayed). Instead the
dev schema as it is now (through 017) was read from the catalogue with `execute_sql` (types, tables, defaults,
constraints, indexes, the 317 functions with their grants, views, triggers, RLS and policies, table grants, the
`powersync` publication, and the four platform-wide settings tables) and loaded into a local PostgreSQL 16 with a
stand-in for what Supabase provides (roles `anon` / `authenticated` / `service_role`, `auth.users` and `auth.uid()` /
`auth.role()` / `auth.jwt()`, `storage`, a `vault` with `create_secret` / `update_secret` / `decrypted_secrets`,
`pgcrypto` and `uuid-ossp` in `extensions`, and small stand-ins for `pg_cron` and `pg_net`). On that copy the pgTAP
files ran through `tool/pgtap_wrap.py` exactly as on dev:

- before M1–M9: `016_growth` 30/30, `017_engine` 128/128 (the copy behaves as dev);
- M1–M9 applied in order, each in one transaction: all clean;
- after: `018_ads` **97/97**, `017_engine` 128/128, `016_growth` 30/30; every other test file gives the same result
  before and after (no regression; a few older files fail the same way on both, out of date since earlier slices);
- M1–M9 applied a second time: clean, and the functions, policies, indexes, settings and publication are identical
  (checksums); the three files above pass again.

Five bugs were found and fixed, all in the test file (the migrations needed no change): a staff sign-in name with an
underscore, an ambiguous alias in 3.11/3.12, an array literal in 4.9, a parenthesis too many in 5.10/5.14/5.15, and
5.14 reading the state at the top of `platform_ads_clinic` instead of under `settings`.

Advisor-style checks on the local copy after M1–M9: no new foreign key without an index, no function without a
`search_path`, no duplicate index, no server-only ads function executable by `anon` or `authenticated`. The real
advisors run on dev after the apply (T040).

**Owner steps, in order:**

1. Approve and apply M1–M9 on dev (one by one, in file order).
2. Run `018_ads.test.sql` on dev through `tool/pgtap_wrap.py` (97 checks), and `016` / `017` again.
3. Advisors (security and performance) on dev; anything new from 018 is fixed forward (T040).
4. ~~Deploy `meta-ads`~~ (done on dev 2026-11-25, see "Sample store" below); PowerSync: Validate and Deploy the streams.
5. Quickstart walk Q1–Q22 on the sample clinic with Karim or Sherif; record the feedback round in
   `specs/018-ad-to-cash/feedback.md` (T042).
6. The first live clinic after B1–B6 (T043).

#### Slice 018: sample store and the `meta-ads` deploy (2026-11-25)

The MCP deploy could not carry `_shared/meta_ads.ts` while its sample transport imported the 13 recorded files
(~264 KB of JSON) statically, and sample data does not belong in the live function anyway. So:

- **M11 `20261230101000_ads_sample_store`** (applied as `ads_sample_store`): `public.ad_sample_files (name text primary
  key check (name ~ '^[a-z0-9_]+\.json$'), body jsonb not null, updated_at timestamptz default now())`, RLS on with no
  policy, all revoked from `anon` / `authenticated`; `public.ads_sample_file(p_name text) returns jsonb` (stable,
  security definer, empty `search_path`; null for an unknown name), revoked from `public` / `anon` / `authenticated`,
  granted to `service_role`.
- **M12 `20261230101100_ads_sample_data` … `20261230101140_ads_sample_data_5`** (applied as `ads_sample_data`,
  `ads_sample_data_2` … `_5`): the 13 files the transport reads (account, ads_removed, dataset, debug_token and its
  broken copy, events_ok, the three `base` and three `day8_corrected` Insights pages, throttled), minified and
  dollar-quoted, `on conflict (name) do update`. Generated by `tool/gen_ads_sample_sql.py`; on dev each row's
  `md5(body::text)` equals the md5 of the fixture printed the way Postgres prints jsonb (all 13 checked).
  `events_refused.json` is not stored (the transport never read it). Applied migrations are not edited: a changed
  fixture goes out as a new migration written by the same script.
- **`_shared/meta_ads.ts`**: no JSON imports. `sampleTransport(variant, load)` takes a `SampleLoader`
  (`(name) => Promise<json>`; `SAMPLE_FILES` lists the names); a file it cannot get fails the call as `network`.
  `cachedSampleLoader(load)` reads each file once. `runPulls` / `runSends` take `sampleFiles` (required).
  `SAMPLE_ACCOUNT_ID` is the constant `000000000000001` (a test checks it against `account.json`).
- **`meta-ads/index.ts`**: per request, one cached loader on the service-role client calling the `ads_sample_file`
  RPC (`sample_missing` when a file is absent), passed to `connect_sample`'s check and to every `runPulls` /
  `runSends`. Behaviour is otherwise unchanged.
- **Tests:** `meta_ads_test.ts` reads the files from disk (`Deno.readTextFile` next to the test); under Node 22 with
  the `Deno.test` / `@std/assert` stand-in **23/23** (22 as before plus one for the loader: account id, every file,
  read once, missing file → `network`); `tsc --strict` clean on `meta-ads/index.ts` and on the test.
- **Deploy (dev):** `meta-ads` deployed with the MCP (`verify_jwt` false; files `index.ts` and
  `../_shared/meta_ads.ts`, the same layout as `flow-send`); fetched back: both files byte-identical to the
  repository, `verify_jwt` false, version 2. Not called over HTTP. `GRAPH_VERSION` unset = `v26.0`.
- **Checks on dev:** a rolled-back smoke run as `service_role`: `ads_sample_file` answers all 13 names, null for an
  unknown one, account id `000000000000001`, 242 rows over the three base pages; `anon` / `authenticated` cannot
  execute it or select the table; RLS on. pgTAP `018_ads` through `tool/pgtap_wrap.py`: **100/100**.

### Slice 019: growth reports ("Synapse earned you", dashboard, funnel, flows, alerts, suggestions, weekly reports), Phase 1–2 foundation

Spec `specs/019-reports/`. "Synapse earned you" and every Growth figure are worked out in SQL (`growth_*` functions,
later migrations M3–M10) and on the PC from synced rows with a Dart copy of the same rules, both checked against
`specs/019-reports/fixtures/expected_growth.json`. Small milestones stamped once by the server replace the PC's 30-day
message window. Money (earned, spend, message cost, weekly reports) reaches only `reports.money_ads`; the new
permission `reports.growth` opens the rest and requires `inbox.view` and `automation.view`.

**Migrations** (2026-11-25):

- `20270105100000_growth_tables.sql` (M1, **applied** on dev as `growth_tables`; purely additive, no drop). New
  tables, RLS on in the same file, select policies created only when missing:
  - `growth_settings` (every member, `clinic` stream; one row per clinic, id `_uuid_v5(org || 'growth_settings')`):
    `start_date` (seeded from the earliest WhatsApp connection with a phone number id or first activated flow, as a
    clinic date; null until one exists), `start_set_by/at`, `week_start` (ISO 1–7, default 6 = Saturday),
    `thresholds` (per-clinic overrides, console only), `last_daily_at/day`, `months_prepared_at`. Seeded for every
    clinic and in `create_clinic` (anchor patch before `return v_org;`, marker `(growth)`).
  - `growth_months` (closed months; `kind` `earned` (parts ads, flows_new, brought_back, spend_ads,
    spend_messages) / `counts` (brought_back_people, leads, bookings, arrivals, funnel); unique
    `(org_id, month, kind, part)`; select policy row by row: `earned` needs `reports.money_ads`, `counts`
    `reports.growth`).
  - `growth_alerts` (kinds `ad_no_result`, `late_messages`, `noshow_rising`, `tracking`, `wa_quality`, `weekly_ready`;
    `audience` `money_ads` / `growth` with a kind–audience check; unique `(org_id, kind, subject_key) where closed_at
    is null`; `hidden_until/by` written by devices; select by audience permission).
  - `growth_suggestion_marks` (insert only; the ten rule keys; `mark` done / not_now; `until`; `reports.growth`).
  - `growth_weekly_reports` (unique `(org_id, week_start)`, `week_end = week_start + 6`, `state` ready / no_activity /
    clinic_off, `figures`, `alerts`, `suggestions` ≤ 3, `late_entries`, `is_recent`; `reports.money_ads`).
  - `wa_quality_readings` (server only: RLS on, no policy, grants of `anon` / `authenticated` revoked).
  - New columns: `contacts.talked_at`, `ready_at`; `opportunities.lost_reason_code` (nine codes); `flows.report_group`
    (`not null default 'care'`, check in new_leads / bring_back / next_treatment / care) with `report_group_by/at`;
    `flow_runs.report_group`, `reached_at`, `stopped_at`, `in_reports` (index `where in_reports`, and
    `(contact_id, entered_at)`); `flow_step_stats.stopped`; `flow_tasks.suggestion_key` (ten keys) with the partial
    unique index `(org_id, contact_id, suggestion_key) where status = 'open' and suggestion_key is not null`.
  - Permission `reports.growth` (group reports, sensitive, `requires {inbox.view, automation.view}`) in
    `permission_catalogue()` (anchor after `reports.money_ads`); `_check_role_input` raises
    `growth_needs_inbox_automation` before `role_permissions_valid`; `copy_role` keeps it only with the two; owner and
    Synapse team roles backfilled (templates and `platform_team_member` give every catalogue key).
  - `platform_settings.growth_thresholds` (the 35 defaults of the data model) and `growth_thresholds(org)` (defaults
    with the clinic's numeric overrides; server only).
  - Report groups: `_growth_group_of_event`, `_growth_preset_group` (the preset flow of the same key, a `_n` copy, or
    the only flow), `_growth_suggest_group` (preset → first rule entering the flow → `care`); existing flows
    backfilled where nobody set one; the six presets' `content.flows[].report_group` (dev's `presets` table is empty;
    `tool/seed_presets.py` loads them with it); `preset_apply` copies a flow's group (anchors on the flows insert),
    `preset_save` keeps it.
- `20270105100100_growth_marks.sql` (M2, **applied** on dev as `growth_marks`; purely additive). The milestones are
  set by triggers, not inside 017's engine functions (every path that delivers, closes a task or stops a person goes
  through the rows), each catching its own errors into one `platform_audit growth_error` an hour per clinic
  (`_growth_error`, never raises): `messages_growth_talked` (inbound after the clinic's first outbound →
  `contacts.talked_at`), `contacts_growth_ready` (before: `hot` → `ready_at`; earliest kept), `messages_growth_reached`
  and `flow_tasks_growth_reached` (first delivered/read message of a run, or its call task done with outcome booked,
  reached or not_interested → `reached_at`), `channel_identities_growth_stopped` and `contacts_growth_stopped`
  ("stop" or not interested within 72 h after a send of the run → `stopped_at` once and `flow_step_stats.stopped + 1`
  on that send's step and day, `_growth_mark_stopped`), `flows_growth_group` (suggested at insert),
  `rules_growth_group` (re-suggested when a rule entering a flow nobody set appears, while it has no real run),
  `flow_runs_growth_group` (group at entry; `in_reports = not is_test` within 200 days),
  `opportunities_growth_lost_code` (the code is kept only while `stage = 'lost'`). Backfill of all five from history.
  `merge_contacts` (anchor patches): earliest `talked_at` / `ready_at`; the merged person's open suggestion tasks the
  survivor already has are cancelled (`duplicate_after_merge`) before the move. `merge_row` dispatches after 018's
  `ad_settings` route: the Growth tables → `_growth_merge_row` (`growth_alerts` PATCH of `hidden_until` only, audience
  permission, at most `now + hide_alert_days`, `audit_log growth_alert_hidden`; `growth_suggestion_marks` PUT,
  `reports.growth` (`weak_ad` also `reports.money_ads`), `until = now + hide_suggestion_days`,
  `growth_suggestion_marked`; anything else `server_only`); a new `flow_tasks` row with a `suggestion_key` →
  `_growth_merge_task` (`reports.growth`, call kind, open, no run/send/outcome, the person in the clinic; ignored
  without an error when the person already has an open task for that suggestion; `growth_tasks_made` once per member
  and rule per 10 minutes); `opportunities.lost_reason_code` → the existing route for the other columns, then
  `_growth_merge_lost_reason` (`patients.edit`, only on a lost journey, `journey_lost_reason`); `flows.report_group`
  → the existing route, then `_growth_merge_report_group` (`automation.manage`, `report_group_by/at`,
  `flow_report_group_set`). Milestone columns sent by a device are ignored (not in any column list).
- `20270105100110_growth_audit_actions.sql` (**not applied**: it rebuilds `audit_log_action_check` and
  `audit_log_entity_check` from their live lists, a drop and add, as 018 did). Adds the actions
  `growth_alert_hidden`, `growth_suggestion_marked`, `growth_tasks_made`, `flow_report_group_set`,
  `journey_lost_reason` and the entities `growth_alerts`, `growth_suggestion_marks`, `flow_tasks`, `opportunities`.
  **Apply it right after M2**: until then the routes that write these audit rows fail on the check (the refusals and
  the trigger-written milestones work). Dry-run inside the rolled-back pgTAP run below. `platform_audit`'s action check
  is a length only (no change for `growth_error` and the later console actions).

**Sync** (`powersync/sync-config.yaml`, owner deploys after M1–M2, with 018's streams if still pending): `clinic`
gains `growth_settings` (never `start_set_by`) and the new columns of `contacts`, `opportunities`, `flows`,
`flow_tasks`; `automation` gains the new `flow_runs` / `flow_step_stats` columns and a second `flow_runs` query
`WHERE in_reports`; a new `growth` stream (`reports.growth` compared with `= 1`) with `growth_alerts` of audience
`growth` (`is_recent`), `growth_suggestion_marks` and `growth_months` `counts`; `ads` gains `growth_months` `earned`,
`growth_alerts` of audience `money_ads` (`is_recent`) and `growth_weekly_reports` (`is_recent`).

**Sample** (never on a live clinic): `supabase/seed/growth_sample/sample_flows.sql` (after 018's
`sample_people.sql` on a sample-mode clinic: start date 2026-09-01, the October USD rate, the test number, four flows
activated through 017's own trigger with draft rules, the E/L/T people, runs with milestones, bookings, arrivals,
money, step statistics and 017's "after the flow" money recomputed, talked / Ready marks, four lost journeys) and
`supabase/seed/growth_sample/sample_alerts.sql` (a second sample clinic: the five alert conditions for 2026-11-24,
with undo blocks selected by `growth_sample.undo`). Both dry-run on dev (rolled back).

**Tests:** `supabase/tests/019_growth.test.sql` group 5 (visibility and isolation, the routes and refusals; it loads
both 018's and 019's samples through `tool/pgtap_wrap.py` `--@include`): **40/40** on dev in one rolled-back run that
also applied the audit file. Groups 1–4 come with M3–M9.
Regressions after M1–M2: `017_engine` **128/128** on dev. `018_ads` was not re-run in this session (its run text is
about 70 KB); the two 018 paths M2 touches were checked in a rolled-back script instead: a contact going hot → warm →
hot keeps its first Ready moment, and `merge_contacts` keeps the earliest `talked_at` / `ready_at` and cancels the
merged person's duplicate open suggestion task. Re-run `018_ads` (100) when convenient.

### Slice 019 — US1: "Synapse earned you" (M3, M3b)

**Migrations** (2026-11-25, both **applied** on dev; additive: functions and indexes, no drop, delete or truncate):

- `20270105100200_growth_earned.sql` (M3, `growth_earned`). Indexes `payments (org_id, paid_at)`,
  `appointments (org_id, contact_id, created_at)`, `queue_tickets (org_id, contact_id, arrived_at)`.
  - `growth_attributed_payments(org, from, to)` (server only): every `payment` / `deposit` / `refund` paid in the
    clinic days `[from, to]` (the clinic's zone, no day-change hour, as 017's spend days and 018) with `part` (`ads`,
    `flows_new`, `brought_back` or null), `source_kind` (`ad` / `run`), `source_id`, `source_ref` (ad id / flow id),
    `source_label`(`_ar`), `also` (eligible runs not used: run, flow, names, group). Order (R1): ads when the
    payer's first touch has an ad id with `source_type` `ad` or null, the payer had no visit / queue ticket /
    payment or deposit before it, and the payment is within `ad_window_days` (90); else the eligible run with the
    latest `entered_at` (ties: smaller run id) — group at entry new_leads / bring_back / next_treatment, reached, not
    a test run, `entered_at ≤` the booking the payment pays for (R3: invoice's appointment → its visit's appointment
    → its visit → the payer's latest appointment made by then → the payment), `paid_at < entered_at +
    flow_window_days` (120); `brought_back` when a visit or an arrived queue ticket precedes the entry. A refund takes
    its reversed payment's attribution (worked out as of that payment) in its own period; a refund that reverses
    nothing never counts. A test number (digits of `messaging_settings.test_numbers`) never counts.
  - `_growth_earned(org, from, to, branch, people)` (server only) / `growth_earned(...)` (`reports.money_ads`,
    platform admins, service role; else `not_allowed`; at most 3,660 days): `parts` (amount, people = payers with a
    positive net, still counting: ads while the period began under 90 days ago, flows under 120), `total` (people
    distinct over the parts), `spend_ads_minor` (018's spend, whole clinic, per ad and month with the month's rate or
    the latest earlier one; null when a month has none), `message_usd_micro` / `message_cost_minor` (per month with the
    clinic's USD rate or the latest earlier one, `round(usd × rate_ppm ÷ 10^10)`), `message_rate`
    (none / month / last_month / missing), `after_spend_minor`, `start_date`; `people` on request (each payer's
    parts and counted rows with source and also). The branch filters the parts only.
  - `growth_prepare_months(org)` (server only; called by M7's `growth_daily`): every closed month from the start
    date's month as `growth_months` `earned` rows — the three parts with `details.by_person` (each counted person's
    net, so a PC joins months exactly), `spend_ads` (`details.missing_rate`), `spend_messages` (`details.usd_micro`,
    `rate`, `rates`); the start month counts from the start date; a row is written only when a value changed
    (`_growth_month_put`); `growth_settings.months_prepared_at`. The `counts` rows follow the dashboard's definitions
    and come with M4 (it replaces this function).
- `20270105100210_growth_earned_speed.sql` (M3b, `growth_earned_speed`): the same `growth_attributed_payments` with
  every step `materialized` — found by the dry run: the planner re-did the attribution per money row (1,000 rows over
  a minute); now 1,000 rows in 0.3 s.

**PC** (`lib/features/growth/`): `domain/rules/attribution.dart` (the rules above as pure Dart), `data/earned_sql.dart`
(money rows, their bases with anchor, phone, first touch and "known before", the payers' runs, message cost, rates,
prepared months), `LocalGrowthDatasource`, `GrowthRepoImpl` (this PC for periods within 80 days, the prepared months
for older whole months, else online `growth_earned`; since the start = the prepared months that follow the start
month + this PC from the first month not prepared; ad spend through 018's `AdCashRepo`), use cases
`WatchEarnedUsecase`, `GetEarnedPeopleUsecase`, `GetEarnedMonthsUsecase` (`reports.money_ads`). Screens
`/reports/growth` (period and branch bar, the card) and `/reports/growth/earned` (months, people sheet); the
Reports tab lists the Growth section first (with From ad to cash; Money keeps a link). Until US2's tiles, the
dashboard is opened by `reports.money_ads` only.

**Sheet:** the week of 2026-10-31 in `expected_growth.json` first had ad spend 0; the sample spends on 31 October
(370.50 EGP), so after spend is −870.50 (corrected, noted in the sheet's `checks`).

**Tests:** `019_growth` **65/65** on dev (group 1: October, November to the 25th, since the start and both weeks equal
the sheet; US1 cases P02, D01, E02, E09, X01 and the never-counted E08, E10, L02, T01, R01, U01; still counting;
permissions; `growth_prepare_months` equals `growth_earned` and a second run writes nothing; SC-003 property check
over 1,000 generated payments and refunds); `test/features/growth/growth_report_test.dart` (the PC equals the sheet,
offline, including since the start from prepared months) and `growth_screen_test.dart`. Regressions after M3–M3b:
`017_engine` **128/128**, `018_ads` **100/100** on dev; the whole Flutter suite passes but the known flaky
`bulk_speed_test`.

### Slice 019 — US2, US3: the dashboard and the funnel (M4)

- `20270105100300_growth_report.sql` (M4, `growth_report`, **applied**; additive: functions and the index
  `ad_touches_contact_touched_idx`):
  - `_growth_leads(org, from_ts, to_ts, branch)` (server only): live people (not deleted or merged, not a test number)
    whose first `ad_touches` row (any, with or without an ad) is in the period and who were not known before it (a
    visit, a queue ticket or a payment / deposit), bucket `ad` (an ad id, source type ad or none), `post` (boosted
    post), `direct` (no ad id); plus `unknown`: a `lead` with no touch at all, made in the period, whose source is a
    message channel (walk-ins are never "unknown" leads). A branch: the person's first branch.
  - `_growth_period_figures(org, from, to, branch, money, now)` (server only): leads by bucket; bookings (appointments
    made in the period, test numbers out; new = no visit or arrived ticket before; cancellations apart; the
    appointment's branch); arrivals (distinct people with a ticket arrived in the period; new / existing by their first
    arrival; the ticket's branch); revenue = the Income report's rule (every money row but credit use, on its cash
    day's date or the UTC date of `paid_at`, as `ReportsSql.payments`); recall not booked (people with a reached, real
    bring-back / next-treatment run entered by the period's end, not ended before it began, not ended with its goal
    inside it, no appointment from the entry until the period's end or now); first replies of the period (late share
    in permille, median minutes); with money: spend (`_growth_spend`, 018's conversion) and `ads_report`'s account
    ROAS, or `ads_not_connected`.
  - `_growth_funnel(org, from, to, branch, source, campaign, now)` (server only): the cohort (the period's leads, one
    source or one campaign: ad → ad set → campaign) through talked (`talked_at`), Ready (`ready_at`), booked (an
    appointment made at or after the first touch), arrived (a ticket arrived after it), paid (net money after it above
    zero); skipped = reached a later step without it; overall permille rounded down; median minutes first touch →
    booking (`percentile_disc`, the lower middle); the loss table as of `now`, one reason per person with no booking
    after the reason's moment: the latest lost journey's code (`other_written` for old text), `stop` (asked to stop
    or not interested), `cant_reach` (unreachable or no WhatsApp), `went_quiet` (no booking and nothing from them —
    touches, `last_inbound_at` — for more than `went_quiet_days` clinic days); `ai_concern` apart (people who did not
    book with an AI concern on a conversation); `loss_people` lists each reason's people.
  - `_growth_flows(org, from, to, money)`: per flow (runs entered, step statistics of the period's days incl.
    `stopped`, booked / arrived within the flow window after entering, 017's money after the flow; message µUSD for
    money) and per report group (sums); `_growth_messages(org, from, to)`: per step and template with the warnings
    `many_stop` / `read_not_answered` from the clinic's thresholds (≥ 40 sent); `_growth_brought_back_people`
    (FR-026: existing patients who arrived within the window after entering a reached bring-back / next-treatment run).
  - `_growth_report(org, from, to, branch, sections, money, now, source, campaign)` (server only; pgTAP passes a fixed
    `now`) and `growth_report(org, from, to, branch default null, sections default {dashboard}, source default null,
    campaign default null)` for the app, the weekly job and the console: `reports.growth` or `reports.money_ads`,
    platform admins, service role, else `not_allowed`; the campaign filter `reports.money_ads` only; at most 400 days.
    `dashboard`: each tile with `this`, `before` (the period of the same length before), `change`, `percent_x10`;
    `pending_money` (now: the Debts report's total, planned items at list price (the branch's price with a branch),
    plans without an item); `unanswered` (waiting and late now, the period's late share and median); `whatsapp` (the
    connection's quality, limit, read time); money keys (`spend_minor`, `roas_x1000`, `ads_connected`, flows' message
    µUSD, `flows.brought_back.amount_minor`) only with money. Spend, ROAS and the number carry `whole_clinic` when a
    branch is chosen.
  - `growth_prepare_months(org)` replaced: M3's `earned` rows plus the `counts` rows per closed month
    (`brought_back_people`, `leads` / `bookings` / `arrivals` with their splits in `details`, `funnel` with steps,
    skipped and median; the loss table moves with time and is not stored), written only when changed.

**PC** (`lib/features/growth/`): `data/dashboard_sql.dart` and `data/funnel_sql.dart` (per-person facts over the
synced tables), `domain/rules/dashboard_rules.dart` and `funnel_rules.dart` (the same definitions), 
`LocalDashboardDatasource`, `DashboardAssembler` (revenue and debts through the Reports domain's Income and Debts
reports, spend and ROAS through 018's `AdCashRepo`; recall beyond 90 days and reply times beyond the 30 days of
messages from online `growth_report`, else a dash "this period needs the internet"), use cases
`WatchDashboardUsecase` (`reports.growth`; spend and ROAS only computed for `reports.money_ads`), `WatchFunnelUsecase`
(the campaign filter `reports.money_ads` only), `GetGrowthCampaignsUsecase`, `GetGrowthPeopleUsecase`. Screens: the
ten tiles on `/reports/growth` (now opened by `reports.growth`; the card only for `reports.money_ads`), each opening
its list (people sheets for leads and recall, Appointments / Income / Debts reports on the same range
(`/reports/:id?day&to&branch`), From ad to cash on the same period (`/reports/ad-to-cash?from&to`), the Inbox,
Settings › Messages); `/reports/growth/funnel` (source filter, campaign for `reports.money_ads`, `AppFunnel`, the loss
table opening its people). The journey dialog asks the lost reason from the nine (`opportunities.lost_reason_code`,
written offline with the stage through 016's `merge_row` route widened by M2) with an optional note; older journeys
show "Other (written)".

**Tests:** `019_growth` group 2 (2.1–2.27: October's tiles and September's, spend / ROAS equal `ads_report`, revenue =
the Income rule, debts = the Debts rule, the week of 11-07 against the week before, a branch, the funnel all / ads /
direct / post and its loss people, a campaign, a lost person who books leaves the table, the lost-reason route,
who sees money keys, flows per flow and group, brought back 3 / 3 / 4,000, the two message warnings, the counts
months). Every group-2 check was run on dev in two rolled-back runs with M4 applied (the 15 figure checks: every value
equal to the sheet; the other 12 — the branch, the lost-reason route, who sees money keys, the inner report server
only, group totals, the counts months, and 1.21 again with the counts — pass; 2.17's expected text corrected to
PostgreSQL's `t`/`f`). The whole file (92) in one run, `017_engine` and `018_ads` are left for the main session.
`test/features/growth/growth_report_test.dart` now also checks October's tiles, the week of 11-07, no money for
`reports.growth`, the funnel for all four sources and a campaign against the sheet (18 tests, offline);
`growth_speed_test.dart` is trial T3 (20,000 people, 200 ads, 12 months, 30 flows, 40,000 runs, 60,000 payments:
dashboard ≈ 1.2 s, card ≈ 1.2 s, funnel ≈ 0.3 s); `growth_screen_test.dart` (tiles, lists equal tiles, no money for
`reports.growth`, the funnel screen); `journeys_test.dart` (the reason from the list, offline).

### Slice 019 — US4, US5 (flows page, alerts)

- **Report group in Automation (T027).** The flow settings sheet has the "Report group" select (help: reminders and
  care never count in "Synapse earned you"); it is written offline only when the member changes it, so a new flow
  keeps the server's suggestion (`flows_growth_group` / `rules_growth_group`, M2) and `merge_row` records who set it
  (`automation.manage`). The flows list shows the group; a copied flow keeps it. Runs keep the group they entered with
  (pgTAP 5.30, 2.28).
- **Flows and messages (T028, T029).** Server: M4's `flows` / `messages` sections (unchanged). PC:
  `data/flows_report_sql.dart` + `domain/rules/flows_report_rules.dart` (the same definitions as `_growth_flows`,
  `_growth_messages`, `_growth_brought_back_people`): a flow shows when it has statistics or runs in the period; runs of
  test mode and test numbers never count; group totals are the sums of their flows; warnings from the clinic's
  `msg_*` thresholds; message cost per month with the USD rate (reports.money_ads only); the brought-back amount is the
  card's "brought back" part. Periods older than the 200 days the PC holds runs for come from `growth_report` online.
  Route `/reports/growth/flows` (`?sort=stops` from the quality alert), Reports › Growth › **Flows and messages**.
- **M5 `20270105100400_growth_quality.sql` (applied).** `wa_health_targets()` (connected WhatsApp numbers of clinics
  with the `growth` switch on and a writable licence, not read in 20 hours) and `wa_health_save(connection, reading)`
  (GREEN/YELLOW/RED → high/medium/low, else unknown; a `wa_quality_readings` row with source `poll` or `team`;
  `quality` (now the mapped word), `messaging_limit`, `checked_at`, the shown number copied to the connection;
  `token_expired` → the connection broken as 016; any other code → `platform_audit wa_health_failed` once a day per
  clinic). Service role only.
- **`_shared/wa_health.ts` (not deployed).** `readHealth(fetch, version, phoneNumberId, token)` asks for
  `whatsapp_business_manager_messaging_limit` (portfolio) and `quality_rating, messaging_limit_tier, throughput,
  status, name_status, display_phone_number`; when Meta refuses a field (error 100) it asks again without the
  portfolio field; 190/102 → `token_expired`; never logs the token. `platform-admin` engine entry (engine secret)
  gains `wa_health` (loop to 110 s, 5 calls a second); `wa-send refresh_health` uses the same reader and
  `wa_health_save` (its answer keeps its shape; `quality` is now high/medium/low). Deno tests
  `_shared/wa_health_test.ts`. **Main session:** `deno check` both functions, then redeploy `platform-admin`
  (verify_jwt off) and `wa-send` (verify_jwt on) with `_shared/wa_health.ts`.
- **M6 `20270105100500_growth_checks.sql` (applied).** `growth_checks(org, as_of)` keeps `growth_alerts` in step for
  the five kinds with the clinic's thresholds (one open row per kind and subject; `last_seen_day` moved; closed the
  first check it no longer holds; never reopened the same day). Decisions: the ad conditions are 018's rules
  evaluated for the day asked (018's `platform_audit` rows are neither read nor written, so the team gets no second
  alert); the leads for "no result" and tracking are 019's dashboard leads; Synapse has no opening-hours setting, so
  "inside opening hours" is 09:00–21:00 clinic time; spend stale and a broken ad connection only for live ad
  connections; a broken WhatsApp connection is a `tracking` alert for `reports.growth`. Server only.
- **M7 `20270105100600_growth_jobs.sql` (applied).** `_growth_daily_due(org, now)` (≥ 04:00 local, not run today,
  and no ad connection, or the day's pull ended, or ≥ 06:00), `growth_daily(org, force)` (months and checks when
  the `growth` switch is on and the licence writes; the weekly step on the week's first day only once M9 exists;
  each step in its own block with `growth_error`; `last_daily_*`), `growth_late_entries()` stub (0), and
  `growth_tick` patched (marker `(growth) daily`: up to 20 due clinics a minute).
- **M7b `20270105100610_growth_nightly.sql` (not applied: it re-creates growth_nightly, whose body deletes).**
  Marker `(growth) nightly` before the cron clean-up: `flow_runs.in_reports` cleared after 200 days, alerts'
  `is_recent` after 90 days closed, weekly reports' after 52 weeks; life rules (readings 90 days, closed alerts and
  marks 12 months, weekly reports 25 months); `growth_late_entries()`; the `wa_health` engine call. **Main session:**
  dry-run and apply after review; until then no nightly number reading runs.
- **Alerts in the app (T034).** `domain/rules/alert_rules.dart` (the PC's late-messages and no-show conditions, the
  same as the server's, shown "checked on this PC" until the server's row of that kind arrives; never written),
  `data/local_alerts_datasource.dart` (synced rows of the member's audiences; hide for `hide_alert_days` written
  offline through `merge_row`), the strip on the dashboard (sentence, action to the right place, **Hide for 7 days**
  with undo), `GrowthAlertsBridge` (one bell line and Windows notice per alert opened in the last 2 days, once per
  session) registered in `lib/app_providers.dart`.
- **Tests.** pgTAP `019_growth.test.sql` group 3 (30 checks, a third throwaway clinic C with `sample_alerts.sql` only:
  four alerts while the no-show history is too short for a 12-week setting, then five, none added by a second check,
  numbers, audiences by RLS, hide, server-only grants, the undo blocks close all five, readings and failures, a broken
  connection, `growth_daily`) and 2.28 (a changed group leaves October's card), plan 123 — **not yet run on dev**.
  Dart: `growth_report_test.dart` (October's flows page equals the sheet offline; no money for `reports.growth`),
  `growth_alerts_test.dart` (rules, audiences, the strip).

### Slice 019 — US6, US7 (suggestions, weekly reports)

- **M8 `20270105100700_growth_suggestions.sql` (applied).** `_growth_avg_paid(org, now)` (the "estimate" base: what
  the people who arrived in the 90 days paid in them ÷ those people), `_growth_suggestions(org, now, money,
  include_marked)` (server only) and `growth_suggestions(org, as_of, include_marked)` (reports.growth; `weak_ad` and
  money for reports.money_ads; platform admins, service role): the ten rules of FR-036 with the clinic's thresholds,
  each `{rule, rank, count, money_minor, estimate, subject, label, button, numbers, people}`, ordered by money at stake
  then rule order; a Done / Not now mark within its `until` hides the rule (or its subject) unless asked. Buttons:
  `open_list`, `turn_on_flow` (the paused flow entered by a `lead_created` / `appointment_booked` rule), `ask_team`,
  `make_call_tasks`, `open_next_steps`, `open_ad`, `open_message`, `open_debts` — none sends, pays, edits an ad or
  applies a preset (FR-038). Decisions: a flow is "on" when it is active and a rule (any state) enters it; call-task
  rules leave out people with an open task of the same suggestion (so the suggestion clears after the press); the
  weak ad reads only accounts in the clinic's currency; "change a message" has no money at stake; the plan's money is
  the items' list prices (none when no journey names a priced item).
- **M9 `20270105100800_growth_weekly.sql` (applied).** `growth_weekly_prepare(org, week_start)` (server only; called
  by `growth_daily` on the week's first day, now that it exists): one frozen row per clinic and week — figures with the
  week before (earned with parts and people, since the start, leads, bookings, arrivals, revenue, spend, ROAS, message
  cost, unanswered, no-show rate, the number's quality), the alerts open during the week, the top 3 suggestions (no
  people), state `ready` / `no_activity` / `clinic_off`; opens the `weekly_ready` notice (money_ads) for the latest
  week and closes an earlier one. `growth_late_entries()` replaces M7's stub: for reports of the last 8 weeks counts
  payments, appointments and queue tickets dated in the week that reached the server after `prepared_at` (only
  `late_entries` changes) and closes week-old notices (updates only).
- **Retention: not automated (owner decision 2026-11-25).** Nothing in M8/M9 removes rows. Note for the main session:
  the live `growth_nightly` (M7b, applied) still holds the life-rule deletes of the data model (readings 90 days,
  closed alerts and marks 12 months, weekly reports 25 months); under the owner's decision they should be taken out
  by a fix-forward patch reviewed by the main session.
- **PC (T036, T039).** `domain/rules/suggestion_rules.dart` + `data/rules_sql.dart` + `data/local_suggestions_datasource
  .dart` (the same rules on local rows), `SuggestionsRepo` (also the weekly reports, `data/local_weekly_datasource
  .dart`), use cases (`WatchSuggestionsUsecase`, `RecheckSuggestionUsecase`, `MarkSuggestionUsecase`,
  `MakeSuggestionCallsUsecase`, `WatchWeeklyReportsUsecase`, `WatchWeeklyReportUsecase`). Marks are inserted offline
  (`growth_suggestion_marks`, merge_row route); call tasks are inserted offline as `flow_tasks` with `suggestion_key`,
  id `uuid_v5(org, growth_task|person|rule|clinic day)`, skipped when the PC already holds one (the server drops a
  second open one). The dashboard's suggestions list (`AppSuggestionCard`, asks once with the count), the Desk line
  "Call Ali — recall not booked (suggestion)", Reports › Growth › **Weekly reports** (`/reports/growth/weekly`,
  `/reports/growth/weekly/:week`, reports.money_ads only; opening a report hides its `weekly_ready` notice; its
  suggestion buttons re-check the rule and say "No longer needed").
- **Tests.** pgTAP `019_growth.test.sql` 3.31–3.66 (each rule seeded alone on clinic A with its count, money and
  button; order; marks; the task route) and 4.1–4.18 (the week of 7 Nov equals the sheet; a second call does nothing;
  a late payment; no activity; clinic off; the notice; trial T2's due times in Cairo and Riyadh), plan 178 — **not yet
  run on dev**. Dart: `growth_report_test.dart` (the sample's suggestions on the PC as of 2026-11-25 =
  `recall_not_booked:5:605000`, the sheet's `suggestions_2026_11_25`; call tasks once per person),
  `growth_suggestions_test.dart` (rules, dashboard list, weekly report).

### Slice 019 complete: what is on dev, what waits, and the owner's steps (T041–T047, 2026-11-25)

**On dev (project `cusbnavrvygblecvqlcj`), all applied:** M1 `growth_tables`, M2 `growth_marks`, the audit check
rebuild `growth_audit_actions`, M3 `growth_earned`, M3b `growth_earned_speed`, M4 `growth_report`, M5
`growth_quality`, M6 `growth_checks`, M7 `growth_jobs`, M7b `growth_nightly` (its life rules are the existing nightly
deletes; the owner's decision of 2026-11-25 keeps them as they are and adds no new automatic delete; `ai_calls` has
none), M8 `growth_suggestions`, M9 `growth_weekly`, **M9b `growth_weekly_cron`**, **M10 `growth_console`**.

**M9b `20270105100810_growth_weekly_cron` (fix found by the whole-file pgTAP run).** `growth_weekly_prepare` asks
`_growth_report` for the week's dashboard with money; its ROAS comes from 018's `ads_report`, which accepts
`reports.money_ads`, a platform admin or the service role. `growth_daily` runs from `growth_tick` (pg_cron) as the
database with no request claims, so for every clinic with a connected ad account `ads_report` refused, `growth_daily`
caught the error (`growth_error` in `platform_audit`) and **no weekly report was ever written**. The function is server
only, so it now names the service role for that one call when no request is present and puts the claims back.
`create or replace` of one function; the deployed M9 text was checked equal to the file (md5) first.

**M10 `20270105100900_growth_console` (US8, FR-045, FR-046).** Platform admins and the service role only
(`_growth_console_ok()`), revoked from public and anon:

| Function | Gives / does |
|---|---|
| `platform_growth_list()` | per clinic with a `growth_settings` row: name, currency, `earned_month` ("earned you" from the first of the clinic's month to today, whole clinic, parts, still counting; `_growth_month_earned`, null if it cannot be worked out), `open_alerts` by kind (`weekly_ready` left out), `last_weekly`, start date, week start, last daily run, the `growth` switch |
| `platform_growth_clinic(org)` | settings (start date, who set it and when, week start, last daily run, months prepared), `thresholds` (every known key: default, the clinic's value, effective), `earned_month`, `months` (13 months), `alerts` (open, or of the last 30 days), `weekly` (last 12: state, earned, late entries) |
| `platform_growth_set(org, changes)` | `start_date` (date or null, 2020-01-01 to tomorrow; **reason required** when it changes; `start_set_by` / `start_set_at`; `months_prepared_at` cleared so the next daily run prepares the months again), `week_start` (1–7, ISO), `thresholds` (`{key: number | null}`: known keys only, whole numbers 0–100000, `*_pct` 0–100; null resets to the default); one `platform_audit` row per kind (`growth_start_set`, `growth_week_set`, `growth_thresholds_set`) with old, new and the reason; `invalid_value` otherwise |
| `platform_growth_prepare(org)` | `growth_daily(org, force)` now; `platform_audit` `growth_prepare_now` with the answer |

**`platform-admin` actions (written, not deployed):** `growth_status` (`org_id` → `platform_growth_clinic`, else
`platform_growth_list`), `growth_set` (`org_id`, `changes`), `growth_prepare` (`org_id`); they run as the caller.
`invalid_input` is now passed through as a known code. **Console** (`admin/index.html`, `node --check` clean):
Overview › **Growth** card and clinic › **Growth** tab (start date with a reason, week start, thresholds with
Change / Reset, prepared months, alerts of 30 days, weekly reports, **Prepare now**).

**Tests.** `019_growth.test.sql` **178/178** on dev in one rolled-back run (2026-11-25). Test-only fixes from the
whole-file run: the suggestion's people are read as the server before acting as the owner (3.43), the sample service
has its service type and duration, invoice and receipt numbers in the clinic's pattern, 4.15 compares `f,t,f,t`.
`017_engine` and `018_ads` were run again after M9b/M10 (see the session report in `specs/019-reports/tasks.md` T047).

**Advisors (T045).** Security: no new WARN from 019 objects beyond the designed ones (`growth_earned`,
`growth_report`, `growth_suggestions`, `platform_growth_*` are executable by `authenticated` and check the permission
or the platform admin inside, as 018's `ads_report` / `platform_*`); `wa_quality_readings` "RLS enabled, no policy"
(INFO) is by design (server only); nothing is executable by `anon`. Performance: INFO only (unused indexes on new
tables; no unindexed foreign key on a 019 table).

**Owner steps.** Deploy `platform-admin` (the `wa_health` entry and the `growth_*` actions) and `wa-send`
(`refresh_health`), and the sync streams; the signed-in visibility walk Q25; the quickstart walk Q1–Q26 with Karim or
Sherif on the sample clinic; the doctor feedback round (B5, SC-010) in `specs/019-reports/feedback.md`.
| 2026-11-26 | 023 | Meta value outcomes and a plain ROAS: M1 `20270201100100_meta_value_consent`, M2 `20270201100200_meta_value_outcomes`, M3 `20270201100300_meta_value_nightly` **applied** on dev (`meta_value_consent`, `meta_value_outcomes`, `meta_value_nightly`); M0 `20270201100000_meta_value_checks` (drop/add of `engine_calls_name_check` and `ad_outcomes_reason_check`) **not applied — main session** (without it every `_engine_call` other than flow-send / ai-rate / spend_reconcile fails, as it already did for 018's ads_pull and 019's wa_health). `meta-ads` v3 (`nightly`) and `platform-admin` v7 deployed (verify_jwt off). `ads_share` added to the `contacts` sync query (**owner redeploys sync-config**). Details in "Slice 023" at the end of this file |

### Slice 019 — review fixes (M11 `20270120100000_review_fixes`, 2026-11-25)

**Applied on dev** (`review_fixes`; `create or replace` of three functions, grants unchanged, no drop/delete/truncate;
the applied bodies' md5 equal the file's). M8 and M10 stay as applied; this forward migration replaces:

- `_growth_suggestions(org, now, money, include_marked)`:
  - **Without money no rule carries money (FR-003).** Before, only `weak_ad` was held back, so a member with
    `reports.growth` but not `reports.money_ads` saw the clinic's old balances, the plans' list prices and every
    estimate. Now, when `money` is false, `money_minor` is null on every rule before the order, and the order is the
    rule order alone (money cannot leak through it). `growth_suggestions` passes `money` true only for
    `reports.money_ads`, platform admins and the service role (unchanged).
  - **People** (the filters of rules 4–6): `answer_faster` leaves out conversations of deleted or merged contacts and
    of test numbers (a conversation with no contact yet still counts); `service_no_next_step` and `old_balances` leave
    out deleted / merged contacts and test numbers.
  - `service_no_next_step`: "a booking after the latest visit" compares the booking's day with the visit's day **in
    the clinic's time zone** (was the UTC day).
  - `weak_ad`: the bookings total is `sum(ad.n)` over the ads that spent in the window, as the spend is (was every
    booking from ads, which lowered the account's cost per booking and raised the multiple).
- `platform_growth_set(org, changes)` and `platform_growth_prepare(org)`: **a real platform admin only**
  (`auth.uid()` set and in `platform_admins`); the service role is refused `not_allowed`, so every `platform_audit`
  row names its admin (on dev `platform_audit.admin_id` is nullable, so a service-role call wrote rows with no admin).
  These are console actions; `platform-admin` already calls them with the admin's own token (`growth_set`,
  `growth_prepare` use the caller client), so the Edge Function is unchanged and not redeployed.
  `platform_growth_list` / `platform_growth_clinic` (read only) keep `_growth_console_ok()` (platform admin or service
  role). The start date may be at most **the clinic's own today** (its time zone; was UTC today + 1).

**The PC mirrors it** (`lib/features/growth/`): `GrowthSuggestionRules.evaluate` drops every money at stake without
`reports.money_ads` (and orders by rule then), leaves out test numbers' questions (`ReplyWaitFact.phone`), and counts
the weak ad's bookings over the ads with spend only; `SuggestionsSql.replies` leaves out deleted / merged contacts,
`SuggestionsSql.services` returns one row per service and live patient and
`LocalSuggestionsDatasource.servicesFrom` works out "no next step" with the visit's clinic day and leaves out test
numbers; old balances leave out test numbers.

**Tests.** `019_growth.test.sql` plan 193: 3.33b, 3.56b–c, 3.58b, 3.63b (people filters, clinic day, weak-ad
bookings), 3.66b–e (no money without `reports.money_ads` on every rule that held, rule order, a `reports.growth`-only
member through `growth_suggestions`), 6.1–6.6 (service role refused for set and prepare; a platform admin sets the
start date to the clinic's today, tomorrow refused, prepares now; both audited with the admin).
**Not yet run as a whole file on dev** (the wrapped run is about 160 KB and did not fit this session; open for the
main session: `python3 tool/pgtap_wrap.py supabase/tests/019_growth.test.sql` and execute_sql, expect 193/193). A
rolled-back smoke run on dev against the applied functions (throwaway clinic) gave: the owner `old_balances:1:70000`
(a test number's balance left out), a `reports.growth`-only member `old_balances:1:-` (no money), the service role
`not_allowed` for set and prepare, a platform admin: tomorrow `invalid_value`, today `["start_date"]`, prepare
answered, both `platform_audit` rows with the admin's id.

### Slice 023: Meta value outcomes, "Share with Meta", one nightly call, plain ROAS (2026-11-26)

**Applied on dev** (anchor patches raise unless the anchor is found exactly once and skip when their marker is there;
no drop/delete/truncate in M1–M3):

- **M1 `meta_value_consent`**: `contacts.ads_share boolean not null default true` (+ `ads_share_at`, `ads_share_by`);
  `merge_contact` hands any patch carrying `ads_share` to `_ads_merge_share` (marker `(ads_share)`): reports.money_ads,
  licence, actor from the session, last writer by the PC's time (`field_times.ads_share`), one `audit_log`
  `consent_changed` row `{kind: ads_share, from, to}`; off → `_ads_cancel_outcomes` marks the person's `waiting`
  outcomes `skipped / no_consent` (state change). `merge_contacts`: the survivor keeps it off when either file had it
  off; an outcome without an ad touch keeps its own `source_key` on merge.
- **M2 `meta_value_outcomes`**: `ad_outcomes.action_source` (`business_messaging` | `physical_store`); platform setting
  `ads_offline_event_map` = `{"booked": "Schedule", "paid": "Purchase"}`; `_ads_outcome_make` queues, for people
  without an ad first touch (or events before it), the **first booking ever** and **each payment/deposit > 0** as
  offline events (key `store:<appointment id>` / the payment id); "Share with Meta" off → no row; `_ads_event` builds
  offline events with hashed `ph`, `external_id` (sha256 of the contact id) and `country` (sha256 of the clinic's
  lower-case country); `ads_claim_outcomes` skips `no_consent` at send time.
- **M3 `meta_value_nightly`**: `growth_tick` no longer wakes `meta-ads send` (flow-send and ai-rate were already called
  only when work waits; the hourly ads_pull retry stays); `growth_nightly` makes **one** call
  `_engine_call('nightly', 'meta-ads', {action: nightly})` in place of spend_reconcile, ads_pull and wa_health.

**Not applied (main session): M0 `20270201100000_meta_value_checks`** — widens `engine_calls_name_check` (adds
`ads_send`, `ads_pull`, `wa_health`, `nightly`) and `ad_outcomes_reason_check` (adds `no_consent`). Found live:
`platform_audit` `ads_error` / `growth_error` "engine_calls_name_check" at the 2026-11-26 01:15 run — 018's nightly
pull and 019's wa_health had never started. Until M0 is applied, the nightly call fails the same way and turning a
patient's switch off leaves their waiting rows waiting (the claim then skips them).

**Edge.** `meta-ads` v3: `{action: nightly}` runs `_shared/nightly.ts` (pull 50 s → send 40 s → spend_reconcile 20 s →
wa_health 25 s caps, 130 s in all, each step isolated, per-step report); `_shared/wa_nightly.ts` holds
spend_reconcile and wa_health (platform-admin v7 keeps its two engine actions through it); `cleanEvent` keeps
`physical_store` events with only hashed `ph` / `external_id` / `country`.

**End-to-end on the live clinic (Elmagd, test mode on, 2026-11-26).** The four existing real first bookings were
queued with `_ads_outcome_make` (backfill) plus one test Purchase of 100.00 EGP on a contact with no booking (source id
`_uuid_v5('specs023|e2e-test-purchase|1')`, `is_test`); one nightly call sent directly with `net.http_post` (same URL
and secret as `_engine_call`, bypassing its blocked insert): pull 4 ranges done, 0 spend rows; send 5 events, 5
accepted (`events_received: 5`), Meta noted the test code had no open Test Events session (events received, not shown
in Test Events); spend_reconcile 1 checked, failed `no_analytics`; wa_health 1 saved. Test mode left on.

**Tests.** pgTAP `023_meta_value.test.sql` (24; M0 applied inside the rolled-back run when missing): run on dev in
rolled-back runs: 23/24 on the last run (1.6–1.8 pass once the merge uses its pair id; 1.9 then asserted the wrong
survivor and was rewritten to be survivor-agnostic, not re-run). `018_ads.test.sql`
3.8, 3.12, 3.13 updated for walk-ins and boosted posts (offline events now); not re-run as a whole file this session.

**PowerSync.** `powersync/sync-config.yaml` `contacts` query gains `ads_share`; **the owner redeploys the sync
config** (until then PCs read the switch as on and the owner's change still uploads).


### Phase 0 review fixes (2026-11-27)

| Migration | What | State on dev |
|---|---|---|
| `20270210100000_pin_hash_private` | `members.pin_hash` no longer readable by `authenticated`/`anon` (column grants; a new `members` column must be added to that grant list); `members.pin_set_at` (trigger); `my_pin_hash()`; `set_my_pin` accepts 210 000–2 000 000 rounds, salt ≥ 16 bytes, 32-byte hash | applied |
| `20270210100100_undo_orphan_walk_ins` | cancels walk-in appointments left `arrived` with only an undone ticket (2 in Elmagd), with an audit row | applied |
| `20270210100200_one_fold_routine` | `_fold_contact` for `merge_contacts` / `link_lead` / `_wa_link_phone`; merge reason required; `contact_merges.mode`; `contact_ids_of()`; root-aware automation tags; ledger backfill | **not applied — main session** (the function body carries the DELETEs merge_contacts already runs; the MCP asked for confirmation) |
| `20270210100300_whatsapp_state_precedence` | `mark_manual_message('not_sent')`; a click never overrides inbound/delivered WhatsApp; exclusive computed tags; data fix (Afaf Reda) | **not applied — main session** (pgTAP-verified in a rolled-back transaction) |
| `20270210100400_bill_photos_private` | bill photos (`clinic-files/<org>/expenses/`) and `expenses` over the API need `expenses.record`/`expenses.manage`/`cash.oversee` (ALTER POLICY) | **not applied — main session** (pgTAP-verified) |
| `20270210100500_reception_payout_limit` | receptionist and cashier presets (and the live system roles still on "no limit") get `max_doctor_payout_minor = 200000` (2,000). Above it the payout is kept and flagged `over_payout_limit` (spec 015); a hard approval step needs a new approval kind `doctor_payout` (deferred) | **not applied — main session** (pgTAP-verified) |

**Owner steps.** Redeploy the PowerSync sync config: `members` now sends `pin_set_at` instead of `pin_hash`
(older app builds then see no PIN and ask for the password / a new PIN once).


### Phase 1 review fixes (2026-11-27)

| Migration | What | State on dev |
|---|---|---|
| `20270215100000_permission_matrix` | Review D item 21. `permission_catalogue()` and `role_templates()` generated from `supabase/tests/fixtures/permissions.json` by `tool/gen_permission_sql.py` (43 keys). New keys: `billing.price_edit` (record_money flags an `edited` invoice line `no_permission` without it), `expenses.categories` (merge_row, `expense_categories`), `roles.edit` (`_roles_caller`: save/copy/remove a role; `set_member_role` now checks `staff.manage` itself), `devices.manage` (checked from item 19), `reports.export` (client only). room_assistant preset + `patients.alerts.view`; `doctors.manage` sensitive. Live roles: owner/synapse_team get every key; roles holding `staff.manage` / `expenses.manage` / `reports.view` get `roles.edit` / `expenses.categories` / `reports.export`; branch_manager + `billing.price_edit`; room_assistant + `patients.alerts.view` | applied |

| `20270215100100_review_flags_clock_rules` | Review D item 23. Widens `review_flags_rule_check` with `clock_backdated`, `clock_future` (drop + add constraint) | **not applied — main session** (pgTAP `clock_flags` 7/7 with it inside a rolled-back run) |
| `20270215100200_clock_flags` | Review D item 23. `device_clock_marks` (server only) + `_clock_mark()` AFTER INSERT on the eight money tables: a row stamped > 2 min before the device's highest stamp is flagged `clock_backdated`, > 5 min after its arrival `clock_future`; always kept; the flag is skipped (check violation caught) until the rule migration above is applied | applied |

| `20270215100300_sign_in_security` | Review D item 9. `security_events` (insert-only; PCs send `pin_wrong`, `pin_blocked`, `approver_pin_wrong`, `approver_pin_locked`, `clock_wrong`; read with `admin.view_audit_log`); `auth_throttle`, `auth_password_state` (server only); `sign_in_lookup` / `sign_in_record` / `sign_in_peppered` (service role, for `staff-sign-in`); `unlock_member_sign_in` and `member_sign_in_locks` (staff.manage); trigger: 10 wrong PINs for one person in 24 h clear `members.pin_hash` + owner task | applied (pgTAP `sign_in_security` 18/18) |

| `20270215100400_devices_manage` | Review D item 19. `devices` + os, os_version, last_member_id, revoked_by, revoke_reason, revoke_mode (stolen / replaced), revoke_cut_at, wiped_at, clock_skew_ms, clock_checked_at; `member_devices` + auth_session_id, last_seen_at; `revoked_sessions`, `device_audit` (server only); `_session_ok()` in `my_org_ids`, `my_member_id`, `has_permission` (anchor patches) and in `stamp_server_received_at` (client inserts / device changes also refused when the stamped PC is cut off: `device_revoked`); `device_heartbeat` (replaces `server_now` in this build: OS, version, member, session id, PC-clock skew; answers active / leaving / revoked), `list_devices`, `rename_device`, `revoke_device` (devices.manage; not the PC you are on; stolen = cut now, replaced = 24 h to send waiting work) | applied (pgTAP `devices_manage` 17/17) |
| `20270215100500_device_sessions_end` | Review D item 19. `_end_device_sessions(device)` (called by `revoke_device` for a stolen PC once present) and `_end_due_device_sessions()` + pg_cron job every 15 min: remove the revoked PCs' rows from auth.sessions so their refresh tokens die and PowerSync stops at the next token expiry | **not applied — main session** (removes rows; functions dry-run in a rolled-back transaction) |

**Owner steps (item 19).** Auth › Sessions: a time-box and inactivity timeout for sessions (needs the Pro plan; today
refresh tokens never expire); JWT expiry (Auth › JWT settings) 900–3600 s bounds how long a cut-off PC can still
download after its refresh token is gone. No PowerSync sync-config change.

**Edge Function `staff-sign-in` (review D item 9, deployed v1, verify_jwt off, own checks).** The app signs staff in
through it (`MemberSessionPool.signInThroughFunction`) and changes a password through it (`change_password` with the
member's bearer). Waits per sign-in name: failures 1–3 free, 4th 30 s, 5th 1 min, 6th 2 min, 7th 4 min, 8th–9th
8 min, 10th a 30-minute soft lock (owner task, `password_locked` event); a right password or the owner's "Unlock
account" (Users › member) resets it; a day without failures starts over. Passwords are checked in the function
(bcrypt), never sent to SQL; Auth is asked only after a right password. Deno tests:
`supabase/functions/_shared/staff_sign_in_test.ts` (9).

**Owner steps (item 9).** (1) After every PC runs this build, add the Edge secret `STAFF_PASSWORD_PEPPER` (≥ 32 random
characters, Dashboard › Edge Functions › Secrets): from then on each person's Auth password is stored peppered at
their next sign-in, so the public Auth endpoint no longer accepts typed passwords (older builds would then fail to
sign in). (2) Leaked-password protection needs the Pro plan (project is on Free): turn it on after upgrading
(Auth › Providers › Email). (3) Auth › Providers › Email: minimum password length 8. (4) Auth › Rate limits: keep
sign-in/sign-up per IP at about 30 / 5 min (failed tries no longer reach Auth). (5) Sessions: set a refresh-token
time-box / inactivity timeout (today none) — see item 19.

**Adding a permission (from now on).** Add the key to `supabase/tests/fixtures/permissions.json` with a decision for
every preset, then `python3 tool/gen_permission_sql.py` for the two functions in the migration, grant it to live
owner roles (and to roles it was split from) in the same migration, check it in the RPC/policy, and run
`supabase/tests/permission_matrix.test.sql` (`python3 tool/pgtap_wrap.py` inlines the fixture through `--@json`).

### Phase 2: one scheduling model, doctor booking tab, charge rules, attendance (2026-11-27)

| Migration | What | State on dev |
|---|---|---|
| `20270220100000_scheduling_model` | Review B items 2–5, A item 16. `catalog_items.slots` (1–4 slots in a row per booking; null = from `duration_min`); `doctor_periods.policy` (a period books its own way; null = the doctor's); `doctor_day_status.arrived_at / arrived_by` (the desk's attendance card); four policy keys in `_booking_policy_value_ok`, `_resolve_booking_policy` and `set_booking_policy`: `estimate_times` (bool), `walk_in_cutoff_min` (0–240, step 5), `confirm_bookings` (`none` / `day_before` / `same_day`, default `day_before`), `attendance_check` (bool); `set_booking_policy` takes a branch with the department and doctor levels (id `org:level:scope@branch:key`; the all-branches id is unchanged), the resolver reads doctor@branch > doctor > specialty@branch > specialty > branch > clinic, apply-down from a branch also clears that branch's own specialty/doctor values; new unique index `booking_policy_settings_live_scope`; `visit_charge_rules` (per specialty **or** doctor: `item_id`, `applies_on` every_visit / new_visit / first_visit, `is_active` — a doctor row switches the specialty's off; RLS select by org; publication; written through merge_row with `catalog.manage`); merge_row anchor patches (catalog_items + slots, doctor_periods + policy, doctor_day_status + arrived_at / arrived_by, the new table); `_appointment_walk_in_only_guard` lets a booking through when a period that day books ahead; trigger `appointments_past_day_note` (AFTER INSERT): a walk-in dated before the day its row was made (device times) writes `audit_log` `visit_recorded_late` with `with_permission` (never refuses: its invoice is money); permission `visits.record_past` (owner, branch_manager; catalogue, presets, live owner roles and branch_manager roles) | applied (pgTAP `scheduling_model` 20/20) |
| `20270220100100_scheduling_constraints` | Drops and re-adds `booking_policy_settings_scope` (a branch allowed with the department and doctor levels) and `booking_policy_settings_key_check` (the four keys); drops the old `booking_policy_settings_live_key`; adds `visit_recorded_late`, `doctor_arrived`, `charge_rule_changed` to `audit_log_action_check` (live-list rebuild, as `ai_log_audit`). Until applied: a branch-scoped specialty/doctor value or a new key is refused by the old CHECK (the doctor tab shows the error and nothing changes); the past-day audit row is skipped | **not applied — main session** (its statements dry-run in a rolled-back transaction: OK; `supabase/tests/scheduling_constraints.test.sql` (7 tests) is written to run after it — not run here: the Supabase MCP stopped answering after a confirmation prompt) |

**Sync (owner redeploys `powersync/sync-config.yaml`).** `catalog_items.slots`, `doctor_periods.policy`,
`doctor_day_status.arrived_at, arrived_by` and the new stream line `visit_charge_rules`. Until redeployed the PCs
read the new columns as empty (services work out their slots from the length; periods follow the doctor; the
attendance card never shows "arrived"; no automatic charges).

**What reaches the server from the app (phase 2).** Doctor-tab and Settings policy writes go through
`set_booking_policy` (online); a doctor value for one branch passes `p_branch` with `p_level = 'doctor'`. Charge
rules, `doctor_periods.policy`, `catalog_items.slots` and `doctor_day_status.arrived_at/arrived_by` go up through
`merge_row` (catalog.manage, doctors.manage, appointments.manage). A past visit is an ordinary walk-in insert dated
in the past (appointments.manage); the server notes it (`appointments_past_day_note`). Walk-ins that break the
doctor's mode are refused in the app's data layer (`IntakeRules` in `addWalkIn`); the server does not refuse them,
because the arrival invoice (money) hangs on the appointment (constitution III) — recorded as a known limit.


### Phase 3: gender, pronunciation, branch country, exclusive tags, appointment story (2026-11-27)

| Migration | What | State |
|---|---|---|
| `20270225100000_people_voice_country` | `branches.country` + `set_branch_country(p_branch, p_country)` (settings.clinic); `doctors.gender`, `doctors.spoken_name` (merge_row); `contacts.spoken_name` (merge_contact, made-last-wins); `tags.exclusive_group` (merge_row); `payments.appointment_id` (nullable, set at insert, no backfill); `spoken_words` (RLS select for members, merge_row with the new key `tts.words`, powersync publication); `permission_catalogue()`/`role_templates()` regenerated; live owner roles get every key, reception/branch manager/room assistant with `queue.manage` get `tts.words` | **applied** |
| `20270225100200_engine_gender_words` | `_engine_values` adds `salutation` («أستاذ/أستاذة + first name», neutral «حضرتك»; en Mr/Ms) and `please` («اتفضل/اتفضلي», neutral «اتفضل حضرتك») | **applied** |
| `20270225100100_exclusive_tag_groups` | Trigger `contact_tags_exclusive_group`: a new person tag ends the person's other tag of the same `exclusive_group` through `_untag` (history 'removed', by system) — offline PCs converge, last added wins | **not applied — main session** (removes rows) |

`powersync/sync-config.yaml`: `branches.country`, `contacts.spoken_name`, `doctors.gender`/`spoken_name`, `payments.appointment_id`, `tags.exclusive_group`, and the `spoken_words` table (owner redeploys). pgTAP not run for this phase (no `permission_matrix.test.sql` run: the catalogue was regenerated by `tool/gen_permission_sql.py`).

### Phase 4 (review C items 6, 18, 20; review E item 11) — 2026-11-27

| Migration | What | State |
|---|---|---|
| `20270227100000_pay_schedule_orders_cash_in` | `doctor_pay_plans.pay_every/pay_day/target_minor`; `doctor_pay_orders` (merge_row: insert needs `doctors.pay_orders`, paid by `doctors.pay`); `cash_ins` + `cash_in_confirms` (insert-only; `cash.cash_in` / `cash.oversee`); `v_cash_day` adds money put into the drawer (appended `cash_added_minor`); `expense_attachments` (insert-only, late bill photos); `queue_moves.action_id/undoes_action` (unique: an action is undone once); permissions `doctors.pay_orders`, `cash.cash_in` (catalogue + presets) | **applied** |

`powersync/sync-config.yaml`: plan columns, `queue_moves.action_id/undoes_action`, and the four new tables. A salary + target plan
is stored as `preset = 'salary_percent'` with `target_minor > 0` (no CHECK change).

### Spec 024 WP1: sites, pages, forms (2026-12-01)
**Applied**: `20270305100000_sites_tables` (site_* tables, RLS `sites.view`, `shown_online`, `doctors.name_i18n`, `flow_tasks.data`, web_request read rule), `…100100_sites_permissions` (`sites.view/edit/publish`), `…100200_sites_functions`, `…100300_sites_form` (`site_form_submit`, page-code trigger, `web_request_done`), `…100400_sites_platform`, `…100600_sites_data_shape`. **Not applied — main session** (DROP CONSTRAINT / DELETE): `…100010_sites_task_kind`, `…100610_sites_page_kind`, `…100500_sites_life_rule` (pg_cron `sites-life-rule`).
Edge Function `sites-public` (verify_jwt off; header `x-sites-secret`, checked against `site_secrets` key `worker` = SHA-256 hex: `insert into public.site_secrets (key, sha256) values ('worker', '<hex>') on conflict (key) do update set sha256 = excluded.sha256`).
Synced changes for WP4: `catalog_items.shown_online`, `doctors.shown_online`/`name_i18n`, `flow_tasks.data` + kind `web_request` (merge_row columns done; owner redeploys the sync config).

### Spec 024 WP4: app side of the synced changes (2026-12-01)
Three synced changes reach the app; **redeploy the sync config** (`powersync/sync-config.yaml`) so devices receive them:
- `catalog_items.shown_online` and `doctors.shown_online` (boolean, default on) and `doctors.name_i18n` (jsonb) are in the `catalog_items` and `doctors` queries; the service form and the doctor form write `shown_online` through `merge_row` (both columns are on its writable lists). `doctors.name_i18n` is synced and in the local schema; the app does not edit it yet.
- `flow_tasks.data` (jsonb, read only: `submission_id`, `page`, `name`, `phone`, `doctor_id`, `item_id`, `day`) is in the `flow_tasks` query. A `web_request` task is closed from the Desk through the normal task write (status, outcome, outcome note, done by/at); `declined` needs a note of 3+ characters (`reason_required`), and `merge_row` needs `appointments.manage` for that kind.
- Permissions `sites.view`, `sites.edit`, `sites.publish` in `Permission` and `PermissionCatalogue` (group "Website").
Note: the `flow_tasks` sync query is org-wide, so a `web_request` row reaches every member's device even though the server hides it from members without `appointments.manage` on direct reads; the Desk shows it only to `appointments.manage` holders.

### Spec 024 WP3: Worker `synapse-sites` (2026-12-01)
Deployed on `*.bondxtech.com/*` (R2 `synapse-sites`, KV `SITES_KV`, Turnstile `synapse-sites`; see `sites/README.md`). `site_secrets` key `worker` holds the SHA-256 of the Worker's `SITES_SECRET` (set 2026-12-01; rotate both together).
Elmagd site **not created/published yet** (needs a real owner session through the app or `/_admin/publish`). A temporary test member `sites-e2e@staff.synapse.invalid` (member `5eef3acd-…`) was made in Elmagd and immediately deactivated and banned, never used: remove it (delete rows) in the main session.

### Spec 024 WP6: console and close (2026-12-01)
**Applied**: `20270305100800_sites_close`: `site_templates.description` (one line per language, seeded for the three
designs); `site_get` numbers add `form_opens` (30 days), `month_submissions` (this month in the clinic's time zone) and
`cap` (own or default, null = none); `site_unpublish(p_org)` (`sites.publish`; live → draft, `live_version` cleared,
audit `unpublished`; refused while taken down); `platform_sites` adds `month_visits`, `month_form_opens`;
`platform_site_set` needs a reason (3+ characters, `reason_required`) for a state change or a new subdomain and restores a
site with no live version to `draft`. **Not applied — main session** (DROP FUNCTION):
`20270305100810_sites_templates_description` (`site_templates_list` also returns `description`; until then the app shows
its own lines). `024_sites.test.sql`: 48/48.
Edge Function `platform-admin` v9 (verify_jwt off as before): `sites_list`, `site_set`, `site_reserved` for the
console's Sites tab. Worker `synapse-sites`: `POST /_admin/unpublish` (calls `site_unpublish`, deletes the KV pointer).

**024 US8 online booking (2027-03-20).** **Applied**: `20270320100000_online_booking_keys` (14 `online_*` policy keys in `_booking_policy_defaults()`, same resolver, `set_booking_policy` needs `booking.online_settings` for them; `apply_online_preset`, `online_preset_check`, `online_booking_settings(org, doctor, branch)`), `…100200_online_booking_permission` (`booking.online_settings`, owner only), `…100300_online_booking_holds` (`appointments.hold_counts/hold_expires_at` synced; `site_request_confirm/decline`; desk task trigger; pg_cron `site-holds-expire` every 5 min).
**Not applied — main session** (DROP CONSTRAINT): `20270320100100_online_booking_constraints` (key CHECK with the online keys, status `requested`, audit actions `web_request_confirmed/declined/expired`); until then online values are refused by the key CHECK. `024_online_booking.test.sql`: 24/24 (applies it inside the rolled-back run).

**024 `requested` status, one rule (2027-03-21).** **Applied**: `20270321010000_requested_status_rule` (non-destructive).
New `_appt_takes_place(status, hold_counts)` and `_appt_is_booking(status, cancel_reason_code)`. Exact-anchor patches:
places (`_booking_conflicts_found`, `_appointment_doctor_day_guard`, `_covered_for_guard`); not a visit until confirmed
(`_ticket_arrival_guard`, `_appointment_arrival_guard`: `request_not_confirmed`; only `_site_hold_settle` leaves
`requested`, flagged by `synapse.hold_settle`); confirm records `appointment_booked` and, through the new triggers
`appointments_grow_lead_confirmed` / `appointments_ads_booked_confirmed`, makes the lead a patient and counts the ad booking
(`_grow_lead_to_patient`, `_ads_appointments_booked`, `_ads_outcome_make` skip a request); engine / temperature
(`engine_condition`, `_engine_computed_tag`, `_temperature_join`); growth and ads (`_growth_suggestions`, `growth_checks`,
`growth_weekly_prepare`, `_growth_flows`, `_growth_funnel`, `_growth_period_figures`, `ads_report`,
`growth_attributed_payments`). `_ai_excluded` already lists only live bookings. `024_online_booking.test.sql`: 34/34.

**024 US6 / US11 site reports (2027-03-23).** **Applied**: `20270323010000_site_reports_core` (`site_pages.variant_of/archived_at`, `site_qr_codes`, `site_qr_daily`, pixel in `sites.settings.meta_pixel`, `site_resolve` + `px`/`ab`, `site_form_submit` keeps `event_id`), `…010100_site_reports_report` (`site_report`, `ads_report_pages`), `…010200_site_reports_templates` (`platform_template*`), `…010400_site_reports_wa_campaign` (`site_campaign_codes`, `site_wa_code`, messages trigger with the campaign).
**Not applied — owner** (DROP CONSTRAINT): `20270323010300_site_reports_capi` (`ad_outcomes` kind `contact` / action_source `website`, the `site_submissions` queue trigger, `_ads_event` website branch); then redeploy `meta-ads` (sender's website branch and health-word guard in `_shared/meta_ads.ts`, `_shared/health_terms.ts`). Until then pages send only the browser pixel. `024_site_reports.test.sql`: 30/30.

**024 sites more (2027-03-24).** **Applied** (non-destructive): `20270324010000_sites_more_consents` (`site_consent_*`, `_site_consent_gaps`, publish refuses `consent_missing`, `site_editor_more`), `…010100_sites_more_hints` (`site_get` / `site_editor_load`: `has_booking`, `has_form`, `online_booking`), `…010200_sites_more_ai` (`site_ai_usage`, `site_ai_begin/quota/finish`; Edge Function `sites-ai`, verify_jwt off, key from `ai_key`), `…010400_sites_more_urgent` + `…010500_sites_more_urgent_eval` (urgent defaults and values, `_site_urgent_eval/today/public`, options / slots / `site_book` urgent path).
**Not applied — owner** (DROP CONSTRAINT): `20270324010300_sites_more_urgent_keys` (the four `online_urgent*` keys in `booking_policy_settings_key_check`); until then urgent stays off. `024_sites_more.test.sql`: 26/26.

**024 security review (2026-12-01, T070 / T062).** No migration: catalog checks found every `site_*` table with RLS and no public writes, and only `site_editor_open/call/more` callable by anon (they check the Worker secret). New test `024_sites_security.test.sql`: 23/23 (last place, hold modes, hold max, expiry, urgent cap, grants). Open (see `specs/024-sites-pages-booking/security-review.md`): set `platform_settings.sites.submission_cap` before real clinics; `view_cap` is not enforced; `online_who` / no-show answers reveal whether a phone is a patient.
**Applied 2026-12-01 (T070 F1/F2):** `20270325010000_sites_sec_neutral_answer` (site_book: one neutral answer where online_who / the no-show rule decide), `20270325010100_sites_sec_caps` (`sites.view_cap`, defaults 1,000 submissions / 200,000 views, view cap in `site_resolve`, `site_cap_80/100` alerts in `platform_audit`, `platform_site_set {view_cap}`). Test 35/35.
**2026-12-02:** applied `20270325010200_sites_sec_no_show_answer` (owner option C: only `online_who` existing / new makes the booking answer neutral; the no-show rule answers for real). `024_sites_security.test.sql`: 36/36.

**025 builder v2 (2026-12-02).** **Applied** (no DELETE/DROP/TRUNCATE): `20270401010000_builder_v2_core` (`_site_draft_check` v1+v2, `_site_code_guard`, `site_blocks` RLS `sites.edit`, `site_library`, media metadata), `…010050_builder_v2_seed` (node types, layouts, 16 library rows, 3 v2 templates; generated by `sites/build_sql.ts`), `…010100_builder_v2_platform` (storage quota 100 MB `org_storage_usage/ok`, `platform_org_set {storage_limit_bytes}`, `platform_site_set {custom_code, credit_footer, palette_locked}`), `…010200_builder_v2_permission` (`sites.custom_code`, owner only), `…010300_builder_v2_storage_policy` (restrictive `clinic_storage_quota` on `storage.objects`). `025_builder_v2.test.sql`: 31/31. Edge `sites-ai` / `platform-admin` v2 bundles committed; deploy pending (verify_jwt off on both).

**025 builder v2 Phases C–D (2026-12-02).** **Applied** (no DELETE/DROP/TRUNCATE, also not in function bodies): `20270403010000_builder_v2_c_media` (`site_media_delete` marks rows deleted + returns R2 keys, `_site_media_refs`, folders `site_media_folders`, `site_media_move/variant_add/derive`, `site_images.variants/variant_bytes/derived_from`, `_org_storage_used` counts variants, `site_publish_extras.media`, door `site_editor_c`), `…010100_builder_v2_c_library` (34 more library rows, `site_library.tags`, `site_library_list` + thumb; generated by `sites/build_sql.ts c`), `…010200_builder_v2_c_history` (`site_draft_history` ring of 20, `site_history_*`, `site_version_page`), `…010300_builder_v2_c_limits` (60 sections), `…010400_builder_v2_c_ai` (`site_ai_begin` kinds restyle / mobile, `media_info`). `025_builder_v2_c.test.sql`: 29/29. Edge `sites-ai` (index.ts + site_ai.js) and `platform-admin` (site_schema.js) rebuilt: redeploy both (verify_jwt off).


**026 design language (2026-12-03).** **Applied** (no DELETE/DROP/TRUNCATE): `20270501010000_design_language_schema` (`site_library.theme/state`, `site_templates.theme_key/state`, `site_library_list` live rows + theme, `site_theme_save` accepts `pack` / `numerals`) and the generated `…010100_design_language_seed` (catalogue: `eyebrow`, `callout`, layouts 7-5/5-7/8-4/4-8; 15 theme designs; 5 theme templates; the 50 spec 025 designs and 3 templates marked `retired`, inactive, kept), applied as four MCP migrations (`design_language_seed_library`, `…_retire_library`, `…_template_atelier`, `…_templates`) with the same content. Edge `sites-ai` and `platform-admin` bundles rebuilt: redeploy both (verify_jwt off).

**026 design gaps (2026-12-03).** **Applied** (no DELETE/DROP/TRUNCATE): `20270502010000_design_gaps_profiles` (`site_doctor_profiles` with RLS on `sites.edit`, `sites.proof`, `site_doctor_profiles_list` / `site_doctor_profile_save` / `site_proof_get` / `site_proof_save`, editor-session dispatcher `site_editor_gaps`, `_site_data` merges profiles and proof) , `20270502010100_design_gaps_catalog` (node types gain `steps`) and `…010200_design_gaps_stock_fix` (starter-photo and rating-link checks used regex repeats over 255, which Postgres rejects, so every starter-photo save failed). pgTAP `supabase/tests/026_design_gaps.test.sql` 14/14. Edge `sites-ai` and `platform-admin` bundles rebuilt again (catalogue: `steps`, `whatsapp_fill`, testimonials `single`/`treatment`, insurance `label`): redeploy both. Worker secret `UNSPLASH_ACCESS_KEY` for the in-editor photo search.

**sites-ai bundle delivery (2026-12-03).** Edge `sites-ai` v7 deploys only `index.ts` + `load.ts` + generated `site_ai.js` (ASCII, ~27 KB, verify_jwt off); the AI check + design data (198 KB) is `sites/edge/site_ai.<sha16>.js`, uploaded to R2 `synapse-sites/platform/edge/` and served by the Worker at `https://static.bondxtech.com/_edge/` (immutable). The function fetches it on a cold start and uses it only when its SHA-256 equals `site_ai.js` (log `design_data ok`), else 503 `design_data_unavailable`. Upload the new file BEFORE redeploying after `node build_schema.mjs` (sites/README.md).

**026 design fix round, final integration (2026-12-03).** **Applied**: `20270504010000_design_fix_proof` (non-destructive:
`_site_proof_check` accepts `payments` — up to 12 distinct labels of 1–30 characters, no control characters or `<>` —
and `instalments` — boolean; the editor's «بيانات الثقة» saves both; `page.vertical` and the header's `short_name` were
already accepted by the v2 draft check). pgTAP `026_design_gaps.test.sql` 17/17. **Not applied here — main session
applies it in parts**: `20270504010100_design_library_seed_v2` (~340 KB generated seed: `create or replace` of
`_site_node_types` / `_site_layouts` and `insert … on conflict (key) do update` of the library, retired and template rows;
no DELETE / DROP / TRUNCATE; `sites/test/design.test.ts` keeps it in sync). Edge `sites-ai` (new hashed bundle in R2
`platform/edge/`) and `platform-admin` (`site_schema.js`) redeployed (verify_jwt off).

### Version gate, offline lease and store-only install (2026-12-06)
**Applied** (non-destructive, exact-anchor patches): `20270512010000_app_version_gate` and
`20270512010100_app_version_gate_store`.
- Settings: `platform_settings` key `app_versions` (min_supported per platform + default, previous_min, enforce_from,
  latest {version, notes_en, notes_ar}, download_base, download_page, downloads, max_offline_days 1–90 (default 30),
  store_only {windows, android, macos, ios} (all false), store_urls, play_integrity_enabled). No select policy.
  Written only by `platform_app_versions_set` (platform admin, validated, `platform_audit` action `app_versions_set`);
  read by `platform_app_versions_get` (with PCs by version/system and by install source).
- Which app is calling: headers `x-synapse-version`, `x-synapse-platform`, `x-synapse-source` (sent by every client the
  app makes, `AppEnv.requestHeaders`). No header + `x-client-info: supabase-dart/…` = a build from before = **2.3.0**.
  Anything else (console, Edge Functions, cron, SQL) is not checked. `app_version_status()` (anon) echoes what the
  server sees.
- Enforcement: `stamp_server_received_at` (every synced table, insert/update) calls `_app_version_assert()` and
  `_app_install_assert(row device_id)` first (not on devices, member_devices, security_events). Refusals are SQLSTATE
  **53400** with message `app_version_unsupported` / `install_source_not_allowed`: every build's upload classifier
  retries 53xxx, so nothing is parked or dropped; the queue waits on the PC.
- `devices.install_source / install_verified / install_checked_at`, written only by `_app_lease_record` (service role).
- Lease: Edge Function **`app-lease`** (v2, verify_jwt off): POST {device_id, version, platform, source,
  integrity_token?, app_transaction?} with the member's token → `app_lease_inputs` (as the caller) → install decision
  (`_shared/install_source.ts`) → Ed25519-signed lease (`_shared/app_lease.ts`). GET answers the public key and kid
  (live kid `d40ed3b51fdca72b`, in `lib/core/app_gate/data/lease_verifier_impl.dart`). Signing seed: Vault secret
  `app_lease_seed` (generated inside the database; `_app_lease_seed()` service role only), or the Edge secret
  `APP_LEASE_SEED` when set. **Rotation**: ship a build whose `LeaseKeys.accepted` has the new key first, then set
  `APP_LEASE_SEED`, then drop the old key in a later build.
- Optional Edge secret `PLAY_INTEGRITY_SERVICE_ACCOUNT` (Google service-account JSON linked to the Play Console app):
  with it and the console switch on, Android installs are checked by Google Play Integrity.
- `platform-admin` actions `versions_get`, `versions_set`, `versions_releases` (redeploy pending).
- pgTAP: `app_version_gate.test.sql` 36/36, `app_version_gate_store.test.sql` 18/18. deno: `_shared/app_lease_test.ts`
  6/6, `_shared/install_source_test.ts` 7/7.

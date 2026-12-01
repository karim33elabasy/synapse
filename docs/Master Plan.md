# SYNAPSE — Master Plan

Nov 9, 2026 · @Karim

## 1. Product summary

Status: revised 11 November 2026 after the Spec Kit setup. The binding rules are in `.specify/memory/constitution.md`; where this plan and the constitution differ, the constitution wins. The look and behaviour of every screen is defined in `docs/DESIGN_SYSTEM.md`, code conventions in `docs/ARCHITECTURE.md`, and every Supabase step, convention and snippet in `docs/SUPABASE.md`.

SYNAPSE is one multi-tenant system for medical facilities, built in two phases. Phase 1 is the clinic's official daily system: patients, doctors, booking and queue, billing, cash, doctor accounts and reports, working with or without internet. Phase 2 adds the marketing engine on the same data: tags, rules, WhatsApp journeys, offer pages and message reports.

**Who uses it**

| User | Default role | Main work |
| --- | --- | --- |
| Receptionist | Receptionist | Register patients, book, check in, run the queue, record the visit from the doctor's slip, collect money, close the cash day |
| Accountant | Accountant | Expenses, doctor statements and payouts, insurance claims, financial reports |
| Branch manager | Branch manager | Everything in one branch, approvals, schedules |
| Clinic owner | Owner | Everything in all branches, roles, prices, reports |
| Us | Platform admin | Create clinics, licences, setup, data import, support, and in Phase 2 the marketing content |
| Doctor | Not a user yet | Has a full profile, schedule and financial account on the system, but does not log in |
| Patient | Not a user yet | Receives messages in Phase 2; a mobile app comes later |

Roles are fully custom per clinic (section 5); the four above are templates each clinic starts with.

**What ships, in order**

| Release | What it contains | Proven when |
| --- | --- | --- |
| 1A · Reception day | Patients, sign-in with PIN, sync, services and prices, doctors and shifts, fixed-time and walk-in booking, queue, visit recording, invoices and payments, cash day, PDF receipts, Today screen, Arabic and English. Two fixed roles (Owner, Receptionist); we set the clinic up ourselves | The dental pilot clinic runs full working days on it, including a day with the internet cut |
| 1A+ · Reception complete | Role editor, limits and approvals, licence states, the other three booking policies and conflicts, doctor absence, full patient profile and merge, setup wizard, guided steps engine | The multi-specialty pilot clinic runs its reception on it with several booking policies side by side |
| 1B · Full accounts | Expenses, doctor earnings and payouts, insurance and contracted companies, treatment plans and instalments, attachments, owner reports, daily summary, data import | The multi-specialty pilot clinic closes a month and the doctor statements match its own books |
| 2A · Marketing core | Consent, tags, rules, templates, journey engine and list builder, WhatsApp Cloud API, message tracking | A real journey sends on schedule and stops when the patient books |
| 2B · Pages and reports | Offer landing pages, marketing reports, replies inbox | Bookings are attributed to journeys |
| Later | Inventory and labs, doctor workspace (dental chart, prescriptions), visual journey canvas, patient app, tax e-receipt link, other verticals | Demand from paying clinics |

**Not in this plan's build scope**

- Clinical records written by the doctor (notes, prescriptions, dental chart): they wait for the doctor workspace.
- Inventory and lab orders: until that module, materials and lab bills are recorded as expenses or as a cost on the invoice line.
- Online payment gateways, SMS, AI content generation.
- Integration with the Egyptian Tax Authority e-receipt system (section 15 explains what to check).

## 2. Principles and the UX contract

Two sets of rules govern every feature: how we build, and what the receptionist experiences. Both go into the Spec Kit constitution (section 12) and every spec is reviewed against them.

**How we build**

1. **Simple first.** One database, one backend (Supabase), one Flutter codebase. No microservices, no message brokers, no custom servers.
2. **Offline-first.** The app reads and writes a local database; the server confirms and shares. No screen in Phase 1 may need the internet to do its daily job. Sending a message to a patient is an allowed online exception (constitution 1.4.0, II).
3. **Near-zero running cost.** Free tiers while building and piloting; a small fixed bill only once clinics pay (section 3).
4. **Money is never edited.** Invoices, payments, expenses and payouts are insert-only. A mistake is fixed by a reversing entry with a written reason.
5. **Generic core, vertical presets.** Core tables speak of contacts, items and events. A clinic is a preset (labels, specialties, services, starter journeys); academies and medical sales become new presets, not new code.
6. **Clean architecture, feature first.** Three layers per feature (domain, data, presentation), one use-case class per action, built as runnable vertical slices: every spec ends with a screen that works in the app (`docs/ARCHITECTURE.md`).
7. **The database is the source of truth.** Rules that must never break (tenant isolation, permissions, totals, consent, dedupe) live in Postgres constraints, RLS and functions, not only in Flutter.
8. **"Do not message" beats everything.** The default is to send: a number with no recorded permission is a warning shown to the person who builds the flow, never a block. A person marked "do not message", or who wrote "stop", receives no system message; this, and quiet hours, are checked when a message is queued and again when it is sent (constitution 1.4.0, XII).
9. **Safe by default.** Anything risky starts as a draft, needs a reason, or needs approval.
10. **MVP discipline.** Build what the two pilot clinics need; every "later" idea goes to a backlog file, not into the code.

**The UX contract**

| # | Promise | How it is enforced |
| --- | --- | --- |
| 1 | Usable with no training by a receptionist with basic education | Acceptance test for every release: a new person registers, books, checks in and collects from one patient without help |
| 2 | Arabic and English from day one; a new language is one translation file | All text lives in one JSON file per language (`easy_localization`) behind `<Feature>Strings` keys; a test fails when the files differ or text is written inside widgets; right-to-left and left-to-right layouts both tested |
| 3 | Plain everyday words, not terms | One approved glossary per language; every field that can confuse has a short hint beside it |
| 4 | The most frequent actions are the most visible | The Today screen opens on five large actions (new patient, book, check in, collect, queue); rare actions sit in menus; keyboard shortcuts for the five |
| 8 | It looks and feels premium | One design system (`docs/DESIGN_SYSTEM.md`): tokens, shared components, a running component gallery, and a checklist every screen passes |
| 5 | The system behaves like a helpful colleague | Guided steps: short cards that say what to do next, each with a button that does it and a "Done" tick (section 7.2) |
| 6 | Nothing is lost | Queue moves, discounts, voids, refunds and schedule changes need a reason and are logged with who and when |
| 7 | Work never stops when the internet does | Offline-first design (section 4), tested by cutting the network during a working day |

One accepted trade-off: low cost comes before hardened security, but three basics stay because they are free and the data is medical. Row Level Security for tenant isolation, an encrypted local database on each PC (PowerSync's SQLCipher build, key kept in the Windows credential store; proven on Windows in slice 001), and no patient data in logs or URLs.

## 3. Tech stack and running cost

Building and piloting costs about the price of a domain. With paying clinics the fixed bill is about $74 a month (Supabase Pro $25 plus PowerSync Pro $49), or about $25 plus a small server if PowerSync is self-hosted.

| Layer | Choice | While building and piloting | With paying clinics |
| --- | --- | --- | --- |
| App | Flutter, one codebase: Windows desktop first, tablet-adaptive; mobile screens added later in the same code | $0 | $0 |
| Local data and sync | PowerSync: SQLite on each PC kept in sync with Postgres | Free plan: 2 GB synced a month, 50 devices online at once, paused after 1 week with no activity ([pricing](https://www.powersync.com/pricing)) | Pro from $49/month, or the free self-hosted Open Edition on a small server |
| Database, auth, files, RLS | Supabase | Free plan (pauses after a week idle, no backups) | Pro $25/month from the first real clinic, for backups and no pausing |
| Automation clock | `pg_cron` + SQL functions inside Supabase | $0 | $0 |
| Outbound workers (Phase 2) | Supabase Edge Functions, 500,000 calls a month free. One function, `staff-admin`, arrives in Phase 1 (slice 002) because staff accounts need the Auth admin key | $0 | $0 at this scale |
| Staff alerts on desktop | An in-app alerts list fed by synced rows (approvals, items to review, tasks), so it also works offline; a Windows toast through `flutter_local_notifications` when the window is in the background | $0 | $0 |
| Push to phones (later) | Firebase Cloud Messaging, for the mobile screens and the patient app. The Flutter FCM plugin does not support Windows, so it is not used on desktop | $0 | $0 |
| Receipts and reports | PDF generated on the PC | $0 | $0 |
| WhatsApp (Phase 2) | Meta Cloud API, connected directly | $0 | Each clinic pays Meta per message |
| Email (Phase 2) | Resend or Brevo free tier | $0 | $0 until high volume |
| Clinic sites and landing pages (spec 024), download page | Cloudflare Worker + R2 (Pages for the download page) | $0 | $0 |
| Windows installer and updates | Installer package plus an in-app update check | $0 | A code-signing certificate is a yearly cost; without it Windows shows a warning on install |
| Domain | .com or .app | About $10 to $20 a year | Same |
| Error tracking | Sentry free tier | $0 | $0 |

**Why Supabase for data:** the data is relational (patients, invoices, payments, doctor earnings), reports need joins and sums, and the engine needs transactions and row locks. Postgres does all of this natively.

**Why PowerSync and not our own sync:** offline sync with conflict handling is the hardest part of this system to get right. PowerSync already handles the local database, the upload queue, retries and partial sync per clinic, and has a Flutter SDK that runs on Windows. Free-plan limits fit the two pilots; the 50-device limit is the point to move to Pro or self-host.

**Desktop first:** every screen is designed for a PC with keyboard and mouse, then adapts to tablet below 900 px. A screen gets separate desktop and tablet widgets only when its layout truly differs; the logic underneath is shared.

## 4. System architecture (offline-first)

The app reads and writes a local SQLite database, so reception never waits for the internet. PowerSync keeps that database in step with Supabase, and anything that must be decided once for everyone (permissions, totals, automation) is decided on the server.

&#91;embedded content: data path · device to server and back\]

**How a change travels**

1. The receptionist saves. The row is written to local SQLite and the screen updates at once.
2. The change waits in the upload queue. When the PC is online, the sync connector sends it to Supabase.
3. Each change is uploaded with the session of the staff member who made it, so the server knows who acted without trusting a field sent by the app. Simple rows are saved under Row Level Security. Sensitive actions go through a database function (`book_appointment`, `post_payment`, `close_cash_day`) that validates. A function may refuse a booking or an edit; it never refuses a money row (see "Money that breaks a rule" below).
4. Postgres is the source of truth. PowerSync streams every accepted change to all the clinic's devices.
5. A refused change is never dropped silently: it appears in a "Needs attention" list on the device with a plain explanation and the choices available.

**Offline and sync rules**

| Data | What happens when two devices disagree | Why it is safe |
| --- | --- | --- |
| Patient, doctor and settings fields | The latest change to each field wins; the other value stays in the audit log | Two people rarely edit the same field; nothing is lost |
| Invoices, payments, expenses, payouts | No conflict is possible: rows are only added | Corrections are new reversing rows |
| Fixed-time appointments | The server accepts the first booking of a slot; the second becomes `conflict` and shows in the reception's conflict list | A person decides who moves |
| Queue tickets | Each PC issues numbers with its own device code (A-12, B-7; one letter, two after the 26th device of a branch); order is by check-in time; manual moves keep their reason | Numbers never repeat, even offline |
| Receipt and invoice numbers | Made on the PC as branch code, device letter, serial (for example `MN-A-000123`) and never renumbered | A printed receipt always matches the system |
| Deletes | Soft delete only | A late edit from an offline PC cannot revive or lose a row |
| Time | Each row stores device time and server arrival time. A payment belongs to a cash day by the day's id, written on the device when the money is taken, never by its clock time. Server time rules the licence. The app refuses to open a cash day when the PC clock is earlier than the last time it saw from the server | A wrong PC clock cannot move money between days, and the day can be closed offline |
| Cash day closing | Works offline. Each drawer is used from one PC, so its day is complete on that PC. A row that reaches the server for an already closed day is kept and listed as a late entry on that closing | Closing never waits for the internet and nothing is lost |
| Licence | Checked whenever online; a PC that stays offline keeps working for 14 days, then becomes read-only | The clinic is never locked out by a short outage |
| Attachments | Queued and uploaded when online, with retry | The visit can be saved first |
| Marketing engine (Phase 2) | Runs on the server only; events recorded offline trigger automation when they arrive, and messages already too late are skipped | No duplicate or stale messages |

**What each device holds:** only its own clinic's data. All patients, doctors, prices and open balances; visits and money rows of the last 12 months; older history loads on demand when online. The local database is encrypted.

**Signing in and shared PCs**

- A PC is registered once to a branch by an owner or by us, and gets its device code.
- Each staff member signs in once on each PC they use, online, with their own account. Their session is kept in the Windows credential store.
- After that they unlock with a personal PIN (4 to 6 digits), which works offline. "Switch user" and "Lock" are one click; the PC locks by itself after a few idle minutes. Five wrong PINs require the full sign-in again.
- Every row records who wrote it (`updated_by`). When the PC is online, each person's changes are uploaded with that person's own session, so permissions are checked on the server against the real actor, and a modified app cannot claim to be someone else.
- If a person's account was disabled before their offline work was uploaded, their ordinary changes wait in "Needs attention" for someone who can approve them; their money rows are kept and flagged.
- Accepted limit: someone with full control of the Windows account on the PC could reach the saved sessions. We accept this for the pilots, since the local database is encrypted and each clinic controls its PCs.

**Money that breaks a rule**

Money may already be in the drawer and the receipt printed before the server sees the row, so the server never throws a money row away.

- The device prevents what it can: the discount limit, a closed day, an expired licence. A discount above the limit needs an approver's PIN on the same PC (works offline; the approval is uploaded with the approver's session) or an approval from their own device.
- The server accepts every well-formed money row from a member of the clinic, exactly once (the row id makes a repeated upload harmless).
- If the row breaks a rule on arrival (limit exceeded, no permission, closed day, disabled account), it is kept and a `review_flags` row is created. The owner sees it under "To review" and either accepts it or reverses it with a reason. Both choices are logged.
- The only money rows the server refuses are malformed ones and ones for another clinic.

**Phase 2 automation loop.** The marketing engine runs entirely on the server:

&#91;embedded content: engine loop · event to message and back\]

A reception action writes an event; `handle_event()` applies rules and creates enrollments; the tick advances enrollments and queues messages; `dispatch` sends them; reads and replies come back through webhooks as new events, which can end the journey at its goal.

**Parts and their jobs**

- **Flutter app:** all screens; reads local SQLite through live queries, so every list updates by itself when data changes.
- **PowerSync:** local database, upload queue, download stream, partial sync per clinic.
- **Postgres (Supabase):** all tables, RLS, validating functions, reports as SQL views, and in Phase 2 the rule and journey engines.
- **pg\_cron:** nightly jobs in Phase 1 (daily summary, licence status); the one-minute engine clock in Phase 2.
- **Edge Functions (Phase 2):** `dispatch` (send), `webhooks` (delivery status and replies), `go` (tracked links). API keys live only here.
- **Alerts:** a booking conflict, an approval request, an item to review and (later) a patient reply are rows that arrive through sync and appear in the in-app alerts list, with a Windows toast when the window is in the background. Supabase Realtime is not needed in Phase 1.

## 5. Tenancy, permissions and licensing

One shared database with an `org_id` on every business table keeps clinics apart; inside a clinic, custom roles decide what each person can see and do; one subscription covers the whole clinic with all its branches.

**Tenant hierarchy**

- **Organization** = the customer we bill (a clinic or clinic group; later an academy or a medical sales company).
- **Branch** = a physical location. Patients are shared across branches; money, cash days, queues and schedules belong to one branch. Each patient records the branch that first registered them, and every visit, appointment and payment records its branch.
- **Member** = a staff login inside an organization, with one role and a personal PIN.
- **Device** = one PC or tablet, registered to a branch and given a code (a letter) used in ticket and receipt numbers. A cash drawer is used from one device.

**How isolation works**

- Every table has `org_id uuid not null`; every RLS policy is `org_id in (select my_org_ids())`.
- PowerSync sync rules send each device only its own organization's rows.
- Server-side code that runs with full rights always filters by `org_id`, and an automated test proves two clinics cannot see each other.
- Platform admins (us) are listed in a separate table and can enter any clinic for setup and support; every such entry is logged.

**Custom roles and permissions**

A role is a named set of permissions plus limits. Each clinic starts with four templates (Receptionist, Accountant, Branch manager, Owner) and can edit them or create its own. The Owner role cannot be deleted or reduced.

| Permission group | Permissions |
| --- | --- |
| Patients | view, create, edit, delete, export, see medical alerts, see attachments |
| Appointments and queue | view, book, reschedule, cancel, overbook, reorder the queue, mark urgent |
| Visits and billing | record visit, create invoice, collect payment, give discount, void invoice, refund |
| Cash | open and close own cash day, see all cash days, record expense |
| Doctors | manage profiles and shifts, record absence, see doctor accounts, pay out |
| Insurance | manage payers, manage claims |
| Reports | operational reports, financial reports, see profit figures |
| Administration | users and roles, prices, booking policies, clinic settings, approve requests |
| Marketing (Phase 2) | tags and rules, templates, journeys, landing pages, inbox |

- **Limits per role:** maximum discount percent, which branches the role covers, and how many days back it may edit.
- **Approvals:** an action above a limit (a larger discount, a void, a refund) creates an approval request. Someone with the right permission approves on the same PC with their PIN (works offline), or from their own device.
- **Where it is enforced:** the app hides what a user cannot do; the server identifies the actor from the session that uploaded the change and checks the same permission again, so a modified app cannot bypass it. A booking or edit without permission is refused; a money row without permission is kept and flagged for the owner.
- **The role editor is plain language:** each permission is a sentence with a switch ("Can give a discount, up to \_\_ %").

**Licensing**

| State | When | What the clinic can do |
| --- | --- | --- |
| Trial | First setup, length set by us | Everything |
| Active | Paid period running (monthly or yearly, whole clinic) | Everything |
| Grace | Up to 7 days after the period ends | Everything, with a daily reminder to the owner |
| Expired | After grace | Read, print and export only |
| Suspended | Set by us | Read and export only |

- Payment is collected outside the system at first (transfer or InstaPay) and a platform admin records it, which extends the period. No payment gateway in this plan.
- The licence is cached on each device, so it survives offline work for 14 days.
- A platform admin console (a hidden area of the same app) creates clinics, sets licences, runs data imports and shows each clinic's last sync and app version.

**Keeping the core generic**

| Core concept | Clinic label | Academy label | Medical sales label |
| --- | --- | --- | --- |
| Contact | Patient | Student | Doctor or pharmacy |
| Department | Specialty | Track | Product line |
| Catalog item | Service or diagnosis | Course | Product |
| Visit | Visit | Class attended | Sales call |
| Goal event | Appointment booked | Course purchased | Order placed |

`organizations.vertical` selects the preset: labels, default specialties and services, role templates, and in Phase 2 the starter tags and journeys. The scheduling, queue and doctor-account modules are switched on for the clinic vertical; contacts, billing and the Phase 2 engine are shared by all.

## 6. Database schema

Groups 6.1 to 6.7 are Phase 1; 6.8 and 6.9 are Phase 2, with three more Phase 2 tables in sections 13 and 14. Every table also has `id uuid pk` (created on the device), `org_id uuid not null` (except `organizations` and `platform_admins`), `created_at`, `updated_at`, `created_by`, `updated_by` (the member who made the change, set on every write) and `device_id`; they are left out below. Money amounts are whole numbers of the smallest currency unit (piastres). Flexible settings go in `jsonb` columns instead of extra tables.

**6.1 Tenancy, access and licence**

```sql
organizations   name, vertical ('clinic'|'academy'|'med_sales'), timezone ('Africa/Cairo'),
                locale ('ar'), currency ('EGP'), public_slug, brand jsonb, settings jsonb,
                onboarding_step
                -- brand: logo, colors, phone, whatsapp, address (receipts now, landing pages later)
                -- settings: {idle_lock_minutes (1..30, default 5), ...}
branches        name, code (short, used in numbers), address, phone, map_url, is_active,
                device_seq int   -- last device code issued; only goes up, so codes are never reused
roles           key ('owner'|'receptionist'|... stable), name, is_system, permissions jsonb, limits jsonb
                -- permissions: {"billing.payment.collect": true, ...}
                -- limits: {max_discount_pct, branch_ids | "all", edit_days_back}
members         user_id -> auth.users, role_id, display_name, sign_in_name (unique, lower case),
                phone, pin_hash, must_change_password, locale, is_active, disabled_reason
                -- staff sign in with sign_in_name + password; no email needed (slice 002)
devices         branch_id, name, code ('A'..'Z', then 'AA'..; unique per branch), last_seen_at, app_version,
                retired_at null
member_devices  member_id, device_id, enrolled_at, revoked_at null
                -- a member signed in on this device; PIN unlock is allowed only for these
subscriptions   plan, period ('monthly'|'yearly'), starts_on, ends_on,
                status ('trial'|'active'|'grace'|'expired'|'suspended'), amount, notes
                -- one row per period; written only by a platform admin
platform_admins user_id                      -- no org_id
approvals       kind ('discount'|'void'|'refund'|'queue_override'|'price_override'),
                entity, entity_id, requested_by, amount, reason,
                status ('pending'|'approved'|'rejected'), decided_by, decided_at
audit_log       actor_member_id, entity, entity_id, action, reason, diff jsonb, at
                -- insert-only; every sensitive action writes one row
sync_issues     entity, entity_id, problem, details jsonb, status ('open'|'resolved'), resolved_by
                -- changes the server refused; shown as "Needs attention"
review_flags    entity, entity_id, rule ('over_discount_limit'|'no_permission'|'closed_day'|
                'late_entry'|'member_disabled'|'licence_expired'), details jsonb,
                status ('open'|'accepted'|'reversed'), decided_by, decided_at, reason
                -- money rows the server kept although they broke a rule; shown as "To review"
```

**6.2 Catalog, prices and money settings**

```sql
departments     name, name_i18n jsonb, color_index, preset_key null, is_active  -- Dental, Dermatology, Physiotherapy...
catalog_items   department_id, kind ('service'|'diagnosis'|'course'|'product'), code, name, name_i18n jsonb,
                service_type ('consultation'|'follow_up'|'procedure'|'session'|'other') null,
                default_price_minor bigint null, duration_min null, default_tag_ids uuid[], is_active,
                preset_key null, search_text
                -- the clinic's price list and diagnosis list, seeded from a specialty preset
item_prices     item_id, branch_id null, doctor_id null, payer_id null, price_minor bigint
                -- optional overrides; lookup order: payer, doctor+branch, doctor, branch, default_price_minor
price_changes   item_id, scope ('clinic'|'branch'|'doctor'), branch_id null, doctor_id null,
                old_minor null, new_minor null, currency, bulk_id null, note null, changed_at
                -- insert-only price history (specs/003 T087, T112); every change writes one row
cash_accounts   branch_id, name, kind ('cash_drawer'|'bank'|'wallet'), is_active
                -- where money physically sits
payment_methods name, kind ('cash'|'card'|'instapay'|'wallet'|'bank_transfer'|'other'),
                cash_account_id, is_active   -- clinics add their own
expense_categories name, is_active
payers          name, kind ('insurance'|'company'), coverage_pct, discount_pct, notes, is_active
event_types     key, label, signal ('strong'|'weak'), score_points int, is_system bool
                -- org_id null = system type; full list in section 8.7
```

**6.3 People**

```sql
contacts        code (patient number: branch code, device letter, serial), full_name,
                phone_e164, phone2, gender, birth_date, birth_date_is_estimate bool, area, national_id null,
                source ('walk_in'|'referral'|'ad'|'website'|'import'|'landing_page'),
                first_branch_id, guardian_name, family_id null,
                alerts jsonb, notes, flags text[], payer_id null, payer_member_no,
                score int default 0, attributes jsonb, lifecycle ('lead'|'active'|'inactive'),
                search_text, deleted_at, field_times jsonb (server only)
                -- field_times: when each column's current value was made, so the change made
                --   last wins per field even when an older one arrives later (slice 002)
                -- search_text: normalised name, phone digits and code, written by every writer of
                --   contacts (app and import tool); lets search forgive Arabic spelling variants
                -- phone is NOT unique: a parent and children often share one number.
                --   Same phone on save shows "same family?" and links them by family_id
                -- alerts: {allergies, chronic, medications, pregnant, other}
contact_channels contact_id, channel ('whatsapp'|'email'|'push'|'sms'|'call'), address,
                consent ('unknown'|'opted_in'|'opted_out'), consent_at, consent_source,
                is_valid bool, last_failure_at
                -- unique (contact_id, channel); an opt-out applies to the address,
                --   so it covers every contact sharing that phone
doctors         name, title, department_id, phone_e164, notes, branch_ids jsonb (null = every branch),
                offers_all_of_specialty bool, is_active, search_text, booking_policy_id,
                share_model ('percent'|'fixed_per_item'|'salary'|'percent_after_costs'),
                share_config jsonb
                -- share_config: {default_pct, per_item: {item_id: pct or amount}, salary_amount}
doctor_services doctor_id, item_id, rule ('include'|'exclude')
                -- a doctor's exceptions to the specialty (specs/003 T083, T085)
attachments     contact_id, visit_id null, kind ('xray'|'lab'|'photo'|'document'),
                file_path, size_bytes, caption, upload_status
events          contact_id, event_type_key, occurred_at, received_at, branch_id, actor_member_id,
                data jsonb, source ('manual'|'system'|'webhook'|'import'), idempotency_key unique null
                -- written from day one by Phase 1 screens, so Phase 2 has history to work with
tags            key (stable, english), label, color, kind ('diagnosis'|'service'|'behavior'|'system'|'manual')
contact_tags    contact_id, tag_id, added_at, added_by ('rule'|'manual'|'journey'|'import'),
                source_event_id, expires_at null
```

**6.4 Scheduling and queue**

```sql
doctor_booking_settings doctor_id (one row per doctor, id derived from it), mode ('fixed_time'|
                'walk_in'|'mixed'), queue_rule ('first_due'|'booked_when_due'|'booked_always'),
                default_minutes, max_per_period null, allow_over, late_after_min, follow_up_days
                -- clinic defaults live in organizations.settings.booking (specs/004 data-model §1-2)
doctor_schedules doctor_id, kind ('regular'|'dated'), valid_from null, valid_to null, label null
                -- the regular week and dated schedules; a dated one replaces the regular week for its range
doctor_periods  schedule_id, doctor_id, branch_id, weekday (1-7), starts 'HH:MM', ends 'HH:MM', room, label
                -- one block of hours; the times are 5-minute steps, 15 min to 16 h (specs/003 T096)
doctor_absences doctor_id, branch_id null, from_ts, to_ts, reason, substitute_doctor_id null
appointments    branch_id, doctor_id, contact_id, item_id null, kind ('new'|'follow_up'|'walk_in'|
                'urgent'), source ('desk'|'phone'|'landing_page'|'whatsapp'), date (clinic day),
                starts 'HH:MM' null, ends 'HH:MM' null (none for walk-ins), status ('booked'|'confirmed'|
                'arrived'|'in_room'|'done'|'no_show'|'cancelled'), cancel_reason_code, cancel_reason_text,
                confirm_state ('none'|'confirmed'|'no_answer'), confirm_at, confirm_by, notes
                -- times are the clinic's wall clock; clashes between PCs are found on each PC
queue_tickets   appointment_id, branch_id, doctor_id, contact_id, date, ticket_no ('A-12': PC code +
                daily serial), due_key, urgent, booked_on_time, pinned, status ('waiting'|'called'|
                'in_room'|'done'|'left'|'undone'), arrived_at, called_at, in_room_at, done_at
                -- order = the doctor's queue_rule over these fields, merged field by field (R3)
queue_moves     ticket_id, appointment_id, action ('move'|'urgent'|'not_urgent'|'called_later'|
                'undo_arrival'), from_key, to_key, reason_code, reason_text, moved_by, at (insert-only)
visits          appointment_id null, contact_id, branch_id, department_id, doctor_id, visited_at, notes
visit_items     visit_id, item_id, kind ('service'|'diagnosis'), qty, site (tooth or body part) null, notes
tasks           contact_id null, type ('call'|'confirm_booking'|'reschedule'|'collect_balance'|
                'redeem_offer'|'follow_up'), title, due_at, status ('open'|'done'|'skipped'),
                outcome, source ('assistant'|'absence'|'journey'|'manual'), enrollment_id null,
                assigned_member_id null, done_by, done_at
```

**6.5 Billing and collection (insert-only)**

```sql
invoices        number (branch code, device letter, I + serial), contact_id, visit_id null, appointment_id null,
                replaces_invoice_id null, branch_id, doctor_id, payer_id null, currency,
                subtotal_minor, line_discount_minor, invoice_discount_minor + reason, total_minor,
                payer_share_minor, line_count, issued_at, issued_by
                -- insert-only, no status column: the status (open | partly_paid | paid | overpaid | void)
                -- is derived from payments and the void row (slice 005)
invoice_lines   invoice_id, item_id, description, qty, site null, list_price_minor null, unit_price_minor,
                price_source ('rule'|'typed'|'edited'), discount_minor + reason,
                invoice_discount_share_minor, total_minor, doctor_id, external_cost_minor, sort
invoice_voids   invoice_id (unique), reason_code, reason_text, voided_by, voided_at     -- insert-only
payment_methods code, kind ('cash'|'card'|'transfer'|'wallet'|'other'), name_i18n, needs_reference,
                sort, is_active                                            -- the clinic's own list (mergeable)
payments        receipt_no (branch code, device letter, R + serial; shared by the rows saved together),
                group_id, invoice_id null, contact_id, branch_id, payment_method_id null,
                cash_day_id null (set on the device for drawer money; slice 006),
                amount_minor (negative = refund), currency,
                kind ('payment'|'deposit'|'refund'|'credit_use'|'opening_balance'),
                reference, reason_code, reason_text, received_by, paid_at, reverses_payment_id null
                -- credit_use = a pair of rows (-X without invoice, +X on the invoice) that moves credit
visits          appointment_id null, contact_id, branch_id, doctor_id, department_id, visited_at, notes
visit_items     visit_id, item_id, kind ('service'|'diagnosis'), qty, site (tooth or body part), notes
payer_claims    payer_id, invoice_id, amount, status ('pending'|'submitted'|'paid'|'rejected'),
                submitted_at, paid_at, payment_id null
treatment_plans contact_id, doctor_id, title, total_price, status ('proposed'|'active'|'done'|'cancelled'), notes
treatment_plan_items plan_id, item_id, qty, price, done_qty
installments    plan_id null, invoice_id null, contact_id, due_on, amount, status ('due'|'paid'|'late')
```

**6.6 Cash, expenses and doctor accounts (insert-only)**

> *As built in slice 006:* `cash_accounts` (drawer per PC, safe, bank, owner, wallet), `cash_days` (opening, blind count), `cash_day_closings` (a day is closed when it has a closing row), `cash_transfers` (reversed by a negative row). Expected cash is computed: opening + cash payments - cash refunds - transfers. Late rows are kept and flagged `late_entry`; a difference above the owner's threshold is flagged `cash_difference`.
>
> *As built in slice 013:* the desk shows one list, "Next steps", that replaces the colleague panel and "Do now". Flows are data (`assets/guide/flows.json`): patient arrived, patient left, doctor absent, start of day, shift handover, end of day, needs attention (every "Do now" kind plus PC offline, licence ending, changes set aside, doctor late) and the practice run. Steps read each doctor's own settings and each member's permissions (a clinic with a cashier sends "Collect" to the cashier), ticks by hand sync to every PC, the Help switch follows the person and turns off after 10 sign-in days, and the owner turns flows and optional steps on or off in Settings › Guided steps.

```sql
cash_days       branch_id, cash_account_id, device_id, business_date, opened_by, opened_at, opening_balance
cash_day_closings cash_day_id, expected_closing, counted_closing, difference, difference_reason,
                closed_by, closed_at
                -- insert-only: a day is closed when it has a closing row; closing works offline
cash_transfers  from_account_id, to_account_id, amount, reason, moved_at   -- drawer to bank, to owner
expenses        branch_id, category_id, amount, cash_account_id, cash_day_id null, description, paid_to, spent_at,
                reverses_expense_id null
doctor_earnings doctor_id, branch_id, payment_id, invoice_line_id, basis_amount, share_amount,
                rule_snapshot jsonb, earned_at
                -- created when money is collected; a refund creates a negative row
doctor_payouts  doctor_id, branch_id, amount, cash_account_id, period_from, period_to, paid_at, notes
```

**6.7 Balances are views, never stored**

```sql
v_contact_balance   -- sum(non-void invoices.total_minor) - sum(payments.amount_minor) per contact (positive = owes)
v_invoice_state     -- paid / refunded / status per invoice (derived)
v_money_numbers_check -- invoice or receipt numbers used twice; must be empty
v_payer_balance     -- sum(payer_share) - sum(paid claims) per payer
v_doctor_balance    -- sum(doctor_earnings.share_amount) - sum(doctor_payouts.amount) per doctor
v_cash_position     -- opening + payments in - expenses - payouts - transfers per cash day (by cash_day_id)
v_cash_day_late     -- rows that reached the server after their cash day was closed
```

**6.8 Automation (Phase 2)**

```sql
rules           name, event_type_key, conditions jsonb, actions jsonb, priority, is_active
                -- actions: [{type:'add_tag',tag_id}, {type:'remove_tag',tag_id},
                --           {type:'add_score',points}, {type:'enroll',journey_id}, {type:'exit_journey',journey_id},
                --           {type:'set_consent',channel,value}, {type:'create_task',task}, {type:'set_attribute',key,value}]
templates       name, channel, language, category ('marketing'|'utility'),
                subject, body, variables jsonb, media_url,
                buttons jsonb, provider_template_name, approval_status
                ('draft'|'pending'|'approved'|'rejected'), rejection_reason
journeys        name, description, status ('draft'|'active'|'paused'|'archived'),
                current_version_id, folder, created_by
journey_versions journey_id, version int, published_at, published_by,
                trigger jsonb, settings jsonb, steps jsonb
                -- trigger:  {type:'tag_added'|'event'|'segment'|'manual'|'date_field', ...}
                -- settings: {goal, re_enroll, send_window, freq_cap, exit_on_tags, test_mode}
                -- steps:    [{id, type, config, next, branches}]   (section 8)
enrollments     journey_id, journey_version_id, contact_id, status
                ('active'|'waiting'|'completed'|'exited'|'failed'), current_step_id,
                next_run_at, entered_at, exited_at, exit_reason, context jsonb,
                attempts int, locked_until
                -- partial unique (journey_id, contact_id) where status in ('active','waiting')
                -- index (next_run_at) where status = 'active'
enrollment_logs enrollment_id, step_id, step_type, outcome, detail jsonb, at
```

**6.9 Messaging (Phase 2)**

```sql
outbox          contact_id, enrollment_id null, step_id null, channel, template_id,
                to_address, rendered jsonb, send_after, status
                ('queued'|'sending'|'sent'|'delivered'|'read'|'failed'|'skipped'|'canceled'),
                skip_reason, provider_message_id, error, attempts, sent_at, updated_at
                -- unique (enrollment_id, step_id) prevents double send
inbound_messages contact_id null, channel, from_address, body, provider_message_id,
                received_at, handled bool
-- the audit log is the audit_log table in 6.1
```

**Key design choices**

- **Money rows are insert-only.** Nothing in 6.5 or 6.6 is edited or deleted, apart from status columns. A wrong payment is reversed by a new negative row that points to it. This gives a clean audit trail and makes offline sync conflict-free.
- **Balances are calculated, never stored.** A stored balance can drift from its rows; a view cannot.
- **Doctor earnings are created at collection time** with a snapshot of the rule used, so changing a doctor's percentage later never rewrites history. For `percent_after_costs`, the line's `external_cost` is deducted first.
- **Numbers are made on the device** (branch code, device code, serial), so receipts printed offline keep their number forever.
- **The server never discards money.** A money row that breaks a rule is kept and flagged in `review_flags` for the owner.
- **Doctor earnings are written by the server** when a payment arrives, so a device cannot invent them; the device shows an estimate until then.
- **Phone is not a unique key.** Families share numbers; the patient code identifies a person, and consent follows the phone number.
- **Events are recorded from Phase 1.** Every booking, visit, diagnosis and payment writes an append-only event, so the marketing engine starts with real history.
- **Journey steps live as `jsonb` inside a version** (Phase 2), so publishing a new version never breaks contacts already inside the old one.
- **One `outbox` table** (Phase 2) holds the message queue and the delivery status.
- **Soft delete** everywhere, plus a real erase function for data deletion requests.

## 7. Phase 1 · Clinic management modules

Phase 1 is fourteen modules that together replace the clinic's paper and spreadsheets. Each is one Flutter feature folder and one or more Spec Kit specs (section 12).

| # | Module | Release | Daily user |
| --- | --- | --- | --- |
| 7.1 | Setup wizard | 1A+ (we set up the 1A pilot ourselves) | Owner, with us |
| 7.2 | Today screen and the reception colleague | 1A (two fixed flows), engine in 1A+ | Receptionist |
| 7.3 | Patients | 1A (register, search, basic profile), rest in 1A+ | Receptionist |
| 7.4 | Doctors, shifts and absence | 1A (profiles, shifts), absence in 1A+ | Owner, receptionist |
| 7.5 | Booking and queue | 1A (fixed time, walk-in, mixed), other policies in 1A+ | Receptionist |
| 7.6 | Visit recording | 1A | Receptionist |
| 7.7 | Billing and collection | 1A | Receptionist |
| 7.8 | Cash day | 1A | Receptionist, accountant |
| 7.9 | Expenses | 1B | Accountant |
| 7.10 | Doctor accounts | 1B | Accountant, owner |
| 7.11 | Insurance and contracted companies | 1B | Accountant |
| 7.12 | Treatment plans, instalments, attachments | 1B | Receptionist |
| 7.13 | Reports and daily summary | 1B | Owner |
| 7.14 | Printing, data import, admin console | 1A and 1B | Us |

### 7.1 Setup wizard

A new clinic is ready to take its first patient after one guided session. Each step explains itself in plain words and can be changed later in Settings.

1. Clinic name, logo, phone, language.
2. Branches, and the PCs in each (each PC gets its letter).
3. Specialties: tick from a list; each brings its suggested services and diagnoses.
4. Services and prices: review the suggested list, set prices one by one or all at once, add or remove services. One price for all branches by default; a branch or a doctor can have its own.
5. Doctors: name, specialty, working days and hours per branch.
6. How each doctor takes patients: the booking policy (7.5), asked as a simple question with pictures.
7. Payment methods and where the money goes (cash drawer, bank, wallet).
8. Staff: add users, pick a role for each, set PINs.
9. A practice run with a pretend patient, then "Start for real".

### 7.2 Today screen and the reception colleague

> *As built in slice 006:* the Today screen (`/today`) is reception's home: five actions with F2/F3/F4/F9/F6, today's appointments and queue, the money card of this PC's open day and the colleague with the two fixed flows plus start and end of day.

The Today screen is the receptionist's home: today's appointments, the waiting queue per doctor, money collected so far, and five large buttons (New patient, Book, Check in, Collect, Queue).

The **colleague** is a panel of guided steps. It watches what is happening and says the next thing to do, in short sentences, with one button per step and a tick when done.

| Situation | Steps it shows |
| --- | --- |
| A patient arrives | Confirm the phone number · Collect the fee (amount shown) · Patient is number 5 for Dr Ahmed |
| A patient leaves the doctor | Enter what the doctor wrote on the slip · Collect the rest (amount shown) · Book the next visit? |
| A doctor will be absent | 8 patients are affected · For each: move, replace doctor or cancel · Call these patients (list) |
| Start of day | Open the cash day · Count the drawer · 3 patients to call from yesterday |
| End of day | 2 patients still waiting · Count the drawer · Close the day |
| Something needs attention | A booking clash to fix · A discount waiting for approval · This PC has been offline for 2 hours |

- Steps are defined as data (trigger, text key, action, done condition), so new flows are added without new screens. Release 1A ships the two daily flows (patient arrives, patient leaves the doctor) as fixed steps; the data-driven engine and the other flows come in 1A+.
- Every label has a "What is this?" hint; a Help switch turns on fuller explanations for new staff.
- Mistakes are prevented, not explained afterwards: the Save button says what is missing in plain words.

### 7.3 Patients

- **Quick register:** name and phone only. A matching phone shows the existing people on that number: "same person" or "family member".
- **Full profile:** second phone, gender, birth date or age, area, national ID (optional), how they heard of us, guardian for a child, family links, insurance and member number.
- **Medical alerts:** allergies, chronic conditions, current medicines, pregnancy, shown as a red strip wherever the patient appears.
- **Timeline:** every appointment, visit, service, diagnosis and payment in one list, each marked with its branch. The profile shows the branch that first registered the patient.
- **Account:** total billed, paid and owed; instalments; deposits.
- **Notes and flags** (VIP, often late). Consent per channel is recorded now so Phase 2 can use it.
- **Diagnoses:** the diagnoses recorded on past visits show on the profile as tags, the latest first.
- **Search** by name, phone or patient number, instant and offline.
- **Merge** two records of the same person, with a preview, logged.

### 7.4 Doctors, shifts and absence

- **Profile:** name, title, specialty, phone, branches, services offered with any personal prices, booking policy, follow-up rule (its own, or the specialty's or clinic's), share model.
- **Shifts:** working days and hours per branch, with a validity period for seasonal schedules.
- **Absence:** record that a doctor is away for a day or a period. The system lists every affected appointment and for each offers: a substitute doctor (the appointment keeps the original doctor's name beside the substitute's), a new time, or cancel. It then creates a call list for reception; in Phase 2 the patients are also messaged automatically.
- **Late or leaving early:** the same screen shifts or shortens one day's shift.

### 7.5 Booking and queue

Each doctor (or specialty) follows one booking policy, chosen in setup:

| Policy | How it works | Typical use |
| --- | --- | --- |
| Fixed time | Each patient has an exact time; length comes from the service (30, 45, 60 minutes) | Dental, dermatology, physiotherapy |
| Book a period, first come first served | Patient books morning or evening; order is by arrival | Internal medicine, paediatrics |
| Booking order | A number is given at booking; patients enter by number, latecomers go after those present | Consultants |
| Walk-in only | No booking; a ticket on arrival | Urgent care, small clinics |
| Mixed | Fixed times with a share of each period kept for walk-ins | Most clinics in Egypt |

- **Policy settings:** slot length, maximum patients per period, overbooking allowed or not, free or reduced follow-up within N days, deposit, minutes before a no-show is marked.
- **Booking never asks for a service.** Reception picks the patient, then a specialty (its doctors are listed with the next free day, soonest first) or a doctor, then the day and time. The app picks the entry service itself: the doctor's consultation, or the follow-up service for a follow-up. The owner chooses whether booking starts with specialty or doctor, specialty first, or doctor only.
- **New visit or follow-up, three levels:** the doctor's rule wins over the specialty's, which wins over the clinic's. Each rule has a mode (automatic within N days of the last visit, the doctor decides at checkout, or no follow-ups), the days, free or paid, and how many free follow-ups one visit gives. The booking and walk-in sheets suggest the type and say why ("Last visit 12 Sep, 63 days ago; follow-up was until 26 Sep"). Reception can change it; the change is kept in the audit log. A free follow-up makes no invoice.
- **Calendar:** one column per doctor, filter by specialty and branch; drag to move; colours by status.
- **Check-in** puts the patient in that doctor's queue and gives a ticket number.
- **Queue screen:** waiting, called, in the room, done. "Call next" follows the policy's order.
- **Reorder with a reason:** the receptionist can move a patient up or down by choosing a reason (urgent case, elderly, child, doctor's request, or free text). The move is logged with her name and time; it can require approval if the role says so.
- **Urgent** tickets go to the front and are marked.
- **Statuses:** booked, confirmed, checked in, in room, completed, no-show, cancelled (with reason).

### 7.6 Visit recording

Doctors may sign in for the room screen and their own day only (slice 010, permission `room.use`). Each clinic chooses the way of working (`work_mode`): **reception_all** (the default), where the receptionist records the visit from the doctor's slip, or **doctor_records**, where the doctor (or the assistant at the room PC) records services and presses "Ready for next". All other doctor data stays managed by the owner.

- At check-in the app can print a **visit slip** (PDF): patient, doctor, and a tick list of that doctor's common services and diagnoses.
- After the visit the receptionist records it on one sheet in four blocks: **diagnosis** (tags, the doctor's specialty first, with search, add in place, and the doctor's own words), **services** (prices from the list, editable), **payment** (all, part or later), and **follow-up and next visit** (the doctor's decision: none, free or paid within N days; then the book sheet opens with the patient, doctor and day filled in).
- **Services are required**, except on a follow-up visit, which can be saved with none. **Diagnosis** follows the clinic's rule: not asked, asked (a warning, save allowed) or required. It drives Phase 2 marketing.
- A tooth number or body part can be noted per service.
- Saving creates the visit, its items, the invoice lines, and the events.

### 7.7 Billing and collection

- **Invoice** is built from the visit: services, prices from the price list (the price can be edited or typed per line, the list price stays beside it), line and invoice discounts, insurance share (slice 016), patient share.
- **Fee due moment:** the owner chooses "when the visit is recorded" or "on arrival"; on arrival the invoice is made at check-in and reception chooses to collect now or not yet. Changing the services later replaces an unpaid invoice (void with reason) or bills the added services on an extra invoice.
- **Collect** in one screen: amount, payment method (cash, card, InstaPay, wallet, or any method the clinic added, renamed or turned off), optional reference number. Part payment leaves a balance on the patient's account; paying from the profile settles the oldest invoices first; extra becomes credit.
- **Deposit** before a visit, used later (credit is offered, never applied silently).
- **Discount** by amount or percent per line and per invoice with a reason; percent discounts round the patient's total down to the clinic's cash step; above the role's limit the PC refuses (approvals come in slice 007).
- **Void and refund** only by reversing entries, with a reason and the right permission. Reception may void an unpaid invoice; refunds are the owner's until granted.
- **Receipt** as a PDF on A5 or A4 (the owner's choice) with the clinic's name, header and footer text; number made on the PC; reprints are marked "Copy".
- **Balance reminder:** a patient who owes money is shown at check-in with a Collect button.
- **Money settings** (Settings → Money and receipts): fee due moment, collect-now prompt, visit slip on arrival, rounding step, payment methods (drag to reorder), role limits and money permissions, discount, void and refund reason lists, paper, copies, header and footer text.
- **To review:** money the server kept although it broke a rule (discount above the limit, no permission, member turned off, refunds above the payment, a void with payments, licence ended, totals not adding up); the owner accepts it or reverses it with a reason.

### 7.8 Cash day

> *As built in slice 006:* blind count with a notes-and-coins grid per currency (EGP, SAR, AED, QAR, KWD, BHD, OMR), difference threshold to "To review", a day change hour for late-night clinics, a float suggestion at closing, transfer destinations and a printed closing report. All of it is set in Settings → Money and receipts → Cash day.

- Each cash drawer is opened in the morning with a counted amount and closed at night.
- Closing shows: expected cash (opening + cash payments - cash expenses - payouts), the counted amount, and the difference with a required reason.
- Non-cash methods (card, InstaPay, wallets) are totalled separately for checking against the bank.
- A closed day cannot be changed; a correction is a new entry on a later day.
- Opening and closing work offline. Each drawer belongs to one PC, and every payment and expense carries the id of the day it was taken in, so the PC that closes the day has all of its rows.
- The working date is chosen when the day is opened, so a clinic that works past midnight keeps one day.
- A row that reaches the server after its day was closed is kept, listed as a late entry on that closing, and shown to the owner under "To review".
- Transfers: drawer to bank, drawer to owner.

### 7.9 Expenses

> *As built in slice 014:* the receptionist records a drawer expense in two taps from the desk (F8: item chips,
> amount, optional bill photo); the full form adds account, payee, reference, a doctor, VAT and tax number for
> Gulf clinics. Each role has a single-expense limit (receptionist 500, branch manager 2,000; owner and
> accountant none); over it the expense waits for an `expense` approval, and if it is saved anyway it is kept
> and flagged "To review". Expenses are insert-only: a mistake is reversed with a reason as a negative row.
> The closing shows the day's expenses and the expected cash takes them off. Monthly expenses (rent, salaries)
> are templates recorded with one tap when due. The month page shows income − expenses = net, by item, against
> last month. Bill photos are shrunk on the PC and uploaded in the background to the private `clinic-files`
> bucket. 14 preset items, all renamable; set in Settings → Expenses.

Category, amount, paid from which account, paid to whom, note, optional photo of the bill. Categories are the clinic's own (rent, salaries, materials, lab, utilities). Recurring expenses can be repeated monthly with one tap.

### 7.10 Doctor accounts

> *As built in slice 015:* each doctor has a dated pay plan picked from seven presets (per shift, percent of
> collected, percent after lab, per check-up, salary + percent, the higher of a guarantee or a percent, no pay), with
> overrides per service, category and branch, who carries a discount, card fee, withholding, an assistant's share and
> a live preview. Earnings are written with the payment (rule snapshot, insert-only); shifts are marked by the first
> patient in or "Doctor arrived". A Lab expense can be linked to a case. Reception pays from the drawer in one tap
> (the closing counts it); above the balance it becomes an advance with approval and instalments. Statements print,
> export to PDF and Excel and add up to the unit. Paid periods are frozen.

A doctor earns when the patient pays, not when the work is done.

| Share model | How the share is calculated |
| --- | --- |
| Percent | A percent of each collected amount, with a default and optional percent per service |
| Fixed per service | A fixed amount for each service performed, released as it is paid |
| Salary | A fixed monthly amount; services earn nothing extra |
| Percent after costs | Lab and material cost of the line is deducted first, then the percent applies |

- A part payment earns a proportional share. A refund takes the share back.
- **Doctor statement** for any period: services, collected amounts, share per line, total earned, paid out, balance. Printable as PDF.
- **Payout** records money given to the doctor and reduces the balance.
- Unpaid patient balances per doctor are shown, so the doctor sees what is still coming.

### 7.11 Insurance and contracted companies

- A payer has a coverage percent, an optional discount and optional own prices.
- The invoice splits into the patient's share (collected now) and the payer's share (a claim).
- Claims are grouped per payer and month, marked submitted, then paid or rejected. A paid claim is a payment that releases the doctor's share for that part.

### 7.12 Treatment plans, instalments and attachments

- **Treatment plan:** a list of services with a total price and number of sessions (braces, implants, a physiotherapy course). Each visit marks progress; the plan shows done, remaining, paid and owed.
- **Instalments:** a schedule of due dates and amounts; overdue ones appear on the Today screen as calls to make.
- **Attachments:** X-rays, lab results, before and after photos, documents. Images are compressed on the PC and uploaded when online.

### 7.13 Reports and daily summary

> *As built in slice 015:* a Reports tab opens on the day's summary; nine reports (income, expenses and net,
> doctors, services, cash days, debts, patients, appointments, activity log) share one page, one filter bar and one
> export path (print, PDF, Excel), worked out on the PC from synced data. When the last drawer of a branch closes, the
> owner's bell says "The day closed at …: net …". E-mail/WhatsApp delivery waits for Phase 2.

| Report | Shows | Filters |
| --- | --- | --- |
| Income | Collected money by day, method, doctor, service, specialty | Branch, period |
| Expenses and net | Expenses by category; income minus expenses minus doctor shares | Branch, period |
| Patients | New patients, visits, returning rate, source | Branch, period |
| Appointments | Booked, attended, no-show, cancelled; busiest hours and days | Doctor, branch |
| Debts | Patients who owe, by age of debt; insurance claims outstanding | Branch, payer |
| Doctors | Earned, paid out, balance per doctor | Period |
| Cash days | Each day's opening, closing and difference | Branch |
| Activity log | Who changed what, with reasons | User, action |

- Every report exports to PDF and Excel.
- **Daily summary** for the owner after each branch closes: income, expenses, patients seen, no-shows, cash difference. First as an email and a phone-friendly web page; as a WhatsApp message once Phase 2 is live.

### 7.14 Printing, data import and admin console

- **Printing:** PDF first (receipt, visit slip, doctor statement, patient statement, reports), printed on any printer. Direct thermal receipt printing and queue ticket printing come later.
- **Data import:** we move a clinic's old data as a service. An internal tool maps columns from Excel or another program's export to patients, opening balances and future appointments, shows a preview and the rows it could not read, then imports.
- **Admin console:** create a clinic from a preset, manage its licence, watch sync health per device, enter a clinic for support (logged).

### Later modules

**Inventory, labs and outside providers** (needs research first):

1. Research how competing systems handle it simply, and interview three clinics on how they do it today.
2. Labs and outside providers: add a lab, create a lab order for a patient (a crown, a denture), its cost and due date, the lab's account and payments. The cost flows to the invoice line so `percent_after_costs` works without manual entry.
3. Simple stock: items, quantities, low-stock alert.
4. Suppliers and purchase bills.
5. Automatic stock use per service.

**Doctor workspace:** doctor login, dental chart, prescriptions, clinical notes, growth charts for children, consent forms. At that point the doctor records the visit and the slip disappears.

## 8. Phase 2 · The Journey engine

> **23 Nov 2026:** Phase 2 is re-planned as a new milestone in `docs/growth-engine-plan.md` (Arabic). Where that file and sections 8–14 here differ, that file wins. Unfinished steps of the earlier specs are not carried over.

Phase 2 starts only after Phase 1 is in daily use, and it reads the events Phase 1 already records (bookings, visits, services, diagnoses, payments, no-shows). In the first version we build the tags, rules and journeys for each clinic ourselves; the owner sees the results.

A journey is a small program stored as JSON: one trigger, a graph of steps, a goal and settings. The engine runs it per contact inside Postgres, so it is powerful to design and cheap and reliable to run.

### 8.1 Triggers: how a contact enters

| Trigger | Example | MVP |
| --- | --- | --- |
| Tag added | Tag `fracture_hand` added | Yes |
| Event occurred (+ filters) | `visit_completed` where department = Orthodontics | Yes |
| Manual or bulk | Marketer selects 200 contacts and enrolls them | Yes |
| Date-based | 6 months after last visit; 1 day before appointment; birthday | Yes |
| Segment entry | Contact now matches "score above 50 and no visit in 90 days" (checked nightly) | Phase 2 |
| Tag removed, webhook or API | Lead form on a website | Phase 2 |

Every trigger also has **entry filters** (must have or must not have tags, attributes, a usable channel) and a **re-entry policy**: never, after N days, or always.

### 8.2 Step types

| Step | What it does | Main options |
| --- | --- | --- |
| Send | Queues one message | Channel, template, fallback channel if the first is missing or opted out, "skip if" condition |
| Wait (duration) | Pauses | Minutes, hours, days; "align to send window" |
| Wait (until) | Pauses until a moment | Specific date and time, next weekday at a time, X days before a date field (appointment) |
| Wait for event | Pauses until something happens or a timeout | Event type + filters, timeout duration; branches "happened" and "timed out" |
| Condition | If / else branch | Any condition from section 8.4, AND/OR groups |
| Split | Random A/B test | Percentages per branch (for example 50/50) |
| Action | Changes data | Add or remove tag, add score, set attribute, notify a staff member (push), create a reception task |
| Enroll | Moves the contact to another journey | Target journey, exit this one or not |
| Exit | Ends the journey here | Reason label |

The **goal** is not a step: it is watched at every moment. When the goal event happens (for example `appointment_booked` in Physiotherapy), the contact leaves from wherever they are with reason `goal_reached`.

### 8.3 Journey settings

- **Goal:** event type + filters, and an optional deadline (count as converted only within 30 days).
- **Send window:** allowed hours and days in the org's timezone (for example 10:00 to 20:00, not Friday before 14:00). A message due outside the window waits for the next opening.
- **Frequency cap:** at most N messages per contact per X days across all journeys; the org-level cap always wins.
- **Exit rules:** leave when a tag is added (for example `deceased`), when the person is marked "do not message" or wrote "stop" on every channel, or after a maximum duration.
- **Priority:** when two journeys want to send on the same day, the higher priority sends and the other waits.
- **Test mode:** sends only to listed staff numbers and shows each step's result immediately (waits are shortened to 1 minute).

### 8.4 Conditions available in the builder

- Contact: attribute, age, gender, city, source, score, lifecycle.
- Tags: has, has not, has any of, has all of.
- Events: happened or not, how many times, within the last X days, with filters.
- Messages in this journey: previous message delivered, read, clicked, replied, failed.
- Channel: has a valid WhatsApp / email / push that is not marked "do not message". Recorded permission can be a condition, but it is never required to send (constitution 1.4.0, XII).
- Operators: equals, not equals, greater, less, in list, contains, is empty, within days. Groups combine with AND / OR.

### 8.5 How a journey is stored

```json
{
  "trigger": { "type": "tag_added", "tag_key": "fracture_hand",
               "filters": { "all": [ { "field": "channel.whatsapp", "op": "can_message" } ] } },
  "settings": { "goal": { "event": "appointment_booked", "where": { "department": "physio" } },
                "re_entry": { "policy": "after_days", "days": 90 },
                "send_window": { "start": "10:00", "end": "20:00", "days": [0,1,2,3,4,6] },
                "exit_on_tags": ["do_not_contact"] },
  "steps": [
    { "id": "s1", "type": "send", "channel": "whatsapp", "template_id": "…", "fallback": "push", "next": "s2" },
    { "id": "s2", "type": "wait_event", "event": "message_read", "timeout": "P2D",
      "branches": { "happened": "s3", "timed_out": "s4" } },
    { "id": "s3", "type": "wait", "duration": "P3D", "next": "s5" },
    { "id": "s4", "type": "send", "channel": "whatsapp", "template_id": "…", "next": "s5" },
    { "id": "s5", "type": "send", "channel": "whatsapp", "template_id": "offer…", "next": "end" },
    { "id": "end", "type": "exit", "reason": "completed" }
  ]
}
```

The list builder and the later canvas both edit this same JSON, so the canvas adds no backend work.

### 8.6 The execution loop

1. **Event in.** Inserting a row in `events` fires a database trigger that runs `handle_event()`: apply rules, update score, add tags, check goals of active enrollments, resume "wait for event" steps, and create new enrollments for matching triggers.
2. **Tick every minute.** `pg_cron` runs `process_due_enrollments()`. It claims up to 500 rows where `status = 'active' and next_run_at <= now()` using `for update skip locked`, so two runs never process the same contact.
3. **Advance.** For each enrollment it runs steps in a loop until it hits a wait or a send. Instant steps (condition, action, split) run in the same tick. A safety limit of 20 steps per tick stops infinite loops.
4. **Queue, do not send.** A send step only inserts into `outbox` with a unique key (enrollment, step), then moves on.
5. **Dispatch.** A second cron job calls the `dispatch` Edge Function (via `pg_net`) when the outbox has queued rows. It re-checks consent, send window and caps at the last moment, sends, and writes the result.
6. **Feedback.** Provider webhooks (WhatsApp, email) hit a `webhooks` Edge Function, which updates `outbox` status and inserts `message_read`, `message_replied`, `link_clicked` events, which flow back to step 1.
7. **Nightly jobs.** Date-based triggers (birthdays, "6 months since last visit"), expired tags, segment checks, and clean-up of old logs.

Every step result is written to `enrollment_logs`, so "why did this patient get this message?" always has an answer on the contact's timeline.

### 8.7 Event catalog (everything a journey or rule can react to)

These are the system event types seeded for every clinic. Any of them can be a trigger, a condition, a "wait for" target or a goal.

| Group | Event keys | Signal |
| --- | --- | --- |
| Contact | `contact_created`, `contact_updated` (field), `consent_changed`, `tag_added`, `tag_removed`, `score_threshold_crossed` | Weak, except consent |
| Appointments | `appointment_requested`, `appointment_booked`, `appointment_confirmed`, `appointment_rescheduled`, `appointment_cancelled`, `appointment_no_show`, `checked_in` | Strong |
| Visits | `visit_completed`, `diagnosis_recorded`, `service_done` (a treatment or session finished) | Strong |
| Messages | `message_sent`, `message_delivered`, `message_read`, `message_failed`, `link_clicked`, `message_replied`, `keyword_received` (1, 2, YES, STOP...), `opted_out` | Read and delivered weak; click and reply strong |
| Landing pages | `page_viewed`, `form_submitted`, `offer_claimed`, `offer_redeemed`, `offer_expired` | View weak; the rest strong |
| Tasks | `task_completed` with outcome (`booked`, `reached`, `no_answer`, `not_interested`, `wrong_number`) | Strong |
| Time (nightly) | `days_since_last_visit`, `days_before_appointment`, `birthday`, `date_field_reached`, `inactive_for` | n/a (computed) |

### 8.8 Builder options that cover the remaining situations

- **Wait for reply** with keyword branches: "1" books, "2" asks for a call, "STOP" opts out, anything else creates a task for reception.
- **Create task** step: call the patient, confirm a booking, redeem an offer. The journey can wait for `task_completed` and branch on its outcome.
- **Send page link** step: inserts a personal link to a landing page (section 13), so views and claims are tied to the contact.
- **Channel fallback ladder:** WhatsApp, then push, then email, then a call task, chosen per step.
- **Multiple goals** (any of), and a **conversion window** (count bookings within 30 days).
- **Journey groups:** a contact can be in only one journey of a group at a time (for example "Promotions"), so offers never stack.
- **Holdout group:** keep 10% of entrants out of messages to measure the real lift.
- **Relative dates:** wait until 1 day before the appointment, 6 months after last visit, or on the birthday at 10:00.
- **Preview path:** pick a contact and see which branch each step would take, before publishing.
- **Clone, folders and templates:** start a new journey from any library recipe below.

### 8.9 Funnel library (ready recipes per clinic)

| Funnel | Trigger | Steps in short | Goal |
| --- | --- | --- | --- |
| Diagnosis to treatment | Diagnosis tag (fracture, cavity, braces needed) | Education message, 2 days: offer page link, wait for click 3 days, else call task | Booking in that department |
| Treatment not started | Diagnosis recorded, no booking in 7 days | Reminder, then offer with expiry, then call task | Booking |
| Appointment reminders | `appointment_booked` | 24 h before: confirm (reply 1 confirm, 2 reschedule), 2 h before: location link | `checked_in` |
| No-show recovery | `appointment_no_show` | Same day "we missed you" + rebook page, 2 days: call task | Booking |
| Cancellation rebook | `appointment_cancelled` | 1 hour later rebook link, 3 days reminder | Booking |
| Recall | 6 months since last visit (cleaning, check-up) | Reminder, 7 days offer, 14 days call task | Booking |
| Multi-session treatment | `service_done` session N (ortho, physio pack) | Book-next-session reminder until booked | Next booking |
| Post-treatment care | `service_done` | Care instructions now, 3 days "how are you?" reply; a problem keyword creates an urgent task | Completed |
| Feedback and review | `visit_completed` | Rate 1 to 5 by reply; 4-5 get the Google review link, 1-3 create an owner task | Completed |
| New lead nurture | `form_submitted` by a new contact | Instant thanks, call task within 1 hour, 1 day info, 3 days offer | Booking |
| Offer campaign | Bulk or segment enroll | Page link, 3 days reminder to non-clickers, last-day reminder | `offer_redeemed` |
| Cross-sell | `service_done` (for example braces removed) | Related offer (whitening, retainer) after 7 days | Booking |
| Birthday | Birthday date | Greeting with gift offer page | `offer_redeemed` |
| Reactivation | No visit for 12 months | "We miss you" + offer, 7 days reminder, then tag inactive | Booking |
| Referral | Rating 4-5 | Invite-a-friend page with a personal code | Friend's booking |
| Hot lead alert | Score crosses 50 | Call task + push to owner (internal only) | Task done |
| Unresponsive fallback | Inside any journey: 2 messages not read | Switch channel, then call task | Any reply |

### 8.10 Rule library (automatic tags and scores)

| Rule | When | If | Then |
| --- | --- | --- | --- |
| Diagnosis tag | `diagnosis_recorded` | Item = X | Add tag X (or use the item's default tags) |
| New patient | `visit_completed` | Visit count = 1 | Add `new_patient`, remove `lead` |
| Loyal patient | `visit_completed` | Visit count ≥ 5 | Add `loyal` |
| Treated | `service_done` | Item = X | Remove the diagnosis tag (ends its funnel), add `treated_x` |
| No-show risk | `appointment_no_show` | 2 or more in 180 days | Add `no_show_risk` (reminders send an extra message) |
| Engagement score | Click, reply, page view, form | Always | +10, +15, +5, +30 points |
| Hot lead | Score threshold crossed | Score ≥ 50 | Add `hot_lead` |
| Opt-out | `keyword_received` STOP or opt-out link | Always | Mark the person "do not message", exit all journeys |
| Unhappy patient | Rating reply | 1 to 3 | Add `unhappy`, exit promotions group, create owner task |
| Bad number | `message_failed` | 2 hard failures | Mark channel invalid, create task "update phone" |
| Source | `contact_created` | Source = ad or landing page | Add `from_ad` or `from_page` |
| Inactive | Nightly | No event for 365 days | Add `inactive` |

Rule safety: rules run in priority order, a rule cannot re-trigger itself, and chains stop after 3 levels.

## 9. Phase 2 · Risks and edge cases the engine handles

Each case below has a fixed answer built into the schema or the engine, so the marketer cannot break it by accident.

| Situation | What the system does | Where it lives |
| --- | --- | --- |
| Same tag added twice, or the event arrives twice | One enrollment only; events dedupe on `idempotency_key` | Partial unique index on enrollments; unique key on events |
| Contact already in the same journey | Ignored, or re-entered per the re-entry policy after exit | `handle_event()` |
| Contact opts out (replies STOP, link, or reception marks "do not message") | Channel marked "do not message"; queued messages on that channel become `skipped`; enrollments with no usable channel exit `opted_out` | Checked at queue time and again at dispatch |
| Contact books before the journey ends | Exits immediately with `goal_reached`; queued messages canceled | Goal check on every event |
| Message due at night or on a blocked day | Waits for the next send window | Dispatch and wait steps |
| Too many messages from several journeys | Frequency cap delays or skips by priority | Dispatch |
| WhatsApp template rejected or disabled | Journey cannot be published with it; if disabled later, the step falls back to the fallback channel or is skipped and the marketer is notified | Publish checklist + dispatch |
| Provider down or rate limited | Retry with backoff (1, 5, 30 minutes), max 3; then `failed` and the enrollment continues or exits per step setting | Dispatch |
| Invalid number or bounced email | Channel marked invalid after 2 hard failures; no more sends to it | `contact_channels.is_valid` |
| Journey edited while contacts are inside | Edits create a new version; current contacts finish their version unless the marketer chooses "move everyone to the new version" (only when the step ids still exist) | `journey_versions` |
| Journey paused | Enrollments freeze; queued messages held; resume continues from the same step with times re-checked | Status check in the tick |
| Step deleted that contacts are waiting on | Not allowed in place: it is a new version (above) | Builder validation |
| Loop in the graph (A goes to B goes to A) | Allowed only through a wait step; max 20 instant steps per tick | Builder validation + engine limit |
| Contact deleted or merged | Enrollments exit `contact_deleted`; merge keeps the older contact and moves events, tags and enrollments | Merge function |
| Duplicate patients (same person, two numbers) | Duplicate warning on register; manual merge tool | Contacts module |
| Cron missed (project paused, outage) | Next tick picks up all overdue rows; messages more than 24 hours late are skipped as `stale` unless the step allows late send | Tick + dispatch |
| Clock and timezone | Everything stored in UTC; windows computed in the org timezone (Egypt and Gulf differ) | Engine |
| A bad rule tags thousands by mistake | Rules have a dry-run count before activation; journeys have a daily entry limit and a kill switch | Rules and journey settings |
| Sending to the whole list by accident | Bulk enroll above 100 contacts asks for typed confirmation and shows cost estimate | Builder |
| Medical privacy in message text | Templates never include the diagnosis by default; preview warns when a sensitive variable is used | Template editor |
| One tenant sees another's data | RLS on every table; service-role code always filters `org_id`; a test suite checks isolation | Database |

**Legal note for the meeting:** Egypt's Personal Data Protection Law (No. 151 of 2020) and Gulf laws apply. Where a patient gives permission it is recorded with time and source, and that record is the proof. By the owner's decision of 23 Nov 2026 (constitution 1.4.0, XII) the default is to send: unknown permission is a warning to the person who builds the flow, not a block. "Do not message" and "stop" are always respected. The legal review in section 15 stays open.

**Shared phone numbers.** Because family members often share one number, the engine treats the phone as the unit for sending: "do not message" or "stop" silences every contact on that number, the frequency cap counts messages per number, two journeys never message the same number in the same hour, and every message names the patient it is about ("for Omar's appointment").

**Reception is part of the loop.** Journey steps can create tasks that appear in the reception colleague (section 7.2), and offline events from reception trigger journeys when they reach the server; a reminder whose moment has already passed is skipped, not sent late.

## 10. Phase 2 · Channels

WhatsApp through Meta's Cloud API, connected directly, is the channel from the first marketing release; every other channel is a fallback or a later addition.

| Channel | How it works | Cost to us | Risk | When |
| --- | --- | --- | --- | --- |
| WhatsApp Cloud API (direct from Meta, no reseller) | An Edge Function sends approved templates; webhooks return delivered, read and replied | $0; each clinic pays Meta from its own account | Template approval delays; the number's quality rating | 2A |
| Call task for reception | The engine adds "call this patient" to the reception colleague, with the reason and a result to record | $0 | Depends on staff time | 2A |
| WhatsApp click-to-send | One click opens WhatsApp Desktop with the text filled in; staff press send | $0 | Manual; no delivery or read status | Emergency fallback only (API down, number not yet approved) |
| Email | Resend or Brevo; unsubscribe link required | $0 on free tier | Rarely read by patients in Egypt | 2A, optional |
| Alert to staff on desktop | In-app alerts list fed by synced rows, plus a Windows toast: new reply, approval needed, item to review | $0 | None | 1A |
| Push to the patient app | Firebase Cloud Messaging; the app registers with the patient's id | $0 | Needs the patient app | Later |
| SMS | Local gateway | Per message | Cost | Later, on demand |
| Unofficial WhatsApp automation | Automates a normal WhatsApp number | $0 | Against WhatsApp's terms; the clinic's number can be banned | Never |

**Connecting a clinic's number**

1. The clinic needs a Meta Business account, verified with its commercial documents, and a phone number that can receive a code.
2. We create its WhatsApp Business account and connect the number. In the beginning this is a manual setup we do with each clinic; with many clinics we apply to become a Meta technology provider so clinics can connect by themselves in a few clicks.
3. The clinic adds its own payment card in Meta, so message costs never pass through us.
4. The access token is stored only on the server, per clinic.
5. Templates are submitted for approval; allow several days before the first journey can go live.

**Before building 2A, confirm with Meta's current policies** which health-related messages are allowed as marketing templates and which must be utility templates. This decides how the funnel library in section 8.9 is worded.

**Permission when we can get it.** A QR code at reception ("Scan to get your reminders and offers on WhatsApp") makes the patient send the first message. That message is recorded as permission and links the number to the patient's file. It helps, but it is not required to send: the default is to send, and only "do not message" or "stop" blocks (constitution 1.4.0, XII).

**Template variables (fixed list at first):** `{{first_name}}`, `{{full_name}}`, `{{clinic_name}}`, `{{branch_name}}`, `{{doctor_name}}`, `{{appointment_time}}`, `{{booking_link}}`, `{{unsubscribe_link}}`. Each has a fallback value when empty.

**WhatsApp pricing to explain to clinics** ([Meta pricing](https://developers.facebook.com/documentation/business-messaging/whatsapp/pricing)): billing is per delivered template message. Marketing templates are always charged. Since 1 October 2026, Meta also charges utility templates and service replies sent inside the 24-hour customer service window (some providers report a monthly free allowance for service replies). Design journeys so promotional steps use marketing templates and reminders use utility templates, and price your plan so the clinic pays Meta directly.

**One adapter per channel.** The `dispatch` function calls `ChannelAdapter.send(message)` and gets back `{ok, providerId, error, retryable}`. Adding SMS or a patient app later is one new adapter, nothing else.

## 11. Flutter structure (feature-first clean architecture)

Feature-first folders with three layers each. `flutter_bloc` for state, `get_it` for dependency injection, `dartz` for errors, `go_router` for navigation, PowerSync for local data, `supabase_flutter` for sign-in and server functions, `easy_localization` for Arabic and English. One repository holds the app, the database and the specs; the Flutter project sits at the repository root. The full coding rules are in `docs/ARCHITECTURE.md` and the visual rules in `docs/DESIGN_SYSTEM.md`.

```text
synapse/                        # Flutter app at the root: Windows first, tablet-adaptive, mobile later
  lib/
    core/
      sync/                     # PowerSync schema, connector (upload queue), sync issues
      auth/                     # sessions per member, PIN unlock, current member, permission checks
      strings/                  # <Feature>Strings key classes
      theme/                    # design tokens: colours, typography, sizes, motion (DESIGN_SYSTEM.md)
      widgets/                  # App* shared components
      printing/                 # PDF builders: receipt, slip, statements
      db/  failure/  usecases/  router/  utils/
    features/
      dev_gallery/              # every shared component in every state (debug builds)
      setup_wizard/
      today/                    # Today screen + reception colleague (guided steps)
      patients/
        domain/                 # entities, params, repository interface, use cases (pure Dart)
        data/                   # models, local data source (SQLite queries), repository implementation
        presentation/           # screens, widgets, manager/ (cubits and states)
      doctors/                  # profiles, shifts, absences
      scheduling/               # policies, calendar, appointments
      queue/
      visits/
      billing/                  # invoices, payments, receipts, approvals
      cash/                     # cash days, transfers
      expenses/
      doctor_accounts/
      payers/
      treatment_plans/
      attachments/
      reports/
      settings/                 # roles, users, prices, policies
      admin_console/            # platform admins only
      # Phase 2
      tags_rules/  templates/  journeys/  landing_pages/  inbox/  marketing_reports/
    main.dart
  assets/translations/          # ar.json, en.json (one file per language)
  assets/fonts/                 # IBM Plex Sans, IBM Plex Sans Arabic
  pages/                        # Phase 2: static landing-page renderer for Cloudflare Pages
  supabase/
    migrations/                 # all SQL: tables, RLS, functions, views, cron jobs
    functions/                  # Phase 2 Edge Functions: dispatch, webhooks, go
    seed/                       # presets: clinic specialties, role templates, later verticals
    tests/                      # pgTAP: RLS isolation, money rules, later the engine
  powersync/                    # sync rules (which rows go to which device)
  specs/                        # Spec Kit output, one folder per slice
  .specify/                     # constitution and templates
  docs/                         # this plan, decision log, ARCHITECTURE, DESIGN_SYSTEM, backlog
```

**Rules for the code**

- The domain layer has no Flutter, Supabase or PowerSync imports.
- Screens read from local SQLite through watch queries; they never call Supabase to read. The exceptions are heavy reports and the admin console, which need the internet anyway.
- Every write goes to the local database. Writes that need server validation are still local rows; the sync connector uploads them through a database function, with the session of the member who wrote them, and records a sync issue if refused.
- No text inside widgets: every string is a `<Feature>Strings` key stored in the JSON files. Numbers, dates and money are formatted through one helper that respects the language.
- One use-case class per action. Cubits call use cases only; a list cubit subscribes to a watch use case.
- Rules that exist on both sides (permissions, invoice totals) are written once in SQL as the authority and mirrored in Dart for instant feedback, with shared test cases.
- Screens are built only from the shared `App*` components and design tokens.
- Packages kept short: `flutter_bloc`, `get_it`, `dartz`, `equatable`, `go_router`, `supabase_flutter`, `powersync`, `flutter_secure_storage`, `easy_localization`, `intl`, `pdf`, `printing`, `flutter_local_notifications`, `lucide_icons_flutter`, `phone_numbers_parser`, `uuid`, `logging`, `path_provider`, `fl_chart`, `file_picker`; tests with `mocktail` and `bloc_test`. `firebase_messaging` joins only with the mobile screens. Any other package needs a reason written in the spec's plan.
- Layout: desktop above 900 px with a navigation rail, side panels and keyboard shortcuts; tablet below it with larger touch targets.

## 12. Executing with Spec Kit

The constitution is ratified in `.specify/memory/constitution.md`. Work is one Spec Kit cycle per slice, in the order below; each cycle is specify, clarify, plan, tasks, analyze, implement ([Spec Kit](https://github.com/github/spec-kit)).

**Setup (done)**

```bash
uv tool install specify-cli --from git+https://github.com/github/spec-kit.git
```

```bash
specify init --here --force --integration claude
```

The commands are `/speckit-constitution`, `/speckit-specify`, `/speckit-clarify`, `/speckit-plan`, `/speckit-tasks`, `/speckit-analyze` and `/speckit-implement`.

**The main rule: runnable vertical slices.** Every slice ends with a screen that works in the running app. Domain, data and presentation are built together, one user story at a time; tables, policies and sync rules are added only for what the slice shows. Cross-cutting parts start thin (one seeded Owner role, a fixed PIN screen) and are thickened by later slices.

**Slice order (one `/speckit-specify` each)**

| # | Slice | Scope in one line | Done when |
| --- | --- | --- | --- |
|  | **Release 1A · Reception day** |  |  |
| 001 | App shell and patients (local) | Design tokens, core components and gallery, shell with rail and search, Arabic and English, encrypted local database, quick register, search, basic profile. Checks: encryption and notifications build on Windows | A patient is registered in under 20 seconds and found instantly, in both languages |
| 002 | Sign-in, clinic, device and sync | Supabase project, organizations, branches, members, device registration, per-member session with PIN unlock, RLS, sync rules, connector, "Needs attention" list | Two PCs edit different patients offline, reconnect, and both show both; two clinics cannot see each other |
| 003 | Services, prices and doctors | Departments, catalog from a specialty preset, prices, doctor profiles and shifts | The clinic's price list and doctors are entered in one sitting |
| 004 | Booking and queue | Fixed-time and walk-in (mixed) policies, calendar, statuses, check-in, tickets, call next, reorder with reason, urgent | A patient is booked, checked in and called; every queue move is logged |
| 005 | Visit, invoice and collection | Visit slip, visit recording, pricing, discount within the limit, part payment, deposit, void and refund by reversal, PDF receipt, events, "To review" flags | A visit is recorded, invoiced and collected in under a minute, offline |
| 006 | Cash day and Today screen | Open, count, close offline, transfers, late entries; Today screen with the five actions and the two fixed guided flows | The day's expected cash equals the sum of its rows; a new receptionist completes a visit from the Today screen |
|  | **Release 1A+ · Reception complete** |  |  |
| 007 | Roles, limits and approvals | Role editor in plain language, limits, approval requests from another device, audit log screen | A receptionist cannot exceed her discount limit, and an over-limit row sent by a modified app is flagged |
| 008 | Licence states | Trial, active, grace, expired, suspended; 14 days offline | An expired clinic can read, print and export only |
| 009 | Full patient profile | Alerts strip, family links, guardian, payer, timeline, flags, consent, merge | A shared phone number links a family; two records merge with a preview |
| 010 | All booking policies and conflicts | Period first-come, booking order, walk-in only; overbooking; offline double booking | Each of the five policies books correctly; an offline double booking shows as a conflict |
| 011 | Doctor absence | Absence, substitute, reschedule, call list; late or leaving early | Marking a doctor absent lists every affected patient with a choice for each |
| 012 | Setup wizard | The nine steps in 7.1, practice run | A new clinic is ready for its first patient in one session |
| 013 | Guided steps engine | Steps as data, all flows in 7.2, hints, help mode | A new receptionist completes a full day using only the guided steps |
|  | **Release 1B · Full accounts** |  |  |
| 014 | Expenses | Categories, expenses, recurring, bill photo | Net income is correct for a test month |
| 015 | Doctor accounts | Four share models, earnings at collection, statements, payouts | Statements match a hand-calculated month for each model |
| 016 | Insurance and companies | Payers, coverage, own prices, claims | Patient and payer shares split correctly; a paid claim releases the doctor's share |
| 017 | Treatment plans and instalments | Plans, progress, instalment schedule, overdue calls | A six-session plan tracks done, paid and owed |
| 018 | Attachments | Compressed upload queue, viewer | A photo taken offline uploads later by itself |
| 019 | Reports and daily summary | All reports in 7.13, PDF and Excel export, owner summary | The owner receives a correct summary after closing |
| 020 | Admin console and import tool | Create clinic from preset, licence management, sync health, data import | A clinic's old patient list and balances are imported with a preview |
|  | **Release 2A · Marketing core** |  |  |
| 021 | Consent, tags and rules | Consent capture, tags, When-If-Then rules with dry run, rule library (8.10) | A recorded diagnosis adds the right tag by itself |
| 022 | Templates and WhatsApp connection | Template editor, approval status, Cloud API adapter, number setup | An approved template reaches a test phone |
| 023 | Journey engine (SQL) | Enrollments, tick, all step types (8.2, 8.8), goals, exits, versions, caps, windows | Every case in section 9 passes in tests |
| 024 | Journey builder | List builder, settings, validation, preview path, test mode, funnel library (8.9) | We build and publish a journey in ten minutes |
| 025 | Dispatch, webhooks and tracking | Outbox dispatch, status webhooks, replies, tracked links | A message's status moves from sent to read to clicked |
|  | **Release 2B · Pages and reports** |  |  |
| 026 | Marketing reports and inbox | Reports in section 14, follow-up queue, replies inbox | The owner sees bookings per journey |
| 027 | Landing pages and offers (replaced by `specs/024-sites-pages-booking/`) | Clinic sites, landing pages, forms, online booking | A clinic publishes its site and gets leads and bookings from it |
|  | **Later** |  |  |
| 028+ | Inventory and labs, doctor workspace, visual canvas, mobile screens, patient app, tax e-receipt link | One spec each when scheduled |  |

**Working rhythm per slice**

1. `/speckit-specify` with the slice's row above plus the relevant section of this doc pasted in.
2. `/speckit-clarify` and answer its questions; this is where most mistakes are caught.
3. `/speckit-plan` with: "Use the schema in section 6, `docs/ARCHITECTURE.md` and `docs/DESIGN_SYSTEM.md`."
4. `/speckit-tasks` (grouped by user story, never by layer), then `/speckit-analyze` to check spec, plan and tasks agree.
5. `/speckit-implement`, run the app and the tests, walk the screen checklist in the design system, commit, then the next slice.

Slices 002 (sync and identity), 005 (money) and 023 (engine) carry the most risk: give them the most time in clarify, and write their tests before the code.

**Execution briefs for smaller models.** Each slice can get a brief written so a smaller, cheaper model can build it without making design decisions: the exact tables and columns, the files to create, the function signatures, the text keys in both languages, the components to use, the acceptance tests to pass, and what is out of scope. The larger model writes specs, plans and reviews; smaller models implement task by task.

## 13. Phase 2 · Landing pages and offers

> **Replaced (2026-12-01) by `specs/024-sites-pages-booking/`** (clinic websites, landing pages, forms and online
> booking: section JSON + one static renderer, Cloudflare Worker + R2, leads through the spec 016 model, online
> booking through the existing booking policies). The text below is the older design and is kept for history only;
> where it differs (the `landing_pages` / `offer_claims` tables, public Supabase functions called from the browser
> with the public key, Supabase Storage for images, offer claim codes), spec 024 wins. Offer codes are not in 024.

The admin builds a mobile page from blocks in a few minutes, links it from any journey step, and every view, claim and booking on it flows back as an event, so pages close the funnel instead of being a dead end.

**Blocks available in the builder**

- Hero (image, headline, short text), offer card (what is included, old and new price), countdown to the expiry date.
- Doctor card and services list, pulled from the `doctors` and catalog tables.
- Gallery, FAQ, location with map and working hours (from the branch), real testimonials only with the patient's consent.
- Action buttons and a form (below). Brand colors and logo come from the organization, so every page looks like the clinic.

**Actions a page can offer (one primary, others secondary)**

| Action | What happens | Event |
| --- | --- | --- |
| Book appointment | Form (name, phone, department, preferred day) creates an appointment with status `requested` and a `confirm_booking` task for reception | `form_submitted`, `appointment_requested` |
| Claim offer | Creates a unique code (for example `SYN-4F7K`), shows it with a QR, and sends it by WhatsApp | `offer_claimed` |
| WhatsApp us | Opens WhatsApp with a prefilled message that includes the offer reference | `link_clicked` |
| Call now, directions | Phone dialer, map app | `link_clicked` |

**Personal and anonymous visitors**

- A link sent from a journey carries a personal token (`go.synapse.app/{clinic}/{page}?t=…`): the form is prefilled and every action is tied to that contact.
- An anonymous visitor (from an ad or social post) becomes a new contact on submit, with a required consent checkbox, source `landing_page`, and enters the "New lead nurture" funnel.

**Offer settings:** start and end date, maximum claims, one claim per contact, branch, and what to show after expiry ("offer ended, book normally").

**Redeeming at reception:** the receptionist types or scans the code; the app checks it is valid, marks it redeemed and writes `offer_redeemed`, which is the usual goal of offer funnels.

**New tables**

```sql
landing_pages   slug, title, status ('draft'|'published'|'expired'|'archived'),
                blocks jsonb, primary_action jsonb, offer jsonb,
                -- offer: {title, old_price, new_price, code_prefix, max_claims, per_contact_limit, valid_until}
                branch_id, theme jsonb, published_at, expires_at, preview_token
                -- unique (org_id, slug)
offer_claims    page_id, contact_id, code unique, status ('claimed'|'redeemed'|'expired'|'canceled'),
                claimed_at, redeemed_at, redeemed_by
```

**How it is hosted at near-zero cost**

- One small static web app (plain HTML and JavaScript, not Flutter web, so it loads fast on weak mobile data) on Cloudflare Pages, under a subdomain of your domain.
- It reads the published page with one Supabase function, `get_page(org_slug, page_slug)`, and submits with `submit_page_form(...)`. Both run with the public key and check everything inside (page published, not expired, limits, honeypot field, at most 5 submissions per phone per hour).
- Images live in a public Supabase Storage bucket. The Flutter builder's preview opens the same URL with a preview token, so what the admin sees is exactly what patients see.

**Page edge cases:** offer full or expired shows the fallback; a second claim by the same contact shows their existing code; a forwarded personal link whose form phone differs from the token's contact is treated as a new anonymous lead; a fake or wrong number gets a call task instead of an automatic message.

## 14. Phase 2 · Message tracking and reports

Every message is one `outbox` row whose status only moves forward (queued, sent, delivered, read, clicked, replied, or failed), and every report is a query over that table and the events it produces. A personal tracked link is the one signal that works on every channel, so every message with an action carries one.

**What each channel can tell you**

| Channel | Sent | Delivered | Read / opened | Clicked | Replied |
| --- | --- | --- | --- | --- | --- |
| WhatsApp Cloud API | Yes | Yes (webhook) | Yes, unless the patient turned read receipts off | Tracked link | Yes |
| WhatsApp click-to-send | Staff marks it | No | No | Tracked link | Staff logs it |
| Email | Yes | Yes (provider) | Open pixel, inflated by Apple Mail privacy; counted as weak | Tracked link | No |
| Push (staff now, patient app later) | Yes | Accepted by FCM | App opened (patient app) | Tracked link | No |

**Outbox additions:** one timestamp per status (`sent_at`, `delivered_at`, `read_at`, `clicked_at`, `replied_at`, `failed_at`), `failure_reason`, and `is_marked_manual` for click-to-send. A later status fills earlier ones (a read message was delivered), and a status never moves backwards when webhooks arrive out of order.

**Tracked links (new table)**

```sql
tracked_links   code (short, unique), outbox_id, contact_id, target_url, page_id null,
                first_clicked_at, last_clicked_at, click_count
```

- Links look like `go.synapse.app/r/AB12cd`. A tiny redirect function looks up the code, logs `link_clicked` for that contact and message, then redirects.
- WhatsApp and email preview bots open links automatically. Clicks from known preview user agents, or within 3 seconds of sending, are ignored.

**Reports**

| Report | What it shows | Who sees it |
| --- | --- | --- |
| Message log | Every message with its status timeline; filter by journey, template, channel, status, date | Admin, owner |
| Delivery health | Sent, delivered, read, clicked and failed rates per channel; top failure reasons | Admin |
| Journey funnel | Entered, reached each step, read, clicked, exit reasons, bookings | Admin, owner |
| Template performance | Read and click rate per template, and A/B split results | Admin |
| Landing page report | Views, unique visitors, submissions, claims, redemptions, conversion rate | Admin, owner |
| Patient timeline | Every message and its status on the patient's profile | Reception |
| Follow-up queue | Not delivered, not read after 48 hours, clicked but did not book; each becomes a call task | Reception |
| Daily summary | Push to the owner each morning: messages sent, read, bookings from journeys | Owner |

**Attribution:** a booking counts for a journey when it happens within the journey's conversion window after the contact read or clicked one of its messages; the last touch wins. Bookings with no touch count as organic, so the owner sees the real lift (and the holdout group in section 8.8 confirms it).

**How reports stay fast and free:** each report is a SQL view plus one Supabase function taking a date range. When data grows, a nightly job fills a `daily_stats` rollup (per org, day, journey, template, channel) and dashboards read from it.

## 15. Roadmap, risks and open items

Working full-time with Spec Kit, the dental pilot can start on release 1A after about 8 weeks, 1A+ is ready for the multi-specialty pilot at about week 12, Phase 1 is complete at about week 18, and the marketing engine is live at about week 26. Release 1A was cut down to one reception day (two booking policies, two fixed roles, clinic set up by us) so that 8 weeks is realistic for one developer; the work moved to 1A+ is why Phase 1 ends later than the first estimate of 14 weeks. These are estimates; the gates are the commitment, not the dates.

&#91;embedded content: roadmap · 4 releases, 4 gates\]

Each release ends at a gate: the next one does not start until its test passes in a real clinic. Release 2A holds the custom engine, the riskiest part of the build; release 1A is the longest because it carries the offline foundation. (The embedded roadmap picture predates release 1A+.)

**Pilot plan**

- **Dental clinic (our friend's):** starts on 1A. It tests fixed-time booking and part payments, then treatment plans and lab costs in 1B.
- **Multi-specialty clinic (where Karim works):** starts on 1A+, once 1A is stable in the dental clinic. It tests several booking policies side by side, the queue, doctor accounts and insurance.
- Both keep their paper or old system in parallel for the first two weeks.
- We are on site or on call for each clinic's first week, and we import their old data ourselves.
- Move Supabase to Pro before a clinic stops keeping a parallel record.

**Risks and how the plan answers them**

| Risk | Answer in the plan |
| --- | --- |
| Offline sync loses or duplicates data | Insert-only money, ids and numbers made on the device, a visible "Needs attention" list, an offline test for every feature, parallel paper during the pilot |
| Money collected offline breaks a rule | The device prevents it where it can; the server keeps the row and flags it for the owner instead of refusing it |
| A shared PC hides who did what | Per-member sessions unlocked by PIN; each change is uploaded as the person who made it |
| A package does not work on Windows | Local encryption and Windows notifications are built and tested in slice 001, before anything depends on them |
| One developer and a large scope | Five gated releases built as runnable slices; 1A alone is a usable product; later modules are named and kept out |
| Reception staff do not adopt it | The UX contract is tested with a real receptionist at every release; guided steps; we sit with them in the first week |
| Free tiers pause or run out | Supabase Pro at first real use; PowerSync Pro or self-hosting at the 50-device limit |
| Meta restricts a clinic's WhatsApp number | Consent by the patient's first message, frequency caps, quiet hours, one-tap opt-out; each clinic owns its number and account |
| Patient data and the law | Consent recorded with time and source; export and erase functions; a written agreement with each clinic |
| Installing on Windows is blocked or scary | A signed installer and in-app updates |

**Open items**

- [x] Confirm this plan and ratify the constitution (11 November 2026).
- [ ] Glossary of approved words in Arabic and English (`docs/glossary.md`), started in slice 001.
- [ ] Confirm with the dental pilot that fixed-time plus walk-in booking covers its first weeks.
- [ ] Subscription prices: monthly and yearly, one subscription per clinic covering all branches. Decide whether the price is flat or grows with size, and whether marketing is a paid add-on.
- [ ] Tax: ask each pilot clinic's accountant whether it is already required to issue electronic receipts through the Egyptian Tax Authority, which has been adding taxpayers to its e-receipt system in phases. Until a link is built, SYNAPSE receipts are internal documents, and clinics must be told so.
- [ ] Legal: a privacy policy, a data agreement with each clinic, and the patient consent wording, reviewed against Egypt's Personal Data Protection Law (151 of 2020).
- [ ] Meta: start business verification for the pilot clinics early, and confirm the rules for health-related messages (section 10).
- [ ] PowerSync: cloud Pro or self-hosted, decided before the free limits are reached.
- [ ] Windows code-signing certificate, and the domain.
- [ ] Backups: daily on Supabase Pro, plus a weekly export that we keep.
- [ ] Research for the inventory and labs module (section 7, later modules).

# Feature Specification: Clinic Websites, Landing Pages, Forms and Online Booking

**Feature Branch**: `024-sites-pages-booking` (work on `claude/magical-bohr-1puzrr`)

**Created**: 2026-12-01

**Status**: Decided (open questions closed by the owner 2026-12-01); phase 1 in build

**Input**: Owner's decisions (Karim, 2026-12-01, Egyptian Arabic, paraphrased): one builder with three uses (the
company site, a site per clinic, landing pages for ads); a page is a list of sections from a fixed library, stored as
JSON and turned into small static pages by one renderer; three ways to build (template filled from the clinic's data,
AI, real drag and drop); hosted on Cloudflare; forms create leads through the existing lead model; online booking is
controlled by the clinic owner, follows the existing booking policies and writes into the same appointments; tracking
is built for Meta's health restrictions; security is a first-class part of the spec.

## Sources

- **`docs/growth-engine-plan.md`** §11 (forms and pages, rewritten with this spec) and §17 station 8 (this spec).
  Binding rules kept from the plan: spam and bot protection, a limit per phone, data goes to its own clinic only, a
  per-clinic cap after which **the form closes and is reopened only from the admin console**, a QR or code per paper
  campaign, any person who fills a form is a **lead** (§5), agency mode (§14), keys on the server only (§4.2),
  every growing table has a life rule (§16).
- **Spec 016** (built): contacts with `lifecycle = lead`, channel identities, `ad_touches` (its `channel` already
  allows `form`), first touch kept for life, a lead becomes a patient at the first booking or arrival, "do not
  message" and "stop".
- **Spec 017** (built): rules and flows. A new lead or a form event can start the welcome flow; this spec only raises
  the events.
- **Specs 018, 019, 023** (built): ad-to-cash report, Growth dashboard, outcomes to Meta. This spec adds the page as
  a step before the lead, and follows 018's note on Meta's health-and-wellness restrictions.
- **Specs 004, 010 and `supabase/migrations/20270220100000_scheduling_model.sql`** (built): one appointments table,
  five booking policies (`fixed_time`, `mixed`, `period`, `booking_order`, `walk_in`), settings inherited clinic →
  branch → specialty → doctor through `booking_policy_settings` and `_resolve_booking_policy`, keys `slot_minutes`,
  `period_max`, `allow_over`, `over_max`, `estimate_times`, `walk_in_cutoff_min`, `confirm_bookings`,
  `attendance_check`, per-period policy (`doctor_periods.policy`), permission `booking.settings`.
- **Spec 007** (built): the permissions catalogue and preset roles.
- **Constitution 1.6.0**: II (offline-first; this spec uses the allowed exception: publishing and public pages need
  the internet, the desk keeps working without it), IV (the database is the authority: every public write goes
  through a narrow SQL function), V (nothing is lost: versions and audit), VII (Arabic and English), IX (generic
  core, vertical presets: templates per specialty), X (few tests, on the risky parts), XI (near-zero running cost, no
  custom servers), XII (default is to send; "do not message" and "stop" always respected).
- **`docs/Master Plan.md` §13** (older design: block builder, offers and claim codes). Replaced by this spec; offer
  codes and redeeming at reception are not in this spec (see Out of Scope).

## Clarifications

### Session 2026-12-01

Standing rule (owner): the product is not in production and all data is fake, so the right design is chosen even
when it changes existing tables, the app schema or the sync config.

- Q: Who picks and changes the subdomain? → A: any `sites.edit` holder picks it when the site is created; later
  changes are platform-only (FR-021).
- Q: Where does "not shown online" live? → A: a real synced flag on services and on doctors, from phase 1; no
  per-site hidden list (FR-030).
- Q: What is the "requested booking" task? → A: a new task kind `web_request`, shown on the desk to whoever holds
  the booking permission (`appointments.manage`), with confirm / decline / call actions (FR-024).
- Q: How do holds count? → A: by default a hold takes a real place for everyone; the maximum is counted per period
  where the doctor works in periods, else per day; default expiry 24 hours. Hold on / off, how it counts
  (`capacity` / `online_share` / `outside`), the maximum and the expiry are owner settings that inherit clinic →
  branch → specialty → doctor like every booking policy (FR-029, FR-034a).
- Q: Languages? → A: Arabic is the default of every site. A site has a default language plus optional extra
  languages (English first, structure open for more): per-section translated content, a language switcher,
  `hreflang`, fallback to the default language when a translation is missing, RTL / LTR per language. Empty
  address, phone or logo blocks are hidden and never block publishing (FR-010a, FR-010b).
- Q: Storage? → A: Cloudflare R2 only for everything in this spec (published files, images, uploads, form
  attachments, AI assets); no Supabase Storage anywhere in 024. Moving the existing bill photos (bucket
  `clinic-files`) to R2 is a separate later change (FR-020a).
- Q: Limits and codes? → A: accepted: 5 per minute and 30 per day per IP, 3 per day per phone; one fixed WhatsApp
  code per page in phase 1 and one per campaign in phase 2; a numeric `ad_id` address parameter is accepted
  (SEC-010, FR-026, FR-024).
- Q: Cloudflare? → A: the token has full edit rights when the build starts (Workers Routes, Turnstile, KV, SSL /
  custom hostnames): the wildcard route `*.bondxtech.com/*` and Turnstile are in phase 1, with no interim.
- Q: How is the build run? → A: orchestrated; tasks carry a model tier and phase 1 is grouped into work packages
  (tasks.md).

## Baseline: what the app already has

| Already in the app | Gap this spec closes |
|---|---|
| Leads from WhatsApp, Messenger and Instagram, with the ad's id from the first message. | A clinic has no page of its own; an ad can only open a chat. |
| Clinic data: name, logo, branches, hours, doctors, services and prices. | Nobody outside the clinic can see it; the Synapse team rebuilds it by hand on other tools. |
| Appointments with five policies and inherited settings; `source` is `desk` or `phone`. | Patients cannot ask for or make a booking themselves. |
| Ad-to-cash report from the ad to the payment. | The page between the ad and the lead is not measured; paper campaigns are not tracked. |
| Admin console with per-clinic switches and caps for messages. | No caps or kill switch for public pages and forms. |

## The model in one page

- **Site**: one per clinic (more only for the company itself). It has a subdomain (`<clinic>.bondxtech.com`), later
  the doctor's own domain, a theme (colours, font, logo from the clinic), and pages.
- **Page**: `home`, normal pages, and **landing pages** (for ads: no site menu, one goal). A page is a JSON document:
  an ordered list of **sections**.
- **Section**: one item from a **fixed, versioned section library**. Each section has `type`, `version`, `content`
  (texts, image ids, links, chosen doctors or services) and `settings` per breakpoint (desktop, tablet, mobile).
- **Section library v1**: hero, services, doctors, hours / branches / map, offer, testimonials, before / after (only
  with recorded consent), FAQ, form, booking, WhatsApp button, call / directions buttons, gallery, text, footer.
- **One renderer** turns the JSON into small static HTML and CSS. The editor preview and the published page use the
  same renderer, so they are identical.
- **No free-form HTML, CSS or script from users.** AI output is section JSON checked against the schema, never raw
  code.
- **Versions**: every publish makes a numbered version; the live site points to one version; rollback points it to
  an older one.

## User Scenarios & Testing *(mandatory)*

Phases: **P1** = phase 1 or the core of a later phase, **P2** = phases 2–3, **P3** = phase 4 and later.

### User Story 1 - A clinic gets a real site from a template in minutes (Priority: P1, phase 1)

The Synapse team (agency mode) or the clinic owner opens **Website** in SYNAPSE, picks one of three templates, and the
template is filled from the clinic's live data: name, logo, services (prices only if the owner chose to show them),
doctors, working hours and branches. They change a few texts, preview, and publish. The site is live at
`elmagd.bondxtech.com`.

**Why this priority**: it is the first thing the owner can show a doctor, and everything else stands on it.

**Independent Test**: on a clinic with data, pick a template, publish, open the address on a phone.

**Acceptance Scenarios**:

1. **Given** a clinic with a logo, 2 branches, 5 doctors and 20 services, **When** a template is chosen, **Then** the
   draft shows that data with no typing, and services marked "not shown online" do not appear.
2. **Given** a draft, **When** the member presses Preview, **Then** they see exactly what will be published, in
   desktop, tablet and mobile widths.
3. **Given** a member with the publish permission and the internet, **When** they press Publish, **Then** the site is
   reachable at its subdomain within 1 minute and a new version is listed with who and when.
4. **Given** the PC has no internet, **When** they press Publish or open the editor, **Then** they see "Needs the
   internet" and nothing is lost.
5. **Given** a published site, **When** the clinic later changes a doctor's name or its hours in SYNAPSE, **Then**
   sections that read live data show the change after the next publish, and the Website screen says "Your site is
   behind your clinic data: publish to update" (no silent republish in phase 1).
6. **Given** version 3 is live, **When** the member rolls back to version 2, **Then** version 2 is live within 1
   minute and the action is in the audit log.

### User Story 2 - A visitor fills the request form and becomes a lead (Priority: P1, phase 1)

A visitor opens the clinic's page, fills "Request a booking" (name, phone, optional doctor or service, preferred day,
optional note), ticks nothing more than the consent line requires, and sends. Reception sees a new lead in SYNAPSE
with the page and campaign it came from, and the welcome WhatsApp flow can start.

**Why this priority**: it is the first money-making use and needs no change to booking.

**Independent Test**: submit the form from a phone with `utm_campaign` and `fbclid` in the address; find the lead.

**Acceptance Scenarios**:

1. **Given** a valid submission, **When** it is accepted, **Then** a contact with `lifecycle = lead` is created (or
   the existing contact with that phone is reused, never duplicated), with a touch whose channel is `form` and whose
   source holds the site, page, variant, utm values, `fbclid` / `gclid` and QR code id when present.
2. **Given** the phone belongs to an existing patient, **When** the form is submitted, **Then** the submission is
   attached to that patient, no new person is made, and the first touch of that person does not change.
3. **Given** a lead was created, **When** the clinic has a rule on "form filled", **Then** the existing engine can
   send the welcome WhatsApp; a person marked "do not message" gets nothing.
4. **Given** the form's clinic is in another tenant, **When** any member of a different clinic looks, **Then** they
   never see the lead, the submission or the count.
5. **Given** a submission, **When** reception opens the lead, **Then** they see the answers, "From: {page name}" and
   the campaign; and a "requested booking" task so nobody is forgotten.
6. **Given** the visitor presses the WhatsApp button instead, **When** their first message arrives, **Then** the
   message carries the page's short tracking code and the lead is attributed to that page.

### User Story 3 - A bot or an angry competitor cannot hurt the clinic or its neighbours (Priority: P1, phase 1)

Public pages and forms are attacked as soon as they exist. The clinic's plan, its reception's time and other clinics'
data must be safe without anyone watching.

**Independent Test**: run the abuse script of the test plan (burst from one IP, many phones, wrong site, oversize
fields, script in a name) and check each is refused and counted.

**Acceptance Scenarios**:

1. **Given** 50 submissions in a minute from one IP, **When** the limit is passed, **Then** the rest are refused with
   a polite message and no lead is created.
2. **Given** a clinic reached its monthly submission cap, **When** a visitor opens the form, **Then** the form is
   closed with "Call us or write on WhatsApp", the clinic's admin-console row shows "Form closed (cap)", and only a
   platform admin can reopen it.
3. **Given** a request names another clinic's id in its body, **When** it is handled, **Then** the id is ignored: the
   site and the clinic come only from the hostname.
4. **Given** a name field holds `<script>`, **When** it is shown anywhere (page, app, console), **Then** it appears as
   plain text.
5. **Given** a site is reported for abuse, **When** a platform admin turns the takedown switch, **Then** the site
   shows a neutral "not available" page within 1 minute and forms stop.

### User Story 4 - SYNAPSE is the hub: sites, pages, versions, numbers and leads (Priority: P1, phase 1 basics)

The Website area in the desktop app lists the clinic's site and pages with their state (draft, live, behind), the
address, visits, leads and bookings of the period, and the actions: edit, preview, publish, roll back, copy address,
make QR. Leads and bookings from pages open in the existing lead and appointment screens.

**Acceptance Scenarios**:

1. **Given** a member with `sites.view` only, **When** they open Website, **Then** they see the list and numbers but
   no edit or publish buttons.
2. **Given** a page with visits, **When** the owner opens it, **Then** they see visits → leads → bookings → arrived,
   and, only with `reports.money_ads`, the money ("This page earned you X").
3. **Given** the PC is offline, **When** Website is opened, **Then** the last loaded list is shown marked "as of
   {time}", and editing and publishing say "Needs the internet".

### User Story 5 - The doctor or the Synapse team builds with real drag and drop (Priority: P2, phase 2)

"Edit" opens the editor inside SYNAPSE (a WebView; on Linux a separate window; if neither works, the default browser)
already signed in through a one-time link. The member drags sections from the library, reorders them, edits texts in
place, picks images, and switches between desktop, tablet and mobile views. Widths are fluid; a section or an element
can be hidden on a breakpoint and sizes can be overridden per breakpoint. Save keeps a draft; Close returns to
SYNAPSE.

**Acceptance Scenarios**:

1. **Given** the editor is open, **When** a section is dragged between two others, **Then** the order changes in the
   preview at once and after Save the draft JSON holds the new order.
2. **Given** the mobile view, **When** a section is set "hidden on mobile", **Then** it is hidden on mobile only, and
   the published page behaves the same.
3. **Given** the one-time sign-in link was used once or is older than 2 minutes, **When** it is opened again,
   **Then** it is refused.
4. **Given** the editor session of clinic A, **When** it asks to load or save a page of clinic B, **Then** it is
   refused.
5. **Given** two members edit the same page, **When** the second saves an older copy, **Then** they are told "This
   page changed while you were editing" and choose to reload or save as a copy; nothing is silently overwritten.
6. **Given** an image upload of a non-image file or of more than the size limit, **When** it is sent, **Then** it is
   refused; accepted images are re-encoded and resized.

### User Story 6 - Landing pages for ads that are measured to the cash drawer (Priority: P2, phase 2)

The Synapse team makes a landing page on the clinic site for one campaign, with one goal (form, WhatsApp or booking),
adds the clinic's Meta Pixel id, makes a QR for the paper version, and optionally a second variant. The owner sees
which page and which variant brought bookings and cash.

**Acceptance Scenarios**:

1. **Given** a landing page with the clinic's pixel, **When** a visitor opens it and submits, **Then** the browser
   pixel and the server (Conversions API) send the same generic event with one shared event id so Meta counts it
   once; no service, diagnosis, doctor specialty or price is in the URL or in any event field.
2. **Given** a page slug or a utm value holds a word from the health-terms list, **When** the member publishes,
   **Then** they are warned and offered a neutral slug; ad links made by SYNAPSE use neutral codes.
3. **Given** two variants A and B, **When** visitors arrive, **Then** each visitor keeps one variant, and the page
   report shows visits, leads, **bookings** and arrivals per variant; the "better" mark is given by bookings, and
   only after a minimum sample.
4. **Given** a QR made for "flyer-december", **When** someone scans it and submits, **Then** the lead's source shows
   that QR and the QR report counts the scan and the lead.
5. **Given** the ad-to-cash report, **When** a lead came through a page, **Then** the page is shown as a step of that
   ad's path and the figures do not change meaning (018's definitions stay).

### User Story 7 - AI writes the first draft (Priority: P2, phase 2)

The member writes one line ("صفحة عرض تبييض لشهر ديسمبر، كلام بسيط، زرار واتساب") and gets a draft page made of
library sections in Egyptian Arabic, filled with the clinic's real data, ready to edit.

**Acceptance Scenarios**:

1. **Given** a prompt, **When** the AI answers, **Then** the result is accepted only if it passes the section schema
   (known types and versions, field lengths, image ids from the clinic's own library); anything else is dropped and
   the member sees "Try again".
2. **Given** the AI returns markup or script inside a text field, **When** it is rendered, **Then** it shows as plain
   text.
3. **Given** the clinic used its monthly AI page allowance, **When** the member asks again, **Then** they are told so
   and can still build by template or by hand.

### User Story 8 - The owner decides how patients book online, in one tap (Priority: P1 of phase 3)

In Settings › Booking the owner finds "Online booking" with five presets and the detailed settings under them. The
choice can be made for the clinic, a branch, a specialty or one doctor, and follows the same inheritance as every
other booking policy ("From: clinic" / "Own value").

| Preset | What the patient does | What happens |
|---|---|---|
| «اطلب حجز وهنكلمك» (default) | Picks a preferred day, leaves the phone | A request that holds a place (unless the owner turned holding off); reception confirms or declines |
| «احجز ميعادك» | Picks an exact free time | An appointment is made at once |
| «احجز دورك» | Picks a day and a period | Gets a number and an estimated time |
| «احجز يوم بس» | Picks a day | Booked for that day; comes in the working hours |
| «بالدور من غير حجز» | Nothing to book | The page shows hours and the WhatsApp button only |

**Acceptance Scenarios**:

1. **Given** the clinic preset is «اطلب حجز وهنكلمك» and Dr Mona is set to «احجز ميعادك», **When** a visitor opens
   booking, **Then** Dr Mona offers times and every other doctor offers a request.
2. **Given** a doctor whose policy is `period` with `period_max` 20 and "online share" 40%, **When** 8 online
   bookings exist for that period, **Then** the period shows as full online while reception can still book the other
   12.
3. **Given** a preset that does not fit a doctor's policy (exact time for a `walk_in` doctor), **When** the owner
   picks it, **Then** the app says why and offers the presets that fit.
4. **Given** a member without `booking.online_settings`, **When** they open the screen, **Then** they can read the
   values but not change them.
5. **Given** a setting is changed, **When** it is saved, **Then** an audit row holds who, when, the level, before and
   after.

### User Story 9 - A patient books online and reception sees it like any other booking (Priority: P1 of phase 3)

The visitor picks a doctor or service, then a day / period / time as the settings allow, types name and phone, and
(if the clinic turned it on) types the code received on WhatsApp. The appointment appears on the desk with a
"Website" mark, obeys the same rules as a desk booking, and the usual reminders apply.

**Acceptance Scenarios**:

1. **Given** instant booking with exact time, **When** two visitors pick the same last free slot, **Then** one gets
   it and the other is told it was just taken and sees the next free times; no double booking, and online never uses
   over-capacity.
2. **Given** WhatsApp code is required, **When** the code is wrong three times or older than 10 minutes, **Then** no
   appointment is recorded; **When** it is right, **Then** the appointment is recorded and the phone is marked
   "has WhatsApp".
3. **Given** "who may book = existing patients", **When** an unknown phone tries, **Then** it is turned into a
   request (as in `request` mode), not refused with an error.
4. **Given** a phone with 2 no-shows in the last 90 days (clinic setting), **When** it books, **Then** it gets
   "request only" whatever the preset.
5. **Given** minimum notice 2 hours and booking ahead 14 days, **When** the visitor looks, **Then** nothing sooner
   than 2 hours or later than 14 days is offered.
6. **Given** a visiting consultant who works only on listed dates, **When** the visitor opens that doctor, **Then**
   only those dates are offered.
7. **Given** the doctor is marked absent after the page was opened, **When** the visitor submits, **Then** the
   server refuses that day and shows the next ones.
8. **Given** an online appointment, **When** reception opens the day, **Then** it carries source `website`, is
   counted in the same capacity, and can be moved or cancelled like any other.
9. **Given** the PC of the clinic is offline, **When** an online booking is made, **Then** it is recorded on the
   server, and when the PC returns it arrives; a desk booking made offline for the same slot is handled by the
   existing conflict rules (spec 010), with the online one kept and reception told.

### User Story 10 - Urgent visit: jump the queue for a higher fee (Priority: P2, phase 3)

Where the owner turns it on, a doctor's page offers "كشف مستعجل" for today with its own fee and a daily limit. The
visitor sees the fee before confirming. On the desk the appointment is marked urgent and is placed by the existing
queue rule for urgent visits.

**Acceptance Scenarios**:

1. **Given** urgent is on with a limit of 3 a day, **When** the fourth visitor asks, **Then** urgent is not offered.
2. **Given** an urgent booking, **When** the visit is charged, **Then** the urgent service and price from the catalog
   are used; the page never sets a price itself.

### User Story 11 - The Synapse team builds for many clinics (Priority: P2, phases 1–2)

A team member enters a clinic in agency mode and does everything the owner can do with sites; saves a page as a
**template** for other clinics; and the admin console shows every site with its state, numbers, caps and switches.

**Acceptance Scenarios**:

1. **Given** a team member in clinic A, **When** they save a page as a platform template, **Then** the template keeps
   sections and placeholder texts only: no clinic data, no images of people, no phone numbers.
2. **Given** the admin console, **When** a platform admin opens Sites, **Then** they see per clinic: subdomain, live
   version, visits and submissions against the caps, form state, and the takedown switch.

### User Story 12 - Later-phase stories (Priority: P3, phase 4 and after)

Each is a story of its own when its phase is planned; listed here so the model in phases 1–3 leaves room for them.

- **L1 Deposits.** A booking can ask for a deposit (Paymob / Fawry / InstaPay) before it is confirmed. Starts after
  the company is registered. The deposit is recorded through the existing append-only payments model.
- **L2 Custom domain.** The doctor's own domain through Cloudflare for SaaS custom hostnames, with a guided DNS step
  and automatic certificates.
- **L3 Company site.** `bondxtech.com` is built with the same builder as a site owned by the platform.
- **L4 Tech Provider.** Meta Tech Provider status, so connecting pixel, WhatsApp and pages is one click.
- **L5 SEO articles.** Article pages with AI drafts reviewed by the doctor.

### Edge Cases

- **Same phone, many forms.** One person; each submission is kept as its own row and touch; the per-phone rate limit
  applies.
- **Phone typed wrong.** Format is checked on the page and on the server; a number that fails WhatsApp delivery gets
  the existing "confirm the number" task, not a second message.
- **Clinic changes its subdomain.** The old name answers with a redirect for 90 days and cannot be taken by another
  clinic for 12 months.
- **Clinic's licence ends or the clinic is suspended.** The site shows a neutral page; forms and booking stop; data is
  kept.
- **A doctor or service shown on a page is turned off in SYNAPSE.** The booking widget stops offering it at once
  (it reads live availability); the static card disappears at the next publish; the Website screen shows the
  "behind" notice.
- **Before / after photo whose consent is withdrawn.** The section drops the photo at once from the live site (a
  forced republish of the current version without it) and the image file is deleted from R2.
- **Renderer upgraded.** A section keeps its `version`; old versions keep rendering the same; a migration of a
  section version is explicit and previewed.
- **Publish fails half-way.** The live pointer moves only after every file of the new version is stored; a failed
  publish leaves the old version live.
- **Visitor without JavaScript.** Content, hours, phone and WhatsApp links work; form and booking ask to enable it.
- **Right-to-left and left-to-right.** Every section renders in Arabic and English; a site has a default language and
  optional extra languages (FR-010a).
- **Period booking with estimated time.** The estimate uses the existing `estimate_times` logic and is shown as
  "about"; it is never promised as exact.
- **Mixed policy doctor.** Online uses the fixed-time part only unless the owner chose «احجز دورك» for a period that
  has its own policy.
- **Overbooking.** `allow_over` / `over_max` stay a desk decision (`appointments.overbook`); online stops at
  capacity × online share.
- **Daylight and time zone.** Days and times are the clinic's time zone, shown with the zone when the visitor's
  differs.
- **Monthly cap reached mid-submit.** The submission that crosses the cap is accepted; the next is refused.
- **Pixel blocked by the browser.** The server event still goes (if the clinic's sharing switches allow it); our own
  numbers do not depend on the pixel at all.
- **Person asked "stop" or is "do not message".** Their lead is still created from a form (they asked us), but no
  automatic message is sent and nothing is sent to Meta for them (023's rule).

## Requirements *(mandatory)*

### Functional Requirements

**Sites, pages and the section library**

- **FR-001**: A clinic MUST have at most one site in phases 1–3; the platform itself MAY own sites (company site).
- **FR-002**: A page MUST be stored as JSON: page meta (title, slug, language, kind: `home` / `page` / `landing`) and
  an ordered list of sections `{id, type, version, content, settings{desktop, tablet, mobile}}`.
- **FR-003**: Section types and their schemas MUST come from one versioned library kept in the repo; the server MUST
  reject any page JSON that does not pass the schema (unknown type or field, wrong type, text longer than its limit,
  more sections than the page limit, an image id that is not the clinic's).
- **FR-004**: Per-breakpoint settings MUST cover: hidden on this breakpoint, size overrides from a fixed scale
  (spacing, text size, columns, image ratio), and alignment. Widths are fluid; no pixel positions.
- **FR-005**: Sections that show clinic data (services, doctors, hours / branches / map, booking) MUST read it from
  the clinic's records at render time, choosing which items to show; they MUST NOT copy it by hand. Prices appear
  only when the owner's "show prices" setting allows.
- **FR-006**: The before / after and testimonial sections MUST accept only items that have a recorded consent
  (person, date, how it was given, who recorded it); without it the item cannot be published.
- **FR-007**: One renderer MUST produce the HTML and CSS for both preview and publish from the same JSON and the same
  data snapshot; a published page MUST NOT need a framework download to show its content.
- **FR-008**: The theme (colours, font pair, corner style, logo) MUST come from a fixed set of choices plus the
  clinic's brand colours; no custom CSS.
- **FR-009**: Draft, publish and rollback: a site has one draft per page and numbered immutable versions; publish
  needs the internet and the publish permission; rollback re-points the live site to an older version; at least the
  last 20 versions are kept.
- **FR-010**: The Website screen MUST tell when live pages are behind the clinic's data or behind the draft.
- **FR-010a**: Languages. A site has a default language (Arabic unless changed) and an ordered list of extra
  languages (English first; the list of supported languages is data, open for more). Every text of a section is
  stored per language. Each language is published under its own path (`/` for the default, `/<lang>/` for the
  others) with its own direction (RTL / LTR), a language switcher on every page, and `hreflang` links between the
  versions of a page. A text missing in a language falls back to the default language; clinic data falls back the
  same way (a service with no English name shows its Arabic name).
- **FR-010b**: A block whose clinic data is empty (address, phone, logo, map link, prices) is hidden. Missing clinic
  data never blocks publishing.

**Three ways to build**

- **FR-011**: Templates: at least three in phase 1 (general clinic, dental, one landing page), each a page set made
  of library sections with placeholders filled from the clinic's data. More templates and specialty presets are data,
  not code (constitution IX).
- **FR-012**: AI: a server function takes a prompt and the clinic's public data, calls Gemini with the key held in
  Vault, and returns section JSON that passes FR-003. The key and the call never reach the PC or the browser. A
  monthly allowance per clinic applies. Patient data is never sent.
- **FR-013**: Drag-and-drop editor: a web app (Puck) opened inside SYNAPSE in a WebView (`flutter_inappwebview`;
  Linux: a separate window; fallback: the default browser), with desktop / tablet / mobile views, drag from the
  library, reorder, in-place text edit, image pick and upload, hide per breakpoint and size overrides, undo / redo,
  save draft, preview.
- **FR-014**: The editor is opened with a one-time sign-in link: single use, valid for 2 minutes, bound to one member,
  one clinic and one site, and exchanged for a short editor session that can only read and save that site's drafts
  and upload its images. Publishing is not possible from the editor session.
- **FR-015**: A JS bridge between the editor and SYNAPSE MUST carry only three messages: saved, upload image (native
  file picker), close. Messages from any origin other than the editor's are ignored.
- **FR-016**: Editing drafts offline is not required. Without the internet the app shows the last list and "Needs the
  internet" on edit and publish.
- **FR-017**: Everything a clinic owner can do with sites, a Synapse team member in agency mode can do, and each
  action is audited under the team member's name (016's hidden member).

**Hosting and delivery**

- **FR-018**: Published files MUST be stored in Cloudflare R2 under `sites/<site>/<version>/…`; one Worker serves
  `*.bondxtech.com` by resolving the hostname to a site and its live version. GitHub Pages MAY be used only for early
  demos with no forms.
- **FR-019**: Pages MUST be cached at the edge; a normal page view MUST NOT reach the database. Publish, rollback and
  takedown purge or re-key the cache so the change is visible within 1 minute.
- **FR-020**: Images are uploaded through a signed upload, re-encoded, resized to a fixed set of widths, stored in R2
  and served with long cache times.
- **FR-020a**: Cloudflare R2 is the only file store of this spec: published files, images, uploads, form attachments
  and AI assets. No Supabase Storage is used. The existing bill photos (Supabase bucket `clinic-files`) move to R2
  as a separate later change, not part of phases 1–3.
- **FR-021**: Subdomains: lower-case letters, digits and hyphens, 3–40 characters, unique, not on the reserved list,
  chosen by any `sites.edit` holder when the site is created; a later change is platform-only (admin console).
- **FR-022**: Custom domains (phase 4) use Cloudflare for SaaS custom hostnames; a domain is accepted only after
  ownership is proven, and is removed from the Worker's map when the site is deleted or the clinic leaves.

**Forms and leads**

- **FR-023**: The form section has a fixed field set for phase 1: name, phone (required), doctor or service (from the
  clinic's shown lists), preferred day, note; plus the consent line and privacy link (SEC-023). Custom fields from a
  fixed type list (short text, choice, date) come in phase 2.
- **FR-024**: An accepted submission MUST, in one server transaction: store the submission, find the contact by phone
  (016's matching) or create a lead, add a touch with channel `form` and the source (site, page, variant, utm_source /
  medium / campaign / content, `fbclid`, `gclid`, QR id, referrer host), raise the "form filled" event for the
  engine, and create a task of the new kind `web_request` when the form asked for a booking. The task is shown on the desk
  to whoever holds `appointments.manage`, with the actions confirm (opens booking for that person), decline (with a
  reason) and call. A numeric `ad_id` address parameter, when present, is kept on the touch so the lead joins the
  ad-to-cash report.
- **FR-025**: First-touch rules of 016 / 018 MUST hold: a form touch becomes the first touch only when the person had
  none; later touches are kept as later touches.
- **FR-026**: The WhatsApp button MUST open WhatsApp with a prefilled message that ends with a short tracking code;
  when the first inbound message holds a valid code, the lead gets a touch for that page . Phase 1: one fixed code
  per page. Phase 2: one code per campaign (the code names the page and the campaign). An unknown or old code is ignored, never an error.
- **FR-027**: A QR code or short link per paper campaign: a name, a neutral code, a target page; scans and leads are
  counted per code.
- **FR-028**: A lead from a form is a normal lead everywhere (Inbox, lists, tags, rules, reports). It becomes a
  patient at the first booking or visit, as today.

**Online booking**

- **FR-029**: Online booking settings MUST be new keys of the existing booking policy settings, resolved by the
  existing resolver with the same inheritance (clinic → branch → specialty → doctor, per branch where set) and
  changed through the existing setter with a new permission. The keys:

  | Key | Values | Default |
  |---|---|---|
  | `online_mode` | `off` / `request` / `instant` | `request` |
  | `online_pick` | `day` / `day_period` / `exact_time` / `queue_number` | `day` |
  | `online_cap` | number per slot or period, or empty | empty |
  | `online_share_pct` | 0–100: share of capacity open online; the rest is kept for phone and desk | 50 |
  | `online_confirm` | `instant` / `reception` / `wa_code` | `reception` |
  | `online_ahead_days` | 1–90 | 14 |
  | `online_min_notice_min` | 0–10080 | 120 |
  | `online_who` | `all` / `new` / `existing` | `all` |
  | `online_show_prices` | true / false | false |
  | `online_request_hold` | true / false: a request holds a place as an appointment in the `requested` state | true |
  | `online_hold_counts` | `capacity` (a real place for everyone) / `online_share` (only reduces the online share; the desk may still fill the place) / `outside` (outside capacity) | `capacity` |
  | `online_hold_max` | most held places per doctor, counted per period where the doctor works in periods, else per day; empty = no extra limit | empty |
  | `online_hold_expire_min` | minutes after which an unconfirmed hold expires and frees the place | 1440 (24 hours) |
  | `online_no_show_limit` | no-shows in 90 days after which a phone gets request only; 0 = off | 2 |
  | `online_urgent` | true / false (with a daily limit and a catalog service for the fee) | false |

- **FR-030**: Which doctors and services are offered online: a doctor is offered when their resolved `online_mode` is
  not `off` and "shown online" is on; a service has its own "shown online" flag in the catalog. Both flags are
  real synced columns from phase 1 (default on), edited in the doctor and service forms, and they also decide what
  the site's doctors and services sections show.
- **FR-031**: Five presets set several keys in one tap and stay editable after:

  | Preset | `online_mode` | `online_pick` | `online_confirm` | Fits doctor policy |
  |---|---|---|---|---|
  | «اطلب حجز وهنكلمك» (default) | `request` | `day` | `reception` | any |
  | «احجز ميعادك» | `instant` | `exact_time` | `instant` (or `wa_code`) | `fixed_time`, `mixed` |
  | «احجز دورك» | `instant` | `day_period` → number + estimated time | `instant` (or `wa_code`) | `period`, `booking_order`, `mixed` |
  | «احجز يوم بس» | `instant` | `day` | `instant` (or `wa_code`) | `period`, `booking_order`, `walk_in` |
  | «بالدور من غير حجز» | `off` | — | — | any (page shows hours + WhatsApp) |

- **FR-032**: The settings MUST cover the Egyptian clinic patterns: fixed time; period with a cap; booking-order
  number; walk-in only; mixed; overbooking (desk only); estimated time; phone confirmation (`request`, or the
  existing `confirm_bookings`); visiting consultant days (only dated periods are offered); different rules per
  doctor in the same clinic.
- **FR-033**: Free days, periods and times shown to a visitor MUST be computed on the server from the same data and
  rules the desk uses (hours, periods, absence, existing appointments, capacity), reduced by the online settings. The
  answer holds no patient data: only free / full.
- **FR-034**: An online booking MUST be written by the same server rules as a desk booking into the same
  `appointments` table, with source `website`, and MUST re-check everything at write time (never trust what the page
  showed). `request` mode is an owner setting (FR-034a).
- **FR-034a**: **Requests hold a place by default.** With `online_request_hold` on (the default), a request creates
  the lead and an appointment in a `requested` state that counts as `online_hold_counts` says (by default a real
  place for everyone); reception confirms it (it becomes a
  normal booking) or declines it (the place is freed and the person stays a lead). The owner can turn holding off:
  then a request is a lead + a `web_request` task only, and holds nothing. The four hold settings inherit clinic →
  branch → specialty → doctor like every booking policy. `online_hold_max` limits the held places per
  doctor per day or period; a request above the limit is still accepted as a lead + task without a hold. A hold not
  confirmed within `online_hold_expire_min` expires by itself, frees the place, and leaves the lead and a task
  "request expired: call back". Every confirm, decline and expiry is audited. Phase 1 (before online booking
  exists) records a request as a lead + `web_request` task; holding arrives with phase 3.
- **FR-035**: `online_confirm = wa_code`: the server sends a one-time code by WhatsApp to the typed phone; the
  booking is recorded only after the right code; codes are single use, 10 minutes, 3 tries, and limited per phone
  and per IP. The code is **off until the clinic turns it on** (no preset turns it on by itself).
- **FR-036**: `online_who`: `existing` = the phone matches a contact that is already a patient; `new` = it does not.
  A visitor outside the allowed group is turned into a request.
- **FR-037**: A phone at or above `online_no_show_limit` gets request-only, with the same polite text as any request.
- **FR-038**: After an online booking the visitor sees a confirmation (day, time or number and estimated time,
  doctor, branch with map link, what to bring) and the clinic's normal confirmation / reminder messages apply.
- **FR-039**: The patient cancels or reschedules by calling or writing on WhatsApp; the confirmation says so. A
  self-service link is not part of this spec.
- **FR-040**: Urgent visit (phase 3): on when `online_urgent` is true; today only; a daily limit; the fee comes from
  a catalog service; the appointment uses the existing urgent type and queue rule.
- **FR-041**: Deposits (phase 4) are out of the first three phases; the booking model MUST leave room for "held until
  paid" without changing phase-3 behaviour.

**Tracking and numbers**

- **FR-042**: Our own numbers are the source of truth: visit → lead → booking → arrival → cash, per page, variant,
  campaign and QR, computed from our own rows (visits counted at the edge and stored as daily totals; the rest from
  touches, appointments, visits and payments). Money is shown only to `reports.money_ads`, using 018's definitions.
- **FR-043**: A site MAY have the clinic's own Meta Pixel id (digits only, typed, checked) and use the clinic's
  dataset for Conversions API (018's connection). Browser and server events share one event id for de-duplication.
- **FR-044**: Tracking MUST be designed for Meta's health-and-wellness data-source restrictions: (a) no service,
  diagnosis, specialty, doctor or price words in page URLs, utm values made by SYNAPSE, event names or event
  parameters; (b) the page sends `PageView` and **one generic upper-funnel event** whose Meta name is a platform
  setting (`Contact` to start, verified on the first live account), and the clinic's campaigns optimise on that event; (c) no `content_name`, `content_category`, `value` or
  custom fields are sent from pages; (d) lower-funnel outcomes follow 018 / 023 as built, and a name Meta refuses is
  auto-blocked per clinic as in 018; (e) nothing we show the owner depends on what Meta accepted.
- **FR-045**: The clinic's sharing switches (018 "Send outcomes", 023 "Share with Meta" per patient, "do not
  message", "stop") apply to server events from pages.
- **FR-046**: A / B: a landing page MAY have up to 3 variants with a traffic split; a visitor keeps the same variant;
  the report judges by bookings (then arrivals), shows the sample size, and never names a winner under the minimum
  sample.
- **FR-047**: Other pixels (Google tag, TikTok, Snap) are added later, each from an allow-list, by id only.

**Permissions**

- **FR-048**: Four new keys join the permissions catalogue, all sensitive:

  | Key | Lets the member | Requires |
  |---|---|---|
  | `sites.view` | see sites, pages, versions and page numbers (no money) | — |
  | `sites.edit` | create and edit drafts, upload images, use templates and AI, make QR codes | `sites.view` |
  | `sites.publish` | publish, roll back, unpublish, set the pixel id and variants | `sites.edit` |
  | `booking.online_settings` | change online booking settings and presets | `booking.settings` |

- **FR-049**: Decision for every preset role (the owner may change custom roles; the role editor shows the keys in a
  new "Website" group and `booking.online_settings` under Appointments):

  | Role | `sites.view` | `sites.edit` | `sites.publish` | `booking.online_settings` |
  |---|---|---|---|---|
  | owner | yes | yes | yes | yes |
  | synapse_team | yes | yes | yes | yes |
  | branch_manager | no | no | no | no |
  | receptionist | no | no | no | no |
  | accountant | no | no | no | no |
  | doctor | no | no | no | no |
  | room_assistant | no | no | no | no |
  | cashier | no | no | no | no |

  No role has a special rule. Access follows the permissions matrix only: the owner grants `sites.view`,
  `sites.edit`, `sites.publish` and `booking.online_settings` to any role (preset copy or custom) in Settings ›
  Roles. The table above is only the starting value of each preset.
- **FR-050**: Leads and bookings that come from pages need no new key: they follow the existing lead, inbox and
  appointment permissions. Page money follows `reports.money_ads`. Caps, form reopening, takedown, subdomain changes
  and reserved names are platform-admin only (admin console).

**Admin console**

- **FR-051**: The admin console MUST show per clinic: site, subdomain, live version, visits and submissions against
  caps, form state (open / closed by cap / closed by admin), pixel id, last publish; and the actions: set caps,
  reopen form, takedown on / off, change subdomain, manage reserved names, view the publish and settings audit.

## Security *(mandatory)*

Every requirement below must have at least one test or a recorded manual check before its phase is called done.

**Tenant isolation**

- **SEC-001**: Every new table has `org_id` and row-level security; a member reads and writes only their own
  clinic's sites, pages, versions, images, submissions, QR codes and stats. Tested with two clinics for every table
  and every function.
- **SEC-002**: Public endpoints (Worker and Edge) MUST NOT accept a clinic id, site id or org id from the client. The
  site is resolved on the server from the request hostname → site → org. Any such field in a request is ignored.
- **SEC-003**: Slot and availability answers hold no patient data and no other clinic's data; a doctor, service or
  branch id in a request is accepted only if it belongs to the resolved site's clinic and is shown online.
- **SEC-004**: Stats, leads and submissions reach only the owning clinic's devices and the Synapse team in agency
  mode; platform templates hold no clinic data.

**Narrow server surface**

- **SEC-005**: The browser never holds the service role or any key that can read tables. Public writes go through a
  small fixed set of server functions (submit form, ask for free slots, start a code, make a booking), each doing one
  thing, with execute rights revoked from anonymous and signed-in roles.
- **SEC-006**: Only parameterised queries; no SQL is built from input anywhere (Worker, Edge, SQL functions).
- **SEC-007**: Every field of every public request is validated against a schema: type, pattern, length limit, and a
  total body size limit (rejected before parsing when larger). Unknown fields are dropped.
- **SEC-008**: Secrets (Gemini key, Turnstile secret, Worker-to-backend secret, R2 keys, Conversions API tokens,
  payment keys later) live only in Vault or Worker secrets; none is in the repo, the app, the editor or a published
  page.

**Abuse and cost protection**

- **SEC-009**: Forms and booking require Cloudflare Turnstile (checked on the server), a honeypot field, and a
  time-to-submit check (too fast = refused silently).
- **SEC-010**: Rate limits per IP, per phone and per site on every public write, with numbers kept as platform
  settings (start: 5 per minute and 30 per day per IP, 3 per day per phone); refused requests are counted, not stored in full.
- **SEC-011**: A monthly cap of submissions per clinic. At the cap the form closes (the page shows phone and
  WhatsApp instead) and only a platform admin reopens it; the Synapse team is alerted at 80% and at 100%.
- **SEC-012**: A monthly cap of page views and of bandwidth per clinic; at 80% an alert; at 100% **the site stays
  up** (pages are static and cached) and only the form and booking close, reopened from the admin console, so a bot
  cannot exhaust the plan or raise a bill. The cap numbers are platform settings, decided later with pricing.
- **SEC-013**: Page loads are served from the edge cache and never query the database; availability answers are
  cached for a short time per doctor and day.
- **SEC-014**: Bot and WAF rules are on for the zone; no directory listing of R2; the Worker serves only known paths
  of the live version; drafts and old versions are not reachable by guessing.
- **SEC-015**: WhatsApp codes are limited per phone, per IP and per site and per day, so the form cannot be used to
  spend the clinic's message money or to spam a stranger's phone.

**Content safety**

- **SEC-016**: The renderer escapes all user and AI text in every context (HTML, attribute, URL, JSON-in-page);
  links accept only `https`, `tel`, `mailto` and WhatsApp addresses.
- **SEC-017**: A strict Content-Security-Policy on every published page: no inline scripts from users, scripts only
  from our own origin and the allow-listed vendors (Turnstile, the chosen pixels); frames only for the allow-listed
  map provider.
- **SEC-018**: Pixels are added only by id from an allow-list of vendors; the id is validated by pattern; no pasted
  script, no custom HTML, no custom CSS, anywhere.
- **SEC-019**: Uploads use signed upload addresses that expire, allow only image types by content (not by name) and
  a size limit; every image is re-encoded on the server (which drops metadata and hidden payloads); SVG is not
  accepted from users.
- **SEC-020**: CSRF and origin checks: public writes are accepted only with the site's own origin and a valid
  Turnstile token; editor and app calls need the member's session; cookies (if any) are `Secure`, `HttpOnly`,
  `SameSite`.
- **SEC-021**: The one-time editor link and the editor session follow FR-014; the WebView allows navigation only to
  the editor origin; the bridge checks the message origin.

**Privacy**

- **SEC-022**: Published pages and files in R2 contain no patient data. Testimonials and before / after show only
  what the recorded consent allows.
- **SEC-023**: Every form and booking step shows a consent text and a link to the clinic's privacy page (a default
  page comes with every template); the consent text version is stored with the submission.
- **SEC-024**: Raw submissions and visit logs have a life rule (plan §16): raw request details (IP, user agent) are
  kept hashed or cut and removed after 30 days; submissions are kept with the lead; daily totals are kept.
- **SEC-025**: Phone verification by WhatsApp code before a booking is recorded is available per clinic (FR-035).

**Names and domains**

- **SEC-026**: A reserved-names list for subdomains (`www`, `app`, `api`, `admin`, `mail`, `editor`, `cdn`, `login`,
  `status`, brand names, offensive words, and names that look like the company) is enforced on the server.
- **SEC-027**: Subdomain takeover prevention: the wildcard points only to our Worker; no hostname is ever pointed at
  a third party; a removed site's name stops resolving to content at once and is held for 12 months; custom
  hostnames are verified before use and removed on delete; no dangling DNS records.

**Audit and response**

- **SEC-028**: An audit row for every publish, rollback, unpublish, template save, pixel change, cap change, form
  reopen, takedown, subdomain change and online-booking setting change (who, when, before, after).
- **SEC-029**: An abuse report link on every site footer ("Report this page") and a takedown switch per site in the
  admin console that works within 1 minute and is itself audited.
- **SEC-030**: Dependencies of the editor, renderer and Worker are pinned; the editor is served only from our origin.

### Key Entities

- **Site**: belongs to a clinic (or the platform); subdomain, custom domain (later), theme, main language, live
  version, state (draft / live / taken down), pixel id, caps and counters.
- **Page**: belongs to a site; kind, slug, title, draft JSON, variants (landing pages).
- **Site version**: number, snapshot of all pages' JSON and of the data used, who published and when, the files'
  location. Immutable.
- **Section library**: the list of section types and schema versions (in the repo, not user data).
- **Template**: a named set of pages made of sections with placeholders; platform-owned.
- **Site image**: belongs to a site; sizes, type, consent link when it shows a person.
- **Consent record** (for testimonials and before / after): person, date, how given, who recorded, what it covers.
- **Form submission**: site, page, variant, answers, consent text version, source values, the contact it joined.
- **Page touch**: an `ad_touches` row with channel `form` (or WhatsApp with a page code) carrying page and campaign.
- **QR / short code**: name, code, target page, counters.
- **Site daily stats**: per site, page, variant, day: visits, form opens, submissions, bookings (totals, no people).
- **Online booking settings**: new keys in the existing booking policy settings (no new table).
- **Appointment**: the existing row, with source `website`.
- **Verification code**: phone hash, code hash, expiry, tries (short life).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a clinic with data, a first site is live in under 15 minutes with no text typed for services,
  doctors, hours or branches (phase 1, measured on `elmagd.bondxtech.com`).
- **SC-002**: A published page weighs under 150 KB before images and shows its main content in under 2.5 seconds on a
  mid-range phone on 3G-like data.
- **SC-003**: Preview and published page are the same output for the same JSON and data (checked by comparing files).
- **SC-004**: 100% of accepted form submissions appear as a lead with page and campaign in SYNAPSE within 1 minute
  when the PC is online.
- **SC-005**: Two-clinic tests: zero rows of clinic A readable or writable from clinic B or from clinic B's hostname,
  for every table and public function.
- **SC-006**: The abuse script (burst, many phones, oversize, wrong origin, script injection, direct R2 paths) is
  refused at every step and creates zero leads and zero database reads for cached pages.
- **SC-007**: A clinic at its cap costs the platform nothing more: forms and booking closed, page views served from the
  edge cache.
- **SC-008**: Zero double bookings from online + desk in the concurrency test; online never exceeds capacity × share.
- **SC-009**: An owner sets online booking for the clinic with one tap and for one different doctor in under 1
  minute.
- **SC-010**: The page report shows visit → lead → booking → arrival → cash for a test campaign, and its lead,
  booking and cash figures equal the ad-to-cash report's for the same people.
- **SC-011**: No event sent to Meta from a page holds a word from the health-terms list (checked on the outgoing
  payloads of the test campaign).
- **SC-012**: Rollback and takedown take effect within 1 minute.

## Assumptions

- The domain is `bondxtech.com`, on Cloudflare, owned by the company.
- **Appointment source**: a new value `website` is added. The value `landing_page`, reserved in spec 004 and never
  written, stays valid and unused.
- Sites data is online-only in the app (not synced for offline editing). Online-booking settings sync like other
  booking policy settings; leads and appointments sync as they do today.
- The WhatsApp code needs an approved authentication template on the clinic's WhatsApp number and costs the clinic
  the normal Meta price per message.
- Map and directions use a link to the map app and an optional embedded map from one allow-listed provider.
- Cookie use is small (a visit id and the A / B variant); the privacy page says so. A consent banner is a setting
  per site, off by default in Egypt, to be reviewed for Gulf clinics.
- AI page generation uses the existing Gemini key and its free allowance; a monthly allowance per clinic is a
  platform setting.
- Tests are few and on the risky parts (constitution X): tenant isolation and public functions (pgTAP), the renderer
  (escaping and same output), the Worker (hostname resolution, caps, cache), and booking concurrency.

## Dependencies

- Specs 016, 017, 018, 019, 023, 004, 010 and the scheduling model as built; spec 007's catalogue and role templates.
- Cloudflare account: zone for `bondxtech.com`, R2, Workers, Turnstile, WAF; later Cloudflare for SaaS.
- The clinic's WhatsApp connection (016) for the welcome message and codes; the clinic's dataset (018) for server
  events.
- Company registration before deposits and Tech Provider (phase 4).

## Out of Scope

- Free-form HTML, CSS or scripts; third-party widgets; a blog engine before phase 4.
- Offline editing of drafts.
- Offer claim codes and redeeming at reception (Master Plan §13): not in this spec; may return as a section later.
- Meta lead forms (Lead Ads) as a lead source: a separate small spec; Messenger and Instagram are already in the
  Inbox.
- Online payment before phase 4; patient accounts or a patient app; tele-consultation.
- Google, TikTok and Snap pixels before the allow-list is extended (FR-047).
- Selling domains; email hosting.
- Stories L1–L5 beyond the room left for them in the model.

## Phases

| Phase | What is delivered | The owner can |
|---|---|---|
| 1 | Model, languages, "shown online" flags, section library v1, renderer, 3 templates, Worker + R2 + wildcard route + Turnstile, request form → lead + `web_request` task, caps and security core, Website hub (list, preview, publish, rollback), admin console Sites | publish `elmagd.bondxtech.com` and get leads from it |
| 2 | Drag-and-drop editor in the WebView, landing pages, QR, pixel + Conversions API, A / B, page report, AI drafts, save as template | build a campaign page and see what it earned |
| 3 | Online booking settings and presets, slots, instant booking, WhatsApp code, no-show fallback, urgent visit | let patients book the way each doctor works |
| 4 | Deposits, custom domains, Tech Provider, SEO articles, company site | — |

## Decisions (Karim, 2026-12-01)

No open questions remain.

1. **Meta's generic event**: `Contact`, a platform setting, verified on the first live account (FR-044).
2. **Appointment source**: a new value `website`; `landing_page` stays reserved and unused (FR-034).
3. **Caps**: at the monthly view cap the site stays up; only the form and booking close, reopened from the admin
   console. The numbers are decided later with pricing (SEC-011, SEC-012).
4. **Roles**: no special rule for the branch manager or any role. Access follows the permissions matrix; the owner
   grants the four keys to any role in Settings › Roles. Presets: owner and synapse_team have all four, every other
   preset has none (FR-049).
5. **WhatsApp code**: off until the clinic turns it on (FR-035).
6. **Requests**: an owner setting. By default a request holds a place (an appointment in a `requested` state that
   reception confirms or declines); the owner can turn holding off (lead + reception task only), set a maximum of
   held places per doctor per day or period, and set the time after which an unconfirmed hold expires and frees the
   place (FR-034a).
7. **Dropped**: patient self-service link and live queue position, waiting-list auto-fill, Google Business /
   Reserve with Google / review requests, the doctor link-in-bio page, the AI policy checker and AI variants. QR per
   paper campaign (FR-027) and A / B (FR-046) stay, as in the original brief.

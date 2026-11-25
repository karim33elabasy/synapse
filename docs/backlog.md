# SYNAPSE Backlog

Ideas that are out of the current slice go here, not into the code (constitution, Principle XI).
One line each: the idea, where it came from, and the slice or release it might join.

| Idea | Source | Likely home |
| --- | --- | --- |
| Direct thermal receipt and queue ticket printing | Master Plan 7.14 | After 1B |
| Arabic-Indic digits as a clinic setting | Design system §3 | 1A+ |
| Member-device signing key, so a copied session cannot be used on another PC | Review, 11 Nov | Before the first paying clinic |
| Self-hosted PowerSync | Master Plan §3 | At the 50-device limit |
| Inventory, labs and outside providers | Master Plan, later modules | After 2B |
| Doctor workspace (login, dental chart, prescriptions) | Master Plan, later modules | After 2B |
| Phone layouts and the patient app | Master Plan §1 | After 2B |
| Tax authority e-receipt link | Master Plan §15 | When a pilot clinic is required to |
| Code-signing certificate (the Inno Setup installer script is in `windows/installer/synapse.iss`) | Slice 001 build | Before the first clinic install |
| Component goldens for every shared component (slice 001 covers buttons, chips, empty state and whole screens) | Slice 001 review | Add with each component's next change |
| Server copy of "Needs attention" items, so support can see refused changes | Slice 002 plan, R7 | Slice 020 (admin console) |
| PIN hash only on the PCs where the member signed in (per-device sync parameter) | Slice 002 plan, R11 | Before the first paying clinic |
| Idle lock time per branch or per PC instead of per clinic | Slice 002 clarify | When a clinic asks |
| Windows toast on a real PC (`flutter_local_notifications` Windows part) | Slice 001, T096 | Needs a Windows PC to prove |
| Price for one doctor in one branch only | Slice 003 spec | When a clinic asks |
| Suggested specialty list as a server table, editable from the admin console | Slice 003 research R6 | Slice 020 |
| Clinic setting for the first day of the week (now defaulted from country) | Slice 003 research R4 | Slice 012 |
| Country-specific preset content (Gulf naming, regulated service names) | Slice 003 plan | Gulf release |
| VAT on services and invoices (Saudi Arabia 15%, UAE 5%) | Slice 003 research R3 | Slice 005 / Gulf release |


## Visit charges on the patient (owner request, 2026-11-13; next slice 005)

- A clinic setting decides when a booked visit's fee becomes a due on the patient (when booked, or
  when the patient arrives), using the service's price for that doctor and branch (slice 003
  `effective_price`).
- Reception can change the service of a visit, or add other services, and the due follows; each
  change keeps who, when and why (money is append-only: a correction is a new row, never an edit).
- The patient profile and the queue show what the patient owes; paying and receipts come in the
  same slice.

## From slice 005 (visit, invoice and collection)

- Clinic logo on receipts: upload to the `clinic-brand` bucket, cache on the PC, print it (the bucket and the
  `brand` settings exist).
- `balance_reminded` event when the arrival shows what the patient owes.
- A screen to add and rename diagnoses (catalog items of kind `diagnosis`); the record sheet lists them once
  they exist.
- Dev gallery entries and goldens for the record sheet, the Money section, To review and the receipt.
- Thermal receipt printers, VAT and e-invoicing, WhatsApp receipts (already out of this slice).

## From slice 006 (cash day and Today screen)

- Expenses and doctor payouts (slice 1B), approvals (007), the steps engine (013), bank reconciliation.
- The Collect tile opens the patient search; a dedicated "pick a patient then collect" dialog is not built.
- Arrive in place on the Today appointment list: the button opens the queue, where arrival and the fee prompt live.
- The visit slip does not print the logo yet (receipts and closing reports do).
- Golden and gallery entries for the denomination grid, the step card and the action tile.
- Rich patient-history labels for money events (`balance_reminded` is written; it shows as a general change).
- Visit flow: treatment plans with sessions and instalment dates (slice 017); for now several services on one invoice with part payment.
- Visit flow: a 0.00 invoice line for a free follow-up, if the owner wants free visits in money reports.
- Visit flow: limit who may record the doctor's follow-up decision (now anyone with `visits.record`).
- Visit flow: diagnosis tags feeding marketing rules (slice 021); the doctor's own screen for diagnosis and follow-up (028+).
- Visit flow: the walk-in sheet picks a doctor only (no specialty chips yet).

## From slice 012 (setup guide)

- Clinic self-signup from the website (the platform team still creates each clinic).
- Importing patients, prices and doctors from Excel or another program (Master Plan 7.14).
- Packages and session bundles (slice 017); the "sessions" clinic kind uses fixed times until then.
- The guided steps engine (slice 013) replaces the six fixed practice steps.
- A different clinic name per branch on receipts (now one clinic name, the branch name under it).
- An `events` row for branch changes needs `events.contact_id` to allow null; the audit log holds it now.
- The old "Start from your specialties" catalog flow adds services only; diagnoses come through the guide.
- Picture illustrations for the clinic kinds and booking styles (icons for now).

## From slice 013 (guided steps engine)

- Owners writing their own flows (today flows ship with the app; the owner turns them on or off).
- Guide settings per branch (today one setting for the whole clinic).
- Operating-system notifications for steps (steps are in-app and synced).
- "Mark in" for a late doctor on the desk (the step opens the doctor's queue).
- The practice card on every screen (today it shows in "Next steps" on the desk).
- "Move to tomorrow" and "Mark not seen" in one tap from the close-day check (today it opens the queue).
- `guided_steps` (the PC-only ticks of slice 006) is left unused; drop it with the next schema clean-up.

## From slice 014 (clinic expenses)

- Payroll and staff advances (salaries are a plain expense item today).
- The lab module: a lab expense linked to a patient and a treatment.
- Camera capture from a Windows webcam (today: the phone/tablet camera, or a picture file on Windows).
- Doctors' shares on the month page (comes with doctor accounts, §7.10).
- Budgets per item and alerts when a month goes over.

## From slice 015 (doctor pay and reports)

- Payroll for staff other than doctors.
- Materials cost from an inventory module (today: a fixed or percent cost on the service, or a linked Lab expense).
- The daily summary by e-mail or WhatsApp (Phase 2 messaging).
- Insurer payments feeding doctors' shares (slice 016: they are payments, so they already flow through).
- Typing a date in `AppDateField` (today only the calendar picker sets it).
- "Due · Pay" on the desk card by the end of the doctor's last shift (today: when the doctor's patients are done).
- Monthly salary split by branch in branch-filtered reports.
- Friendly names for entities and actions in the activity log report.


## From slice 016 (messages inbox, leads and tags)

- Archive of messages to Cloudflare R2: messages older than 12 months move to storage instead of being kept in
  the database (today `growth_nightly` only drops them from the devices after 30 days; research R12). Station 9.
- Phone push notices for new messages: today each PC raises its own bell alert and Windows notice; a push sender
  goes beside `InboxAlertsBridge` when the phone app exists (research R25). Station 9.
- WhatsApp Coexistence (the clinic's number on the Business app and the API together, so manual sends come from
  the clinic's own number and their answers reach the Inbox): needs a Tech Provider or a partner, so it waits for
  the company's registration with Meta (research table A, spec "Coexistence is tried, not relied on").
- "Connect in one click" for a clinic's WhatsApp (Embedded Signup) after the company's registration; today the
  Synapse team connects each clinic by hand with `docs/whatsapp-setup.md`.

## From slice 017 (rules, flows, existing patients and AI scoring)

- SMS and e-mail senders: a flow step and the fallback chain know WhatsApp (template or conversation message) and a
  call task only; SMS and e-mail are later senders beside `flow-send`. Station 9.
- Template media headers (an image, video or document at the top of a template) stored in Cloudflare R2 and handed
  to Meta at submission; today templates are text with buttons only. Station 9, with the R2 archive.
- The reports of spec 018 (station 7): flow and message performance over time, "what Synapse earned you", the funnel
  and the reasons for loss. Today only the flow screen's numbers and the coach's suggestions exist.
- Meta's Marketing Messages API (Marketing Messages Lite) for marketing templates (delivery optimisation, its own
  numbers); today every template goes through the Cloud API.
- Paid Gemini: the AI rating runs on the free tier with daily budgets in `ai_settings`; a paid key, higher budgets
  and the cost per clinic in the console once usage needs it.
- A wait kind "4 hours before the free window closes" for the 72-hour race preset: today the last chance is a fixed
  wait (44 hours after the second message) because the engine has no wait anchored on the end of the 72-hour free
  window; add the kind so the last message lands just before the window closes whatever the timing of the earlier
  steps.
- Verify Meta's `pricing_analytics` (the nightly `spend_reconcile` of `platform-admin`) against a real clinic's
  invoice: its shape, its delay and its currency are from the documentation only, and the reconciliation difference
  in the console is not trusted until checked.
- The per-month spend estimate in the coach (FR-041 "per step, per person and per month") was removed by the owner's
  decision of 2026-11-24: the coach shows an estimate per person only, to members with `automation.manage`, and
  never money spent on Automation screens. Pending the owner's decision whether a monthly figure comes back.

## From slice 018 (ad spend, the ad-to-cash report and outcomes sent to Meta)

- Other ad platforms (Google, TikTok, Snapchat): today only Meta's ad accounts are pulled; the tables keep a
  platform-neutral shape (`ad_objects`, `ad_spend_days`) so a second reader can be added beside `_shared/meta_ads.ts`.
- Asynchronous Insights reports for large accounts: the nightly pull reads Insights page by page within the Edge
  Function's time budget; an account with many thousands of ads a day needs Meta's async report jobs.
- Export and print of the "From ad to cash" report (CSV / PDF): left out on purpose for now (no print or export).
- Spend by branch: Meta does not know branches; a campaign-to-branch mapping set by the owner would split spend.
- Agency ad accounts shared by several clinics: today one account belongs to one clinic (FR-004); a shared account
  would need a split rule per campaign.
- Outcomes for patients who did not come from an ad, if decision 3 changes (today only people with a first ad touch).
- Switch to Graph API v27.0 when Meta announces it: set `GRAPH_VERSION` on `meta-ads` after a run on the sample and one
  live clinic (the default stays `v26.0`).
- Meta's automatic events for WhatsApp (left off: Synapse sends the clinic's real outcomes itself); revisit if Meta
  makes them required for a category.
- Meta's match quality (event match quality of the dataset): the console shows "not reported" today
  (`platform_ads_clinic.match_quality` is null); read it from the dataset's quality endpoint in the nightly checks.
- A sample tracking day for quickstart Q20: the sample seed (`supabase/seed/ad_sample/sample_people.sql`) has no
  day where most new WhatsApp people lack an ad id, so `ads_tracking_broken` cannot be seen on the sample without
  adding two direct messages by hand; add such a day (31 October) to the seed and its expected sheet.

## From slice 019 (growth reports)

- The plan's "later" list (specs/019 plan §12): more suggestion rules, per-doctor and per-branch growth pages, a
  comparison between clinics for the Synapse team.
- WhatsApp quality from Meta's `phone_number_quality_update` webhook: today the number is read once a day
  (`platform-admin` `wa_health`); webhook readings would add the changes between two daily reads.
- Tighten 017's cost columns (owner decision 20): flow message cost is in µUSD from the price table; once Meta's
  pricing analytics reconcile per message, store the billed cost.
- Export or print of the Growth screens, if owner decision 12 changes (today nothing about Growth leaves the app).
- Causal measures (holdout groups) instead of "earned you" attribution rules.
- A phone push for the weekly report and alerts (today an in-app notice only).


## From slice 020 (Obsidian Glass)

- More Hairline figures (relay, settle, drawer, stack, rail...) for other empty moments and section covers.
- A pre-blurred snapshot fallback for overlays, if Full fails on more PCs than the governor's step-down covers.
- Chip glow as an opt-in for non-data screens (data chips stay flat; budget of three neon items).
- A dedicated print theme review: printed documents keep the v1.0 look (section 11) and were not re-checked against
  the new type.
- Hairline goldens redraw with sub-tolerance pixel noise on every `--update-goldens`; pin the stroke antialiasing or
  mask the figure region so a regeneration is a no-op.
- The admin console's Hairline figures need http(s) hosting (ES modules do not load from `file://`); a classic-script
  build of the package would also work from a double-clicked copy.

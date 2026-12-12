# 030 - Builder freedom and the site -> clinic logic

Status: built, round 3 (agent builder). Tests: `supabase/tests/site_person_flow.test.sql` (52 scenarios, run through
`tool/pgtap_wrap.py`), `sites/` deno tests (167) and Worker tests (39), `test/features/sites/site_growth_test.dart`.

## 1. The logic model (short)

- There is ONE person record, `contacts` (spec 031). A website visitor, a lead and a patient are the same row at
  different stages. The site never keeps a lead store of its own.
- Every inbound action of a visitor goes through `person_touch` (one transaction, one lock per phone):
  | action | channel | what lands |
  | --- | --- | --- |
  | request form | `form` | the person (matched by phone + name, else a new lead), the page / UTM / ad as a touch, a `form_filled` line on the timeline, consent, one Desk line |
  | online booking | `online_booking` | same, plus the appointment: `booked` (instant) or `requested` (held, reception confirms) |
  | WhatsApp button | none at tap, then `whatsapp` | the tap is counted per page (anonymous); the chat that follows carries the page's code, the first message becomes the person's WhatsApp touch for that page / campaign |
  | call button | none | the tap is counted per page; a call cannot be tied to a person, the person appears when reception types the call |
- Same phone, same name -> same person, any order of events, any phone typing (`010...`, `+20 10...`, `0020...`, Arabic
  digits). Same phone, another name -> a separate person on that number, reception is asked ("who is this?"); the
  visitor can say "for someone else" (relation + own name): then the person is a separate file on the phone owner's
  number, the owner stays the primary owner (core `phone_owners`).
- A patient who fills the form gets a timeline line and a Desk line, never a second file. When reception registers
  somebody the site already knows (a booked visitor), the website person folds into the registered patient
  (`contacts_site_fold_web`), history follows.
- Booking requests: `requested` holds a place -> reception **Confirm** (appointment `booked`, line closed, flows see
  `appointment_booked`) or **Decline** with a reason (appointment `cancelled`/`request_declined`, place freed, person
  stays a lead). The visitor is told at submit time "the clinic will confirm" (`confirm: reception`).
- Consent: the form's consent line is stored per phone (`channel_consents`: call + WhatsApp, source
  `patient_request`); a newer refusal is never overwritten by an older consent; no consent text -> nothing stored.
- Owner's site report (`site_report`): visits -> people who reached out (form, booking, WhatsApp chat) -> booked ->
  came -> collected (90 days), per page / source / campaign. People are counted once (merged files through the
  survivor, a person who is also a patient is one row); `requests` stays the number of submissions; taps on the
  WhatsApp / call buttons are shown beside.

## 2. Findings (from the log)

| # | Finding | Sev | Status |
| --- | --- | --- | --- |
| 1 | Form / booking used a private matcher and never recorded consent | High | Fixed: `person_touch` + `_site_consent` (20270550100200, 100600) |
| 2 | Parent booking for a child landed in the parent's file | High | Fixed: "for someone else" on form + booking widgets, core's `for_other` |
| 3 | Booked website visitor + reception registers them = two people | High | Fixed: `_site_fold_web_people` (100400) |
| 4 | Report mixed submissions (requests) with people (booked / came); tile said "each person once" | High | Fixed: report + app use people (100500, `site_growth_parse.dart`) |
| 5 | Merged files counted twice in the report | Med | Fixed (survivor id) |
| 6 | WhatsApp-origin people absent from the report | Med | Fixed (leads of the page, "from WhatsApp") |
| 7 | WhatsApp / call taps not measured | Med | Fixed in SQL, Worker `/_api/click`, `menu.ts`; **deploy pending** (Worker, sites-public) |
| 8 | Desk line did not say "for a son, on X's number" / "who is this" | Med | Fixed (`message_duties`, `do_now_list`, 5 languages) |
| 9 | Visitor is not told when a request is declined or confirmed later | Med | Deferred: needs an event `request_declined` + a flow template (WhatsApp / SMS) so it follows consent |
| 10 | Same first word means same person in `person_same_name` (father / son "Mohamed") | Med | Deferred (core): the site flags `name_differs` for reception when the second name differs |
| 11 | A phone tap cannot be tied to a person | Low | By design: only a count; the person arrives by form / chat / typed call |
| 12 | "Came" counts tickets only, not appointments marked arrived with no ticket | Low | Deferred |
| 13 | Meta referral data of WhatsApp click-to-chat ads not merged with the site's page code | Low | Deferred: both end in `ad_touches`; a message with a site code wins (first touch) |
| 14 | Editor findings (Arabic slugs, alt, links, embeds, tables, favicon / GA4, menu, placeholders) | - | Fixed earlier (2fbe41f) |
| 15 | Redirects and custom domain | Med | **Redirects: built** (infra round: editor Settings, slug-change offer, pre-publish check, Worker before page lookup; `src/redirects.ts`). **Custom domain: built, pending owner step** (Cloudflare for SaaS not enabled on the Free zone, Worker route `*/*`, Edge secret `CLOUDFLARE_API_TOKEN`: `docs/custom-domains-setup.md`) |
| 16 | Deleting a clinic left its files in R2 (clinic files, site versions, media, KV) | Med | Fixed (infra round): cleanup rows written by triggers, Worker purge + hourly retry, admin console retry and orphan check (`sites/README.md` "Infra round") |

## 3. Decisions to confirm

1. The consent line on the form is recorded for **call and WhatsApp** on the visitor's phone (the text says "phone or WhatsApp").
2. "For someone else" lists core's relation words (son, daughter, husband, wife, father, mother, brother, sister, relative, other); the visitor's own name is optional.
3. A booked website visitor is folded into a person reception registers with the same phone and a compatible name (codes `WEB- WA- FB- IG- AD- CM- TEL- WI-` only; never into or out of imported / hand-made patients).
4. The report counts WhatsApp people as leads of the page the chat started from.
5. Declined-request notice to the visitor (finding 9) is not built: say if it should go by WhatsApp automatically.

## 4. Pending owner / coordinator steps

- Worker deploy (`/_api/click`, widget keys `for_other`, `relation`, `booker`) and **sites-public** redeploy (same keys, click counters).
- sites-ai and platform-admin site_schema mirrors from the earlier round (see the log).

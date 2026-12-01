# Feature Specification: From the Ad to the Cash Drawer (Ad Spend, Real ROAS and Outcomes Sent to Meta)

**Feature Branch**: `018-ad-to-cash` (work on `claude/magical-bohr-1puzrr`)

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "Station 6 of the growth engine plan (docs/growth-engine-plan.md §8 and §17 row 6): 'From
the ad to the cash register'. Connect each clinic's Meta ad account (through the Synapse agency/system-user path used
for WhatsApp in spec 016, tokens only in Vault), pull daily spend per campaign / ad set / ad, join it to the ad IDs
already recorded on every lead since spec 016 (ad_touches, first_touch_id), and show per ad: spend, leads,
conversations, bookings, arrivals, money paid (from payments) and the real ROAS and cost per booking/patient — inside
the app, with spend visibility rules consistent with spec 017 decision 2 (clinic owner and Synapse team only; never on
general staff screens). Send Meta the clinic's real outcomes through the Conversions API (lead qualified, booked,
arrived, paid with value), deduplicated, consent-aware, with hashed identifiers only, so Meta optimises on real
patients. Offline-first app, server work in the backend. Testing needs a Meta ad account (owner action); design so
everything can be built and tested with recorded sample data before a live account is connected. Owner works in
Egyptian Arabic; collect all owner decisions and owner actions into one list at the end rather than stopping for
each."

## Sources

- **`docs/growth-engine-plan.md`** (Arabic, agreed with the owner on 23 Nov 2026). Every decision marked [كريم] or
  [شريف] there is binding here. This spec covers **station 6** of its §17 ("from the ad to the cash drawer": link the
  ad account, daily spend, real ROAS, Conversions API) and the parts of §8.3 (how the system knows the ad), §8.4
  (sending Meta who paid), §8.5 (spend and ROAS), §15 (reliability) and §16 (database rules) that it needs.
- **Binding rules from the plan:**
  - §8.3 [شريف]: credit goes to the **first ad**, later ads stay on the person's file; revenue is shown for the **first
    90 days and in total**; an unknown source shows as **"unknown"**; the **tracking rate is shown clearly**; ads are
    joined **by the ad's id, never its name**.
  - §8.5 [شريف]: spend is pulled **every day** per ad; per ad: spend → leads → booking → arrival → payment → revenue →
    cost per paying patient → real ROAS. "Meta sees up to the message; we see up to the cash drawer."
  - §8.4 [كريم وافق]: send Meta booked, arrived, paid (with value), so Meta learns to bring people like those who pay.
  - §4.1 and §4.2 [كريم]: pulling spend runs on the server once a day; Meta keys stay on the server only, encrypted,
    never on any PC.
  - §4.9 and §16: no stored value that can be computed; every growing table has a life rule from day one; raw Meta
    payloads are removed after 7 days; ads are keyed by id.
- **Spec 016** (built 23–24 Nov 2026): every first message from a click-to-WhatsApp ad records the ad's id, headline
  and click id as an **ad touch**; a person's **first touch** is kept on their file for life; later ads are kept as
  later touches; a message with no ad is a "direct message". Each clinic owns its Meta business; the Synapse team
  connects it by hand with a **system user** token kept encrypted on the server (`docs/whatsapp-setup.md`). As-built
  record: `docs/SUPABASE.md` "Slice 016".
- **Spec 017 decision 2** (owner, 2026-11-24): money spent is seen by the Synapse team (admin console) and by the
  clinic owner in one owner-only place; never on main screens or general staff screens. The owner later removed money
  spent from the Automation screens too (`docs/backlog.md`, slice 017). This spec applies the same rule to ad spend.
- **Spec 017** stores per-flow "money after the flow"; it is not the same measure as this spec's per-ad revenue and the
  two are never added together.
- **Constitution 1.4.0:** II (offline-first: reports read synced data; the server pulls and sends), III (money is
  append-only, exact minor units; refunds are reversing rows), X (few tests for the growth engine; this spec adds the
  attribution joins and the outcome sender to the risky set), XI (scope discipline), XII (the default is to send;
  "do not message" and "stop" are always respected).
- **What is known about Meta (to be confirmed in `research.md` during planning, not relied on before then):**
  - Ad insights are reported per ad and per day in the **ad account's currency and time zone**; recent days can still
    change for some days after they end; Meta keeps insights for about 37 months.
  - The Conversions API takes an event name, an event time, an **event id used to remove duplicates**, hashed customer
    identifiers (for example the phone number), and for click-to-WhatsApp ads the conversation's click id, sent to a
    **dataset** linked to the clinic's WhatsApp account. Meta refuses events older than a limit (7 days for most
    sources; the limit for business-messaging events is to be confirmed).
  - Meta has restricted some health-related advertisers from sending or optimising on lower-funnel events in some
    countries; whether this applies to a clinic's dataset in Egypt or the Gulf is to be checked on the first live
    account (owner action B3).

## Baseline: what the app already has

| Already in the app (016, 017 and before) | Gap this spec closes |
|---|---|
| Every lead from a click-to-WhatsApp ad carries the ad's id, headline and click id; the first ad is kept for life; later ads are kept as touches. | Nobody can see what an ad cost or brought; the ad is only a label on the profile. |
| Bookings, arrivals, visits, payments and refunds are recorded (offline too), and a lead becomes a patient when they book or arrive. | They are not joined back to the ad that brought the person. |
| The Synapse team connects each clinic's WhatsApp with a system user token kept encrypted on the server. | The clinic's ad account and its events dataset are not connected. |
| Spend on WhatsApp messages is visible to the Synapse team and to the owner in one owner-only place (017). | Ad spend has no place and no visibility rule. |
| Meta knows who wrote from the ad. | Meta does not know who booked, came or paid, so it optimises on chats, not patients. |

## Clarifications needed

Two decisions change what leaves the clinic for Meta. By the owner's instruction (2026-11-25: build on, collect
decisions at the end) they are set to the safer recommended answer and listed for confirmation in the owner's list
(items 2 and 3): FR-031 (Gulf: off until the owner turns it on) and FR-033 (only people who came from a Meta ad).
Item 2 was decided on 2026-11-25: every clinic, Gulf included, sends by default (FR-031).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The Synapse team connects a clinic's ad account, or a recorded sample account (Priority: P1)

A Synapse team member opens the clinic in the admin console, opens **Ads**, and enters the clinic's ad account id, its
events dataset id and the system user's token (the same path as WhatsApp in 016). The console checks the token can read
the account and send to the dataset, shows the account's name, currency and time zone, and the connection state. For
building and testing before any live account exists, the same screen can connect a **recorded sample account** whose
spend and Meta answers come from stored sample files; everything downstream behaves exactly as with a live account and
every number it produces is labelled "sample".

**Why this priority**: nothing in this station works without a connected account, and the sample account lets the
whole station be built and tested before the owner has a live ad account.

**Independent Test**: on the test clinic, connect the recorded sample account; see its name, currency, time zone and
"connected (sample)"; disconnect it and see the state change; connect a second clinic and confirm neither clinic can
see the other's account.

**Acceptance Scenarios**:

1. **Given** a clinic with no ad account, **When** a Synapse team member enters a valid account id, dataset id and
   token, **Then** the console shows "connected" with the account's name, currency and time zone, and the token is
   never shown again nor stored on any device.
2. **Given** a token that cannot read the account or cannot send to the dataset, **When** it is entered, **Then** the
   connection is refused with a plain reason naming what is missing (for example "the system user is not assigned to
   this ad account").
3. **Given** a connected clinic, **When** a team member connects again with a new token, **Then** only the token is
   replaced; history, ids and settings stay.
4. **Given** the recorded sample account, **When** it is connected, **Then** spend, ad names and Meta's answers come
   from the sample files, every screen shows a "sample data" mark, and nothing is sent to Meta.
5. **Given** a clinic member who is not on the Synapse team (owner included), **When** they open Settings, **Then**
   they see the connection state and account name only; they cannot enter or see a token.

---

### User Story 2 - Daily spend per campaign, ad set and ad is pulled and kept correct (Priority: P1)

Every night the server pulls yesterday's spend for each connected clinic, per campaign, ad set and ad, with the names
as they are at Meta, and pulls the last 28 days again so Meta's late corrections replace earlier figures (Meta
restates insights for up to 28 days; research R4). Impressions,
clicks and Meta's own count of conversations started are kept beside spend, for comparison. A Synapse team member can
also press **Pull now** for one clinic.

**Why this priority**: spend is half of every number this station shows; it must be complete and match Meta.

**Independent Test**: with the sample account holding 10 days of spend for 3 campaigns, 5 ad sets and 8 ads, run the
nightly pull; see every day stored per ad; change day 8 in the sample (a Meta correction) and run again; see day 8
replaced and the totals equal the sample file's.

**Acceptance Scenarios**:

1. **Given** a connected clinic, **When** the nightly pull runs, **Then** yesterday's spend per ad (with its ad set and
   campaign) is stored by Meta's ids in the ad account's currency and day, and the last 28 days are refreshed.
2. **Given** an ad renamed at Meta, **When** the next pull runs, **Then** the new name shows everywhere and its history
   stays joined, because the ad is joined by id.
3. **Given** an ad deleted or archived at Meta, **When** the pull runs, **Then** its past spend stays, it shows "removed
   at Meta", and leads that came from it keep their credit.
4. **Given** the server was down or the token broken for several days, **When** the pull runs again, **Then** the
   missing days are pulled (up to 90 days back) and the gap is closed without double counting.
5. **Given** a newly connected account, **When** it is first pulled, **Then** spend back to the earliest ad touch
   recorded for the clinic (at most 12 months) is pulled once, so leads recorded since 016 get their cost.
6. **Given** a pull that fails (Meta down, rate limit), **When** it is retried later the same night or the next night,
   **Then** nothing is stored twice and the Synapse team sees the failure in the console.

---

### User Story 3 - The owner sees, per ad, what it cost and what it brought to the cash drawer (Priority: P1)

The clinic owner opens **Reports › From ad to cash** («من الإعلان للخزنة») and picks a period. Each row is a campaign
that opens into its ad sets and ads; each row shows spend, conversations, new leads, bookings, arrivals, paying
patients, money paid (net of refunds) in the first 90 days and in total, cost per lead, cost per booking, cost per paying
patient, and real ROAS. A line on top shows the totals and the **tracking rate** (how many of the period's new people
came with a known ad, a direct message, or an unknown source). The owner can open an ad and see its people with their
stage. The screen works offline from the last sync and says when spend was last updated.

**Why this priority**: this is the station's promise to the doctor: "every ad: how much it spent and how much it
earned", and the selling proof for the product.

**Independent Test**: with the sample account and a sample clinic holding 40 leads from 4 ads (bookings, arrivals,
payments and one refund mixed in), open the report for the sample month; every figure equals a hand-worked expected
sheet exactly; switch the PC offline and see the same figures.

**Acceptance Scenarios**:

1. **Given** spend and leads for a period, **When** the owner opens the report, **Then** each ad shows spend,
   conversations, new leads, bookings, arrivals, paying patients, money paid (90 days and total), cost per lead, cost
   per booking, cost per paying patient and ROAS, and each campaign and ad set is the sum of its ads.
2. **Given** a lead with two ad touches (ad A first, ad B a month later), **When** the report counts them, **Then** the
   lead, booking, arrival and money count for ad A only; ad B shows them under "also touched" and never in its ROAS.
3. **Given** a payment of 2,000 and a later refund of 500 by a person from ad A, **When** the report is opened,
   **Then** ad A shows 1,500 paid, and the refund lowers the period in which the refund was recorded.
4. **Given** a figure that cannot be computed (no spend, no bookings), **When** it is shown, **Then** it shows a dash
   with a plain hint, never zero or infinity.
5. **Given** leads whose first ad is not in any connected ad account (a boosted post from another account, an ad from
   an old account), **When** the report is opened, **Then** they show under "ad not in a connected account" with their
   outcomes and no cost.
6. **Given** a period whose leads are younger than 90 days, **When** it is shown, **Then** the 90-day column carries a
   "still counting" mark until 90 days have passed for the youngest lead.
7. **Given** a receptionist, a doctor, an accountant or a branch manager, **When** they use any screen of the app,
   **Then** they see no ad spend, cost, ROAS or money-per-ad figure anywhere; they may see an ad's name on a person's
   profile as in 016.
8. **Given** the owner's PC is offline, **When** the owner opens the report, **Then** it shows figures from the last
   sync with "spend updated on [date and time]".
9. **Given** an ad, **When** the owner opens it, **Then** the people it brought are listed with their stage (lead,
   booked, arrived, paid), first-touch date and money paid, and each opens the person's profile.

---

### User Story 4 - The clinic's real outcomes are sent to Meta (Priority: P2)

When a person who came from a Meta ad reaches an outcome — qualified lead, booked, arrived, paid (with the amount) — the
server sends that outcome to the clinic's dataset at Meta once, with only hashed identifiers and the ad conversation's
click id, so Meta's delivery learns which people become paying patients. A person marked "do not message" or who said
"stop" is not sent. Nothing about the service, diagnosis or doctor ever leaves. The Synapse team sees, per clinic, how
many outcomes were sent, accepted and refused, and why.

**Why this priority**: it makes the ads themselves cheaper over time (plan §8.4: "one of the strongest selling points"),
but the report of US3 gives value without it, and it needs a live dataset to prove.

**Independent Test**: with the sample account in **test mode**, take one sample lead through qualified, booked,
arrived and paid 1,500; see four outcomes in the send log with hashed identifiers only and Meta's sample answer
"accepted" (arrived logged "no Meta event" while the event map sends none); sync the same arrival again from a second PC and see no fifth send. With a live dataset and Meta's test
event code, see the same four in Meta's test events screen.

**Acceptance Scenarios**:

1. **Given** a lead from a Meta ad, **When** they first become qualified, book, arrive and pay, **Then** one outcome is
   sent for each (qualified, booked and arrived once per person per ad journey; paid once per payment, with its amount
   and currency).
2. **Given** the same booking or payment uploaded twice, edited, or synced late from an offline PC, **When** it reaches
   the server, **Then** no outcome is sent twice, and Meta can also remove any duplicate by the outcome's stable id.
3. **Given** an outcome event, **When** it is prepared, **Then** it carries only the outcome's name, time, stable id,
   value and currency, hashed identifiers and the click id; no name, plain number, service, diagnosis, doctor or note.
4. **Given** a person marked "do not message" or who said "stop", **When** they book or pay, **Then** no outcome is sent
   for them from that moment, and the skip is logged with the reason.
5. **Given** a payment recorded offline that reaches the server after Meta's age limit, **When** it arrives, **Then**
   it is not sent, is logged "too late for Meta", and still counts in the in-app report.
6. **Given** a broken token or Meta down, **When** outcomes are due, **Then** they wait and are sent when it works again,
   unless Meta's age limit has passed (then "too late for Meta").
7. **Given** test mode on a clinic, **When** outcomes are sent, **Then** they go with Meta's test code only and do not
   affect the clinic's ads.
8. **Given** a refund, **When** it is recorded, **Then** nothing negative is sent to Meta; the in-app report nets it.

---

### User Story 5 - The Synapse team watches tracking and connections across clinics (Priority: P2)

In the admin console the Synapse team sees, per clinic: ad account state and last pull, spend yesterday and this month,
the tracking rate, outcomes sent / accepted / refused this week with the top refusal reasons, Meta's match quality
when Meta reports it, and alerts: token broken or expiring, pull failed, spend with no leads for 3 days, leads with no
ad id while spend runs (tracking broken), and outcomes refused.

**Why this priority**: the team runs the ads for clinics (agency mode); a silent break here means wrong numbers in front
of a doctor. The owner's report works without this screen.

**Independent Test**: on the sample account, break the token and make an ad spend for 3 days with no leads; see both
alerts in the console the next morning, and in the platform audit.

**Acceptance Scenarios**:

1. **Given** a clinic whose token was revoked, **When** the next pull or send fails with an authorisation error,
   **Then** the connection shows "broken" with the reason, the team is alerted, and the owner's report shows "spend
   not updated since [date]".
2. **Given** an ad with spend on 3 days in a row and no new lead from it, **When** the nightly check runs, **Then** the
   team sees "ad with no result".
3. **Given** spend on a day and fewer than half of that day's new WhatsApp leads with an ad id, **When** the nightly
   check runs, **Then** the team sees "tracking may be broken".
4. **Given** outcomes refused by Meta, **When** the team opens the clinic, **Then** they see counts per reason and a
   sample of refused outcomes (hashed fields only).

---

### Edge Cases

- **Attribution window**: credit always goes to the first ad (plan §8.3). Money is counted in a "first 90 days" column
  (from the person's first touch) and a "total" column. A person whose first touch is older than the clinic's
  connection still counts for that ad, with no cost if its spend is older than what Meta can give.
- **A lead with several ad touches**: first ad gets the credit; later ads show the person as "also touched"; nothing is
  counted twice in totals.
- **A patient who already existed before the ad** (a visit or payment before their first ad touch): they are counted
  as **"returning via ad"**, apart from new people; their payments count for the ad only from the touch on, and the
  report can show new people only (the default) or both.
- **A merged person** (016 merge): the kept person keeps the earliest first touch; outcomes already sent are not sent
  again.
- **A family sharing one number**: credit goes to the person the conversation is attached to; outcomes sent for other
  family members who booked are not tied to the ad unless their own file has the touch.
- **Refunds**: a refund lowers money paid in the period it is recorded; a refund larger than the payments of that
  period shows a negative period, never hidden; Meta receives nothing negative.
- **Currency**: spend is kept in the ad account's currency; money paid in the clinic's currency. When they differ,
  ROAS and costs use a conversion rate for the month (see Assumptions) and the screen shows both currencies and the
  rate used. Values sent to Meta are in the clinic's currency.
- **Time zones and Meta's reporting day**: spend belongs to the ad account's day; leads and payments to the clinic's
  day. When the two time zones differ, the report says so and daily figures may not line up by a few hours; monthly
  figures are what the owner is shown by default.
- **Meta corrects recent spend**: the last 28 days are pulled again each night; the report shows the last 7 days with a
  "may still change" mark.
- **An ad deleted at Meta**: past spend and leads stay with "removed at Meta".
- **An ad id on a lead that Meta does not know in the connected account**: shown under "ad not in a connected account".
- **Ads placed in WhatsApp Status** carry no click id (016): they still get credit by ad id; outcomes go to Meta with the
  hashed phone only.
- **Disconnected or expired token**: pulls and sends wait; the team is alerted; on reconnection missing days are pulled
  and waiting outcomes inside Meta's age limit are sent.
- **Consent withdrawn** ("stop" or "do not message" after outcomes were sent): nothing more is sent; what was sent
  cannot be recalled; the person's history in the app is unchanged.
- **Duplicate outcome events** (a booking edited, cancelled and made again; an arrival recorded on two PCs): one
  qualified, one booked and one arrived per person per first ad; a new booking after a cancellation does not send a
  second "booked".
- **Offline devices recording payments late**: the in-app report counts the payment on its own date when it syncs; Meta
  gets it only inside its age limit.
- **A clinic's licence stops or the clinic is switched off remotely**: pulls and sends stop; data is kept; nothing is
  lost.
- **The clinic changes its ad account**: both stay connected for history; spend of the old one stops being pulled
  when it is disconnected, its history stays.
- **Data retention**: spend per ad per day is kept 25 months on the server; the send log 12 months; Meta's raw answers 7
  days; the owner's devices hold the last 13 months of spend.
- **Sample data in a live clinic**: impossible; a clinic is either sample or live, and switching from sample to live
  removes all sample spend and sample send logs.

## Requirements *(mandatory)*

### Functional Requirements

**Connecting the ad account**

- **FR-001**: The Synapse team MUST be able to connect one or more Meta ad accounts and one events dataset to a clinic
  from the admin console, using the clinic's own business and a system user token, the same path as WhatsApp in 016.
- **FR-002**: Tokens MUST be kept encrypted on the server only, MUST never reach any PC or phone, MUST never be shown
  again after entry, and MUST never appear in logs.
- **FR-003**: On connecting, the system MUST check that the token can read the ad account and send to the dataset, and
  MUST refuse with a plain reason naming what is missing.
- **FR-004**: An ad account MUST belong to one clinic only; connecting it to a second clinic MUST be refused.
- **FR-005**: The connection MUST show its state (not connected, connected, sample, broken with the reason), the
  account's name, currency and time zone, and the time of the last successful pull.
- **FR-006**: Connecting again MUST replace only the token; disconnecting MUST stop pulls and sends and keep all
  history.
- **FR-007**: A **recorded sample account** MUST exist that supplies spend, ad names and Meta's answers from stored
  sample files, so that every requirement of this spec can be built and tested without a live account; numbers from it
  MUST carry a "sample" mark on every screen, and nothing MUST be sent to Meta from it.

**Pulling spend**

- **FR-008**: The server MUST pull, every night and for every connected clinic, the spend per ad per day with its ad
  set and campaign, Meta's names, impressions, clicks and Meta's count of conversations started, whether or not any PC
  of the clinic is on.
- **FR-009**: Each nightly pull MUST also refresh the last 28 days, replacing earlier figures for those days; spend MUST
  never be counted twice.
- **FR-010**: Missing days (outage, broken token) MUST be pulled when pulling works again, up to 90 days back; the first
  pull of a new account MUST go back to the clinic's earliest recorded ad touch, at most 12 months.
- **FR-011**: Ads, ad sets and campaigns MUST be joined by Meta's id, never by name; renamed ones keep their history;
  ones removed at Meta keep their spend and are marked "removed at Meta".
- **FR-012**: Spend MUST be kept in the ad account's currency and on the ad account's reporting day.
- **FR-013**: A Synapse team member MUST be able to pull one clinic now, online, at most 4 times an hour.
- **FR-014**: A failed pull MUST be retried, MUST be visible to the Synapse team, and MUST never leave a partial day
  that looks complete.

**Joining spend to people and money**

- **FR-015**: Each person's first ad (016's first touch) MUST decide which ad gets credit for them; later ads MUST be
  shown as "also touched" and MUST NOT count in their ROAS or totals.
- **FR-016**: For each ad, ad set, campaign and the whole account in a chosen period, the report MUST show: spend,
  conversations started from the ad (every ad touch, including people already known), new leads (people whose first
  touch is the ad and whose first touch falls in the period), bookings, arrivals and paying patients among those new
  leads, money paid by them (net of refunds) in the first 90 days after their first touch and in total, cost per lead,
  cost per booking, cost per paying patient, and real ROAS (money paid in the first 90 days ÷ spend).
- **FR-017**: Money paid MUST come from the clinic's recorded payments and refunds only, with the same exact amounts
  as the clinic's money screens.
- **FR-018**: People who had a visit or a payment before their first ad touch MUST be counted as "returning via ad",
  apart from new people; their money MUST count only from the touch on; the report MUST default to new people only and
  let the owner include them.
- **FR-019**: People whose first ad is not in any connected account MUST be shown under "ad not in a connected
  account", with their outcomes and no cost; people with no ad MUST be shown as "direct message"; people with no known
  source as "unknown".
- **FR-020**: The report MUST show the **tracking rate**: of the period's new people, how many came with a known ad, a
  direct message, or an unknown source; and next to each ad, Meta's own count of conversations started beside the
  clinic's count.
- **FR-021**: A figure that cannot be computed MUST show a dash with a hint; a 90-day figure still maturing MUST carry
  a "still counting" mark; recent days that Meta may still correct MUST carry a "may still change" mark.
- **FR-022**: When the ad account's currency differs from the clinic's, costs and ROAS MUST use a monthly conversion
  rate and MUST show both currencies and the rate used.
- **FR-023**: The owner MUST be able to open an ad and see the people it brought with their stage, first-touch date and
  money paid, each opening the person's profile.

**Who sees spend**

- **FR-024**: Ad spend, costs, ROAS and money per ad MUST be visible only to the clinic owner (in Reports › From ad to
  cash) and to the Synapse team (admin console and inside the clinic in agency mode). They MUST NOT appear on any
  other role's screen, on the Today or desk screens, in the Inbox, on Automation screens, on a person's profile, or in
  any printout. A person's profile MAY show the name of the ad that brought them (016).
- **FR-025**: Data needed for these figures MUST reach only the devices of members allowed to see them.
- **FR-026**: The report MUST work offline from the last sync and MUST show when spend was last updated.
- **FR-027**: A member of one clinic MUST never see another clinic's ad accounts, spend, outcomes or send log.

**Sending outcomes to Meta**

- **FR-028**: The server MUST send to the clinic's dataset these outcomes for people whose file carries a Meta ad touch:
  **qualified lead** (the first time the person becomes Ready, or reception marks them qualified), **booked** (first
  booking after the touch), **arrived** (first arrival after the touch), and **paid** (each payment, with its amount
  and currency). Qualified, booked and arrived MUST be sent at most once per person per first ad. Meta's
  business-messaging events are a fixed list with no booking or arrival event, so the Meta event name of each outcome
  is a Synapse team setting (research R12; default qualified → QualifiedLead, booked → OrderCreated, arrived →
  OrderDelivered, paid → Purchase with value and currency; refunds are never sent); an outcome with no Meta name, or a
  name Meta refuses for the clinic, is logged and not sent. Paid takes only Purchase. *Decided by the owner
  2026-11-25 (owner list item 15).*
- **FR-029**: Every outcome MUST carry a stable id made from the clinic's own record, so that a repeat upload, a late
  sync or a retry never sends it twice, and Meta can remove duplicates by that id.
- **FR-030**: An outcome MUST carry only: its name, its time, its stable id, value and currency (for paid), hashed
  identifiers (phone, and the person's Meta ids where known), and the ad conversation's click id. It MUST NOT carry a
  name, a plain phone number, a service, a diagnosis, a doctor, a note or any medical word, including in the event
  name.
- **FR-031**: People marked "do not message" or who said "stop" MUST NOT have outcomes sent from that moment, and each
  skip MUST be logged with its reason. Every clinic, in Egypt, Saudi Arabia and the Gulf, sends outcomes by
  default; the clinic owner can switch sending off by hand (Settings › Ads), and a country never changes the switch.
  *Decided by the owner 2026-11-25 (owner list item 2: "send everything normally in Egypt and the Gulf").*
- **FR-032**: An outcome whose time is older than Meta's age limit when it reaches the server MUST NOT be sent and MUST
  be logged "too late for Meta"; it MUST still count in the in-app report.
- **FR-033**: Outcomes MUST be sent only for people who came from a Meta ad; walk-ins, phone bookings and existing
  patients who never touched an ad are never sent. *Provisional, owner to confirm (owner list item 3).*
- **FR-034**: Refunds MUST NOT be sent to Meta as negative values; they are netted in the in-app report only.
- **FR-035**: Outcomes MUST be sent from the server within 1 hour of the event reaching it, whether or not
  any PC is on; when Meta or the token fails they MUST wait and be retried, never lost silently.
- **FR-036**: A clinic MUST have a **test mode** for outcomes, set by the Synapse team, that sends with Meta's test code
  only; the sample account MUST record outcomes without sending them.
- **FR-037**: Each clinic MUST have an on/off switch for sending outcomes (Synapse team and owner), and the platform
  MUST be able to stop all sending at once (016's remote switch).
- **FR-038**: Every outcome MUST be logged with its state (waiting, sent, accepted, refused with Meta's reason, skipped
  with the reason, too late), visible to the Synapse team.

**Watching and alerts**

- **FR-039**: The admin console MUST show per clinic: connection state, last pull, spend yesterday and this month, the
  tracking rate, outcomes sent / accepted / refused this week with reasons, and Meta's match quality when Meta reports
  it.
- **FR-040**: The Synapse team MUST be alerted (admin console and platform audit, never clinic staff screens) when a
  token is broken or about to expire, a pull fails, an ad spends on 3 days in a row with no new lead, fewer than half of
  a day's new WhatsApp leads carry an ad id while ads are spending, or Meta refuses outcomes.
- **FR-041**: The owner's report MUST say plainly when spend is out of date or the connection is broken, without
  technical words.

**Life rules and language**

- **FR-042**: Every table this spec adds MUST have a written life rule: spend per ad per day 25 months on the server;
  the outcome send log 12 months; Meta's raw answers 7 days; devices hold the last 13 months of spend.
- **FR-043**: Every screen and message MUST be in Arabic (Egyptian and Gulf wording) and English; nothing MUST assume
  dentistry.
- **FR-044**: A written step-by-step guide MUST exist for the Synapse team to connect a clinic's ad account and dataset
  (as a new part of the existing WhatsApp guide), including how to check whether Meta restricts the clinic's dataset.

### Key Entities

- **Ad account connection**: a clinic's link to one Meta ad account and its events dataset: state, currency, time zone,
  last pull, sample or live, test mode, sending on/off. Its token is on the server only.
- **Campaign, ad set, ad**: Meta's ids and current names, their parent, and "removed at Meta".
- **Spend day**: one ad on one reporting day: spend, impressions, clicks, Meta's conversations started, when pulled.
- **Ad touch** (016): the existing record of an ad that reached a person; the person's **first touch** decides credit.
- **Outcome event**: one outcome for one person (qualified, booked, arrived, paid), with its stable id, value,
  currency, state, Meta's answer and reason.
- **Conversion rate**: per clinic and month, from the ad account's currency to the clinic's.
- **Pull run**: one pull for one clinic, with its days, result and error.
- **Ad alert**: a watched condition for the Synapse team (broken token, failed pull, no result, tracking broken,
  refused outcomes).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The clinic owner can say what any ad cost and what it brought in under 1 minute from opening the app.
- **SC-002**: For the recorded sample data (8 ads, 40 people, bookings, arrivals, payments and a refund), every figure in
  the report equals the hand-worked expected sheet exactly.
- **SC-003**: On a live account, spend per ad per month in the report equals Meta Ads Manager's figure for the same ad
  and month within 1%, once 7 days have passed after the month ends.
- **SC-004**: In a test of 1,000 outcomes with repeats, late syncs, two PCs and retries, no outcome is sent twice, none
  carries a plain name, number or medical word, and none is sent for a "do not message" or "stop" person.
- **SC-005**: 99% of outcomes are sent within 1 hour of reaching the server while Meta and the token work.
- **SC-006**: On the first live clinic, Meta accepts at least 95% of outcomes sent in the first month.
- **SC-007**: A walk-through of every screen as receptionist, doctor, accountant and branch manager finds no ad spend,
  cost or ROAS figure.
- **SC-008**: A broken token is shown to the Synapse team within 24 hours, and after reconnecting, missing spend days are
  filled at the next pull.
- **SC-009**: A Synapse team member connects a clinic's ad account and dataset in under 20 minutes following the guide.
- **SC-010**: The report opens in under 2 seconds offline for a clinic with 12 months of spend for 200 ads and 20,000
  people.

## Assumptions

- **Credit and windows** follow the plan (§8.3): first ad, money in the first 90 days and in total. ROAS uses the 90-day
  figure; the total is shown beside it. The period counts **people by their first-touch date** (a cohort) against the
  spend of the same period; their bookings and money are counted whenever they happen inside the window.
- **"Qualified lead"** is the first time a lead becomes Ready (017's temperature) or reception marks them qualified by
  hand; with the AI weight at zero (017) it comes from engagement only.
- **"Paid"** is sent once per payment with the real amount in the clinic's currency; deposits count as payments; credit
  use does not count again.
- **Conversion rate** between the ad account's currency and the clinic's is entered per month by the Synapse team in the
  admin console (the clinic's card rate); until entered, the last month's rate is used and marked. No outside rate
  service is called.
- **Spend visibility** follows 017 decision 2: owner and Synapse team only; the owner cannot grant it to other roles in
  this spec.
- **Spend is per clinic**, not split by branch; outcomes can be filtered by branch, spend cannot.
- **One clinic, its own ad accounts.** An agency ad account shared by several clinics is out of scope.
- **The same system user** in the clinic's business (016) is assigned the ad account and the dataset; its token is
  replaced to add the ad-reading and dataset permissions. No Synapse company registration is needed (plan ع٦); the
  "connect in one click" route waits for registration.
- **Consent** follows constitution XII and the owner's decision (plan §18.4): no consent step; "do not message" and
  "stop" also stop outcomes; the Gulf sends by default like Egypt (FR-031, decided 2026-11-25).
- **The 28-day refresh** of recent spend follows Meta's documented restatement window (research R4) and is checked on the
  first live account.
- **Meta's restrictions on health advertisers** may limit which outcomes a clinic's dataset accepts; the first live
  account is checked before relying on lower-funnel outcomes, and in-app reports do not depend on it.
- **Note (2026-12-01): Meta's health-and-wellness data-source restrictions.** Meta can categorise a clinic's pixel or
  dataset as health and wellness and then restrict what it may send and optimise on. The rules this spec and spec
  024 (clinic sites and landing pages) follow: (1) **no service or diagnosis names** (or specialty, doctor or price
  words) in page URLs, utm values, event names or event parameters; (2) campaigns **optimise on one generic
  upper-funnel event** (its Meta name is a platform setting), never on a lower-funnel event that Meta may block for
  the category; (3) **our own ad-to-cash numbers are the source of truth**: the report, ROAS and "earned you" figures
  are computed from our rows and never depend on what Meta accepted or reports back. Lower-funnel outcomes are still
  sent where Meta accepts them, and a refused name is auto-blocked per clinic (FR-028).
- **Tests are few** (constitution X): one database test file for attribution joins, visibility and isolation; one test
  for the outcome builder (hashing, no forbidden fields, stable ids, consent skips, age limit); one sample-account
  end-to-end check of the report against the expected sheet; one offline test of the report.
- **Windows first**; the report works at tablet width.

## Dependencies

- Spec 016 as built: ad touches and first touch on every lead, the system user path and server-only key storage,
  agency mode, the remote switch, "do not message" and "stop".
- Spec 017 as built: temperature (for "qualified"), the admin console's spend area and visibility rule, the platform
  audit.
- Phase 1 money: payments, deposits and refunds (append-only), the clinic's currency and time zone.
- Owner actions B1–B6 below for the live account; none is needed to build and test with the sample account.

## Out of Scope

- Google, TikTok, Snapchat and other ad platforms (plan §3: later).
- Creating, editing, pausing or budgeting campaigns or ads from the app, and creative management.
- Station 7 reports: the dashboard, "Synapse earned you this much", the funnel and loss reasons, flow and message
  performance over time, the five alerts and suggestions for the owner, and the weekly reports (this spec stores what
  they will read).
- Station 8: clinic sites, landing pages, Synapse forms, QR codes and online booking (`specs/024-sites-pages-booking/`),
  and Meta lead forms (ad touches from them will join this report without change once they exist).
- Splitting spend by branch, agency ad accounts shared by several clinics, and revenue per service.
- Sending outcomes for people from non-Meta sources (unless FR-033 is answered otherwise).
- Phone apps, push notices and the R2 archive (station 9).

## Owner decisions and actions (for Karim)

### أ. قرارات محتاجين تأكيدك (المقترح بين القوسين)

1. **الـ spec دي = المحطة ٦ بس** (الإعلان للخزنة). التقارير (المحطة ٧) والفورمز (٨) في specs بعدها. **(موافق)**
2. **[سؤال مفتوح ١] الخليج والسعودية:** العيادة هناك تبعت نتايج المرضى لميتا تلقائي زي مصر، ولا لازم صاحب العيادة يفعّلها، ولا بس للي عندهم موافقة متسجلة؟ **(اتقرر ٢٠٢٦-١١-٢٥: «ابعت كل حاجة عادي في مصر والخليج». كل عيادة بتبعت تلقائي، وصاحب العيادة يقدر يقفلها بإيده من الإعدادات)**
3. **[سؤال مفتوح ٢] نبعت لميتا نتايج المرضى اللي ما جوش من إعلان** (الكشف العادي، الحجز بالتليفون) برقم متشفّر؟ ده بيعلّم ميتا أكتر، بس بيشارك أرقام وفلوس كل المرضى. **(المقترح: لأ، بس اللي جم من إعلان ميتا)**
4. **الفضل لأول إعلان، والفلوس أول ٩٠ يوم + الكلي، والـ ROAS على الـ ٩٠ يوم.** **(موافق، ده قرار شريف)**
5. **الفترة بتتحسب بتاريخ أول تواصل للشخص** (اللي جم في الشهر ده وصرف الشهر ده، وفلوسهم لحد ٩٠ يوم). **(موافق)**
6. **المريض القديم اللي رجع من إعلان** يتعد لوحده «رجع من إعلان»، والتقرير يبدأ بالجداد بس. **(موافق)**
7. **«ليد مؤهل» = أول مرة يبقى «جاهز» أو الريسبشن تعلّمه مؤهل.** **(موافق)**
8. **«دفع» بيتبعت مع كل دفعة بمبلغها الحقيقي**، والمرتجع ما يتبعتش لميتا ويتخصم في تقريرنا بس. **(موافق؛ ٢٠٢٦-١١-٢٥: الدفع بيتبعت Purchase بالمبلغ والعملة زي ما هو)**
9. **«ممنوع الرسايل» و«وقف» كمان بيوقفوا إرسال النتايج لميتا للشخص ده.** **(موافق)**
10. **مين يشوف الصرف والـ ROAS:** صاحب العيادة (التقارير › من الإعلان للخزنة) وفريق Synapse بس، وصاحب العيادة ما يقدرش يديها لحد تاني دلوقتي. **(موافق)**
11. **العملة:** لو حساب الإعلانات بالدولار والعيادة بالجنيه، فريق Synapse يكتب سعر التحويل كل شهر (سعر الكارت). **(موافق)**
12. **الصرف بيتسحب كل ليلة، ونعيد سحب آخر ٢٨ يوم** (ميتا بتعدّل الأرقام لحد ٢٨ يوم، اتعدلت من ٧ بعد البحث)، وأول ربط يرجع لحد أول ليد متسجل (أقصى ١٢ شهر). **(موافق)**
13. **الاحتفاظ:** الصرف ٢٥ شهر على السيرفر و١٣ شهر على جهاز صاحب العيادة، وسجل الإرسال لميتا ١٢ شهر. **(موافق)**
14. **الصرف للعيادة كلها، مش لكل فرع.** **(موافق دلوقتي، وتقسيمه على الفروع بعدين)**
15. **[جديد من البحث] أسماء الأحداث لميتا:** ميتا في إعلانات الواتساب بتقبل لستة ثابتة (مفيهاش «حجز» ولا «حضر»). المقترح كان: «جاهز» = LeadSubmitted، «حجز» = QualifiedLead، «دفع» = Purchase، و«حضر» ما يتبعتش. **(اتقرر ٢٠٢٦-١١-٢٥: أسماء أنسب للعيادة من نفس اللستة: «جاهز» = QualifiedLead، «حجز» = OrderCreated، «حضر» = OrderDelivered وبقى بيتبعت، «دفع» = Purchase بالمبلغ والعملة؛ المرتجع ما يتبعتش. فريق Synapse يقدر يغيّرها من الأدمن)**
16. **[جديد] تقرير «من الإعلان للخزنة» من غير طباعة ولا Excel** دلوقتي، عشان أرقام الصرف ما تطلعش برا البرنامج. **(موافق؟)**

### ب. مطلوب منك (مش كود)

1. **حساب إعلانات للتجربة** في بيزنس عيادة التجربة، وإعلان «كلمنا على واتساب» صغير (حوالي ١٠٠–٢٠٠ جنيه في اليوم لمدة أسبوع) على رقم التجربة. لحد ما يجهز بنبني ونجرب على بيانات تجربة مسجلة.
2. **في Business Settings بتاع العيادة:** تدّي الـ system user بتاع Synapse (نفس اللي في الواتساب) صلاحية على **حساب الإعلانات** و**الـ dataset** (Events Manager)، وتعمل توكن جديد بصلاحية قراءة الإعلانات وإرسال الأحداث، وتربط الـ dataset بحساب الواتساب.
3. **تتأكد من Events Manager** إن ميتا مش قافلة أحداث الحجز والدفع على العيادة كـ«نشاط صحي»، وتبعتلي سكرين شوت.
4. **كود التجربة (Test event code)** من Events Manager › Test events، عشان نجرب الإرسال من غير ما يأثر على الإعلانات.
5. **صياغة الخصوصية:** جملة قصيرة للعيادة (على الفورم أو اللافتة أو الرسالة الأولى) إن العيادة بتشارك بيانات متشفرة مع ميتا لتحسين الإعلانات، ومراجعة قانونية لو هنبيع في السعودية.
6. **شريف:** ما يمسحش الإعلانات القديمة (يقفلها بس)، ويسمي الحملات بشكل واضح، ويقولنا عملة كل حساب إعلانات وسعر التحويل الشهري.
7. **[جديد من البحث] في التطبيق بتاع العيادة على ميتا:** تضيف صلاحيات `ads_read` و`whatsapp_business_manage_events` (لو ميتا طلبت App Review هنعرف في التجربة T4، والتقرير يشتغل من غيرها)، و**ما تفعّلش «Automatic events»** في إعدادات الواتساب (Privacy and data sharing) عشان الدفع ما يتحسبش مرتين.

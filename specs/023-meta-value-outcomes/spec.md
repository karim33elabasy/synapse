# Spec 023: Meta value outcomes and a plain ROAS for the owner

**Owner's goal (2026-11-26, Egyptian Arabic, paraphrased):** know ROAS in a simple way. When a patient books for the
first time or pays, at the end of the day Meta is told "this phone booked with us / paid X". A per-patient switch, on
by default; when the owner turns it off for someone, nothing is sent for them. Send once a night together with the
other nightly work, in as few Edge Function calls as possible, with clean code.

Builds on spec 018 (ad_outcomes queue, CAPI sender, ad_settings switches, sample mode) and spec 019 (Growth dashboard,
ROAS tile, `reports.money_ads`).

## User stories

- **US1 Share with Meta (per patient).** Every patient has "Share with Meta", on by default. The owner (and the
  Synapse team: `reports.money_ads`) can turn it off on the patient profile, offline. Off: no new outcome is queued
  for the person and their waiting outcomes are marked skipped (`no_consent`), never deleted. Who and when are kept,
  with one `audit_log` row (`consent_changed`, `{kind: ads_share, from, to}`). A merge keeps it off if either file had
  it off.
- **US2 Outcomes for every patient.** People who came from a Meta ad keep 018's business-messaging path. Everyone else
  (walk-ins, phone bookings, direct WhatsApp, boosted posts, and an ad person's events before their ad touch) is sent
  as an offline event (`action_source: physical_store`) to the same dataset: the person's **first booking ever**
  (`Schedule`) and **each payment or deposit > 0** (`Purchase` with value and currency). `user_data`: hashed phone,
  hashed stable person id (`external_id`), hashed clinic country. Never a name, service, doctor, note or medical word.
  Same guards as 018 (do not message, stop, clinic switch, platform switch, licence, blocked names, 7-day limit →
  `too_late`). Stable `event_id` from the booking or payment id.
- **US3 Once a night, one call.** The minute (`growth_tick`) no longer sends outcomes. `growth_nightly` makes ONE Edge
  call, `meta-ads {action: nightly}`, which runs pull → send → spend_reconcile → wa_health, each step on its own. Clinic
  end of day = the existing 01:15 UTC job.
- **US4 Plain ROAS card.** On Reports › Growth, for `reports.money_ads`: "Every 1 pound you spent on ads brought you
  back X pounds" for the chosen period, spend against what new patients from ads paid within 90 days (018's own
  figures), and the campaigns best return first (name, spent, brought back, ×return), with a "Meta isn't connected
  yet" state.

## Out of scope

Sending arrivals or "Ready" for non-ad people; a dedicated per-clinic event-name editor for the offline map (it is a
platform setting `ads_offline_event_map`); re-sending history when the switch is turned back on.

## Decisions to revisit (owner)

1. "First booking" = the person's first appointment ever at the clinic (any later booking is not sent for non-ad
   people). Payments: every payment/deposit > 0 (never refunds, credit use, opening balance).
2. Offline names: booked → `Schedule`, paid → `Purchase` (Meta lists both among the events health datasets may be
   restricted on; a refusal auto-blocks the name per clinic as in 018).
3. The switch is changed offline from the PC (like the clinic's "Send outcomes" switch), not online.
4. ROAS uses 018's definition (money paid within 90 days by new people from ads ÷ spend), so the card and From ad to
   cash never disagree; the English sentence uses the currency code ("EGP"), Arabic the word ("جنيه").
5. The hourly pull retry in `growth_tick` stays (it calls only when a pull is throttled/failed or a first pull is not
   finished).

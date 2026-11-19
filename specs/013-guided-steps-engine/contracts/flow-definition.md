# Contract: flow definition (`assets/guide/flows.json`)

## Shape

```json
{
  "version": 1,
  "flows": [
    {
      "key": "patient_arrived",
      "trigger": "tickets_arrived_today",
      "subject": "ticket",
      "title": "guide.flows.patient_arrived.title",
      "urgency": 2,
      "can_turn_off": false,
      "steps": [
        {"key": "confirm_phone", "text": "guide.steps.confirm_phone", "hint": "guide.hints.confirm_phone",
         "condition": "manual", "action": "open_file", "needs": "patients.view",
         "required": false, "applies_when": null},
        {"key": "collect_fee", "text": "guide.steps.collect_fee", "hint": "guide.hints.collect_fee",
         "condition": "ticket_fee_paid", "action": "collect", "needs": "billing.collect",
         "alt": "send_to_cashier", "required": true, "applies_when": "doctor_fee_on_arrival"}
      ]
    }
  ]
}
```

The loader rejects the file, and a test fails, when any of these holds:

- a key is unknown;
- a condition or action is not in its registry;
- a text or hint key has no English string;
- a step is `required` and its condition is `manual`;
- the same step key appears twice in one flow.

## Registries (code)

### Triggers (yield subjects)

| Key | Subject | Yields |
|---|---|---|
| `tickets_arrived_today` | ticket | tickets that arrived today, not done, in the member's branches |
| `tickets_left_doctor` | ticket | tickets marked ready or done by the room whose visit is not collected or not recorded |
| `absences_open` | absence | today's and tomorrow's absences with undecided patients or open calls |
| `day_start` | member_day | this PC has no open cash day, or there are calls or confirmations left from yesterday |
| `shift_takeover` | cash_day | an open cash day on this PC opened by another member than the one signed in |
| `day_end` | cash_day | the open cash day once the time is past closing minus `close_warn_min` |
| `attention:<do_now_kind>` | depends | one subject per Do now item of that kind (R3) |
| `pc_offline` | member_day | last contact older than `offline_warn_h` |
| `licence_ending` | member_day | licence `daysLeft ≤ 7`, for members with `licence.manage` |
| `sync_set_aside` | sync_issue | open "Needs attention" rows |
| `doctor_late` | doctor | period started more than `doctor_late_min` ago, doctor not marked in, no ticket called |
| `practice` | practice | `PracticeSandbox.active` |

### Conditions (true means the step is done)

- **Visit and money:**
  - `ticket_phone_confirmed` (manual);
  - `ticket_fee_paid`;
  - `ticket_in_queue`;
  - `visit_recorded`;
  - `visit_collected`;
  - `next_visit_booked`.
- **Absence:**
  - `absence_all_decided`;
  - `absence_all_called`.
- **Cash day:**
  - `cash_day_open`;
  - `drawer_counted_open`;
  - `drawer_counted_takeover`;
  - `yesterday_calls_done`;
  - `today_confirmed`.
- **End of day:**
  - `no_patients_waiting`;
  - `all_visits_collected`;
  - `drawer_counted_close`;
  - `cash_day_closed`.
- **Attention:**
  - `attention_cleared:<kind>` (the Do now item is gone);
  - `pc_online`;
  - `licence_renewed`;
  - `sync_issue_resolved`;
  - `doctor_in`.
- **Practice:**
  - `practice_registered`;
  - `practice_booked`;
  - `practice_checked_in`;
  - `practice_called`;
  - `practice_visit`;
  - `practice_paid`.

### Applies-when (false hides the step)

`applies_when` conditions are evaluated per subject, with the doctor's resolved settings (research P3):

| Key | True when |
|---|---|
| `doctor_fee_on_arrival` | the fee is due on arrival for this doctor |
| `doctor_fee_on_visit` | the fee is due at the visit |
| `follow_up_offered` | the doctor's follow-up rule gives a follow-up for this visit |
| `reception_records` | the work mode is `reception_all` |
| `has_booking` | the patient has a booking (not a walk-in) |
| `has_yesterday_calls` | there are calls left from yesterday |
| `has_tomorrow_bookings` | there are bookings tomorrow to confirm |

### Actions (what the button opens)

Every action that Do now has today keeps its meaning. The new ones are:

| Key | Opens |
|---|---|
| `open_file` | patient file |
| `collect` | collect sheet with the amount |
| `checkout` | visit and money sheet |
| `record_visit` | visit screen |
| `book_next` | booking with the follow-up date and fee |
| `send_to_cashier` | marks the ticket "to the cashier" (a mark); the cashier PC shows collect |
| `open_queue` | queue tab for the doctor |
| `open_day` | open cash day |
| `count_drawer` | drawer count |
| `close_day` | close the day |
| `open_absence` | the slice 011 decisions |
| `open_calls` | the slice 011 call list |
| `open_conflict`, `open_approval`, `call`, `confirm`, `task_done`, `finish_money`, `complete_profile`, `next_in`, `see_queue`, `arrived` | the same as Do now today |
| `open_sync_issues` | "Needs attention" |
| `open_licence` | the licence page |
| `call_doctor` | the doctor's phone, plus "mark in" |
| `practice_*` | the practice screens; at the end, "Start for real" |
| `tick` | marks the step done (manual steps) |

## The flows shipped in version 1

| Flow | Steps (in order). Steps marked † are required; † steps cannot be skipped and cannot be turned off |
|---|---|
| `patient_arrived` | confirm_phone (manual) · complete_profile (applies when the booking `needs_completion`) · collect_fee† (applies when `doctor_fee_on_arrival`; alt `send_to_cashier`) · queue_position (information: "number {n} for {doctor}") |
| `patient_left` | record_visit (applies when `reception_records`, or when the visit is not recorded yet) · collect_rest† (alt `send_to_cashier`) · book_next (applies when `follow_up_offered`) |
| `doctor_absent` | decide_each† (progress "{done} of {n}") · call_each† (progress) |
| `day_start` | open_day† · count_open† · yesterday_calls (applies when `has_yesterday_calls`) · confirm_today (applies when `has_tomorrow_bookings` from yesterday) · balances_follow_up (when unpaid visits from yesterday) |
| `shift_takeover` | count_with (manual: "Count the drawer with {name} before you take over") |
| `day_end` | patients_waiting · visits_not_collected · count_close† · close_day† |
| `attention` | one flow per item kind: the 17 Do now kinds, plus pc_offline, licence_ending, sync_set_aside, doctor_late |
| `practice` | register · book · check_in · call · visit · collect, then the "Start for real" step |

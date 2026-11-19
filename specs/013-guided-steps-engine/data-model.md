# Data Model: Guided Steps Engine (013)

## Server and sync

### `guide_marks` (new, synced)

A step ticked by hand or skipped. Steps done by data write nothing.

| Column | Type | Rules |
|---|---|---|
| id | uuid pk | uuid v5 of `org_id || 'guide_mark|' || flow || '|' || step || '|' || subject_id`, worked out on the PC |
| org_id | uuid not null | FK organizations; RLS `org_id in my_org_ids()` |
| branch_id | uuid not null | FK `(branch_id, org_id)` branches |
| flow | text not null | `^[a-z_]{2,40}$` |
| step | text not null | `^[a-z_]{2,40}$` |
| subject_kind | text not null | `ticket`, `appointment`, `visit`, `cash_day`, `absence`, `member_day`, `practice` |
| subject_id | text not null | the record's id (a uuid, or `member_id:yyyy-mm-dd` for member_day) |
| state | text not null | `done` or `skipped` |
| reason | text | at most 200 characters, optional |
| created_by, updated_by | uuid | member |
| created_at, updated_at, server_received_at, deleted_at, device_id | | standard |

- Written through `merge_row` (PUT or PATCH) by any active member of the clinic who can see `branch_id`.
- The server refuses `state = 'skipped'` for a required step (a list in a SQL function, `_guide_required_steps()`,
  that matches the definition file) with `invalid_value`. That refusal shows in "Needs attention".
- A soft delete (`deleted_at`) undoes a tick.
- Index: `(org_id, subject_id)`.
- Retention: rows older than 30 days may be deleted by the existing nightly job. They describe a finished day only.

### `members` (changed)

| Column | Type | Rules |
|---|---|---|
| help_mode | text null | null (auto), `on` or `off` |
| help_days | smallint not null default 0 | 0 to 999 |
| help_last_day | date null | |

- RPC `set_my_help(p_mode text)` sets the value on all active member rows of the caller's account. It raises
  `invalid_input` or `not_allowed`.
- RPC `note_help_day(p_day date)` adds one to `help_days` when `help_last_day <> p_day`. `p_day` must be within ±1 day
  of the server's date in the clinic's time zone.
- Both are synced in the existing `members` stream.

### `organizations.settings.guide` (new key in clinic rules)

```json
{
  "off_flows": ["practice"],
  "off_steps": ["patient_arrived.confirm_phone"],
  "long_wait_min": 30,
  "close_warn_min": 30,
  "close_at": null,
  "offline_warn_h": 2,
  "doctor_late_min": 20
}
```

- Written by `set_clinic_rules(p_org, {"guide": {...}})` with `settings.clinic`.
- The server checks the ranges and that `off_steps` contains no required step, and returns `invalid_input` when either
  check fails.
- Each key is merged on its own, so a missing key keeps the stored value.

## On the PC (Dart, not stored)

### `FlowDef`, `StepDef` (parsed from `assets/guide/flows.json`, see contracts/flow-definition.md)

- **FlowDef.** It holds:
  - `key`;
  - `version`;
  - `trigger` (a condition key that yields subjects);
  - `titleKey`;
  - `subjectKind`;
  - `steps`;
  - `offSetting` (can the owner turn it off);
  - `urgency`.
- **StepDef.** It holds:
  - `key`, `textKey`, `hintKey`;
  - `condition` (a condition key, or `manual`);
  - `action` (an action key);
  - `needs` (a permission);
  - `alt` (a step to show instead when the permission is missing);
  - `required`;
  - `appliesWhen` (a condition key that hides the step when false, for example `fee_on_arrival`);
  - `urgency`.

### `GuideCard` (engine output)

- `id` = `flow:subject`.
- `flow`, `titleKey`, `titleArgs`, `branchId`.
- `steps`: a list of `GuideStep`. Each has `key`, `textKey`, `args`, `hintKey`, `action`, `actionArgs`, and a `state`.
  The state is one of:
  - `todo`;
  - `done`;
  - `skipped`;
  - `askRole(role)`;
  - `hidden`.
- `progress` (done of shown), `urgency`, `since` (for ordering).
- Single-line attention items are cards with one step, shown as a line.

### State of a step (evaluated, never stored except as a mark)

```text
hidden   ← the flow or step is turned off by the owner, or appliesWhen is false, or the member lacks `needs`
           and someone else on duty has it
askRole  ← the member lacks `needs` and nobody on duty has it
done     ← the condition holds in the data, or a mark says done
skipped  ← a mark says skipped (optional steps only)
todo     ← anything else
```

A card is closed when every shown step is done or skipped, or when its trigger no longer yields its subject. When the
trigger stops yielding the subject before the card is closed (for example, a cancelled booking), the list shows a
one-line note for 10 minutes.

### `HelpState`

`HelpState` is worked out from the member row:

- `on` when `help_mode == 'on'`, or when `help_mode` is null and `help_days < 10`;
- `showOffNote` once, when `help_days` first reaches 10 with `help_mode` null.

The note's "shown" flag is kept in `device_settings`. It concerns one PC only, which is acceptable.

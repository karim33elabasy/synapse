# Data model: Licence states (slice 008)

**Conventions** follow slices 002–007:
- Server tables have RLS on. Security-definer functions set `search_path = ''`.
- Dates in the rule are **clinic dates**: `public._clinic_date(ts, org)` on the server, and `ClinicTime` with
  `ClinicRules.dayChangeHour` on the PC (research R3).
- Table names come from `lib/core/db/tables.dart`.
- This slice adds **one** server table (`platform_settings`) and **no** clinic-writable table. The licence is
  worked out, never stored (R4).
- Nothing in this slice deletes or hides clinic data, in any state (SC-007).

## 1. `subscriptions` (exists, now synced, read-only to clinics)

| Column | Type | Synced | Rule |
|---|---|---|---|
| `id` | uuid | ✅ | Server-made. Breaks a `created_at` tie: the higher id wins (case `tie-by-id`). |
| `org_id` | uuid | ✅ | Stream filter `org_id IN my_org`. |
| `plan` | text | ✅ | Shown on the licence page. Not used by the rule. |
| `period` | text | ✅ | `monthly`, `yearly` and so on. Shown only. |
| `status` | text | ✅ | `trial`, `active`, `grace`, `expired`, `suspended` (existing check). |
| `starts_on` | date | ✅ | A row counts only once `starts_on` ≤ today (R2). |
| `ends_on` | date | ✅ | The last clinic day of the period, inclusive. |
| `amount_minor` | bigint | ✅ | The licence page lists it (FR-027). |
| `currency` | text | ✅ | EGP, SAR, AED and so on. |
| `notes` | text | ❌ | The suspension reason and our remarks. It never leaves the server (FR-020). |
| `created_by` | uuid | ❌ | Our platform staff id. |
| `created_at` | timestamptz | ✅ | Decides which row is latest. It also decides when a hand-set Suspended or Expired row starts to count: from the clinic day after `_clinic_date(created_at)`. |

**Rules**
- Only `admin_set_licence` writes rows. It is unchanged (`reason_required` for a suspension without a note).
- Rows are never updated or deleted. A change is a new row, so the history on the licence page is complete.
- The RLS select policy stays admin-only. PCs receive rows through PowerSync replication, scoped by the stream.
- An upload to `subscriptions` from a PC is refused with `invalid_table`, because `merge_row` does not list it.
- No new index. The existing `subscriptions_org_idx (org_id, created_at desc)` serves the rule.

## 2. The worked-out licence

### 2.1 `public.licence_state(p_org uuid, p_at timestamptz)` (server)

| Field | Type | Meaning |
|---|---|---|
| `state` | text | `trial`, `active`, `grace`, `expired` or `suspended` |
| `ends_on` | date null | The effective row's `ends_on`. Null when there is no row. |
| `grace_until` | date null | Set only in Grace: `ends_on + 7` for a lapsed trial or active row, or a hand-set grace row's own `ends_on`. |
| `days_left` | int null | Trial or Active: `ends_on − today`. Grace: `grace_until − today`. Otherwise null. |
| `can_write` | bool | true in Trial, Active and Grace |
| `can_print` | bool | false only in Suspended |
| `can_export` | bool | always true |
| `pending_status` | text null | `suspended` or `expired` when a different row of that status will count from tomorrow (it was recorded today). Otherwise null. |
| `has_row` | bool | false when no row counts yet. The state is then `active` (FR-004). |

### 2.2 The effective row (R2)

1. `today` = `_clinic_date(p_at, p_org)`.
2. **Candidates:** rows with `starts_on ≤ today`. A `suspended` or `expired` row is a candidate only if
   `_clinic_date(created_at) < today`.
3. **Winner:** the latest `created_at`; on a tie, the higher `id`.
4. **No candidate:** `active`, `source = none`, `has_row = false`.

### 2.3 State from the effective row

| Row status | Today | State |
|---|---|---|
| `trial` / `active` | ≤ `ends_on` | Trial / Active |
| `trial` / `active` | `ends_on` + 1 … `ends_on` + 7 | Grace |
| `trial` / `active` | > `ends_on` + 7 | Expired |
| `grace` (hand-set) | ≤ `ends_on` | Grace |
| `grace` (hand-set) | > `ends_on` | Expired |
| `expired` | any | Expired |
| `suspended` | any | Suspended |

**What each state allows**

| State | Write | Print | Export |
|---|---|---|---|
| Trial, Active, Grace | ✅ (as the role allows) | ✅ | ✅ |
| Expired | ❌ | ✅ | ✅ |
| Suspended | ❌ | ❌ | ✅ |

`contracts/licence-cases.json` is the single source of truth for every combination: 40 rule cases and 5 judged-time
cases. Dart and pgTAP both run it.

### 2.4 `LicenceView` (PC, `lib/core/licence/domain/licence_state.dart`)

| Field | Type | From |
|---|---|---|
| `state` | `LicenceState` | the rule, on the trusted today |
| `endsOn`, `graceUntil`, `daysLeft`, `pendingStatus`, `hasRow` | as §2.1 | the rule |
| `offlineDays` | int | `TrustedClock` (§3) |
| `offlineReadOnly` | bool | more than 14 offline days, counted from the next clinic day (FR-003a, FR-012) |
| `canWrite` | bool | `rule.canWrite && !offlineReadOnly` |
| `canPrint` | bool | `rule.canPrint` (offline read-only still prints) |
| `canExport` | bool | always true |
| `strip` | `LicenceStrip` | ui-contract §2. It depends on the state, the offline days and whether the member holds `settings.clinic`. |
| `period` | `LicencePeriod?` | the effective row, for the licence page |
| `contact` | `LicenceContact` | `platform_settings`, or the contact compiled in at build time (§4) |

## 3. `device_settings` keys (PC only, never synced)

| Key | Value | Rule |
|---|---|---|
| `licence.server_seen_at` | ISO-8601 UTC | The server time at the last contact (a checkpoint or an upload ack). |
| `licence.offset_ms` | int | Server time minus PC time at that contact. |
| `licence.latest_seen_at` | ISO-8601 UTC | The highest trusted time ever seen. It never decreases. It is saved every minute and on close. |
| `licence.run_ms_since_contact` | int | Running time since the last contact, from a monotonic stopwatch. It is saved every minute and on close, and reset to 0 on contact. |
| `licence.reminded.<member_id>` | clinic date `YYYY-MM-DD` | The day this member last saw the grace reminder (FR-018). |

**Derived values** (research R6)
- `trustedNow` = `max(pcNow + offset, latestSeenAt)`.
- `offlineDays` = whole clinic days of `max(trustedNow − serverSeenAt, runMsSinceContact)`.
- `clockLooksWrong` = `pcNow + offset < latestSeenAt − 10 min`. It shows the "PC date looks wrong" strip (ui-contract §2)
  and never locks anything on its own.
- A PC that has never reached the server has no `server_seen_at`. That cannot happen after sign-in, which needs the
  server. If the key is missing, `offlineDays` = 0.

## 4. `platform_settings` (new, server-wide)

| Column | Type | Rule |
|---|---|---|
| `key` | text pk | Only `licence_contact` for now. |
| `value` | jsonb not null | See below. |
| `updated_at` | timestamptz not null default `now()` | Set by the setter. |

`licence_contact` value:

| Field | Type | Rule |
|---|---|---|
| `phone` | text | E.164. Required. |
| `whatsapp` | text | E.164. The strip opens `wa.me/<digits>` with a prefilled message. |
| `hours_en`, `hours_ar` | text | Free text, up to 60 characters each. |
| `methods[]` | array | `kind` ∈ `bank_transfer`, `instapay`, `vodafone_cash`, `fawry`, `cash_office`, `other`, plus `label_en`, `label_ar` and `detail` (up to 120 characters each). Up to 8 entries. |

**Rules**
- RLS on. `authenticated` may select `key = 'licence_contact'`. There are no write policies.
- Written only by `admin_set_platform_setting(p_key, p_value)`: security definer, platform admin only. It validates
  the shape above, refuses with `invalid_setting`, and writes a `platform_audit` row.
- Synced through the global `platform` stream.
- The seed row holds placeholders. The owner fills in the real numbers in the console (supabase-steps).
- **Fallback:** `LicenceContact.builtIn`, compiled in at build time, is used until the row syncs.

## 5. Review flag `licence_expired` (exists, meaning widened)

- `record_money` adds it when `not licence_state(org, judged_at).can_write`, which covers Expired and Suspended.
  Before this slice it was UTC-only, ignored grace and ignored Suspended (R9).
- Text: "Taken after the licence ended" / "تم تحصيله بعد انتهاء الترخيص".
- The row is always kept (Principle III, FR-024).

## 6. Sync reason `licence_ended` (new)

- `SyncReasons.licenceEnded = 'licence_ended'` in `lib/core/sync/data/upload_classifier.dart`. It is classified like
  `not_allowed`: the entry is parked, not retried.
- "Needs attention" text: "The licence had ended" / "كان الترخيص منتهيًا".
- The parked entry keeps its data. After renewal the member can retry it from "Needs attention" (FR-025).

## 7. State transitions

```
            ends_on passes           +7 days
 Trial ───────────────────▶ Grace ───────────▶ Expired
 Active ──────────────────▶   │                  │
   ▲                          │                  │
   │   new trial/active row (starts_on ≤ today)  │
   └──────────────────────────┴──────────────────┘
   ▲
   │   new active row (unsuspend)      admin records suspended/expired today
   └──── Suspended ◀──────────── any state ── (counts from tomorrow; pending_status today)
```

- Every arrow except the dated ones is a new `subscriptions` row written by a platform admin.
- **Into read-only** (Suspended or Expired set by hand): effective from the next clinic day. Today shows
  `pending_status` (FR-003a).
- **Out of read-only** (a new trial or active row): effective at once if `starts_on ≤ today`, on the next sync
  (FR-010, SC-002).
- **Offline read-only** is a PC-only overlay on any state. It ends at the next contact.

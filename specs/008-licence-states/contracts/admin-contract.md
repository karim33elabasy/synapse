# Admin contract: Licence states (slice 008)

The console (`admin/index.html`) reads the worked-out state from the server. It never works it out itself.

## `admin_list_clinics` / `admin_clinic_detail` (added fields)

```jsonc
{
  "licence_state": "grace",        // trial | active | grace | expired | suspended
  "licence_days_left": 4,          // null outside Trial, Active, Grace
  "licence_ends_on": "2026-11-03",
  "grace_until": "2026-11-10",     // null outside Grace
  "pending_status": null,          // "suspended" | "expired" when it counts from tomorrow
  "has_licence": true,             // false: no row counts yet (shown as "No licence")
  "licence_status": "active"       // the raw latest row; kept one release, then removed
}
```

## `admin_overview` (added fields)

```jsonc
{
  "licences": {
    "trial": 3, "active": 41, "grace": 2, "expired": 5, "suspended": 1,
    "no_licence": 4,
    "ending_14d": 6,
    "in_grace": 2
  }
}
```

Counts only.

## Console changes

- The clinic chip shows the worked-out state: Trial, Active, Grace (until 10 Nov), Expired, Suspended, No licence.
- A pending row shows "Suspended from tomorrow" or "Expires tonight".
- Filters: Trial, Active, Grace, Expired, Suspended, No licence, Ending in 14 days.
- **Renewal contact** form (Settings): phone, WhatsApp, hours (EN and AR), up to 8 payment methods. It calls
  `admin_set_platform_setting('licence_contact', …)`. A refusal shows `invalid_setting` next to the field named in
  `detail`.
- `admin_set_licence` is unchanged. The form now says: "Suspension and expiry count from the clinic's next day."

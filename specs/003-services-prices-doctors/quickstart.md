# Quickstart: validate slice 003

How to prove the slice works. Details: [spec.md](spec.md), [data-model.md](data-model.md),
[contracts/](contracts/).

## Prerequisites

- Slice 002 working: a clinic with two branches, an Owner and a Receptionist account, two PCs (or
  two app instances) registered, sync connected to the dev project.
- Flutter 3.44+ (CI 3.47.9). Supabase plugin connected in the cloud session for server steps.

## Server checks (Supabase plugin)

1. Migrations of `contracts/server-contract.md` applied to the dev project; `list_migrations`
   shows them.
2. `get_advisors` (security and performance): no new error; warnings recorded in
   `docs/SUPABASE.md` §9.
3. Each pgTAP file run through `execute_sql` in a rolled-back transaction: all checks pass.

## App checks

```bash
flutter analyze
```

```bash
dart run tool/check_ui_rules.dart
```

```bash
flutter test
```

```bash
flutter test --tags sync
```

## Manual validation, story by story (PC A = owner, PC B = receptionist)

**US1 · specialties**: on PC A open Settings → Services and prices; pick Dentistry and
Dermatology; untick three services; add. List shows them under each specialty, all "needs a
price". PC B shows the same within a minute, with no add or edit actions.

**US2 · prices**: Enter prices; price 35 services by keyboard (time it: under 4 minutes); type
`٢٥٠`, `250.5`, `250 جنيه`. Bulk: Dentistry +10%, round to 5; compare preview and result; open a
service's history: two entries with your name.

**US3 · doctors**: add three doctors; untick a service for one; give one a personal price for
consultation. PC B shows them read-only.

**US4 · hours**: give a doctor Sat/Mon/Wed 17:00–23:00 in branch 1 and Tue 09:00–13:00 in branch 2;
add 18:00–01:00 on Thursday; try an overlapping 22:00–23:30 on Monday (refused, names the other
period); copy a period to four days (skips reported); add a Ramadan dated schedule for one month;
change a period already in use (reason asked).

**US5 · who works when**: on PC B, Doctors → Today and This week in each branch; a date inside the
Ramadan range shows the Ramadan hours.

**US6 · list**: add "Teeth whitening" with an English name; search `تبييض` and `whiten`; turn a
service off and on; try to turn off Dentistry (refused, counts shown).

**US7 · what price**: clinic price 300, branch 2 price 350, Dr. Salma 500 → check all combinations
and reasons.

**Offline**: unplug PC A, raise a price and edit a period; on PC B (online, owner signed in) change
the same price; reconnect A; both PCs agree on the later price and its history lists both.

**Gulf readiness**: in a test clinic with currency `KWD` and country `KW`, type `12.250` (accepted,
three decimals), `12.2505` (refused); This week starts on Sunday.

## Acceptance

- Screen checklist (`docs/DESIGN_SYSTEM.md` §13) for every screen in `contracts/ui-contract.md`.
- SC-001: an owner who has not seen the screens sets up a dental clinic in under 20 minutes.
- Results recorded in `specs/003-services-prices-doctors/notes.md`.

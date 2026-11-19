# Quickstart: Guided Steps Engine (013)

## Prerequisites

- A test clinic with two branches and two PCs in branch 1 (PC 1 and PC 2).
- Doctors:
  - Dr Hany: GP, fee on arrival, booking order, reception records the visit.
  - Dr Sara: dermatology consultant, fee at the visit, fixed time, free follow-up for 14 days.
  - Dr Mona: period, records her own visits.
- Members:
  - Owner.
  - Reception "Nour", morning shift; new, so Help is on.
  - Reception "Mai", evening shift.
  - Cashier "Ali", with `billing.collect`; Nour and Mai do not have it in the cashier walk.
- Migrations G1 and G2 applied, and `powersync/sync-config.yaml` deployed.

## Automated checks

1. `flutter test test/features/guide`:
   - the engine cases in `contracts/flow-definition.md`;
   - Do now parity (every kind, the same action);
   - the definition loader;
   - the benchmark for 200 items in under 20 ms.
2. `dart run tool/check_ui_rules.dart`: help coverage and disabled-reason rules on the daily screens.
3. pgTAP `supabase/tests/013_guide.test.sql` through MCP, in a block that rolls back.

## Walks (one per polyclinic situation, research §2)

| Q | Situation | Steps | Expected |
|---|---|---|---|
| Q1 | Start of day | Nour signs in on PC 1 at 9:00, with no open day. | The Start of day card is first: open the day, count, then calls left from yesterday. Opening the day ticks two steps. |
| Q2 | Arrival, fee on arrival (P3) | A patient of Dr Hany arrives. | Card: confirm phone · collect 200 · "No. 4 for Dr Hany". Collect on PC 2 ticks it on PC 1 within 10 s. |
| Q3 | Arrival, fee at visit (P3) | A patient of Dr Sara arrives. | The card has no fee step. |
| Q4 | Cashier window (P2) | Turn off `billing.collect` for reception. A patient of Dr Hany arrives. | Nour sees "Send to the cashier (200)". Ali's PC sees "Collect 200 from …". After Ali collects, both cards tick. |
| Q5 | Leaves the doctor (P4, P6) | Dr Sara marks ready, with two services. | "Patient left": collect the rest (450) · "Book the follow-up (free until …)". Dr Mona's patient shows no record-visit step for reception. |
| Q6 | Leaves without paying (P7) | Skip nothing. The patient leaves. | Collect the rest stays. At closing it is in End of day as "1 visit not collected", and the next morning as "1 balance to follow up". |
| Q7 | Shift handover (P1) | Mai signs in on PC 1 at 15:00 with Nour's day open. | "Count the drawer with Nour before you take over". The tick shows on PC 2 too. |
| Q8 | Rush (P5) | Seed 80 tickets across 4 doctors. | At most 30 items, then "+n more". Long waits are one line per doctor. The list stays smooth. |
| Q9 | Doctor late or absent (P8) | Dr Mona's period started 25 minutes ago with no call. Then mark her absent with 8 bookings. | "Dr Mona has not arrived: call her", then one absence card reading "0 of 8 decided", which reaches "8 of 8" across PC 1 and PC 2. |
| Q10 | Offline and power cut (P9) | Pull the cable for 2 hours, tick two manual steps, then cut the power and restart. | "This PC has been offline for 2 hours" appears. The ticks survive the restart and sync on reconnect. |
| Q11 | New staff and Help (P10) | Nour, day 1. Then set `help_days = 10`. | Every step and daily field shows its explanation. On the next sign-in Help is off and the one-time note shows. Turning Help on in PC 1 shows on PC 2. |
| Q12 | Branches and urgent (P11, P12) | The owner signs in. An urgent walk-in arrives in branch 2. | The owner sees both branches with chips. The urgent card is first. Nour (branch 1) does not see it. |
| Q13 | Owner settings | Turn off "confirm phone" and set long wait to 15. Try to turn off "close day". | The card starts at the fee on both PCs after sync. A long wait shows after 15 minutes. "Close day" is locked. |
| Q14 | Practice on the engine | Start practice from the setup guide. | A Practice card with six steps, ticking as the pretend patient moves on, ending with "Start for real". |
| Q15 | Every clinic kind | Repeat Q2 and Q5 on solo, dental, sessions, with cashier and charity clinics. | No step that does not apply (no fee at arrival for dental, no follow-up for charity or sessions). |

## Sign-off

The day test with five new receptionists (SC-001), with at least 4 of 5 passing, is the owner's acceptance. Record it
in `notes.md`.

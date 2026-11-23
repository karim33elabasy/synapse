# Quickstart: 016

How to prove the spec works. Details are in [contracts/](contracts/) and [data-model.md](data-model.md).

## Before coding: three trials (a day in total)

| # | Trial | Pass | If it fails |
|---|---|---|---|
| T1 | A clinic-owned Meta app in Live mode, unverified business: receive a real message and reply | Notice arrives; reply delivered | Stop and re-plan the connection route |
| T2 | Time from sending a WhatsApp message to seeing it in a running app | Under 10 s | Raise SC-001 honestly, or add a direct fetch when the Inbox is open |
| T3 | `whatsapp://send?phone=…&text=…` on Windows 10 and 11 with Arabic text | WhatsApp opens with the text | Fall back to `wa.me` |

## What the owner and Sherif need to provide

1. A spare phone number for the test clinic, not used on WhatsApp.
2. A Meta business for the test clinic with a WhatsApp account, a system user and its token (the guide
   `docs/whatsapp-setup.md`, written in this spec, lists the clicks).
3. A click-to-WhatsApp ad, even with the smallest budget, to see a real referral.

## Run

- Migrations M1–M3 through the Supabase MCP; `supabase/tests/016_growth.test.sql`.
- Deploy `wa-webhook` and `wa-send`; update `platform-admin`.
- Deploy `powersync/sync-config.yaml` (the `inbox` stream).
- `flutter test` (the few tests of this spec) and the UI rule check.

## Walk (Sherif, on the test clinic)

| # | Do | See |
|---|---|---|
| Q1 | In the admin dashboard mark Sherif as system admin and set his passcode | Saved |
| Q2 | App › "Synapse team" › e-mail, passcode, the test clinic | Inside the clinic; after locking, his name is not in the quick list |
| Q3 | Dashboard › connect WhatsApp with the token; paste the address into Meta; "Send a test" | Connection "Connected"; test message on the phone |
| Q4 | Close the app. Write to the number from a phone. Open the app | The conversation, a new lead, a notice, the rail badge |
| Q5 | Reply | Delivered on the phone; ticks change to read |
| Q6 | Send a photo and a voice note from the phone | Tiles; **Open** shows them |
| Q7 | Write "رقمي 01001234567" from the phone | The question that cannot be closed; Yes adds the number |
| Q8 | Click the test ad on a phone and send its message | "From ad: …"; the free-window strip |
| Q9 | Register a patient at the desk with the lead's number | Linked with no question; the ad stays on the file |
| Q10 | Register another with a new number and the same name as a lead | "Is this the same person?" |
| Q11 | Leave a message unanswered past the limit | One "Reply" line in Do now; gone after the reply |
| Q12 | Settings › Tags: add "Interested in instalments", temporary 1 day; put it on a person | Chip on the profile; gone next day |
| Q13 | Patients: filter has "wrote on WhatsApp", has none of "is patient" | Leads only, under a second |
| Q14 | From three phones: answer fast, only read, switch one off and send twice | Hot, Warm, Cannot be reached; "Update number" in Do now |
| Q15 | Profile › Send by hand › Open in WhatsApp › Sent | "Sent by hand" on the thread |
| Q16 | Go offline | Inbox readable; composer says sending needs the internet |
| Q17 | Dashboard: switch the Inbox off | It is replaced by the maintenance note within a minute |
| Q18 | Sign in as a member of another clinic | None of the above is visible |

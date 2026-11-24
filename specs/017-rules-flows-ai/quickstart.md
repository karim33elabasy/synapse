# Quickstart: 017

How to prove the spec works. Details are in [contracts/](contracts/) and [data-model.md](data-model.md).

## Before coding: five trials (about two days in total, most of it waiting for Meta)

| # | Trial | Pass | If it fails |
|---|---|---|---|
| T1 | On the test clinic, create a utility template through `POST /<WABA>/message_templates` with a named parameter and a quick reply; subscribe the app to `message_template_status_update`; send it to a phone once approved; the next day read the account's pricing analytics | Status notice arrives on 016's address with `pricing`; template delivered; quick-reply payload comes back; pricing analytics shape and delay recorded (R13a) | Keep `wa-templates refresh` as the status source (poll each tick for `submitted` ones) |
| T2 | In `wa-webhook`, answer 200, then send a message in `EdgeRuntime.waitUntil` | The phone gets it within 10 s, on the free plan, 20 times in a row | Call `flow-send` with the clinic id instead (R6) |
| T3 | `pg_net` from `growth_tick` to a function with the engine secret | Called once per minute only when a send is due | Use a Supabase Cron "Edge Function" job instead |
| T4 | Send the same template to a number whose owner has blocked marketing, and to a test number twice in a minute | 131050 / 131049 shapes recorded in `research.md` §G | Adjust R7 |
| T5 | Karim's real conversations (at least 100, Egyptian dialect, Franco and mixed), hand-graded by Sherif; run them one by one and in batches of 10 with `gemini-3.1-flash-lite` | ≥ 80% agreement with Sherif; batch vs single ≥ 95%; free-tier limits of our project read from AI Studio and written in `research.md` §G | Try `gemini-3.5-flash-lite`, a smaller batch, or a better prompt; until it passes, `intent_weight` stays 0 |

## What the owner and Sherif need to provide

1. The test clinic from 016, connected, with the app subscribed to the template fields (`docs/whatsapp-setup.md`
   gains the step).
2. Sherif's test numbers (up to five) and his wording of the six presets (`docs/presets.md`), in Egyptian Arabic and
   Gulf Arabic.
3. Real conversations for T5, with names and numbers removed or not (the cleaner removes them).
4. A Gemini API key on a Google project owned by Synapse.
5. Meta's rate card figures for Egypt and Saudi Arabia (to replace the seeded third-party figures).

## Run

- Migrations M1–M7 through the Supabase MCP; `supabase/tests/017_engine.test.sql`.
- Vault: `engine_secret` (random), `gemini_api_key` (from the admin console).
- Deploy `flow-send`, `wa-templates`, `ai-rate`; redeploy `wa-webhook`, `wa-send`, `platform-admin`.
- Deploy `powersync/sync-config.yaml` (the `automation` stream and additions).
- `flutter test` (the few tests of this spec), `deno test supabase/functions/_shared/`, the UI rule check.

## Walk (Sherif, on the test clinic)

| # | Do | See |
|---|---|---|
| Q1 | Settings › Messaging rules: add his number as a test number | Saved; "Test on my number" enabled |
| Q2 | Automation › Messages: write a utility template "Appointment reminder" with {patient_name} and {appointment_time} and a "Confirm" button; Submit | Submitted, then Approved by itself |
| Q3 | Open a conversation whose window is closed; Send a template | Delivered on the phone |
| Q4 | Presets: apply "72-hour race" | Flow (paused), rule, templates (drafts), tags; submit the templates |
| Q5 | Open the race flow; read the coach | Problems and cost; no block once templates are approved |
| Q6 | Test on my number | Steps happen a minute apart on his phone; "would do" lines; numbers unchanged |
| Q7 | Activate; click the test ad from a phone and write | Answer with buttons within 10 s; the free-window countdown in the Inbox |
| Q8 | Press "I want a time" on the phone | A "Ready lead" line in Do now at once; the flow waits for the task outcome; the button press itself does not stop the flow |
| Q9 | Write free text from another phone inside the flow | The flow stops for that person: "handed to reception" |
| Q10 | Mark a test person "do not message", enter them by hand | Skipped "do not message" on the timeline; nothing on the phone |
| Q11 | Set quiet hours to now; enter someone | The message waits; it goes at the end of quiet hours |
| Q12 | Use a template not yet approved in a step with fallback "by hand" then "call task" | A "Send by hand" line; mark "Has no WhatsApp" → a call task |
| Q13 | Apply "Crown after root canal"; record a visit with a root canal for a test patient (offline, then sync) | The patient enters within 2 minutes of sync; a "Crown" journey opens; recording the visit again does not enter twice |
| Q14 | Automation › Next steps | "Root canal" with a rule ✔; another frequent service without one; Link to a flow |
| Q15 | Apply "6-month recall"; activate; in the dialog "N patients had this in the last [30] days — add them?" switch to 60, then press Add them | No is focused by default; N changes with the period before the answer; those people enter |
| Q16 | Change a step of an active flow | Draft v2; people inside stay on v1; "Move people to v2" maps steps |
| Q17 | Flow screen | Per-step numbers, skipped reasons, cost estimate and actual |
| Q18 | Hold three conversations (eager, price-only, only the clinic wrote); Rate now | Ready with a reason, Interested or Quiet, the third "Automatic"; the temperature shows both parts once the weight is on |
| Q19 | Change a rating by hand; send six more messages; wait for the end of day | The hand rating holds, then the AI rates again |
| Q20 | Sign in as a member of another clinic; then press the emergency stop of the test clinic | Nothing of the above visible; no message leaves after the stop |
| Q21 | In the admin console set the test clinic's cap to USD 0.10; send paid templates past 80% and 100% | Alerts at 80% and 100% in the admin console and `platform_audit`, none on the clinic's screens; paid sends wait for tomorrow, a free one still goes; the owner sees "spent today / this month" only in Settings › Messages; the next morning the reconciliation difference is shown |

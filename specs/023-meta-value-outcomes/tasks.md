# Tasks 023

- [X] T001 M1 consent: column, merge_contact route, audit, cancel waiting outcomes, merge keeps off (applied)
- [X] T002 M2 outcomes for every patient: offline path, event builder, claim guard (applied)
- [X] T003 M3 one nightly call, tick no longer sends (applied); flow-send / ai-rate already guarded in SQL (checked)
- [X] T004 M0 check lists (written; needs the main session: drop/add constraint)
- [X] T005 Edge: `_shared/nightly.ts`, `_shared/wa_nightly.ts`, `cleanEvent` offline events, `meta-ads nightly`,
  `platform-admin` uses the shared module; Deno tests (`nightly_test.ts`, `meta_ads_test.ts`) 32/32
- [X] T006 Deploy `meta-ads` (verify_jwt off) and one end-to-end nightly run on the live clinic (test mode)
- [ ] T007 Deploy `platform-admin` (behaviour unchanged; the refactor waits for its next deploy)
- [X] T008 PowerSync: `ads_share` in sync-config and the local schema (owner redeploys sync-config)
- [X] T009 App: patient "Share with Meta" (offline write, reports.money_ads only), 5 locales
- [X] T010 App: plain ROAS card on Reports › Growth with not-connected / no spend / no rate states; goldens ×4
- [X] T011 pgTAP `023_meta_value.test.sql` (24); `018_ads.test.sql` expectations for walk-ins / posts updated
- [X] T012 docs/SUPABASE.md change log

# Plan 023: Meta value outcomes and a plain ROAS

## Server (migrations, applied on dev unless noted)

| # | File | What |
| --- | --- | --- |
| M0 | `20270201100000_meta_value_checks.sql` | **Not applied (has `drop constraint`; main session).** `engine_calls_name_check` + `ads_send`, `ads_pull`, `wa_health`, `nightly` (the last three were already failing live: the 018/019 nightly calls never ran); `ad_outcomes_reason_check` + `no_consent` |
| M1 | `20270201100100_meta_value_consent.sql` | `contacts.ads_share` (+ `_at`, `_by`), `_ads_merge_share` (merge_contact route, anchor patch), `_ads_cancel_outcomes`, `merge_contacts` patch (survivor keeps off; outcome without touch keeps its key) |
| M2 | `20270201100200_meta_value_outcomes.sql` | `ad_outcomes.action_source`, platform setting `ads_offline_event_map`, new bodies of `_ads_outcome_make`, `_ads_event`, `ads_claim_outcomes` |
| M3 | `20270201100300_meta_value_nightly.sql` | `growth_tick` without "(ads) send"; `growth_nightly` with one `_engine_call('nightly', 'meta-ads')` instead of three |

Edge: `meta-ads` gains `nightly` (`_shared/nightly.ts` runner, `_shared/wa_nightly.ts` holds spend_reconcile and
wa_health, shared with `platform-admin` whose routes stay); `_shared/meta_ads.ts` `cleanEvent` keeps
`physical_store` events with only hashed `ph`, `external_id`, `country`. verify_jwt stays off.

PowerSync: `ads_share` added to the `contacts` query of `powersync/sync-config.yaml` (**owner redeploys**).

## App

- `ad_cash` domain/data: `AdsShareRepo`, `WatchAdsShareUsecase`, `SetAdsShareUsecase` (reports.money_ads),
  `LocalAdsShareDatasource` (one PATCH of `ads_share`).
- `patients` presentation: `PatientAdsShareCubit`, `PatientAdsShareSection` (AppCard + AppCheckbox) under "Do not
  message"; provided by the router only for `reports.money_ads`.
- `growth`: `RoasCard` entity, `RoasRules`, `WatchRoasCardUsecase` (follows the connection, then 018's report),
  `RoasCubit`, `RoasCardView`; on the Growth screen under "Synapse earned you".
- Strings via `tool/add_strings.py` (5 locales) and `make_male_arabic.py --adopt/--check`; 018 "Send outcomes" texts
  updated to "every patient, once a night".

## Constitution check

II offline: the switch is written offline (merge_contact route). III money untouched. IV rules in Postgres (permission,
LWW, guards at queue and send). V audit row on change. VII strings in 5 locales. VIII layers respected (patients uses
ad_cash's domain only). X pgTAP + Deno + Dart tests. XII "do not message"/"stop" still never sent.

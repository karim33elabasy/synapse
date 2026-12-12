# Production checklist (Egypt) - state at the QA round D, 2026-12-10

## Verified on the hosted project (Management API, read-only unless stated)

| Item | State |
|---|---|
| Region | eu-west-3 (Paris). Patient data leaves Egypt: see the legal list below. |
| Plan | Free (leaked-password protection and backups are Pro features). |
| Backups | **None.** `walg_enabled: true`, `pitr_enabled: false`, the backup list is empty. |
| Leaked-password protection (HIBP) | **Off, cannot be switched on** on this plan (API answers 402 `entitlement_required`). Compensation: staff-admin and staff-sign-in refuse the commonest passwords. |
| Password minimum length | was 6, now **8** (matches the app and the edge functions). No character-class rule (random temporary passwords stay valid). |
| Access token (JWT) lifetime | 3600 s (unchanged). |
| Refresh-token rotation | on, reuse interval 10 s. |
| Session timebox / inactivity timeout | 0 (none); these are Pro features. |
| Sign-up | disabled (staff are created by the owner or the platform team). |
| Removed member | login banned, sessions deleted, devices cut: tested in pgTAP (`qa_d_member_removal`). A live refresh-token test needs a throw-away member; not done. |
| Row-level security | on for every table; cross-clinic isolation tested (`tenancy_isolation`, `every_synced_table_has_rls`). |
| `anon` | may call only 10 public functions (version gate, clinic check, storage check, Meta data status, site door, site editor); guarded by pgTAP `anon_function_allowlist`. |

## Owner must do (money or paperwork, not code)

1. **Upgrade Supabase to Pro** before real patients: daily backups, then the Point-in-Time Recovery add-on, leaked-password
   protection, session limits. Then switch on leaked-password protection and set an inactivity timeout (e.g. 14 days).
2. **Practise a restore** once (restore into a new project, open the app against it, note how long it took).
3. **Decide the region.** Paris is fine technically; for Egyptian health data get counsel's view on the cross-border transfer
   rules of Law 151/2020 (licence or conditions from the Personal Data Protection Centre) and whether a nearer region or a
   local copy is needed.
4. **Deploy PowerSync** `powersync/sync-config.yaml` from the dashboard (new streams; the first sync after deploy re-downloads).
5. **Publish the web app** with the encrypted wasm (`tool/publish_webapp.sh`), check sign-in on a preview first.
6. Remove the dead test devices (Settings > Devices; 8 PCs on version 0.2.0 in the main clinic).

## PDPL (Law 151 of 2020): paperwork to have before launch

Confirm each point with an Egyptian data-protection lawyer; this list is a reminder, not legal advice.

- **Roles.** The clinic is the controller of its patients' data; BondX is a processor. Write that down.
- **Data processing agreement** with every clinic (what BondX does with the data, security measures, sub-processors, deletion at
  the end, audit rights, breach duty). Sub-processors today: Supabase (database, auth, functions), PowerSync (sync), Cloudflare
  (web app, website builder, file storage), Meta/WhatsApp (messaging), the AI provider used for replies, and any other service the clinic connects.
- **Privacy notice** for patients, in Arabic and English, that the clinic can post and hand out: what is collected (health data is
  sensitive), why, who sees it, how long it is kept, the patient's rights (access, correction, deletion, objection), whom to ask.
  Marketing messages need the patient's consent (the app records opt-in and opt-out per channel).
- **Breach procedure.** Who decides, who tells the clinic, how fast, who tells the Centre and the patients, what is logged.
  Law sets short deadlines; confirm the current ones. Keep the audit log and device audit as evidence.
- **Local representative and registration.** Check whether BondX (a foreign or Egyptian entity, as registered) needs a local
  representative, a licence/permit as processor, and a data-protection officer; register where required.
- **Retention and deletion.** Decide how long patient records are kept after the last visit and how a deletion request is carried
  out (check what the app offers today before promising it).
- **Staff duties.** Each clinic tells its staff: do not share passwords, lock the screen, use the desktop app on shared desks, sign
  out of browsers. Use `Settings > Devices` to remove lost PCs at once.

## Already in the product

Encrypted local database (desktop and browser), per-role sync (`docs/security/data-on-devices.md`), device removal with wipe,
member removal that cuts sessions, sign-in throttling and owner unlock, PIN rules, audit log, version gate with signed offline
lease, licence states, per-clinic isolation tests, file storage per clinic, Arabic-first screens with Cairo time.

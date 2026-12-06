# QA security suite (phase 3 — permissions and tenant isolation)

Re-runnable checks against the **staging** project, using only the fake QA clinics (`QA عيادة أ` / `QA عيادة ب`)
and their 14 accounts (`docs/readiness/test-accounts.md`). Nothing here contains a secret: passwords stay in Vault
(`qa_test_accounts`) and are only read inside the database; tokens are kept in Vault (`qa_sec_tokens`) and never
printed. Run the SQL steps as `postgres` (SQL editor or MCP `execute_sql`), one step per call, in order.

| Step | What it does | Expected (secure) result |
| --- | --- | --- |
| `anon_sweep.sh` | GET/POST/PATCH/DELETE every public table/view with the publishable key only | 0 rows everywhere, every insert refused, exit 0 |
| `anon_rpc.sh` | calls every function `anon` may execute | refusal or a harmless constant |
| `01_signin.sql` | queues one password sign-in per QA account (pg_net -> Auth) | 14 request ids |
| `02_collect.sql` | ~5 s later: stores the 14 sessions in Vault `qa_sec_tokens`, shows JWT lifetime | 14 rows |
| `03_api_read_queue.sql` | real PostgREST reads, every table x every account, plus an explicit filter on the other clinic | (queued) |
| `03b_api_read_retry.sql` | re-queues requests lost to network hiccups | requeued = 0 eventually |
| `04_api_read_report.sql` | rows visible per role vs rows the clinic owns | `x_tenant` = 0, `outside_own` empty (global tables aside) |
| `05_write_matrix.sql` | direct INSERT/UPDATE/DELETE per table and role, own and other clinic (rolled back) | no unexpected `A` |
| `06_rpc_probe.sql` | every RPC taking a clinic or entity id, `qa.mode = 'x'` (other clinic) or `'own'` (rolled back) | `x`: nothing returns the other clinic's data |
| `07_rpc_targeted.sql` | money, approvals, review flags, patients, roles, devices, disabled member, discount caps (rolled back) | compare with the role catalogue (`roles.permissions`) |
| `08_sessions_step1..3.sql` | logout, refresh, disable a member through `staff-admin` and re-enable it | step 3 restores the member |
| `09_role_propagation.sql` | owner edits the cashier role via `save_role`, cashier's live token sees it, then revert | true after edit, false after revert |
| `lockout_probe.sh` | wrong passwords at the app's sign-in door | throttled from the 4th failure |
| `direct_auth_probe.sh` | wrong passwords at Auth `/token` (status codes only) | should be throttled too |

Rules: every write is either inside a subtransaction that is always rolled back (05–07), or on QA rows and reverted
(08, 09). `08`/`09` must be re-run as a pair (disable -> re-enable, edit -> revert). Tokens expire after the JWT
lifetime; re-run 01/02 first. Afterwards clear the tokens:
`select vault.update_secret((select id from vault.secrets where name = 'qa_sec_tokens'), '{}');`

Since the readiness fixes of 2026-12-06 (migrations `20270510010000`–`20270510010200`), the secure results of 07 are:
a money row by a role without its permission, or by a turned-off member, answers `{"status":"held"}` (it is kept in
`money_holds`, outside every total, until a reviewer decides it); deciding a flag on one's own entry is refused
`own_operation` (the owner excepted); `cap_empty` / `cap_text` cannot store the bad cap (`roles_limits_valid`, 23514);
`cap_missing` flags `over_discount_limit` (fail closed). In 04, money tables are visible only to the roles that hold
their permissions (map in `20270510010200_readiness_money_visibility.sql`).

Since `20270510010300_readiness_invoice_permission.sql` (owner decision 2026-12-06), issuing an invoice needs
`billing.issue` only: an invoice written by a doctor or room assistant account (they hold `visits.record`, not
`billing.issue`, unless the owner grants it) answers `{"status":"held","flags":["no_permission"]}` with `need`
`billing.issue` in `money_holds`, and its lines are held with it; the same doctor's clinical writes (`visits`
notes, diagnosis `visit_items`) still succeed. Receptionist, branch manager and cashier invoices answer `inserted`.
In 04, `invoices`, `invoice_lines` and `invoice_voids` return 0 rows to the doctor and room assistant accounts
(readable with `billing.collect`, `billing.issue`, `billing.review` or `reports.view`); `visit_items` stay readable
by every member of the clinic. `set_role_money` accepts `billing.issue`.

Results and security findings are kept outside this public repository.

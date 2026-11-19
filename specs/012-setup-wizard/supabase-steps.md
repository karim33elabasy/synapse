# Supabase steps: Setup Wizard

Each step is one migration file, recorded in `docs/SUPABASE.md` in the same commit. Run `get_advisors` (security and
performance) after each step.

| # | File (`supabase/migrations/`) | Story | What |
|---|---|---|---|
| M1 | `20261130100000_branches_owner.sql` | US3 | `branches.address`, `phone`, `code_locked_at`; `subscriptions.max_branches`; `manage_branch()`; the `branches_lock_code` triggers on `queue_tickets`, `invoices`, `payments` and `contacts`; audit actions `branch_added`, `branch_changed`, `branch_turned_off`; `admin_set_subscription` accepts `max_branches`. |
| M2 | `20261130100100_payment_destinations.sql` | US7 | `payment_methods.dest_account_id` (FK, cash must be null); `payments.account_id` snapshot; `merge_row` support for both; the `payment_account_mismatch` review flag; the `account_money` view. |
| M3 | `20261130100200_role_presets_assistant_cashier.sql` | US8 | `room_assistant` and `cashier` roles for every clinic lacking them, plus the preset list in `create_clinic` / `admin_create_clinic`. |
| M4 | `20261130100300_staff_readiness.sql` | US8 | `staff_readiness()`. |
| M5 | `20261130100400_clinic_rules_setup.sql` | US1 | `set_clinic_rules` accepts the `setup` key (`kind`, `accepted`, `finished`). |

## PowerSync (`powersync/sync-config.yaml`), which the owner deploys

- `branches`: add `address`, `phone`, `code_locked_at`.
- `devices`: add `last_seen_at`.
- `payment_methods`: add `dest_account_id`.
- `payments`: add `account_id`.

## Owner's manual steps

1. Deploy the sync config after M1–M2.
2. In the admin console, set "Branches allowed" for each clinic that has a branch limit (empty = no limit).
3. Check **Settings › Roles** in clinics that already made their own assistant or cashier role. The new presets sit
   beside them and can be deleted.

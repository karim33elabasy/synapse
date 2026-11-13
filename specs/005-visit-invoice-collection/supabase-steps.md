# Supabase and PowerSync steps for slice 005

What I (Claude) do from the session, and the few things only the owner can do.

## Done from the session (when the Supabase connection works)

1. Write each migration file of [contracts/server-contract.md](contracts/server-contract.md) and apply
   the same SQL to the dev project `cusbnavrvygblecvqlcj`, in order.
2. Run the security and performance advisors after each one; fix any ERROR.
3. Run `money_security.test.sql` (12 checks) in a rolled-back transaction.
4. Record each migration in `docs/SUPABASE.md`.

If the Supabase connection is down in the session, the owner pastes each migration into
**Supabase → SQL editor** in order, then tells me; I record them in `supabase_migrations.schema_migrations`
once the connection is back.

## Owner steps

1. **PowerSync**: deploy the new `powersync/sync-config.yaml` (eight new queries). Prompt for the browser
   extension: *"Open the PowerSync dashboard, instance of the Synapse dev project, Sync Streams. Replace the
   config with the contents I paste, Validate, then Deploy. Report the version and that the queries for
   payment_methods, visits, visit_items, invoices, invoice_lines, invoice_voids, payments and review_flags
   appear."*
2. **Storage**: nothing to click; migration 14 creates the `clinic-brand` bucket. Check it exists under
   Storage after it runs.
3. **Admin console**: re-open `admin/index.html` (static) after the update; no deploy needed beyond the
   SQL functions.
4. **Two-PC offline test** (quickstart scenarios 15 and 16).

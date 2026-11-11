# supabase/seed

Presets that must exist in every environment live in **migrations**, not here, because `db reset`
seeds run only on the local stack and the cloud project gets schema from migrations only.

- The two fixed roles (Owner, Receptionist) and their permissions: `public.role_templates()`, in
  `migrations/*_create_role_templates.sql`. `create_clinic` copies them into each new clinic.
- Put a `.sql` file here only for local-only sample data, and list it in `config.toml` `[db.seed]`.

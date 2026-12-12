-- QA F33: Settings > Help and support showed an empty page because platform_settings had no support_contact row.
-- Puts the platform support contact in now (email only, no phone number); the owner can change it in the admin
-- console. Does nothing when a row already exists. Non-destructive.
insert into public.platform_settings (key, value, updated_at)
values ('support_contact',
  jsonb_build_object(
    'emails', jsonb_build_array(jsonb_build_object('label', 'Support', 'address', 'support@bondxtech.com'))),
  now())
on conflict (key) do nothing;

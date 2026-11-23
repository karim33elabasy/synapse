-- specs/016 T049: foreign keys the performance advisor found without a covering index.
create index if not exists app_config_org_idx on public.app_config (org_id);
create index if not exists conversations_identity_org_idx on public.conversations (identity_id, org_id);

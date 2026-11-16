-- Slice 008, migration 3: replicate subscriptions and platform_settings to PCs (download only).
do $$
declare
  v_t text;
begin
  foreach v_t in array array['subscriptions', 'platform_settings'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'powersync' and schemaname = 'public' and tablename = v_t
    ) then
      execute format('alter publication powersync add table public.%I', v_t);
    end if;
  end loop;

  -- Both are download only: merge_row must not know them (it answers invalid_table).
  if exists (
    select 1 from pg_proc p
    where p.proname = 'merge_row' and p.pronamespace = 'public'::regnamespace
      and (pg_get_functiondef(p.oid) ilike '%''subscriptions''%'
        or pg_get_functiondef(p.oid) ilike '%''platform_settings''%')
  ) then
    raise exception 'merge_row must not accept subscriptions or platform_settings';
  end if;
end;
$$;

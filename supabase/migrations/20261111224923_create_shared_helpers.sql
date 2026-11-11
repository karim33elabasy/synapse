-- Shared trigger functions (docs/SUPABASE.md §5.3, §5.4).

create or replace function public.stamp_server_received_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.server_received_at := now();
  return new;
end;
$$;

create or replace function public.forbid_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Rows in % are insert-only. Add a reversing row instead.', tg_table_name;
end;
$$;

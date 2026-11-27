-- Review D item 23 (part 2 of 2): the server flags money rows whose PC time goes backwards.
--
-- Each PC uploads its rows in the order it made them, so for one device the stamped `created_at` only
-- rises. `device_clock_marks` keeps, per device, the highest stamp received (a row stamped in the future
-- does not move it). A money row (invoices, invoice_voids, payments, cash_days, cash_day_closings, cash_transfers,
-- expenses, doctor_money) is then flagged for the owner's "To review":
--   clock_backdated — stamped more than 2 minutes before that mark (the PC clock was set back);
--   clock_future    — stamped more than 5 minutes after it reached the server (the PC clock was ahead).
-- The row is always kept (money is append-only, constitution III). Rows that come back from a sync issue
-- replay arrive late with their old stamp and may be flagged: the owner accepts them like any flag.
-- Until 20270215100100 widens the rule list the flag is skipped (check violation caught), never an error.
-- Server only: no API access to the marks.

create table if not exists public.device_clock_marks (
  device_id uuid primary key,
  org_id uuid not null references public.organizations(id),
  last_client_at timestamptz not null,
  updated_at timestamptz not null default now()
);

alter table public.device_clock_marks enable row level security;
revoke all on public.device_clock_marks from anon, authenticated;

create or replace function public._clock_mark()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mark timestamptz;
  v_rule text;
  v_arrived timestamptz := coalesce(new.server_received_at, now());
  v_row jsonb := to_jsonb(new);
begin
  if new.device_id is null or new.created_at is null then
    return null;
  end if;
  select m.last_client_at into v_mark from public.device_clock_marks m where m.device_id = new.device_id for update;
  if new.created_at > v_arrived + interval '5 minutes' then
    v_rule := 'clock_future';
  elsif v_mark is not null and new.created_at < v_mark - interval '2 minutes' then
    v_rule := 'clock_backdated';
  end if;
  -- A row from the future does not move the mark (else every right row after it would look back-dated).
  if v_rule is distinct from 'clock_future' then
    insert into public.device_clock_marks as m (device_id, org_id, last_client_at, updated_at)
    values (new.device_id, new.org_id, new.created_at, now())
    on conflict (device_id) do update
      set last_client_at = greatest(m.last_client_at, excluded.last_client_at), updated_at = now();
  end if;
  if v_rule is not null then
    begin
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (new.org_id, tg_table_name, new.id, v_rule, jsonb_build_object(
        'member_id', v_row ->> 'created_by',
        'device_id', new.device_id,
        'at', new.created_at,
        'server_at', v_arrived,
        'previous_at', v_mark))
      on conflict do nothing;
    exception when check_violation then
      null;  -- rule list not widened yet (20270215100100)
    end;
  end if;
  return null;
end;
$$;

revoke all on function public._clock_mark() from public, anon, authenticated;

do $mig$
declare
  t text;
begin
  foreach t in array array['invoices', 'invoice_voids', 'payments', 'cash_days', 'cash_day_closings',
                           'cash_transfers', 'expenses', 'doctor_money'] loop
    execute format('create or replace trigger %I after insert on public.%I '
                   'for each row execute function public._clock_mark()', t || '_clock_mark', t);
  end loop;
end;
$mig$;

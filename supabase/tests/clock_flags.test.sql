-- clock_flags (review D item 23): money rows whose PC time goes backwards, or lies in the future, are kept
-- and flagged for the owner (clock_backdated / clock_future). Needs 20270215100100 and 20270215100200.
begin;
select plan(7);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values ('c1000000-0000-4000-8000-0000000000c1', 'pgtap.clk@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clock clinic', '[{"name":"Main","code":"CK"}]'::jsonb,
  'c1000000-0000-4000-8000-0000000000c1', 'Owner CK', 'pgtap.clk');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.clk';
insert into fx values ('dev', gen_random_uuid()), ('acct', gen_random_uuid());
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = 'dev'), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       'Reception PC', 'Q';
insert into public.cash_accounts (id, org_id, branch_id, kind, device_id)
select (select v from fx where k = 'acct'), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       'drawer', (select v from fx where k = 'dev');

create function pg_temp.day(p_n int, p_at timestamptz) returns uuid language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into public.cash_days (id, org_id, branch_id, cash_account_id, device_id, business_date, opening_minor,
                                opened_by, opened_at, created_at, created_by)
  select v_id, f.v, (select x.v from fx x where x.k = 'branch'), (select x.v from fx x where x.k = 'acct'),
         (select x.v from fx x where x.k = 'dev'), date '2026-01-01' + p_n, 0,
         (select x.v from fx x where x.k = 'owner'), p_at, p_at, (select x.v from fx x where x.k = 'owner')
  from fx f where f.k = 'org';
  return v_id;
end $$;
create function pg_temp.flags(p_id uuid) returns text language sql as $$
  select coalesce(string_agg(rule, ',' order by rule), '') from public.review_flags where entity_id = p_id $$;

insert into fx select 'd1', pg_temp.day(1, now() - interval '1 hour');
insert into fx select 'd2', pg_temp.day(2, now() - interval '30 minutes');
insert into fx select 'd3', pg_temp.day(3, now() - interval '2 hours');
insert into fx select 'd4', pg_temp.day(4, now() + interval '1 day');
insert into fx select 'd5', pg_temp.day(5, now() - interval '20 minutes');
insert into fx select 'd6', pg_temp.day(6, now() - interval '21 minutes');

select is(pg_temp.flags((select v from fx where k = 'd1')), '', 'the first row of a device is not flagged');
select is(pg_temp.flags((select v from fx where k = 'd2')), '', 'a later stamp is not flagged');
select is(pg_temp.flags((select v from fx where k = 'd3')), 'clock_backdated', 'a stamp before the previous row is flagged back-dated');
select is(pg_temp.flags((select v from fx where k = 'd4')), 'clock_future', 'a stamp after its arrival is flagged future');
select is(pg_temp.flags((select v from fx where k = 'd5')), '', 'a row from the future does not make the next right row look back-dated');
select is(pg_temp.flags((select v from fx where k = 'd6')), '', 'within two minutes of the previous stamp is not flagged');
select is((select count(*) from public.cash_days where id in (select v from fx where k like 'd_')), 6::bigint,
  'every row is kept');

select * from finish();
rollback;

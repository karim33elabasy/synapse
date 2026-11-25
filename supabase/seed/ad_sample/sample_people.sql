-- specs/018 T001: the people of the recorded sample account (40 people on its 8 ads), for a throwaway clinic on dev.
-- Never run on a live clinic. Load after console › clinic › Ads › Connect sample account. With psql:
--   psql "$DB" -v org=<clinic uuid> -f supabase/seed/ad_sample/sample_people.sql
-- Through the Supabase MCP, replace :'org' in the first statement with the quoted clinic id.
-- Expected figures: specs/018-ad-to-cash/fixtures/expected_report.json. Phone numbers and click ids are fake.
-- Written through the same columns 016 writes (ad_touches, contacts.first_touch_id) and the clinic's own money
-- tables (invoices, payments; refunds are negative rows reversing a payment). Safe to run again (fixed ids).
select set_config('ad_sample.org', :'org', false);

do $seed$
declare
  v_org uuid := current_setting('ad_sample.org')::uuid;
  v_branch uuid;
  v_owner uuid;
  v_dept uuid;
  v_doctor uuid;
  v_cash uuid;
  v_n integer := 0;
begin
  if not exists (select 1 from public.ad_settings s where s.org_id = v_org and s.mode = 'sample') then
    raise exception 'connect the sample account first (console › clinic › Ads); this seed is for sample clinics only';
  end if;
  select b.id into v_branch from public.branches b where b.org_id = v_org order by b.created_at limit 1;
  select m.id into v_owner from public.members m join public.roles r on r.id = m.role_id
   where m.org_id = v_org and r.key = 'owner' order by m.created_at limit 1;
  select pm.id into v_cash from public.payment_methods pm where pm.org_id = v_org and pm.code = 'cash';
  v_dept := public._uuid_v5(v_org::text || 'ad_sample|department');
  v_doctor := public._uuid_v5(v_org::text || 'ad_sample|doctor');
  insert into public.departments (id, org_id, name) values (v_dept, v_org, 'Sample department')
  on conflict (id) do nothing;
  insert into public.doctors (id, org_id, name, department_id) values (v_doctor, v_org, 'Sample doctor', v_dept)
  on conflict (id) do nothing;

  create temp table if not exists ad_sample_people (key text primary key, n int, kind text, ad_id text, source_type text,
    headline text, touched_at timestamptz, second_ad text, second_at timestamptz, before_at timestamptz,
    book_day date, book_status text, came_day date) on commit drop;
  create temp table if not exists ad_sample_money (key text, i int, kind text, at timestamptz, minor bigint,
    refund_of int) on commit drop;
  truncate ad_sample_people, ad_sample_money;

  insert into ad_sample_people values ('P01', 1, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-02 10:00+00', null, null, null, '2026-10-02', 'done', '2026-10-04');
  insert into ad_sample_money values ('P01', 0, 'payment', '2026-10-04 12:00+00', 200000, null);
  insert into ad_sample_money values ('P01', 10, 'refund', '2026-10-20 14:00+00', -50000, 0);
  insert into ad_sample_people values ('P02', 2, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-03 10:00+00', null, null, null, '2026-10-03', 'done', '2026-10-06');
  insert into ad_sample_money values ('P02', 0, 'deposit', '2026-10-03 12:00+00', 50000, null);
  insert into ad_sample_money values ('P02', 1, 'payment', '2026-10-06 12:00+00', 150000, null);
  insert into ad_sample_people values ('P03', 3, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-05 10:00+00', null, null, null, '2026-10-05', 'done', '2026-10-08');
  insert into ad_sample_money values ('P03', 0, 'payment', '2026-10-08 12:00+00', 300000, null);
  insert into ad_sample_people values ('P04', 4, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-07 10:00+00', null, null, null, '2026-10-07', 'no_show', null);
  insert into ad_sample_people values ('P05', 5, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-09 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P06', 6, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-12 10:00+00', null, null, null, '2026-10-12', 'done', '2026-10-15');
  insert into ad_sample_money values ('P06', 0, 'payment', '2026-10-15 12:00+00', 120000, null);
  insert into ad_sample_people values ('P07', 7, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-20 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P08', 8, 'new', '120000000000101', 'ad', 'First visit offer', '2026-10-25 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('R01', 9, 'returning', '120000000000101', 'ad', 'First visit offer', '2026-10-10 10:00+00', null, null, '2026-06-10 12:00+00', '2026-10-10', 'done', '2026-10-12');
  insert into ad_sample_money values ('R01', 0, 'payment', '2026-10-12 12:00+00', 100000, null);
  insert into ad_sample_money values ('R01', 20, 'deposit', '2026-06-10 12:00+00', 80000, null);
  insert into ad_sample_people values ('P09', 10, 'new', '120000000000102', 'ad', 'Clinic tour video', '2026-10-01 10:00+00', '120000000000101', '2026-10-28 10:00+00', null, '2026-10-02', 'done', '2026-10-04');
  insert into ad_sample_money values ('P09', 0, 'payment', '2026-10-04 12:00+00', 180000, null);
  insert into ad_sample_people values ('P10', 11, 'new', '120000000000102', 'ad', 'Clinic tour video', '2026-10-06 10:00+00', null, null, null, '2026-10-06', 'done', '2026-10-09');
  insert into ad_sample_money values ('P10', 0, 'payment', '2026-10-09 12:00+00', 90000, null);
  insert into ad_sample_people values ('P11', 12, 'new', '120000000000102', 'ad', 'Clinic tour video', '2026-10-14 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P12', 13, 'new', '120000000000102', 'ad', 'Clinic tour video', '2026-10-22 10:00+00', null, null, null, '2026-10-23', 'booked', null);
  insert into ad_sample_people values ('P13', 14, 'new', '120000000000102', 'ad', 'Clinic tour video', '2026-10-29 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P14', 15, 'new', '120000000000103', 'ad', 'Price list', '2026-10-04 10:00+00', null, null, null, '2026-10-04', 'done', '2026-10-07');
  insert into ad_sample_money values ('P14', 0, 'deposit', '2026-10-04 12:00+00', 100000, null);
  insert into ad_sample_money values ('P14', 1, 'payment', '2026-10-07 12:00+00', 150000, null);
  insert into ad_sample_people values ('P15', 16, 'new', '120000000000103', 'ad', 'Price list', '2026-10-11 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P16', 17, 'new', '120000000000103', 'ad', 'Price list', '2026-10-18 10:00+00', null, null, null, '2026-10-18', 'done', '2026-10-21');
  insert into ad_sample_money values ('P16', 0, 'payment', '2026-10-21 12:00+00', 60000, null);
  insert into ad_sample_people values ('P17', 18, 'new', '120000000000103', 'ad', 'Price list', '2026-10-27 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P18', 19, 'new', '120000000000104', 'ad', 'Family plan', '2026-10-08 10:00+00', null, null, null, '2026-10-08', 'done', '2026-10-10');
  insert into ad_sample_money values ('P18', 0, 'payment', '2026-10-10 12:00+00', 400000, null);
  insert into ad_sample_people values ('P19', 20, 'new', '120000000000104', 'ad', 'Family plan', '2026-10-11 10:00+00', null, null, null, '2026-10-11', 'done', '2026-10-14');
  insert into ad_sample_money values ('P19', 0, 'payment', '2026-10-14 12:00+00', 150000, null);
  insert into ad_sample_people values ('P20', 21, 'new', '120000000000104', 'ad', 'Family plan', '2026-10-21 10:00+00', null, null, null, '2026-10-21', 'done', '2026-10-24');
  insert into ad_sample_money values ('P20', 0, 'payment', '2026-10-24 12:00+00', 100000, null);
  insert into ad_sample_people values ('P21', 22, 'new', '120000000000104', 'ad', 'Family plan', '2026-10-25 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P22', 23, 'new', '120000000000105', 'ad', 'Payment plan', '2026-10-02 10:00+00', null, null, null, '2026-10-02', 'done', '2026-10-05');
  insert into ad_sample_money values ('P22', 0, 'payment', '2026-10-05 12:00+00', 30000, null);
  insert into ad_sample_money values ('P22', 10, 'refund', '2026-10-09 14:00+00', -30000, 0);
  insert into ad_sample_people values ('P23', 24, 'new', '120000000000105', 'ad', 'Payment plan', '2026-10-16 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P24', 25, 'new', '120000000000106', 'ad', 'Evening hours', '2026-10-05 10:00+00', null, null, null, '2026-10-05', 'done', '2026-10-08');
  insert into ad_sample_money values ('P24', 0, 'payment', '2026-10-08 12:00+00', 220000, null);
  insert into ad_sample_people values ('P25', 26, 'new', '120000000000106', 'ad', 'Evening hours', '2026-10-13 10:00+00', null, null, null, '2026-10-13', 'done', '2026-10-16');
  insert into ad_sample_money values ('P25', 0, 'payment', '2026-10-16 12:00+00', 130000, null);
  insert into ad_sample_people values ('P26', 27, 'new', '120000000000106', 'ad', 'Evening hours', '2026-10-24 10:00+00', null, null, null, '2026-10-24', 'booked', null);
  insert into ad_sample_people values ('P27', 28, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-03 10:00+00', null, null, null, '2026-10-03', 'done', '2026-10-06');
  insert into ad_sample_money values ('P27', 0, 'payment', '2026-10-06 12:00+00', 25000, null);
  insert into ad_sample_people values ('P28', 29, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-10 10:00+00', null, null, null, '2026-10-10', 'done', '2026-10-13');
  insert into ad_sample_money values ('P28', 0, 'payment', '2026-10-13 12:00+00', 25000, null);
  insert into ad_sample_people values ('P29', 30, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-17 10:00+00', null, null, null, '2026-10-17', 'done', '2026-10-20');
  insert into ad_sample_money values ('P29', 0, 'payment', '2026-10-20 12:00+00', 25000, null);
  insert into ad_sample_people values ('P30', 31, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-26 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('P31', 32, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-28 10:00+00', null, null, null, '2026-10-28', 'done', '2026-10-29');
  insert into ad_sample_money values ('P31', 0, 'payment', '2026-10-29 12:00+00', 25000, null);
  insert into ad_sample_people values ('P32', 33, 'new', '120000000000107', 'ad', '50% off checkup', '2026-10-30 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('X01', 34, 'new', '120000000000999', 'ad', 'Other account offer', '2026-10-09 10:00+00', null, null, null, '2026-10-09', 'done', '2026-10-12');
  insert into ad_sample_money values ('X01', 0, 'payment', '2026-10-12 12:00+00', 100000, null);
  insert into ad_sample_people values ('X02', 35, 'new', '120000000000999', 'ad', 'Other account offer', '2026-10-19 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('B01', 36, 'new', '100000000000555_200000000000777', 'post', 'Boosted post', '2026-10-11 10:00+00', null, null, null, '2026-10-11', 'booked', null);
  insert into ad_sample_people values ('D01', 37, 'direct', null, null, null, '2026-10-07 10:00+00', null, null, null, '2026-10-07', 'done', '2026-10-10');
  insert into ad_sample_money values ('D01', 0, 'payment', '2026-10-10 12:00+00', 50000, null);
  insert into ad_sample_people values ('D02', 38, 'direct', null, null, null, '2026-10-15 10:00+00', null, null, null, null, null, null);
  insert into ad_sample_people values ('U01', 39, 'unknown', null, null, null, '2026-10-08 10:00+00', null, null, null, '2026-10-08', 'done', '2026-10-11');
  insert into ad_sample_money values ('U01', 0, 'payment', '2026-10-11 12:00+00', 70000, null);
  insert into ad_sample_people values ('U02', 40, 'unknown', null, null, null, '2026-10-23 10:00+00', null, null, null, null, null, null);

  -- People: the contact (made when they first wrote, or walked in for the unknown ones), their WhatsApp identity and
  -- touches as 016 stores them, the first ad touch as contacts.first_touch_id.
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
  select public._uuid_v5(v_org::text || 'ad_sample|' || p.key), v_org, 'ADS-' || p.key, 'Sample person ' || p.key,
         '+2010000180' || lpad(p.n::text, 2, '0'), case when p.kind = 'unknown' then 'walk_in' else 'whatsapp' end,
         'lead', coalesce(least(p.before_at, p.touched_at), p.touched_at), v_branch
    from ad_sample_people p
  on conflict (id) do nothing;
  insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state)
  select public._uuid_v5(v_org::text || 'ad_sample|identity|' || p.key), v_org, 'whatsapp',
         '+2010000180' || lpad(p.n::text, 2, '0'), public._uuid_v5(v_org::text || 'ad_sample|' || p.key), 'confirmed'
    from ad_sample_people p where p.kind <> 'unknown'
  on conflict (id) do nothing;
  insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
  select public._uuid_v5(v_org::text || 'ad_sample|touch|' || p.key), v_org, public._uuid_v5(v_org::text || 'ad_sample|' || p.key),
         public._uuid_v5(v_org::text || 'ad_sample|identity|' || p.key), 'whatsapp', p.ad_id,
         case when p.ad_id is not null then 'SAMPLE-CLID-' || p.key end, p.headline, p.source_type, p.touched_at, p.touched_at
    from ad_sample_people p where p.kind <> 'unknown'
  on conflict (id) do nothing;
  insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
  select public._uuid_v5(v_org::text || 'ad_sample|touch2|' || p.key), v_org, public._uuid_v5(v_org::text || 'ad_sample|' || p.key),
         public._uuid_v5(v_org::text || 'ad_sample|identity|' || p.key), 'whatsapp', p.second_ad, 'SAMPLE-CLID2-' || p.key,
         'Sample second ad', 'ad', p.second_at, p.second_at
    from ad_sample_people p where p.second_ad is not null
  on conflict (id) do nothing;
  update public.contacts c set first_touch_id = public._uuid_v5(v_org::text || 'ad_sample|touch|' || p.key)
    from ad_sample_people p
   where c.id = public._uuid_v5(v_org::text || 'ad_sample|' || p.key) and p.ad_id is not null and c.first_touch_id is null;

  -- Bookings (made at 11:00 UTC on the booking day, after the touch), arrivals (a queue ticket at 09:00 UTC).
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, created_at)
  select public._uuid_v5(v_org::text || 'ad_sample|appt|' || p.key), v_org, v_branch, v_doctor,
         public._uuid_v5(v_org::text || 'ad_sample|' || p.key), 'new',
         case when p.kind = 'unknown' then 'desk' else 'whatsapp' end, coalesce(p.came_day, p.book_day + 1), '10:00', '10:15',
         case when p.came_day is not null then 'booked' else p.book_status end, 'fixed_time', p.book_day + time '11:00' at time zone 'UTC'
    from ad_sample_people p where p.book_day is not null
  on conflict (id) do nothing;
  insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key,
                                    status, arrived_at, done_at, created_at)
  select public._uuid_v5(v_org::text || 'ad_sample|ticket|' || p.key), v_org, public._uuid_v5(v_org::text || 'ad_sample|appt|' || p.key),
         v_branch, v_doctor, public._uuid_v5(v_org::text || 'ad_sample|' || p.key), p.came_day, 'S-' || p.n, p.n, 'done',
         p.came_day + time '09:00' at time zone 'UTC', p.came_day + time '09:30' at time zone 'UTC',
         p.came_day + time '09:00' at time zone 'UTC'
    from ad_sample_people p where p.came_day is not null
  on conflict (id) do nothing;
  update public.appointments a set status = 'done'
    from ad_sample_people p
   where a.id = public._uuid_v5(v_org::text || 'ad_sample|appt|' || p.key) and p.came_day is not null and a.status = 'booked';

  -- Money: a payment has its one-line invoice; a deposit none; a refund reverses its payment with a negative amount.
  insert into public.invoices (id, org_id, number, contact_id, branch_id, doctor_id, appointment_id, currency, subtotal_minor,
                               total_minor, line_count, issued_at, issued_by)
  select public._uuid_v5(v_org::text || 'ad_sample|invoice|' || m.key || '|' || m.i), v_org,
         'ADS-Z-I' || lpad((p.n * 100 + m.i)::text, 6, '0'), public._uuid_v5(v_org::text || 'ad_sample|' || m.key), v_branch,
         v_doctor, public._uuid_v5(v_org::text || 'ad_sample|appt|' || m.key), 'EGP', m.minor, m.minor, 1, m.at, v_owner
    from ad_sample_money m join ad_sample_people p on p.key = m.key where m.kind = 'payment'
  on conflict (id) do nothing;
  insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, invoice_id, payment_method_id,
                               reverses_payment_id, amount_minor, currency, reason_code, received_by, paid_at, created_at)
  select public._uuid_v5(v_org::text || 'ad_sample|payment|' || m.key || '|' || m.i), v_org,
         'ADS-Z-R' || lpad((p.n * 100 + m.i)::text, 6, '0'), public._uuid_v5(v_org::text || 'ad_sample|group|' || m.key || '|' || m.i),
         m.kind, public._uuid_v5(v_org::text || 'ad_sample|' || m.key), v_branch,
         case when m.kind = 'payment' then public._uuid_v5(v_org::text || 'ad_sample|invoice|' || m.key || '|' || m.i) end,
         case when m.kind in ('payment', 'deposit') then v_cash end,
         case when m.kind = 'refund' then public._uuid_v5(v_org::text || 'ad_sample|payment|' || m.key || '|' || m.refund_of) end,
         m.minor, 'EGP', case when m.kind = 'refund' then 'other' end, v_owner, m.at, m.at
    from ad_sample_money m join ad_sample_people p on p.key = m.key
   order by m.kind = 'refund', m.key, m.i
  on conflict (id) do nothing;
  get diagnostics v_n = row_count;
  raise notice 'ad sample: % people, % new money rows', (select count(*) from ad_sample_people), v_n;
end
$seed$;

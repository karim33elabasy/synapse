-- Growth reports (specs/019, M3b, US1): growth_attributed_payments, the same rules as M3
-- (20270105100200_growth_earned), with every step of the query materialised once.
--
-- Found by the T014 dry run: the planner inlined the attribution step into the final join and worked it out again
-- for every money row (100 rows took 1.3 s, 1,000 rows over a minute). Each step (`k`, `r`, `an`, `ad`, `er`, `att`)
-- is now `materialized`, so every money row is attributed once. Same columns, same answers.
--
-- Additive only (create or replace). Safe to run again. Needs M3.

create or replace function public.growth_attributed_payments(p_org uuid, p_from date, p_to date)
returns table (payment_id uuid, contact_id uuid, paid_at timestamptz, kind text, amount_minor bigint,
               branch_id uuid, part text, source_kind text, source_id uuid, source_ref text, source_label text,
               source_label_ar text, also jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  with
  k as materialized (
    select z.tz,
           (p_from::timestamp at time zone z.tz) as from_ts,
           ((p_to + 1)::timestamp at time zone z.tz) as to_ts,
           make_interval(days => coalesce((z.th ->> 'ad_window_days')::int, 90)) as ad_win,
           make_interval(days => coalesce((z.th ->> 'flow_window_days')::int, 120)) as flow_win,
           array(select regexp_replace(x, '[^0-9]', '', 'g')
                   from unnest(public._engine_test_numbers(p_org)) as x) as tests
      from (select coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org),
                            'Africa/Cairo') as tz,
                   public.growth_thresholds(p_org) as th) z),
  -- The period's money rows; a refund's base is the payment it reverses, any other row is its own base.
  r as materialized (
    select m.id, m.contact_id, m.paid_at, m.kind, m.amount_minor, m.branch_id,
           b.id as base_id, b.contact_id as base_contact, b.paid_at as base_at, b.invoice_id as base_invoice
      from k
      cross join public.payments m
      left join public.payments b
             on b.org_id = p_org and b.kind in ('payment', 'deposit')
            and b.id = case when m.kind = 'refund' then m.reverses_payment_id else m.id end
     where m.org_id = p_org and m.kind in ('payment', 'deposit', 'refund')
       and m.paid_at >= k.from_ts and m.paid_at < k.to_ts),
  -- Each base once: the booking it pays for (R3) and whether the payer is a test number (R10).
  an as materialized (
    select x.base_id, x.base_contact, x.base_at,
           coalesce(
             (select ap.created_at from public.invoices i join public.appointments ap on ap.id = i.appointment_id
               where i.id = x.base_invoice),
             (select ap.created_at from public.invoices i join public.visits v on v.id = i.visit_id
                join public.appointments ap on ap.id = v.appointment_id
               where i.id = x.base_invoice),
             (select v.visited_at from public.invoices i join public.visits v on v.id = i.visit_id
               where i.id = x.base_invoice),
             (select max(ap.created_at) from public.appointments ap
               where ap.org_id = p_org and ap.contact_id = x.base_contact and ap.deleted_at is null
                 and ap.created_at <= x.base_at),
             x.base_at) as anchor,
           exists (select 1 from public.contacts c, k
                    where c.id = x.base_contact and c.phone_e164 is not null
                      and regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (k.tests)) as test_person
      from (select distinct r.base_id, r.base_contact, r.base_at, r.base_invoice from r where r.base_id is not null) x),
  -- Ads (R1.1, R2): the first touch is from an ad, the payer was new then, the payment within the ad window.
  ad as materialized (
    select an.base_id, t.id as touch_id, t.ad_id,
           coalesce((select o.name from public.ad_objects o
                      where o.org_id = p_org and o.level = 'ad' and o.meta_id = t.ad_id
                      order by o.updated_at desc nulls last limit 1),
                    nullif(btrim(t.headline), ''), t.ad_id) as label
      from an
      cross join k
      join public.contacts c on c.id = an.base_contact
      join public.ad_touches t on t.id = c.first_touch_id
     where not an.test_person and t.ad_id is not null and coalesce(t.source_type, 'ad') = 'ad'
       and an.base_at >= t.touched_at and an.base_at < t.touched_at + k.ad_win
       and not exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = an.base_contact
                          and v.deleted_at is null and v.visited_at < t.touched_at)
       and not exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = an.base_contact
                          and q.deleted_at is null and q.created_at < t.touched_at)
       and not exists (select 1 from public.payments x where x.org_id = p_org and x.contact_id = an.base_contact
                          and x.kind in ('payment', 'deposit') and x.paid_at < t.touched_at)),
  -- Eligible runs (R1.2), the latest entry first.
  er as materialized (
    select an.base_id, fr.id as run_id, fr.flow_id, f.name_en, f.name_ar, fr.report_group, fr.entered_at,
           (exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = an.base_contact
                       and v.deleted_at is null and v.visited_at < fr.entered_at)
            or exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = an.base_contact
                          and q.deleted_at is null and q.arrived_at < fr.entered_at)) as back,
           row_number() over (partition by an.base_id order by fr.entered_at desc, fr.id) as n
      from an
      cross join k
      join public.flow_runs fr on fr.org_id = p_org and fr.contact_id = an.base_contact
      join public.flows f on f.id = fr.flow_id
     where not an.test_person and not fr.is_test and fr.reached_at is not null
       and fr.report_group in ('new_leads', 'bring_back', 'next_treatment')
       and fr.entered_at <= an.anchor and an.base_at < fr.entered_at + k.flow_win),
  att as materialized (
    select an.base_id,
           case when ad.base_id is not null then 'ads'
                when w.run_id is not null then case when w.back then 'brought_back' else 'flows_new' end end as part,
           case when ad.base_id is not null then 'ad' when w.run_id is not null then 'run' end as source_kind,
           coalesce(ad.touch_id, w.run_id) as source_id,
           coalesce(ad.ad_id, w.flow_id::text) as source_ref,
           coalesce(ad.label, w.name_en) as source_label,
           coalesce(ad.label, w.name_ar) as source_label_ar,
           coalesce((select jsonb_agg(jsonb_build_object('kind', 'run', 'run_id', e.run_id, 'flow_id', e.flow_id,
                                        'name_en', e.name_en, 'name_ar', e.name_ar, 'report_group', e.report_group)
                                      order by e.n)
                       from er e
                      where e.base_id = an.base_id and (ad.base_id is not null or e.n > 1)), '[]'::jsonb) as also
      from an
      left join ad on ad.base_id = an.base_id
      left join er w on w.base_id = an.base_id and w.n = 1)
  select r.id, r.contact_id, r.paid_at, r.kind, r.amount_minor, r.branch_id, att.part, att.source_kind,
         att.source_id, att.source_ref, att.source_label, att.source_label_ar,
         case when att.part is null then '[]'::jsonb else att.also end
    from r
    left join att on att.base_id = r.base_id
$$;
comment on function public.growth_attributed_payments(uuid, date, date) is
  'specs/019 R1-R4, R10: every payment, deposit and refund of the clinic days [from, to] with the part of "Synapse earned you" it counts in (ads, flows_new, brought_back or null), its source and "also". Server only.';

revoke all on function public.growth_attributed_payments(uuid, date, date) from public, anon, authenticated;
grant execute on function public.growth_attributed_payments(uuid, date, date) to service_role;

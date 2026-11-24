-- specs/016 US4 T042: when a clinic changes its temperature thresholds (Settings › Temperature, written by a device
-- through merge_row), its people's engagement and temperature follow at once instead of waiting for growth_nightly.
-- Bounded: at most 5,000 identities and 5,000 people per save, most recently active first; the nightly job finishes
-- a larger clinic the same night. Safe to run again.

create or replace function public._grow_settings_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
begin
  -- Engagement first: "reads but does not answer" and "does not read" count the last N messages.
  for r in
    select i.id from public.channel_identities i
     where i.org_id = new.org_id and i.deleted_at is null
     order by coalesce(i.last_inbound_at, i.last_delivered_at, i.created_at) desc
     limit 5000
  loop
    perform public.set_engagement(r.id);
  end loop;
  for r in
    select i.contact_id, max(coalesce(i.last_inbound_at, i.last_delivered_at, i.created_at)) as at
      from public.channel_identities i
     where i.org_id = new.org_id and i.deleted_at is null and i.contact_id is not null
     group by i.contact_id
     order by at desc
     limit 5000
  loop
    perform public.set_temperature(r.contact_id);
  end loop;
  return null;
end;
$$;

revoke all on function public._grow_settings_changed() from public, anon, authenticated;

drop trigger if exists engagement_settings_recompute on public.engagement_settings;
create trigger engagement_settings_recompute
  after update of hot_reply_minutes, hot_within_days, reads_no_reply_after, does_not_read_after, cold_after_days
  on public.engagement_settings
  for each row
  when ((old.hot_reply_minutes, old.hot_within_days, old.reads_no_reply_after, old.does_not_read_after,
         old.cold_after_days)
        is distinct from
        (new.hot_reply_minutes, new.hot_within_days, new.reads_no_reply_after, new.does_not_read_after,
         new.cold_after_days))
  execute function public._grow_settings_changed();

-- Spec 024 US10 (T063, FR-040): the four urgent-visit keys in the booking policy whitelist. MAIN SESSION: it drops
-- and re-adds the CHECK constraint booking_policy_settings_key_check (DESTRUCTIVE in the sense of the session rules,
-- so it is written but not applied by the agent). Until it runs, the urgent keys resolve to their defaults (off) and
-- `set_booking_policy` for them fails on the old CHECK; everything else works as before. Safe to run again.
--
--   online_urgent        true / false                                      default false
--   online_urgent_item   catalog service (uuid) whose price is the fee     default null (no fee item → not offered)
--   online_urgent_cap    urgent visits per doctor per day, 1–50            default 3
--   online_urgent_hours  {"from": "HH:MM", "to": "HH:MM"} or null (= the doctor's periods today)   default null

alter table public.booking_policy_settings drop constraint if exists booking_policy_settings_key_check;
alter table public.booking_policy_settings add constraint booking_policy_settings_key_check check (key in (
  'policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min', 'follow_up_days', 'queue_rule',
  'walk_ins_between', 'work_mode', 'wait_limit_min', 'estimate_times', 'walk_in_cutoff_min', 'confirm_bookings',
  'attendance_check',
  'online_mode', 'online_pick', 'online_cap', 'online_share_pct', 'online_confirm', 'online_ahead_days',
  'online_min_notice_min', 'online_who', 'online_show_prices', 'online_request_hold', 'online_hold_counts',
  'online_hold_max', 'online_hold_expire_min', 'online_no_show_limit',
  'online_urgent', 'online_urgent_item', 'online_urgent_cap', 'online_urgent_hours'));

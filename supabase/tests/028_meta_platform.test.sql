-- specs/028: comments are stored once (our own ignored), a reply is claimed once, the AI cost arithmetic,
-- the quota verdicts and the AI pausing when a member replies.
begin;
select plan(9);
create temp table fx (k text primary key, v uuid);
insert into auth.users (id, email) values ('a0280000-0000-4000-8000-00000000000a', 'pgtap.028@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic 028', '[{"name":"Main","code":"MP"}]'::jsonb,
  'a0280000-0000-4000-8000-00000000000a', 'Owner', 'pgtap.028');
insert into fx values ('conn', gen_random_uuid());
insert into public.channel_connections (id, org_id, channel, status, page_id)
select (select v from fx where k = 'conn'), (select v from fx where k = 'org'), 'messenger', 'connected', '999028111';

select is(public.meta_comment_ingest((select v from fx where k = 'conn'),
  '[{"platform":"facebook","comment_id":"28_1","from_id":"55","from_name":"Mona","text":"price?","verb":"add"},
    {"platform":"facebook","comment_id":"28_2","from_id":"999028111","text":"our own","verb":"add"}]'), 1,
  'a new comment is stored, our own is ignored');
select is(public.meta_comment_ingest((select v from fx where k = 'conn'),
  '[{"platform":"facebook","comment_id":"28_1","from_id":"55","text":"price?","verb":"add"}]'), 0,
  'the same comment twice is stored once');
insert into fx select 'c', id from public.social_comments where comment_id = '28_1';
select isnt(public.comment_claim((select v from fx where k = 'c'), 'reply'), null, 'the first actor claims the reply');
select is(public.comment_claim((select v from fx where k = 'c'), 'reply'), null, 'a second actor is refused');
select public.comment_done((select v from fx where k = 'c'), '{"kind":"reply","ok":true,"by":"ai","text":"hi","category":"price"}');
select is(public.comment_claim((select v from fx where k = 'c'), 'reply'), null, 'a replied comment is never replied again');

select is((public.ai_agent_run_add(jsonb_build_object('org_id', (select v from fx where k = 'org'), 'kind', 'message',
  'model', 'gemini-3.5-flash-lite', 'tokens_in', 1000000, 'tokens_cached', 500000, 'tokens_out', 100000,
  'billable', true, 'units', 1)) ->> 'cost_usd_micro')::int, 102500, 'cost = uncached in + cached + out, per 1M tokens');

insert into public.ai_agent_quotas (org_id, messages, comments, warn_pct, hard_stop) select v, 2, 10, 50, true from fx where k = 'org';
select is(public.ai_agent_quota((select v from fx where k = 'org')) #>> '{messages,verdict}', 'warn', '1 of 2 at 50% warns');
select public.ai_agent_run_add(jsonb_build_object('org_id', (select v from fx where k = 'org'), 'kind', 'message',
  'model', 'gemini-3.5-flash-lite', 'billable', true, 'units', 1));
select is(public.ai_agent_quota((select v from fx where k = 'org')) #>> '{messages,verdict}', 'stop', '2 of 2 stops');
select is((select count(*)::int from public.channel_errors e where e.org_id = (select v from fx where k = 'org')
  and e.code = 'ai_quota_stopped' and e.resolved_at is null), 1, 'the stop is shown to the clinic once');
select * from finish();
rollback;

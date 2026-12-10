-- Website visitor chat ("Bo") on bondxtech.com: sessions, messages and one settings row.
-- Only Edge Functions with the service role touch these tables (site-chat writes, platform-admin reads and edits).
-- RLS is on and there are NO policies: anon and authenticated can read or write nothing. Additive only.

create table if not exists public.site_chat_sessions (
  id               uuid primary key default gen_random_uuid(),
  visitor_id       text not null check (char_length(visitor_id) between 8 and 64),  -- random id from the browser, not PII
  started_at       timestamptz not null default now(),
  last_message_at  timestamptz not null default now(),
  page_url         text check (page_url is null or char_length(page_url) <= 500),
  locale           text check (locale is null or char_length(locale) <= 20),
  user_agent_family text check (user_agent_family is null or char_length(user_agent_family) <= 40),
  ip_hash          text check (ip_hash is null or char_length(ip_hash) <= 64),      -- salted hash, never the raw IP
  lead_name        text check (lead_name is null or char_length(lead_name) <= 120),
  lead_clinic      text check (lead_clinic is null or char_length(lead_clinic) <= 160),
  lead_contact     text check (lead_contact is null or char_length(lead_contact) <= 160),
  lead_captured_at timestamptz,
  status           text not null default 'open' check (status in ('open', 'lead', 'closed')),
  message_count    integer not null default 0 check (message_count >= 0)
);

create table if not exists public.site_chat_messages (
  id          uuid primary key default gen_random_uuid(),
  session_id  uuid not null references public.site_chat_sessions (id) on delete cascade,
  role        text not null check (role in ('visitor', 'assistant', 'system')),
  content     text not null check (char_length(content) <= 4000),
  created_at  timestamptz not null default now(),
  tokens_in   integer,
  tokens_out  integer
);

create table if not exists public.site_chat_settings (
  id                 smallint primary key default 1 check (id = 1),
  enabled            boolean not null default true,
  system_knowledge   text not null default '' check (char_length(system_knowledge) <= 20000),
  daily_message_cap  integer not null default 500 check (daily_message_cap between 0 and 100000),
  per_session_cap    integer not null default 30 check (per_session_cap between 0 and 1000),
  notify_email       text check (notify_email is null or char_length(notify_email) <= 200),
  updated_at         timestamptz not null default now()
);

alter table public.site_chat_sessions enable row level security;
alter table public.site_chat_messages enable row level security;
alter table public.site_chat_settings enable row level security;
revoke all on table public.site_chat_sessions, public.site_chat_messages, public.site_chat_settings from anon, authenticated;

create index if not exists site_chat_sessions_last_msg_idx on public.site_chat_sessions (last_message_at desc);
create index if not exists site_chat_sessions_leads_idx on public.site_chat_sessions (last_message_at desc) where status = 'lead';
create index if not exists site_chat_sessions_ip_idx on public.site_chat_sessions (ip_hash, last_message_at desc);
create index if not exists site_chat_messages_session_idx on public.site_chat_messages (session_id, created_at);
create index if not exists site_chat_messages_created_idx on public.site_chat_messages (created_at desc);

-- The list the console shows: newest conversation first, with the first thing the visitor said. Service role only.
create or replace function public.site_chat_admin_list(p_leads_only boolean, p_before timestamptz, p_limit integer)
returns table (
  id uuid, started_at timestamptz, last_message_at timestamptz, page_url text, locale text, user_agent_family text,
  lead_name text, lead_clinic text, lead_contact text, lead_captured_at timestamptz, status text, message_count integer,
  first_visitor_line text
)
language sql
stable
security definer
set search_path = ''
as $$
  select s.id, s.started_at, s.last_message_at, s.page_url, s.locale, s.user_agent_family,
         s.lead_name, s.lead_clinic, s.lead_contact, s.lead_captured_at, s.status, s.message_count,
         (select left(m.content, 200) from public.site_chat_messages m
           where m.session_id = s.id and m.role = 'visitor' order by m.created_at limit 1)
    from public.site_chat_sessions s
   where (not coalesce(p_leads_only, false) or s.lead_captured_at is not null)
     and (p_before is null or s.last_message_at < p_before)
   order by s.last_message_at desc
   limit greatest(1, least(coalesce(p_limit, 25), 100));
$$;
revoke all on function public.site_chat_admin_list(boolean, timestamptz, integer) from public, anon, authenticated;
grant execute on function public.site_chat_admin_list(boolean, timestamptz, integer) to service_role;

insert into public.site_chat_settings (id, enabled, system_knowledge, daily_message_cap, per_session_cap)
values (1, true, $kb$
BondX is a clinic growth platform for dental clinics. The company is Bondx LLC, a Wyoming limited liability company, 30 N Gould St, Ste R, Sheridan, WY 82801, USA. Tagline: "Your Growth Is Our Commitment". Its co-founders are Karim Adel Elabasy (product and technology) and Sherif Farag Marwan (growth and marketing). Do not state or guess the founders'' professions, titles or personal background beyond this; if asked, say you only have their roles at BondX.

What it does: one system that holds a patient from the first message to the last visit.
- Unified inbox: WhatsApp, Messenger and Instagram in one screen.
- AI assistant: answers patients and books appointments. It says it is automated, gives no medical advice, and hands the conversation to a human when needed.
- Lead to patient: one record per person, from the first message to the last visit.
- Ads to revenue: connects advertising spend to the revenue actually collected, not just the number of messages.
- Automatic follow-up by treatment stage (recall): for example, after a root canal the crown reminder goes out two weeks later on its own.
- Clinic management: appointments, patient files and x-rays, invoices and instalments, doctor earnings, a clinic website builder. It works offline and syncs when the connection returns.

Offer: no upfront fee. The subscription becomes due only once BondX has recovered its cost in revenue collected within 90 days. There is one plan. WhatsApp message costs are separate. There are no prices to quote here.

How it starts: three steps. 1) The clinic connects WhatsApp and its pages in one click. 2) The BondX team sets up the follow-ups, content and clinic website. 3) The clinic runs the practice and watches the numbers. The best next step for a visitor is to book a demo.

Data and privacy: the clinic owns its data and BondX processes it on the clinic's behalf. BondX never sells data. Messages from Meta channels are used only to reply, book and remind. Patients can ask for their data to be deleted. See the Privacy and Data deletion pages on the website. Privacy and deletion requests go to contact@bondxtech.com.

Contact: contact@bondxtech.com for general questions, demos, sales, privacy and deletion requests. support@bondxtech.com is for clinics that already subscribe. There is no phone number. Existing users sign in with the Log in link on the website (app.bondxtech.com).

Limits: do not quote prices or fees. Do not promise or guarantee results, bookings, revenue or patient numbers. Do not give medical, dental or legal advice. Do not name competitors. Do not invent clients, testimonials or statistics. If something is not in this text, say you do not have that information and offer a demo or contact@bondxtech.com.
$kb$, 500, 30)
on conflict (id) do nothing;

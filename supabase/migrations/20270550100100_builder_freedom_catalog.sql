-- Spec 030 (builder freedom): the catalogue gained two elements — `embed` (any https page in a sandboxed frame) and
-- `table` — so the SQL floor check of page drafts must know them. Non-destructive: two `create or replace`.
-- Generated: `deno run --allow-read sites/build_sql.ts catalog` (test/v2.test.ts keeps it in sync).

create or replace function public._site_node_types()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['section', 'row', 'column', 'heading', 'text', 'image', 'button', 'buttons', 'video', 'icon', 'divider', 'spacer', 'list', 'steps', 'quote', 'counter', 'countdown', 'map', 'social', 'accordion', 'tabs', 'card', 'logos', 'badge', 'menu', 'embed', 'table', 'eyebrow', 'callout', 'services', 'doctors', 'doctor', 'specialties', 'hours', 'branches', 'stats', 'booking', 'form', 'whatsapp', 'call', 'contact', 'testimonials', 'before_after', 'faq', 'offer', 'gallery', 'slideshow', 'code', 'logo', 'insurance', 'qr', 'lang_switch', 'header', 'footer']
$$;

create or replace function public._site_layouts()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select $j${"1":1,"1-1":2,"1-1-1":3,"1-1-1-1":4,"2-1":2,"1-2":2,"3-1":2,"1-3":2,"1-2-1":3,"7-5":2,"5-7":2,"8-4":2,"4-8":2}$j$::jsonb
$$;

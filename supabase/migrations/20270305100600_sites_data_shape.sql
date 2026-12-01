-- Spec 024: WP1 made consistent with WP2's renderer (sites/src/types.ts `SiteData`, sites/src/templates/*.json).
-- Non-destructive (a new column, create or replace, upserts).
--
-- 1. site_templates.theme: the template's default theme (palette, font, corners, style); site_create and
--    site_apply_template copy it into sites.theme.
-- 2. _site_data(org) returns the renderer's SiteData shape: clinic {name: I18n, logo_url, brand {primary, accent}},
--    phone, whatsapp, show_prices, currency, branches [{id, name, address, phone, map_url, hours [{day 0=Sun…6, open,
--    close}]}], doctors [{id, name, title, specialty}], services [{id, name, specialty, price (major units, only when
--    show_prices)}]; every name an I18n map. logo_url stays null (the logo is in the private Supabase bucket
--    `clinic-brand`; `logo_path` is given beside it for a later R2 copy).
-- 3. site_templates re-seeded from sites/src/templates/*.json (the source of truth, T014).

-- 1 ---------------------------------------------------------------------------------------------------------------
alter table public.site_templates add column if not exists theme jsonb not null default '{}'
  check (jsonb_typeof(theme) = 'object');

-- 2 ---------------------------------------------------------------------------------------------------------------
create or replace function public._site_data(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites;
  o public.organizations;
  v_def text;
  v_langs text[];
  v_prices boolean;
  v_today date;
  v_name jsonb;
  v_addr jsonb;
begin
  select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null;
  select * into o from public.organizations x where x.id = p_org;
  if o.id is null then
    return null;
  end if;
  v_def := coalesce(s.default_lang, 'ar');
  v_langs := array[v_def] || coalesce(s.extra_langs, '{}'::text[]);
  v_prices := coalesce((s.settings ->> 'show_prices')::boolean, false);
  v_today := (now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date;
  v_name := jsonb_build_object(v_def, o.name)
            || case when 'en' = any (v_langs) and v_def <> 'en' and nullif(btrim(o.brand ->> 'name_en'), '') is not null
                    then jsonb_build_object('en', btrim(o.brand ->> 'name_en')) else '{}'::jsonb end;
  -- brand.address is a text or a map by language.
  v_addr := case
    when jsonb_typeof(o.brand -> 'address') = 'string' and btrim(o.brand ->> 'address') <> ''
      then jsonb_build_object(v_def, btrim(o.brand ->> 'address'))
    when jsonb_typeof(o.brand -> 'address') = 'object'
      then nullif((select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) from jsonb_each(o.brand -> 'address') e
                   where e.key = any (v_langs) and jsonb_typeof(e.value) = 'string' and btrim(e.value #>> '{}') <> ''),
                  '{}'::jsonb)
  end;
  return jsonb_build_object(
    'clinic', jsonb_build_object(
      'name', v_name,
      'logo_url', null,
      'brand', jsonb_build_object('primary', o.brand ->> 'primary', 'accent', o.brand ->> 'accent')),
    'logo_path', nullif(o.brand ->> 'logo_path', ''),
    'phone', coalesce(nullif(s.settings ->> 'phone', ''), nullif(o.brand ->> 'phone', ''),
                      (select nullif(b.phone, '') from public.branches b
                        where b.org_id = p_org and b.is_active and nullif(b.phone, '') is not null
                        order by b.created_at, b.id limit 1)),
    'whatsapp', nullif(s.settings ->> 'whatsapp', ''),
    'show_prices', v_prices,
    'currency', o.currency,
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', b.id,
               'name', jsonb_build_object(v_def, b.name),
               'address', coalesce(case when nullif(btrim(b.address), '') is not null
                                        then jsonb_build_object(v_def, btrim(b.address)) end,
                                   case when b.rn = 1 then v_addr end),
               'phone', nullif(b.phone, ''),
               'map_url', null,
               'hours', coalesce((
                 select jsonb_agg(jsonb_build_object('day', h.weekday % 7, 'open', h.f, 'close', h.t)
                                  order by h.weekday % 7)
                 from (select p.weekday, min(p.starts) f, max(p.ends) t
                       from public.doctor_periods p
                       join public.doctor_schedules sc on sc.id = p.schedule_id and sc.deleted_at is null
                        and sc.valid_from <= v_today and (sc.valid_to is null or sc.valid_to >= v_today)
                       join public.doctors d on d.id = p.doctor_id and d.org_id = p_org and d.is_active
                        and d.deleted_at is null and d.shown_online
                       where p.org_id = p_org and p.branch_id = b.id and p.deleted_at is null
                       group by p.weekday) h), '[]'::jsonb))
             order by b.rn)
      from (select x.*, row_number() over (order by x.created_at, x.id) rn
            from public.branches x where x.org_id = p_org and x.is_active) b), '[]'::jsonb),
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id,
               'name', public._site_lang_map(v_def, v_langs, d.name, d.name_i18n),
               'title', case when nullif(btrim(d.title), '') is not null then jsonb_build_object(v_def, btrim(d.title)) end,
               'specialty', case when dp.id is not null then public._site_lang_map(v_def, v_langs, dp.name, dp.name_i18n) end)
             order by d.name, d.id)
      from public.doctors d
      left join public.departments dp on dp.id = d.department_id and dp.deleted_at is null
      where d.org_id = p_org and d.is_active and d.deleted_at is null and d.shown_online), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', c.id,
               'name', public._site_lang_map(v_def, v_langs, c.name, c.name_i18n),
               'specialty', case when dp.id is not null then public._site_lang_map(v_def, v_langs, dp.name, dp.name_i18n) end,
               'price', case when v_prices and c.default_price_minor is not null
                             then round(c.default_price_minor / 100.0, 2) end)
             order by c.name, c.id)
      from public.catalog_items c
      left join public.departments dp on dp.id = c.department_id and dp.deleted_at is null
      where c.org_id = p_org and c.is_active and c.deleted_at is null and c.shown_online
        and c.kind in ('service', 'course')), '[]'::jsonb));
end;
$$;
revoke all on function public._site_data(uuid) from public, anon, authenticated;

-- 1 (cont.): the template's theme goes into the site ---------------------------------------------------------------
create or replace function public.site_create(p_org uuid, p_subdomain text, p_template text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_site uuid := gen_random_uuid();
  t public.site_templates;
  v_member uuid;
  e jsonb;
  i int := 0;
begin
  if p_org is null or (select auth.uid()) is null or not public.has_permission(p_org, 'sites.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(p_org);
  perform pg_advisory_xact_lock(hashtext('site_create'));
  if exists (select 1 from public.sites s where s.org_id = p_org and s.deleted_at is null) then
    raise exception 'site_exists' using errcode = 'P0001';
  end if;
  select * into t from public.site_templates x where x.key = p_template and x.is_active;
  if t.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_name := public._site_check_subdomain(p_subdomain, null);
  insert into public.sites (id, org_id, subdomain, template_key, theme, created_by)
  values (v_site, p_org, v_name, t.key, t.theme, v_member);
  for e in select * from jsonb_array_elements(t.pages) loop
    insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
    values (p_org, v_site, e ->> 'kind', coalesce(e ->> 'slug', ''), coalesce(e -> 'title', '{}'::jsonb), i,
            coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), v_member);
    i := i + 1;
  end loop;
  perform public._site_audit(p_org, v_site, 'created', jsonb_build_object('subdomain', v_name, 'template', t.key));
  return v_site;
end;
$$;

create or replace function public.site_apply_template(p_org uuid, p_template text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  t public.site_templates;
  v_member uuid := public.my_member_id(p_org);
  e jsonb;
  i int := 0;
begin
  select * into t from public.site_templates x where x.key = p_template and x.is_active;
  if t.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  update public.site_pages p set deleted_at = now()
   where p.site_id = s.id and p.deleted_at is null
     and not exists (select 1 from jsonb_array_elements(t.pages) x where coalesce(x ->> 'slug', '') = p.slug);
  for e in select * from jsonb_array_elements(t.pages) loop
    update public.site_pages p
       set kind = e ->> 'kind', title = coalesce(e -> 'title', '{}'::jsonb), position = i,
           draft = coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), draft_at = now(), draft_by = v_member
     where p.site_id = s.id and p.deleted_at is null and p.slug = coalesce(e ->> 'slug', '');
    if not found then
      insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
      values (p_org, s.id, e ->> 'kind', coalesce(e ->> 'slug', ''), coalesce(e -> 'title', '{}'::jsonb), i,
              coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), v_member);
    end if;
    i := i + 1;
  end loop;
  update public.sites set template_key = t.key, theme = t.theme, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'template_applied',
                             jsonb_build_object('before', s.template_key, 'after', t.key));
end;
$$;

-- 3 ---------------------------------------------------------------------------------------------------------------
insert into public.site_templates (key, name, kind, vertical, position, theme, pages) values
  ('general', $tpl${"ar":"عيادة عامة","en":"General clinic"}$tpl$::jsonb, 'clinic', null, 1, $tpl${"palette":"teal","font":"sans","corners":"soft","style":"classic"}$tpl$::jsonb,
   $tpl$[{"slug":"","kind":"home","title":{"ar":"الرئيسية","en":"Home"},"draft":{"v":1,"sections":[{"id":"s1","type":"hero","version":1,"content":{"title":{"ar":"رعاية طبية تثق بها في {clinic}","en":"Care you can trust at {clinic}"},"subtitle":{"ar":"أطباء متخصصون ومواعيد واضحة. اطلب موعدك في دقيقة، وسنتصل بك لتأكيده.","en":"Specialist doctors and clear hours. Request a visit in a minute and we call you to confirm it."},"button":"form","button_label":{"ar":"اطلب موعدًا","en":"Request a visit"}}},{"id":"s2","type":"text","version":1,"content":{"title":{"ar":"عن العيادة","en":"About us"},"body":{"ar":"في {clinic} نهتم بأن تفهم حالتك وخطة علاجك قبل أي خطوة. نستقبلك في موعدك، ونشرح لك بهدوء، ونتابع معك بعد الزيارة.","en":"At {clinic} we make sure you understand your condition and your plan before any step. We see you on time, explain calmly and follow up after your visit."}}},{"id":"s3","type":"services","version":1,"content":{"title":{"ar":"خدماتنا","en":"Our services"},"intro":{"ar":"كل ما نقدمه في مكان واحد.","en":"Everything we offer, in one place."},"items":"all","group_by_specialty":true}},{"id":"s4","type":"doctors","version":1,"content":{"title":{"ar":"أطباؤنا","en":"Our doctors"},"items":"all"}},{"id":"s5","type":"hours","version":1,"content":{"title":{"ar":"المواعيد والفروع","en":"Hours and branches"},"show_map_link":true}},{"id":"s6","type":"faq","version":1,"content":{"title":{"ar":"أسئلة شائعة","en":"Common questions"},"items":[{"question":{"ar":"هل أحتاج إلى موعد مسبق؟","en":"Do I need an appointment?"},"answer":{"ar":"نفضّل الموعد المسبق حتى لا تنتظر. أرسل الطلب من النموذج وسنتصل بك لتحديد الوقت.","en":"We prefer appointments so you do not wait. Send the form and we will call you to set a time."}},{"question":{"ar":"كيف أعرف موعدي؟","en":"How do I know my time?"},"answer":{"ar":"بعد إرسال الطلب تتصل بك العيادة أو تراسلك على واتساب لتأكيد اليوم والساعة.","en":"After you send the request, the clinic calls you or writes on WhatsApp to confirm the day and time."}},{"question":{"ar":"هل يمكنني تغيير الموعد؟","en":"Can I change my visit?"},"answer":{"ar":"نعم، اتصل بنا قبل الموعد بوقت كافٍ وسنرتب لك موعدًا آخر.","en":"Yes. Call us early enough and we will find you another time."}},{"question":{"ar":"ماذا أحضر معي؟","en":"What should I bring?"},"answer":{"ar":"بطاقة الهوية وأي تحاليل أو أشعة أو أدوية سابقة إن وجدت.","en":"Your ID and any previous tests, scans or medicines, if you have them."}}]}},{"id":"s7","type":"form","version":1,"content":{"title":{"ar":"اطلب موعدًا","en":"Request a visit"},"intro":{"ar":"اكتب اسمك ورقمك، وسنتصل بك لتأكيد الموعد.","en":"Leave your name and number and we will call you to confirm."},"ask_doctor":true,"ask_service":true,"ask_day":true,"button":{"ar":"إرسال الطلب","en":"Send request"},"consent":"consent.v1"}},{"id":"s8","type":"contact","version":1,"content":{"title":{"ar":"نحن في خدمتك","en":"We are here to help"},"call":true,"directions":true}},{"id":"s9","type":"footer","version":1,"content":{"text":{"ar":"نستقبلكم بمواعيد مسبقة، ونرد على الطلبات في أوقات العمل.","en":"Visits by appointment. We answer requests during opening hours."}}}]}},{"slug":"privacy","kind":"page","title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"draft":{"v":1,"sections":[{"id":"p1","type":"text","version":1,"content":{"title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"body":{"ar":"تحترم {clinic} خصوصيتك. نجمع من هذا الموقع فقط ما تكتبه في نموذج الطلب: الاسم ورقم الهاتف، ومعهما الطبيب أو الخدمة أو اليوم والملاحظة إن اخترت كتابتها.\n\nنستخدم هذه البيانات للتواصل معك بخصوص طلبك فقط، ولا نبيعها ولا نشاركها مع أي جهة إعلانية. لا يطلب الموقع أي معلومات طبية.\n\nيحتفظ النظام بعنوان الاتصال الخاص بجهازك في صورة مشفّرة لمدة لا تزيد على ثلاثين يومًا لحماية النموذج من الإساءة، ثم يُحذف.\n\nلتعديل بياناتك أو حذفها اتصل بنا على {phone}.","en":"{clinic} respects your privacy. This site collects only what you type in the request form: your name and phone number, and the doctor, service, day or note if you choose to add them.\n\nWe use this data only to contact you about your request. We do not sell it or share it with advertisers. The site never asks for medical information.\n\nTo protect the form from abuse, a scrambled form of your connection address is kept for at most thirty days and then deleted.\n\nTo change or delete your data, call us on {phone}."}}},{"id":"p2","type":"footer","version":1,"content":{"text":{"ar":"نستقبلكم بمواعيد مسبقة، ونرد على الطلبات في أوقات العمل.","en":"Visits by appointment. We answer requests during opening hours."}}}]}}]$tpl$::jsonb),
  ('dental', $tpl${"ar":"عيادة أسنان","en":"Dental clinic"}$tpl$::jsonb, 'clinic', 'dental', 2, $tpl${"palette":"blue","font":"rounded","corners":"round","style":"bold"}$tpl$::jsonb,
   $tpl$[{"slug":"","kind":"home","title":{"ar":"الرئيسية","en":"Home"},"draft":{"v":1,"sections":[{"id":"s1","type":"hero","version":1,"content":{"title":{"ar":"ابتسامتك تبدأ من هنا","en":"Your smile starts here"},"subtitle":{"ar":"علاج أسنان بلا خوف في {clinic}: فحص دقيق، خطة واضحة، وسعر تعرفه قبل البدء.","en":"Calm dental care at {clinic}: a careful check-up, a clear plan and a price you know before we start."},"button":"form","button_label":{"ar":"احجز فحصك","en":"Book a check-up"}}},{"id":"s2","type":"services","version":1,"content":{"title":{"ar":"علاجات الأسنان","en":"Dental treatments"},"intro":{"ar":"من التنظيف الدوري إلى الزراعة والتقويم.","en":"From regular cleaning to implants and braces."},"items":"all","group_by_specialty":false}},{"id":"s3","type":"text","version":1,"content":{"title":{"ar":"زيارتك الأولى","en":"Your first visit"},"body":{"ar":"نبدأ بفحص كامل وصورة للأسنان عند الحاجة.\n\nثم نشرح لك الخيارات والتكلفة والمدة، وتختار ما يناسبك دون ضغط.\n\nوبعد العلاج نتابع معك حتى تطمئن.","en":"We start with a full check-up and an X-ray when needed.\n\nThen we explain the options, the cost and the time, and you choose with no pressure.\n\nAfter treatment we follow up until you are comfortable."}},"settings":{"desktop":{"align":"center"}}},{"id":"s4","type":"doctors","version":1,"content":{"title":{"ar":"فريق الأطباء","en":"Meet the dentists"},"items":"all"}},{"id":"s5","type":"faq","version":1,"content":{"title":{"ar":"أسئلة عن علاج الأسنان","en":"Questions about dental care"},"items":[{"question":{"ar":"هل العلاج مؤلم؟","en":"Does treatment hurt?"},"answer":{"ar":"نستخدم التخدير الموضعي عند الحاجة، ونتوقف متى طلبت ذلك. معظم المرضى يشعرون براحة أكثر مما توقعوا.","en":"We use local anaesthetic when needed and stop whenever you ask. Most patients find it easier than they expected."}},{"question":{"ar":"كم مرة أحتاج إلى تنظيف الأسنان؟","en":"How often should I have a cleaning?"},"answer":{"ar":"مرة كل ستة أشهر لمعظم الناس، أو كما يرى طبيبك.","en":"Every six months for most people, or as your dentist advises."}},{"question":{"ar":"هل أعرف التكلفة قبل البدء؟","en":"Will I know the cost first?"},"answer":{"ar":"نعم، تعرف الخطة والتكلفة بعد الفحص وقبل أي علاج.","en":"Yes. You get the plan and the cost after the check-up, before any treatment."}},{"question":{"ar":"هل تستقبلون الأطفال؟","en":"Do you see children?"},"answer":{"ar":"نعم، ونهتم بأن تكون الزيارة الأولى للطفل هادئة ومريحة.","en":"Yes, and we make a child's first visit calm and friendly."}}]}},{"id":"s6","type":"hours","version":1,"content":{"title":{"ar":"المواعيد والفروع","en":"Hours and branches"},"show_map_link":true}},{"id":"s7","type":"form","version":1,"content":{"title":{"ar":"احجز فحصك","en":"Book a check-up"},"intro":{"ar":"اختر الخدمة واليوم المناسب، وسنتصل بك لتأكيد الموعد.","en":"Pick a service and a day, and we will call you to confirm."},"ask_doctor":true,"ask_service":true,"ask_day":true,"button":{"ar":"أرسل الطلب","en":"Send request"},"consent":"consent.v1"}},{"id":"s8","type":"whatsapp","version":1,"content":{"title":{"ar":"سؤال سريع؟ راسلنا على واتساب","en":"A quick question? Message us on WhatsApp"},"label":{"ar":"راسلنا الآن","en":"Message us"},"text":{"ar":"مرحبًا، أريد الاستفسار عن موعد.","en":"Hello, I would like to ask about a visit."}}},{"id":"s9","type":"footer","version":1,"content":{"text":{"ar":"عيادة أسنان بمواعيد مسبقة. التعقيم والراحة أولًا.","en":"Dental care by appointment. Sterile, calm and on time."}}}]}},{"slug":"privacy","kind":"page","title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"draft":{"v":1,"sections":[{"id":"p1","type":"text","version":1,"content":{"title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"body":{"ar":"تحترم {clinic} خصوصيتك. نجمع من هذا الموقع فقط ما تكتبه في نموذج الطلب: الاسم ورقم الهاتف، ومعهما الطبيب أو الخدمة أو اليوم والملاحظة إن اخترت كتابتها.\n\nنستخدم هذه البيانات للتواصل معك بخصوص طلبك فقط، ولا نبيعها ولا نشاركها مع أي جهة إعلانية. لا يطلب الموقع أي معلومات طبية.\n\nيحتفظ النظام بعنوان الاتصال الخاص بجهازك في صورة مشفّرة لمدة لا تزيد على ثلاثين يومًا لحماية النموذج من الإساءة، ثم يُحذف.\n\nلتعديل بياناتك أو حذفها اتصل بنا على {phone}.","en":"{clinic} respects your privacy. This site collects only what you type in the request form: your name and phone number, and the doctor, service, day or note if you choose to add them.\n\nWe use this data only to contact you about your request. We do not sell it or share it with advertisers. The site never asks for medical information.\n\nTo protect the form from abuse, a scrambled form of your connection address is kept for at most thirty days and then deleted.\n\nTo change or delete your data, call us on {phone}."}}},{"id":"p2","type":"footer","version":1,"content":{"text":{"ar":"عيادة أسنان بمواعيد مسبقة. التعقيم والراحة أولًا.","en":"Dental care by appointment. Sterile, calm and on time."}}}]}}]$tpl$::jsonb),
  ('landing_offer', $tpl${"ar":"صفحة عرض","en":"Offer landing page"}$tpl$::jsonb, 'landing', null, 3, $tpl${"palette":"coral","font":"serif","corners":"square","style":"landing"}$tpl$::jsonb,
   $tpl$[{"slug":"","kind":"landing","title":{"ar":"عرض خاص","en":"Special offer"},"draft":{"v":1,"sections":[{"id":"s1","type":"hero","version":1,"content":{"title":{"ar":"زيارتك الأولى في {clinic} بسعر خاص","en":"Your first visit at {clinic}, at a special price"},"subtitle":{"ar":"احجز الآن واحصل على كشف وخطة علاج واضحة. الأماكن محدودة كل يوم.","en":"Book now for a check-up and a clear treatment plan. Places are limited each day."},"button":"form","button_label":{"ar":"احجز مكانك","en":"Claim your place"}}},{"id":"s2","type":"offer","version":1,"content":{"title":{"ar":"خصم ٢٠٪ على الكشف الأول","en":"20% off your first visit"},"body":{"ar":"للمرضى الجدد عند الحجز من هذه الصفحة. نتصل بك لتأكيد الموعد خلال ساعات العمل.","en":"For new patients who book from this page. We call you to confirm during opening hours."},"note":{"ar":"لا يُجمع مع عروض أخرى.","en":"Cannot be combined with other offers."}}},{"id":"s3","type":"form","version":1,"content":{"title":{"ar":"احجز مكانك الآن","en":"Claim your place now"},"intro":{"ar":"اسمك ورقمك فقط، والباقي علينا.","en":"Just your name and number. We do the rest."},"ask_doctor":false,"ask_service":true,"ask_day":true,"button":{"ar":"احجز الآن","en":"Book now"},"consent":"consent.v1"}},{"id":"s4","type":"services","version":1,"content":{"title":{"ar":"ما الذي نقدمه","en":"What we offer"},"items":"all","group_by_specialty":false},"settings":{"mobile":{"hidden":true}}},{"id":"s5","type":"doctors","version":1,"content":{"title":{"ar":"من سيستقبلك","en":"Who will see you"},"items":"all"}},{"id":"s6","type":"faq","version":1,"content":{"title":{"ar":"قبل أن تحجز","en":"Before you book"},"items":[{"question":{"ar":"من يستحق العرض؟","en":"Who can use the offer?"},"answer":{"ar":"كل مريض جديد يحجز من هذه الصفحة.","en":"Every new patient who books from this page."}},{"question":{"ar":"متى سأعرف موعدي؟","en":"When will I know my time?"},"answer":{"ar":"نتصل بك خلال ساعات العمل لتأكيد اليوم والساعة.","en":"We call you during opening hours to confirm the day and time."}},{"question":{"ar":"هل أدفع شيئًا الآن؟","en":"Do I pay anything now?"},"answer":{"ar":"لا، الدفع في العيادة يوم الزيارة.","en":"No. You pay at the clinic on the day of your visit."}}]}},{"id":"s7","type":"whatsapp","version":1,"content":{"title":{"ar":"تفضّل واتساب؟","en":"Prefer WhatsApp?"},"label":{"ar":"احجز عبر واتساب","en":"Book on WhatsApp"},"text":{"ar":"مرحبًا، أريد حجز العرض.","en":"Hello, I would like to book the offer."}}},{"id":"s8","type":"hours","version":1,"content":{"title":{"ar":"أين نحن","en":"Where to find us"},"show_map_link":true}},{"id":"s9","type":"footer","version":1,"content":{"text":{"ar":"العرض لفترة محدودة ويخضع لتقييم الطبيب.","en":"Limited-time offer, subject to the doctor's assessment."}}}]}},{"slug":"privacy","kind":"page","title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"draft":{"v":1,"sections":[{"id":"p1","type":"text","version":1,"content":{"title":{"ar":"سياسة الخصوصية","en":"Privacy policy"},"body":{"ar":"تحترم {clinic} خصوصيتك. نجمع من هذا الموقع فقط ما تكتبه في نموذج الطلب: الاسم ورقم الهاتف، ومعهما الطبيب أو الخدمة أو اليوم والملاحظة إن اخترت كتابتها.\n\nنستخدم هذه البيانات للتواصل معك بخصوص طلبك فقط، ولا نبيعها ولا نشاركها مع أي جهة إعلانية. لا يطلب الموقع أي معلومات طبية.\n\nيحتفظ النظام بعنوان الاتصال الخاص بجهازك في صورة مشفّرة لمدة لا تزيد على ثلاثين يومًا لحماية النموذج من الإساءة، ثم يُحذف.\n\nلتعديل بياناتك أو حذفها اتصل بنا على {phone}.","en":"{clinic} respects your privacy. This site collects only what you type in the request form: your name and phone number, and the doctor, service, day or note if you choose to add them.\n\nWe use this data only to contact you about your request. We do not sell it or share it with advertisers. The site never asks for medical information.\n\nTo protect the form from abuse, a scrambled form of your connection address is kept for at most thirty days and then deleted.\n\nTo change or delete your data, call us on {phone}."}}},{"id":"p2","type":"footer","version":1,"content":{"text":{"ar":"العرض لفترة محدودة ويخضع لتقييم الطبيب.","en":"Limited-time offer, subject to the doctor's assessment."}}}]}}]$tpl$::jsonb)
on conflict (key) do update
  set name = excluded.name, kind = excluded.kind, vertical = excluded.vertical, position = excluded.position,
      theme = excluded.theme, pages = excluded.pages, updated_at = now();

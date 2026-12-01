-- Spec 024 US9 (T060): the three templates offer online booking. Their request-form section becomes a `booking`
-- section (which holds the same request form as its fallback), as in sites/src/templates/*.json (the source of
-- truth). Only that section of the home page is replaced, and only while it is still the template's form section.
-- Sites already made keep their pages: the owner adds the section in the editor or applies the template again.
-- Non-destructive.

update public.site_templates
   set pages = jsonb_set(pages, '{0,draft,sections,6}', $sec${"id":"s7","type":"booking","version":1,"content":{"title":{"ar":"احجز موعدك","en":"Book a visit"},"intro":{"ar":"اختر الطبيب واليوم، ثم اكتب اسمك ورقمك.","en":"Pick a doctor and a day, then leave your name and number."},"button":{"ar":"إرسال الطلب","en":"Send request"},"consent":"consent.v1","items":"all"}}$sec$::jsonb), updated_at = now()
 where key = 'general' and pages #>> '{0,draft,sections,6,type}' = 'form'
   and pages #>> '{0,draft,sections,6,id}' = 's7';

update public.site_templates
   set pages = jsonb_set(pages, '{0,draft,sections,6}', $sec${"id":"s7","type":"booking","version":1,"content":{"title":{"ar":"احجز فحصك","en":"Book a check-up"},"intro":{"ar":"اختر الخدمة واليوم المناسب، وسنتصل بك لتأكيد الموعد.","en":"Pick a service and a day, and we will call you to confirm."},"button":{"ar":"أرسل الطلب","en":"Send request"},"consent":"consent.v1","items":"all"}}$sec$::jsonb), updated_at = now()
 where key = 'dental' and pages #>> '{0,draft,sections,6,type}' = 'form'
   and pages #>> '{0,draft,sections,6,id}' = 's7';

update public.site_templates
   set pages = jsonb_set(pages, '{0,draft,sections,2}', $sec${"id":"s3","type":"booking","version":1,"content":{"title":{"ar":"احجز مكانك الآن","en":"Claim your place now"},"intro":{"ar":"اسمك ورقمك فقط، والباقي علينا.","en":"Just your name and number. We do the rest."},"button":{"ar":"احجز الآن","en":"Book now"},"consent":"consent.v1","items":"all"}}$sec$::jsonb), updated_at = now()
 where key = 'landing_offer' and pages #>> '{0,draft,sections,2,type}' = 'form'
   and pages #>> '{0,draft,sections,2,id}' = 's3';

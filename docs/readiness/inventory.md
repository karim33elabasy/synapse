# جرد الـFeatures — SYNAPSE (المرحلة 0)

> اتعمل من الكود ومن قاعدة بيانات المشروع `cusbnavrvygblecvqlcj` يوم 2026-12-06 (فرع `claude/magical-bohr-1puzrr`). الأولويات **مقترحة** ومحتاجة تأكيد من صاحب المشروع. النسخة اللي بتتقري بالآلة: `docs/readiness/inventory.json`.

## الأرقام بسرعة

| البند | العدد |
| --- | --- |
| Features | 27 |
| Routes في `AppRoutes` | 76 |
| كلاسات `*Screen` | 68 |
| جداول `public` | 157 |
| دوال SQL في `public` | 633 |
| Edge Functions منشورة (= اللي في الريبو) | 12 |
| Cron jobs | 7 |
| ملفات pgTAP | 58 |
| ملفات Dart tests | 319 |
| ملفات migrations | 337 |
| migrations متطبقة | 451 |

توزيع الأولويات المقترح: **P0**: 13، **P1**: 9، **P2**: 5

ملاحظة عامة عن الأدوار: الأدوار الحقيقية في السيستم (من `role_templates()`) هي `owner`, `branch_manager`, `receptionist`, `accountant`, `cashier`, `doctor`, `room_assistant`، وصاحب المنصة `platform admin`، وزائر الموقع (مريض) من غير حساب.

## جدول الـFeatures

| # | Feature | الأدوار | أولوية مقترحة | السبب | اختبارات موجودة |
| --- | --- | --- | --- | --- | --- |
| 1 | **الدخول والجلسات وقفل الـPIN** (`auth_session`) | كل الأدوار | P0 | من غير دخول أو فتح القفل محدش يشتغل | pgTAP 5، Dart 20، أخرى 1 |
| 2 | **تسجيل الأجهزة وإدارتها** (`devices`) | owner, branch_manager (devices.manage/register) | P0 | كل PC لازم يتسجل قبل ما يزامن | pgTAP 3، Dart 1 |
| 3 | **المزامنة offline-first (PowerSync + merge_row)** (`sync`) | كل الأدوار (في الخلفية) | P0 | كل الكتابة بتعدي من الرفع ده؛ لو وقف الداتا مبتوصلش السيرفر | pgTAP 2، Dart 13، أخرى 1 |
| 4 | **الأدوار والصلاحيات والموافقات والمراجعة** (`roles_approvals`) | owner (roles.edit, admin.approve_requests), branch_manager | P0 | الصلاحيات على السيرفر هي خط الدفاع الوحيد؛ خطأ فيها = تسريب أو منع شغل | pgTAP 3، Dart 8 |
| 5 | **الموظفين (إضافة، تعطيل، تغيير دور، باسورد)** (`staff`) | owner (staff.manage) | P1 | بيتعمل مرة في الإعداد ومع كل موظف جديد | pgTAP 1، Dart 14 |
| 6 | **الرخصة والاشتراك (قراءة فقط عند الانتهاء)** (`licence`) | owner؛ والكل بيتأثر | P0 | لو حالة الرخصة اتحسبت غلط العيادة كلها تتقفل على القراءة | pgTAP 1، Dart 13 |
| 7 | **المرضى (تسجيل، بحث، ملف، دمج، تنبيهات، دافعين)** (`patients`) | reception, owner, doctor (عرض), room_assistant, cashier (عرض) | P0 | أول خطوة في أي زيارة | pgTAP 6، Dart 19 |
| 8 | **التخصصات والخدمات والأسعار** (`catalog`) | owner (catalog.manage), branch_manager (price_edit) | P0 | الفاتورة بتاخد السعر من هنا | pgTAP 1، Dart 12 |
| 9 | **الدكاترة والجداول والفترات** (`doctors`) | owner (doctors.manage), reception (عرض) | P0 | الحجز مبني على جدول الدكتور | pgTAP 3، Dart 10 |
| 10 | **الحجز والمواعيد والتقويم وسياسات الحجز والتعارضات** (`booking`) | reception (appointments.manage), owner, branch_manager (booking.settings, overbook) | P0 | قلب شغل الريسبشن | pgTAP 6، Dart 28 |
| 11 | **غياب الدكتور وحالة يومه والتغطية** (`doctor_day`) | reception/owner (doctors.absence) | P1 | بيأثر على مواعيد اليوم لكن ليه بديل يدوي | pgTAP 2، Dart 12 |
| 12 | **الطابور وغرفة الكشف والنداء الصوتي** (`queue_room`) | reception (queue.manage), doctor (room.use), room_assistant | P0 | تنظيم دخول المرضى للدكتور يوميًا | pgTAP 0، Dart 19 |
| 13 | **شاشة "اليوم" للريسبشن (Do now، مهام، رسائل يدوية)** (`desk`) | reception, owner | P1 | نقطة البداية اليومية لكن كل حاجة ليها شاشة بديلة | pgTAP 1، Dart 18 |
| 14 | **الزيارة وتسجيل الإجراءات** (`visits`) | doctor (visits.record), room_assistant, reception | P0 | من غير زيارة مفيش فاتورة ولا أجر دكتور | pgTAP 1، Dart 4 |
| 15 | **الفواتير والتحصيل والمرتجع والإلغاء والخصومات** (`billing`) | reception/cashier (billing.collect), owner (void/refund/review) | P0 | الفلوس؛ أي غلط = خطأ High | pgTAP 3، Dart 5 |
| 16 | **الخزنة واليوم المالي والتقفيل والتحويلات** (`cash`) | cashier/reception (cash.manage), accountant/owner (cash.oversee, cash_in) | P0 | تقفيل اليوم والفلوس اللي في الدرج | pgTAP 1، Dart 3 |
| 17 | **المصروفات وفئاتها وقوالبها وصور الفواتير** (`expenses`) | reception (expenses.record), accountant/owner (manage) | P1 | مهمة للحسابات لكن العيادة مش هتقف | pgTAP 2، Dart 3 |
| 18 | **أجر الدكاترة (خطط، نسب، أوامر صرف)** (`doctor_pay`) | owner/accountant (doctors.pay_orders, doctors.manage) | P1 | بيتحسب آخر الشهر، والغلط فيه = High لكن مش بيوقف اليوم | pgTAP 2، Dart 5 |
| 19 | **التقارير والتصدير وسجل المراجعة** (`reports`) | owner, accountant, branch_manager (reports.view/export, admin.view_audit_log) | P1 | للإدارة؛ أرقام غلط = High | pgTAP 0، Dart 5 |
| 20 | **معالج الإعداد والإعدادات العامة والدليل** (`setup_settings`) | owner (settings.clinic) | P1 | مرة واحدة لكل عيادة | pgTAP 3، Dart 21 |
| 21 | **محرك النمو: القواعد والـFlows ورسائل واتساب والتذكيرات والتقييم بالـAI** (`growth_engine`) | owner (automation.manage/view), reception (inbox) | P2 | تسويق ومتابعة؛ لو وقف العيادة بتكمل (إلا لو التذكيرات معتمدة عليه → P1) | pgTAP 2، Dart 12، أخرى 2 |
| 22 | **صندوق رسائل Meta (واتساب/ماسنجر/إنستجرام) والـLeads** (`inbox_leads`) | reception/owner (inbox.view/reply) | P2 | قناة تواصل؛ ليها بديل (الموبايل) | pgTAP 2، Dart 8، أخرى 1 |
| 23 | **الإعلانات: ربط حساب Meta، الصرف، تقرير "من الإعلان للفلوس"، إرسال النتائج لـMeta** (`ads`) | owner (reports.money_ads) | P2 | تقارير تسويق | pgTAP 3، Dart 10، أخرى 3 |
| 24 | **مواقع العيادات (Worker) والمحرر والنشر والـQR والتقارير** (`sites`) | owner (sites.edit/publish/custom_code), زوار الموقع | P2 | واجهة تسويقية؛ العيادة بتشتغل من غيرها | pgTAP 9، Dart 4، أخرى 3 |
| 25 | **الحجز أونلاين من الموقع وفورمات التواصل** (`online_booking`) | زائر الموقع (مريض)، reception يأكد الطلب | P1 | مريض حقيقي بيحجز؛ لو وقع بيضيع حجز أو يتكرر | pgTAP 2، Dart 19، أخرى 1 |
| 26 | **كونسول إدارة المنصة (Synapse team): العيادات، الرخص، واتساب، القوالب، الـAI** (`platform_admin`) | platform admin فقط | P1 | لإنشاء العيادات والرخص؛ مش بيمس اليوم العادي | pgTAP 2، Dart 0 |
| 27 | **معرض المطورين (Gallery) + بيانات تجريبية + اختبار الصوت** (`dev_gallery`) | ظاهر لكل الأدوار في الـrail | P2 | أداة تطوير مش feature؛ لازم تختفي من نسخة الإطلاق | pgTAP 0، Dart 3 |

## تفاصيل كل Feature

### 1. الدخول والجلسات وقفل الـPIN — P0

- **الكود:** `lib/features/sign_in`, `lib/core/auth`
- **الشاشات/Routes:** `/welcome`, `/welcome/register-pc`, `/read-only`
- **الجداول (RLS/عدد الـpolicies):** `members` (RLS/1), `member_devices` (RLS/0), `auth_throttle` (RLS/0), `auth_password_state` (RLS/0), `revoked_sessions` (RLS/0), `security_events` (RLS/2)
- **RPCs بيناديها الكود:** `clear_must_change_password`, `enroll_member_device`, `member_sign_in_locks`, `my_pin_hash`, `permission_catalogue`, `register_device`, `revoke_member_device`, `set_idle_lock_minutes`, `set_my_pin`, `sign_in_lookup`, `sign_in_peppered`, `sign_in_record`, `unlock_member_sign_in`
- **Edge Functions:** `staff-sign-in`
- **Cron:** `end-revoked-device-sessions`
- **الاختبارات:** pgTAP: `pin.test.sql`, `pin_private.test.sql`, `sign_in_security.test.sql`, `register_device.test.sql`, `revoke_member_device.test.sql`؛ Dart: 20 ملف في `test/features/sign_in`, `test/core/auth`؛ أخرى: supabase/functions/_shared/staff_sign_in_test.ts

### 2. تسجيل الأجهزة وإدارتها — P0

- **الكود:** `lib/features/devices`
- **الشاشات/Routes:** `/settings/devices`, `/settings/this-pc`
- **الجداول (RLS/عدد الـpolicies):** `devices` (RLS/1), `member_devices` (RLS/0), `device_audit` (RLS/0), `device_clock_marks` (RLS/0)
- **RPCs بيناديها الكود:** `list_devices`, `rename_device`, `revoke_device`
- **الاختبارات:** pgTAP: `devices_manage.test.sql`, `register_device.test.sql`, `clock_flags.test.sql`؛ Dart: 1 ملف في `test/features/devices`

### 3. المزامنة offline-first (PowerSync + merge_row) — P0

- **الكود:** `lib/core/sync`, `lib/core/db`, `lib/features/sync_issues`
- **الشاشات/Routes:** `/sync/attention`
- **الجداول (RLS/عدد الـpolicies):** `events` (RLS/2), `audit_log` (RLS/1)
- **RPCs بيناديها الكود:** `clinic_exists`, `copy_flags_to_tags`, `device_heartbeat`, `link_lead`, `mark_manual_message`, `merge_contact`, `merge_contacts`, `merge_row`, `my_pin_hash`, `record_doctor_earnings`, `record_doctor_money`, `record_expense`, `record_manual_message`, `record_money`, `seed_patient_flags`, `server_now`, `set_booking_policy`, `tag_contact`, `untag_contact`, `untag_contact_row`
- **الاختبارات:** pgTAP: `every_synced_table_has_rls.test.sql`, `tenancy_isolation.test.sql`؛ Dart: 13 ملف في `test/core/sync`, `test/core/db`, `test/features/sync_issues`, `test/sync`؛ أخرى: test/sync/two_devices_test.dart (tag sync, needs env)

### 4. الأدوار والصلاحيات والموافقات والمراجعة — P0

- **الكود:** `lib/features/roles`, `lib/core/approvals`, `lib/features/billing`
- **الشاشات/Routes:** `/settings/roles`, `/settings/roles/:id`, `/approvals`, `/settings/review`
- **الجداول (RLS/عدد الـpolicies):** `roles` (RLS/1), `approvals` (RLS/1), `review_flags` (RLS/1), `money_tasks` (RLS/1)
- **RPCs بيناديها الكود:** `approval_policy`, `copy_role`, `decide_review_flag`, `delete_role_reassign`, `expire_approvals`, `has_permission`, `permission_catalogue`, `save_role`, `set_clinic_rules`, `set_member_role`, `set_role_money`, `working_dates_between`
- **Cron:** `expire-approvals`
- **الاختبارات:** pgTAP: `roles_security.test.sql`, `permission_matrix.test.sql`, `admin_manage.test.sql`؛ Dart: 8 ملف في `test/features/roles`, `test/core/approvals`

### 5. الموظفين (إضافة، تعطيل، تغيير دور، باسورد) — P1

- **الكود:** `lib/features/settings`, `lib/features/setup`, `lib/features/my_panel`
- **الشاشات/Routes:** `/settings/staff`, `/me`
- **الجداول (RLS/عدد الـpolicies):** `members` (RLS/1)
- **RPCs بيناديها الكود:** `licence_state`, `manage_branch`, `member_sign_in_locks`, `org_storage_usage`, `set_branch_country`, `set_idle_lock_minutes`, `set_member_role`, `set_my_gender`, `set_my_language`, `set_role_money`, `staff_create_member`, `staff_readiness`, `staff_reset_password_flags`, `staff_set_active`, `staff_set_doctor`, `staff_set_role`, `unlock_member_sign_in`
- **Edge Functions:** `staff-admin`
- **الاختبارات:** pgTAP: `staff_rules.test.sql`؛ Dart: 14 ملف في `test/features/settings`, `test/features/setup`

### 6. الرخصة والاشتراك (قراءة فقط عند الانتهاء) — P0

- **الكود:** `lib/core/licence`, `lib/features/settings`
- **الشاشات/Routes:** `/settings/licence`, `/read-only`
- **الجداول (RLS/عدد الـpolicies):** `subscriptions` (RLS/1), `platform_settings` (RLS/1)
- **RPCs بيناديها الكود:** `licence_state`, `member_sign_in_locks`, `org_storage_usage`, `set_idle_lock_minutes`, `set_member_role`, `set_role_money`, `unlock_member_sign_in`
- **الاختبارات:** pgTAP: `licence_states.test.sql`؛ Dart: 13 ملف في `test/core/licence`

### 7. المرضى (تسجيل، بحث، ملف، دمج، تنبيهات، دافعين) — P0

- **الكود:** `lib/features/patients`, `lib/features/tags`
- **الشاشات/Routes:** `/patients`, `/patients/new`, `/patients/:id`, `/settings/patient-rules`, `/settings/payers`
- **الجداول (RLS/عدد الـpolicies):** `contacts` (RLS/1), `contact_alerts` (RLS/1), `contact_flags` (RLS/1), `patient_flags` (RLS/1), `contact_merges` (RLS/1), `payers` (RLS/1), `channel_consents` (RLS/1), `consent_changes` (RLS/2)
- **RPCs بيناديها الكود:** `contact_search_text`, `link_lead`, `merge_contact`, `merge_contacts`, `set_do_not_message`, `set_wa_state`, `tag_contact`, `temperature_of`, `untag_contact_row`
- **الاختبارات:** pgTAP: `contacts_events_isolation.test.sql`, `merge_contact.test.sql`, `patient_merge.test.sql`, `patient_fold.test.sql`, `patient_profile.test.sql`, `whatsapp_state.test.sql`؛ Dart: 19 ملف في `test/features/patients`

### 8. التخصصات والخدمات والأسعار — P0

- **الكود:** `lib/features/catalog`
- **الشاشات/Routes:** `/settings/catalog`, `/settings/catalog/specialties`, `/settings/catalog/price-entry`, `/settings/catalog/what-price`, `/welcome/practice-data`
- **الجداول (RLS/عدد الـpolicies):** `departments` (RLS/1), `catalog_items` (RLS/1), `item_prices` (RLS/1), `price_changes` (RLS/2), `visit_charge_rules` (RLS/1), `presets` (RLS/1), `price_table` (RLS/1)
- **RPCs بيناديها الكود:** `effective_price`
- **الاختبارات:** pgTAP: `catalog_security.test.sql`؛ Dart: 12 ملف في `test/features/catalog`

### 9. الدكاترة والجداول والفترات — P0

- **الكود:** `lib/features/doctors`
- **الشاشات/Routes:** `/doctors`, `/doctors/:id`
- **الجداول (RLS/عدد الـpolicies):** `doctors` (RLS/1), `doctor_services` (RLS/1), `doctor_schedules` (RLS/1), `doctor_periods` (RLS/1)
- **الاختبارات:** pgTAP: `scheduling_model.test.sql`, `scheduling_constraints.test.sql`, `010_doctor_scope.test.sql`؛ Dart: 10 ملف في `test/features/doctors`

### 10. الحجز والمواعيد والتقويم وسياسات الحجز والتعارضات — P0

- **الكود:** `lib/features/booking`, `lib/features/conflicts`, `lib/core/region`
- **الشاشات/Routes:** `/calendar`, `/settings/booking`, `/settings/policy`
- **الجداول (RLS/عدد الـpolicies):** `appointments` (RLS/1), `booking_policy_settings` (RLS/1), `booking_conflicts` (RLS/1)
- **RPCs بيناديها الكود:** `apply_online_preset`, `detect_booking_conflicts`, `resolve_booking_policy`, `set_booking_policy`, `set_booking_policy_branches`, `set_clinic_rules`
- **Cron:** `close-past-booking-conflicts`
- **الاختبارات:** pgTAP: `booking_security.test.sql`, `010_branch_scope.test.sql`, `010_conflicts.test.sql`, `010_numbering.test.sql`, `010_overbook.test.sql`, `010_policy_resolver.test.sql`؛ Dart: 28 ملف في `test/features/booking`, `test/features/conflicts`, `test/core/region`

### 11. غياب الدكتور وحالة يومه والتغطية — P1

- **الكود:** `lib/features/doctor_day`
- **الشاشات/Routes:** `/doctors/absences/:id`
- **الجداول (RLS/عدد الـpolicies):** `doctor_absences` (RLS/1), `absence_decisions` (RLS/2), `doctor_day_status` (RLS/1)
- **الاختبارات:** pgTAP: `011_absence_rules.test.sql`, `011_covered_for.test.sql`؛ Dart: 12 ملف في `test/features/doctor_day`

### 12. الطابور وغرفة الكشف والنداء الصوتي — P0

- **الكود:** `lib/features/queue`, `lib/features/room`, `lib/core/tts`
- **الشاشات/Routes:** `/queue`, `/room`, `/settings/pronunciation`
- **الجداول (RLS/عدد الـpolicies):** `queue_tickets` (RLS/1), `queue_moves` (RLS/2), `room_signals` (RLS/1), `spoken_words` (RLS/1)
- **الاختبارات:** pgTAP: مفيش؛ Dart: 19 ملف في `test/features/queue`, `test/features/room`, `test/core/tts`

### 13. شاشة "اليوم" للريسبشن (Do now، مهام، رسائل يدوية) — P1

- **الكود:** `lib/features/desk`, `lib/features/tasks`, `lib/features/call_items`
- **الشاشات/Routes:** `/desk`, `/tasks`
- **الجداول (RLS/عدد الـpolicies):** `staff_tasks` (RLS/1), `task_routines` (RLS/1), `reminder_calls` (RLS/1), `call_items` (RLS/1), `flow_tasks` (RLS/1)
- **RPCs بيناديها الكود:** `engine_task_outcome`
- **الاختبارات:** pgTAP: `011_call_items.test.sql`؛ Dart: 18 ملف في `test/features/desk`, `test/features/call_items`

### 14. الزيارة وتسجيل الإجراءات — P0

- **الكود:** `lib/features/visits`, `lib/features/billing`
- **الجداول (RLS/عدد الـpolicies):** `visits` (RLS/1), `visit_items` (RLS/1)
- **RPCs بيناديها الكود:** `decide_review_flag`, `set_role_money`
- **الاختبارات:** pgTAP: `money_security.test.sql`؛ Dart: 4 ملف في `test/features/billing`

### 15. الفواتير والتحصيل والمرتجع والإلغاء والخصومات — P0

- **الكود:** `lib/features/billing`, `lib/core/currency`
- **الشاشات/Routes:** `/settings/money`, `/settings/review`
- **الجداول (RLS/عدد الـpolicies):** `invoices` (RLS/1), `invoice_lines` (RLS/1), `invoice_voids` (RLS/1), `payments` (RLS/1), `payment_methods` (RLS/1), `review_flags` (RLS/1)
- **RPCs بيناديها الكود:** `approval_for`, `decide_review_flag`, `record_money`, `set_role_money`
- **الاختبارات:** pgTAP: `money_security.test.sql`, `payout_limit.test.sql`, `bill_photos.test.sql`؛ Dart: 5 ملف في `test/features/billing`, `test/core/currency`

### 16. الخزنة واليوم المالي والتقفيل والتحويلات — P0

- **الكود:** `lib/features/cash`
- **الشاشات/Routes:** `/settings/cash-days`, `/money`, `/money/doctor/:id`
- **الجداول (RLS/عدد الـpolicies):** `cash_accounts` (RLS/1), `cash_days` (RLS/1), `cash_day_closings` (RLS/1), `cash_transfers` (RLS/1), `cash_ins` (RLS/2), `cash_in_confirms` (RLS/2)
- **الاختبارات:** pgTAP: `cash_security.test.sql`؛ Dart: 3 ملف في `test/features/cash`

### 17. المصروفات وفئاتها وقوالبها وصور الفواتير — P1

- **الكود:** `lib/features/expenses`
- **الشاشات/Routes:** `/expenses`, `/expenses/month`, `/settings/expenses`
- **الجداول (RLS/عدد الـpolicies):** `expenses` (RLS/1), `expense_categories` (RLS/1), `expense_templates` (RLS/1), `expense_attachments` (RLS/2)
- **RPCs بيناديها الكود:** `org_storage_usage`, `record_expense`
- **الاختبارات:** pgTAP: `014_expenses.test.sql`, `bill_photos.test.sql`؛ Dart: 3 ملف في `test/features/expenses`

### 18. أجر الدكاترة (خطط، نسب، أوامر صرف) — P1

- **الكود:** `lib/features/doctor_pay`
- **الشاشات/Routes:** `/settings/doctors/:id/pay`
- **الجداول (RLS/عدد الـpolicies):** `doctor_pay_plans` (RLS/1), `doctor_pay_rules` (RLS/1), `doctor_shifts_worked` (RLS/1), `doctor_earnings` (RLS/1), `doctor_money` (RLS/1), `doctor_pay_orders` (RLS/1)
- **RPCs بيناديها الكود:** `backfill_count`, `record_doctor_earnings`, `record_doctor_money`
- **الاختبارات:** pgTAP: `015_doctor_pay.test.sql`, `payout_limit.test.sql`؛ Dart: 5 ملف في `test/features/doctor_pay`

### 19. التقارير والتصدير وسجل المراجعة — P1

- **الكود:** `lib/features/reports`, `lib/features/audit`, `lib/core/export`
- **الشاشات/Routes:** `/reports`, `/reports/:id`, `/settings/audit`
- **الجداول (RLS/عدد الـpolicies):** `audit_log` (RLS/1)
- **الاختبارات:** pgTAP: مفيش؛ Dart: 5 ملف في `test/features/reports`, `test/features/audit`, `test/core/export`

### 20. معالج الإعداد والإعدادات العامة والدليل — P1

- **الكود:** `lib/features/setup`, `lib/features/settings`, `lib/features/guide`
- **الشاشات/Routes:** `/setup`, `/settings`, `/settings/clinic`, `/settings/guided-steps`
- **الجداول (RLS/عدد الـpolicies):** `organizations` (RLS/1), `branches` (RLS/1), `guide_marks` (RLS/1), `app_config` (RLS/1)
- **RPCs بيناديها الكود:** `licence_state`, `manage_branch`, `member_sign_in_locks`, `note_help_day`, `org_storage_usage`, `record_expense`, `set_branch_country`, `set_clinic_rules`, `set_idle_lock_minutes`, `set_member_role`, `set_my_help`, `set_role_money`, `staff_readiness`, `unlock_member_sign_in`
- **الاختبارات:** pgTAP: `012_setup.test.sql`, `013_guide.test.sql`, `create_clinic.test.sql`؛ Dart: 21 ملف في `test/features/setup`, `test/features/settings`, `test/features/guide`, `test/core/settings`

### 21. محرك النمو: القواعد والـFlows ورسائل واتساب والتذكيرات والتقييم بالـAI — P2

- **الكود:** `lib/features/automation`, `lib/features/tags`, `lib/core/messaging`
- **الشاشات/Routes:** `/automation`, `/automation/flows`, `/automation/rules`, `/automation/messages`, `/automation/next-steps`, `/automation/presets`, `/settings/messaging-rules`, `/settings/tags`, `/settings/temperature`
- **الجداول (RLS/عدد الـpolicies):** `rules` (RLS/1), `flows` (RLS/1), `flow_versions` (RLS/1), `flow_steps` (RLS/1), `flow_runs` (RLS/1), `flow_sends` (RLS/0), `flow_step_stats` (RLS/1), `engine_queue` (RLS/0), `engine_calls` (RLS/0), `engine_listeners` (RLS/0), `engine_seen` (RLS/0), `rule_fires` (RLS/0), `tags` (RLS/1), `contact_tags` (RLS/1), `tag_history` (RLS/0), `messaging_settings` (RLS/1), `message_templates` (RLS/1), `engagement_settings` (RLS/1), `ai_calls` (RLS/0), `ai_settings` (RLS/0), `ai_usage` (RLS/0), `ai_call_reviews` (RLS/0)
- **RPCs بيناديها الكود:** `activate_rule`, `backfill_count`, `check_flow`, `engine_enter`, `engine_enter_many`, `engine_stop_run`, `engine_stop_test`, `flow_preview`, `growth_tick`, `migrate_runs`, `preset_apply`, `preset_save`, `rule_preview`, `rule_preview_conditions`, `tag_contact`, `temperature_of`, `untag_contact_row`
- **Edge Functions:** `flow-send`, `wa-send`, `wa-templates`, `ai-rate`
- **Cron:** `growth-tick`
- **الاختبارات:** pgTAP: `016_growth.test.sql`, `017_engine.test.sql`؛ Dart: 12 ملف في `test/features/automation`, `test/features/tags`؛ أخرى: supabase/functions/_shared/ai_batch_test.ts, supabase/functions/_shared/wa_health_test.ts

### 22. صندوق رسائل Meta (واتساب/ماسنجر/إنستجرام) والـLeads — P2

- **الكود:** `lib/features/inbox`
- **الشاشات/Routes:** `/inbox`, `/inbox/:conversationId`, `/settings/messages`
- **الجداول (RLS/عدد الـpolicies):** `channel_connections` (RLS/1), `channel_identities` (RLS/1), `channel_secrets` (RLS/0), `conversations` (RLS/1), `messages` (RLS/1), `opportunities` (RLS/1), `wa_raw_events` (RLS/0), `wa_quality_readings` (RLS/0), `conversation_ratings` (RLS/0)
- **RPCs بيناديها الكود:** `answer_pending_phone`, `attach_conversation`, `link_lead`, `messages_before`, `meta_ingest`, `record_manual_message`, `set_do_not_message`, `set_wa_state`, `wa_ingest`
- **Edge Functions:** `wa-webhook`, `wa-send`, `wa-templates`
- **الاختبارات:** pgTAP: `016_growth.test.sql`, `whatsapp_state.test.sql`؛ Dart: 8 ملف في `test/features/inbox`؛ أخرى: supabase/functions/_shared/wa_health_test.ts

### 23. الإعلانات: ربط حساب Meta، الصرف، تقرير "من الإعلان للفلوس"، إرسال النتائج لـMeta — P2

- **الكود:** `lib/features/ad_cash`, `lib/features/growth`
- **الشاشات/Routes:** `/reports/ad-to-cash`, `/settings/ads`, `/reports/growth`, `/reports/growth/earned`, `/reports/growth/funnel`, `/reports/growth/flows`, `/reports/growth/weekly`, `/reports/growth/weekly/:week`
- **الجداول (RLS/عدد الـpolicies):** `ad_accounts` (RLS/1), `ad_objects` (RLS/1), `ad_spend_days` (RLS/1), `ad_touches` (RLS/1), `ad_settings` (RLS/1), `ad_outcomes` (RLS/0), `ad_pull_runs` (RLS/0), `ad_secrets` (RLS/0), `ad_fx_rates` (RLS/1), `ad_sample_files` (RLS/0), `spend_days` (RLS/0), `growth_settings` (RLS/1), `growth_months` (RLS/1), `growth_alerts` (RLS/1), `growth_suggestion_marks` (RLS/1), `growth_weekly_reports` (RLS/1)
- **RPCs بيناديها الكود:** `ads_report`, `growth_attributed_payments`, `growth_checks`, `growth_earned`, `growth_report`, `growth_suggestions`, `growth_thresholds`, `merge_contact`
- **Edge Functions:** `meta-ads`
- **Cron:** `growth-nightly`
- **الاختبارات:** pgTAP: `018_ads.test.sql`, `019_growth.test.sql`, `023_meta_value.test.sql`؛ Dart: 10 ملف في `test/features/ad_cash`, `test/features/growth`؛ أخرى: supabase/functions/_shared/meta_ads_test.ts, supabase/functions/_shared/nightly_test.ts, supabase/functions/_shared/health_terms_test.ts

### 24. مواقع العيادات (Worker) والمحرر والنشر والـQR والتقارير — P2

- **الكود:** `lib/features/sites`
- **الشاشات/Routes:** `/settings/sites`
- **الجداول (RLS/عدد الـpolicies):** `sites` (RLS/1), `site_pages` (RLS/1), `site_versions` (RLS/1), `site_blocks` (RLS/1), `site_library` (RLS/0), `site_templates` (RLS/1), `site_media_folders` (RLS/0), `site_images` (RLS/1), `site_draft_history` (RLS/0), `site_editor_links` (RLS/0), `site_editor_sessions` (RLS/0), `site_secrets` (RLS/0), `site_audit` (RLS/1), `site_daily_stats` (RLS/1), `site_ip_hits` (RLS/0), `site_qr_codes` (RLS/1), `site_qr_daily` (RLS/1), `site_campaign_codes` (RLS/1), `site_page_codes` (RLS/1), `site_languages` (RLS/1), `site_reserved_names` (RLS/0), `site_ai_usage` (RLS/1), `site_doctor_profiles` (RLS/3), `org_storage_limits` (RLS/0)
- **RPCs بيناديها الكود:** `site_apply_template`, `site_create`, `site_editor_call`, `site_get`, `site_pixel_set`, `site_publish_begin`, `site_publish_commit`, `site_qr_create`, `site_qr_list`, `site_qr_rename`, `site_qr_retire`, `site_report`, `site_set_languages`, `site_templates_list`, `site_tracking_get`, `site_variant_create`, `site_variant_pick`, `sites_life_rule`
- **Edge Functions:** `sites-public`, `sites-ai`, `platform-admin`
- **Cron:** `sites-life-rule`
- **الاختبارات:** pgTAP: `024_sites.test.sql`, `024_sites_more.test.sql`, `024_sites_security.test.sql`, `024_site_reports.test.sql`, `025_builder_v2.test.sql`, `025_builder_v2_c.test.sql`, `026_design_fix2.test.sql`, `026_design_fix3.test.sql`, `026_design_gaps.test.sql`؛ Dart: 4 ملف في `test/features/sites`؛ أخرى: sites/test/*.test.ts (17 files), sites/worker/*.test.ts (5 files), sites/test/browser (Playwright)

### 25. الحجز أونلاين من الموقع وفورمات التواصل — P1

- **الكود:** `lib/features/sites`, `lib/features/desk`, `lib/features/booking`
- **الجداول (RLS/عدد الـpolicies):** `site_submissions` (RLS/1), `site_booking_keys` (RLS/0), `site_consents` (RLS/1), `appointments` (RLS/1)
- **RPCs بيناديها الكود:** `apply_online_preset`, `engine_task_outcome`, `site_apply_template`, `site_book`, `site_booking_options`, `site_booking_slots`, `site_create`, `site_form_submit`, `site_get`, `site_holds_expire`, `site_pixel_set`, `site_qr_create`, `site_qr_list`, `site_qr_rename`, `site_qr_retire`, `site_report`, `site_set_languages`, `site_templates_list`, `site_tracking_get`, `site_variant_create`, `site_variant_pick`
- **Edge Functions:** `sites-public`
- **Cron:** `site-holds-expire`
- **الاختبارات:** pgTAP: `024_online_booking.test.sql`, `024_site_book.test.sql`؛ Dart: 19 ملف في `test/features/sites`, `test/features/desk`؛ أخرى: sites/worker/us6.test.ts

### 26. كونسول إدارة المنصة (Synapse team): العيادات، الرخص، واتساب، القوالب، الـAI — P1

- **الكود:** `admin/ (HTML)`
- **الجداول (RLS/عدد الـpolicies):** `platform_admins` (RLS/0), `platform_audit` (RLS/0), `platform_purges` (RLS/0), `platform_settings` (RLS/1), `app_config` (RLS/1), `presets` (RLS/1), `price_table` (RLS/1)
- **RPCs بيناديها الكود:** `admin_delete_clinic`, `admin_list_clinics`, `admin_set_licence`, `create_clinic`, `is_platform_admin`
- **Edge Functions:** `platform-admin`, `team-enter`, `staff-admin`
- **الاختبارات:** pgTAP: `admin_manage.test.sql`, `create_clinic.test.sql`؛ Dart: 0 ملف في —

### 27. معرض المطورين (Gallery) + بيانات تجريبية + اختبار الصوت — P2

- **الكود:** `lib/features/dev_gallery`
- **الشاشات/Routes:** `/dev/gallery`, `/dev/speech-test`
- **الجداول (RLS/عدد الـpolicies):** `contacts` (RLS/1)
- **الاختبارات:** pgTAP: مفيش؛ Dart: 3 ملف في `test/features/dev_gallery`

## Edge Functions

| Function | `verify_jwt` (منشور) | بيستخدمها |
| --- | --- | --- |
| `staff-admin` | true | الموظفين + إنشاء عيادة (platform admin) |
| `staff-sign-in` | false | باب الدخول بالاسم (throttle + pepper) |
| `team-enter` | false | دخول فريق Synapse للكونسول |
| `platform-admin` | false | كونسول المنصة (بيتحقق من التوكن جوه) |
| `wa-webhook` | false | Webhook ميتا (توقيع X-Hub) |
| `wa-send` | true | إرسال واتساب من الإنبوكس |
| `wa-templates` | true | قوالب واتساب |
| `flow-send` | false | إرسال رسائل الـFlows (سر داخلي) |
| `ai-rate` | false | تقييم المحادثات بالـAI (سر داخلي) |
| `meta-ads` | false | ربط وسحب الإعلانات وإرسال النتائج |
| `sites-public` | false | الـWorker: resolve/حجز/فورم/QR |
| `sites-ai` | false | AI في محرر المواقع |

الـ12 function المنشورة هي نفس الـ12 اللي في `supabase/functions/` (من غير `_shared`). مقارنة محتوى الكود المنشور بالريبو متعملتش في المرحلة دي (ملاحظة: الـcommit الأخير بيقول إن `platform-admin` محتاج redeploy).

## Cron jobs (من `cron.job`)

| الاسم | الجدول الزمني (UTC) | الأمر |
| --- | --- | --- |
| `expire-approvals` | `*/15 * * * *` | `select public.expire_approvals()` |
| `close-past-booking-conflicts` | `30 0 * * *` | `select public.close_past_booking_conflicts()` |
| `growth-nightly` | `15 1 * * *` | `select public.growth_nightly()` |
| `growth-tick` | `* * * * *` | `select public.growth_tick()` |
| `end-revoked-device-sessions` | `*/15 * * * *` | `select public._end_due_device_sessions()` |
| `sites-life-rule` | `40 2 * * *` | `select public.sites_life_rule()` |
| `site-holds-expire` | `*/5 * * * *` | `select public.site_holds_expire()` |

ملاحظة: الـmigration `site_booking_keys_cleanup` بيوصف cron `site-booking-keys-clean` بس مش موجود (الـmigration نفسه متطبقش، شوف قسم الـdrift).

## قواعد المزامنة (PowerSync)

الملف: `powersync/sync-config.yaml` (Sync Streams، `edition: 3`). الـstreams: `clinic` (كل جداول العيادة لكل عضو نشط، `WHERE org_id IN my_org`)، `audit` (بصلاحية `admin.view_audit_log`)، `alerts` (`patients.alerts.view`)، `web_requests` (`appointments.manage`)، `inbox`، `automation`، `ads`، `growth`، `platform`. الـpublication `powersync` فيها 95 جدول. مراجعة نطاق كل stream مقابل الصلاحيات مؤجلة للمرحلة 3.

## Sites Worker (Cloudflare) — الـroutes

من `sites/worker/index.ts` و `editor_routes.ts`: `/_edge/*` (bundle الـAI)، `/_editor` و`/_editor/*` (المحرر)، `/_admin/*` (API المحرر: pages, theme, media, consents, ai, blocks, library, storage, code-preview/check, history, versions, profiles, proof, photos, editor-session/end)، `/media/*`، `/_api/booking/*` (الحجز أونلاين)، `/_preview/*`، `/q/*` (QR)، `/_fonts/*`، `/_lib/*`، وأي `/_*` تاني 404، والباقي صفحات الموقع المنشورة. المحرر نفسه في `sites/editor/src`.

## الكود اليتيم والـFeatures الوهمية (Orphans)

### شاشات من غير route أو مستخدمة

68 كلاس `*Screen`؛ 62 ليهم route مباشر، و5 بيتفتحوا من جوه شاشة/صفحة تانية. واحدة بس يتيمة:

| العنصر | التفاصيل | التصنيف |
| --- | --- | --- |
| `ChooseSpecialtiesScreen` | `lib/features/catalog/presentation/choose_specialties_screen.dart` — مفيش أي مكان بيعملها import أو instance (اتستبدلت غالبًا بـ `catalogSpecialties` route). | orphan / harmless |

### Routes من غير شاشة حقيقية

| العنصر | التفاصيل | التصنيف |
| --- | --- | --- |
| `/coming-soon/:section` | `ComingSoonScreen` — placeholder لأي تاب في الـrail `isLive: false`. حاليًا كل الـdestinations `isLive: true` فمش ظاهر، لكن الـroute لسه موجود. | harmless |
| `/dev/gallery و /dev/speech-test` | معرض المطورين ظاهر في الـrail **لكل الأدوار** ومن غير شرط debug، وفيه زرار "Load 20,000 sample patients" و"Fill test clinic" بيكتبوا في داتا العيادة الحقيقية وبيتزامنوا للسيرفر (أرقام موبايل عشوائية بصيغة مصرية حقيقية `+2010xxxxxxxx`). | **risk** |

### RPCs ممنوحة لـ authenticated/anon ومحدش بيناديها

محدش بيناديها من التطبيق ولا الـEdge Functions ولا الـWorker ولا الكونسول ولا من دالة SQL تانية (فحص بالاسم). كلها `security definer` إلا `effective_price`: لازم تتراجع في المرحلة 3 (تتشال أو يتسحب الـgrant).

| العنصر | التفاصيل | التصنيف |
| --- | --- | --- |
| `ads_report_pages` |  | review (phase 3) |
| `effective_price` |  | harmless (anon, حساب سعر) |
| `engine_backfill` |  | review (phase 3) |
| `online_booking_settings` |  | harmless |
| `online_preset_check` |  | harmless |
| `people_by_tags` |  | review (phase 3) |
| `preset_save_blueprint` |  | review (phase 3) |
| `resolve_booking_policy` |  | harmless |
| `save_flow_version` |  | harmless/legacy |
| `set_rating_by_hand` |  | harmless/legacy |
| `site_consent_withdraw` |  | fake feature? (سحب الموافقة مش متوصل بالواجهة) |
| `site_request_confirm` |  | legacy (التطبيق بيأكد الطلب بـ merge_row) |
| `site_request_decline` |  | legacy |
| `web_request_done` |  | legacy |

### جداول محدش بيقراها من الكود مباشرة

40 جدول مش مذكورين في كود التطبيق/الـfunctions/الـWorker/الكونسول بالاسم. أغلبهم server-only بتستخدمهم دوال SQL (طبيعي): `auth_throttle`, `auth_password_state`, `revoked_sessions`, `member_devices`, `channel_secrets`, `ad_secrets`, `site_secrets`, `engine_queue`, `engine_calls`, `engine_seen`, `engine_listeners`, `rule_fires`, `tag_history(_monthly)`, `conversation_ratings(_monthly)`, `wa_raw_events`, `ad_outcomes`, `ad_pull_runs`, `spend_days`, `platform_purges`, `device_audit`, `device_clock_marks`, `org_storage_limits`, وجداول المواقع (`site_*`) اللي بتتقري عن طريق دوال `site_editor_*`/`site_resolve`. مفيش جدول اتلقى يتيم فعلًا بالفحص ده.

### بحث TODO / FIXME / mock / dummy / hardcoded / sample / fake / placeholder

175 hit في `lib/` و `supabase/functions/`. التصنيف:

| العنصر | التفاصيل | التصنيف |
| --- | --- | --- |
| `placeholder (107)` | نصوص hint في الحقول (`AppTextField`, `AppSelect`...) — كلها مفاتيح ترجمة. | harmless |
| `fake (18)` | `Entity.fake` factories للاختبارات والـgallery (`PatientEntity.fake`, `DoctorEntity.fake`...). مش بتتنادى في مسار الإنتاج. | harmless |
| `sample — doctor_pay` | "يوم تجريبي" لمعاينة خطة الأجر قبل الحفظ (`preview_section.dart`, `pay_inputs.dart`). feature حقيقية. | harmless |
| `sample — ads/growth` | وضع "Sample" مقصود في الإعلانات (`ads_connect_sample`, `ad_sample_files`, 5 migrations `ads_sample_data*`, `meta_ads.ts` sample transport) بيعرض أرقام حساب تجريبي مسجل. موسوم في الواجهة "عينة". | fake feature (by design, labelled) — لازم يتأكد إنه مبيتخلطش بأرقام حقيقية |
| `sample — dev_gallery` | `sample_data_datasource.dart` + `test_clinic_datasource.dart` (659 سطر): بيولّد مرضى/مواعيد/طابور في الداتا الحقيقية. | **risk** |
| `sample — calling` | جمل نداء تجريبية في إعدادات الصوت (`calling_section.dart`, `voice_calling_panel.dart`). | harmless |
| `mock (6)` | تعليقات بتشاور على mock-ups في `specs/` (`ad_cash_tree.dart`، gallery). | harmless |
| `TODO (5)` | متغيرات اسمها `todo` (`flow_checks.dart`) وحالة `GuideStepState.todo` و`SetupStrings.toDo`. مفيش TODO مفتوح في الكود. | harmless |
| `meta_ads.ts / meta-ads (28)` | `sample` mode و`test_event_code` لـMeta (test mode). | harmless (by design) |

### أسرار في الكود

بحث عن `service_role`, `sb_secret_`, JWT (`eyJhbGci`), Meta (`EAAB…`), Google (`AIza…`) في `lib/`, `admin/`, `sites/`, `web/`: **مفيش نتايج** (الـrepo عام). `env/*.json` مش متتبع في git. الفحص الكامل للـhistory في المرحلة 3.

## الـMigration drift

> مقارنة بالاسم (الـversion المتطبق هو وقت التطبيق ومبيطابقش اسم الملف). 337 ملف مقابل 451 entry متطبق؛ الفرق أغلبه إن ملفات الـseed الكبيرة اتطبقت على أجزاء.

| الحالة | عدد الملفات |
| --- | --- |
| متطبق بنفس الاسم | 315 |
| متطبق باسم تاني أو على أجزاء | 18 |
| مفيش entry لكن الـobjects موجودة | 2 |
| **مش متطبق** | 2 |
| مش معروف | 0 |

### ملفات مش متطبقة

- `20270322010100_site_booking_keys_cleanup.sql`: مش متطبق: الدالة `site_booking_keys_clean()` وcron `site-booking-keys-clean` مش موجودين. الملف بيقول إن فيه DELETE والـmain session هي اللي تطبقه. أثره: جدول `site_booking_keys` هيكبر من غير تنظيف.
- `20270323010300_site_reports_capi.sql`: مش متطبق (موثّق في `docs/SUPABASE.md` إنه مستني صاحب المشروع لأنه فيه DROP CONSTRAINT): `_site_outcome_queue()` والـtrigger `site_submissions_outcome` مش موجودين؛ الموقع بيبعت pixel من المتصفح بس.

### ملفات من غير entry باسمها لكن محتواها موجود

- `20261115100200_link_payments_cash_day.sql`: مفيش entry باسمه، بس العمود `payments.cash_day_id` والـindex `payments_cash_day_idx` موجودين → اتطبق جوه migration تاني أو يدوي.
- `20261115101000_publication_cash.sql`: مفيش entry باسمه، بس جداول الخزنة موجودة في الـpublication `powersync` → اتطبق ضمنيًا.

### Entries متطبقة من غير ملف

دي اتطبقت مباشرة على المشروع (hotfix أو أجزاء إضافية) ومفيش ملف بنفس الاسم في `supabase/migrations`. لازم نتأكد إن محتواها موجود في ملف (يعني لو اتعمل production من الملفات هيطلع نفس الـschema):

- `merge_row_roles_approvals_body (20261116173527)`
- `walk_in_only_guard_follow_up (20261118082656)`
- `meta_inbox_functions (20261128164354)`
- `meta_connect_save_keeps_name (20261128170330)`
- `builder_v2_storage_table / _used / _usage (20261202163801..820)`
- `builder_v2_c_library_rows_a/b/c (20261202211829..2018)`
- `builder_v2_library_refresh_part2/3 (20261202220027, 220237)`
- `design_library_seed_v5_p02b_resend_cta_band, design_library_seed_v5_p04_resend`
- بالإضافة لـ~120 جزء seed (`design_library_seed*_pNN`, `builder_v2_seed_*`, `design_language_seed_*`, `engine_rules_1..4`) — دول أجزاء لملفات موجودة.

### ملاحظات تانية

- `clock_flags` متطبق مرتين (20261127115933 و 20261127120008) وفيه ملف واحد بس.
- اسمين متكررين في الملفات بـversions مختلفة: `growth_tables` و `growth_jobs` (20261123… و 20261125…)، والاتنين متطبقين.
- ترتيب التطبيق مختلف عن ترتيب الملفات في أماكن (مثلًا `extend_audit_log_money` اتطبق بعد ملفات الخزنة). إعادة بناء production من الملفات بالترتيب لازم تتجرب على branch قبل الإطلاق.
- كل الجداول الـ157 وكل دوال `public` الـ633 اسمها موجود في ملف migration واحد على الأقل (مفيش objects اتعملت من الداشبورد بس، بالفحص البسيط بالاسم).
- نسخ الـEdge Functions: الـ12 المنشورين هم نفس الـ12 في الريبو بالاسم؛ مقارنة المحتوى متعملتش.

<details><summary>الجدول الكامل ملف ← entry متطبق</summary>

| الملف | الحالة | المتطبق |
| --- | --- | --- |
| `20261111224923_create_shared_helpers.sql` | applied | 20261111225014 |
| `20261111224926_create_tenancy.sql` | applied | 20261111225043 |
| `20261111224928_create_tenant_functions.sql` | applied | 20261111225108 |
| `20261111224930_create_audit_log.sql` | applied | 20261111225112 |
| `20261111224932_create_role_templates.sql` | applied | 20261111225116 |
| `20261111224934_create_clinic_function.sql` | applied | 20261111225121 |
| `20261112010148_create_device_functions.sql` | applied | 20261112010434 |
| `20261112015902_create_pin_functions.sql` | applied | 20261112020054 |
| `20261112022422_create_contacts_events.sql` | applied | 20261112022559 |
| `20261112022425_create_merge_contact.sql` | applied | 20261112022618 |
| `20261112022427_create_powersync_publication.sql` | applied | 20261112022621 |
| `20261112072339_create_revoke_member_device.sql` | applied | 20261112072400 |
| `20261112100000_create_staff_functions.sql` | applied | 20261112075915 |
| `20261112110000_create_departments.sql` | applied | 20261112093356 |
| `20261112110100_create_catalog_items.sql` | applied | 20261112093402 |
| `20261112110200_create_item_prices.sql` | applied | 20261112093408 |
| `20261112110300_create_price_changes.sql` | applied | 20261112093414 |
| `20261112110400_create_catalog_search_text.sql` | applied | 20261112093420 |
| `20261112110500_create_doctors.sql` | applied | 20261112093426 |
| `20261112110600_create_doctor_services.sql` | applied | 20261112093432 |
| `20261112110700_create_doctor_schedules.sql` | applied | 20261112093438 |
| `20261112110800_create_doctor_periods.sql` | applied | 20261112093443 |
| `20261112110900_create_merge_row.sql` | applied | 20261112093527 |
| `20261112111000_extend_permissions_catalog.sql` | applied | 20261112093550 |
| `20261112111100_extend_audit_log_catalog.sql` | applied | 20261112093601 |
| `20261112111200_extend_org_settings_region.sql` | applied | 20261112093606 |
| `20261112111300_publication_catalog.sql` | applied | 20261112093611 |
| `20261112111400_create_effective_price.sql` | applied | 20261112145958 |
| `20261113100000_create_doctor_booking_settings.sql` | applied | 20261112231433 |
| `20261113100100_create_appointments.sql` | applied | 20261112231439 |
| `20261113100200_create_queue_tickets.sql` | applied | 20261112231444 |
| `20261113100300_create_queue_moves.sql` | applied | 20261112231448 |
| `20261113100400_extend_merge_row_booking.sql` | applied | 20261112231513 |
| `20261113100500_extend_permissions_booking.sql` | applied | 20261112231515 |
| `20261113100600_extend_audit_log_booking.sql` | applied | 20261113100600 |
| `20261113100700_publication_booking.sql` | applied | 20261112231909 |
| `20261113100800_create_set_clinic_rules.sql` | applied | 20261113100800 |
| `20261113120000_create_platform_admin_console.sql` | applied | 20261113120434 |
| `20261114100000_create_payment_methods.sql` | applied | 20261113154045 |
| `20261114100100_create_visits.sql` | applied | 20261113154052 |
| `20261114100200_create_invoices.sql` | applied | 20261113154106 |
| `20261114100300_create_payments.sql` | applied | 20261113154112 |
| `20261114100400_create_review_flags.sql` | applied | 20261113154118 |
| `20261114100500_create_money_views.sql` | applied | 20261113154123 |
| `20261114100600_extend_audit_log_money.sql` | applied | 20261114100600 |
| `20261114100700_create_record_money.sql` | applied | 20261113174937 |
| `20261114100800_create_decide_review_flag.sql` | applied | 20261114100800 |
| `20261114100900_extend_permissions_money.sql` | applied | 20261114100900 |
| `20261114101000_create_set_role_money.sql` | applied | 20261114101000 |
| `20261114101100_extend_set_clinic_rules_money.sql` | applied | 20261114101100 |
| `20261114101200_extend_merge_row_money.sql` | applied | 20261114101200 |
| `20261114101300_create_clinic_brand_bucket.sql` | applied | 20261114101300 |
| `20261114101400_publication_money.sql` | applied | 20261114101400 |
| `20261114101500_extend_admin_console_money.sql` | applied | 20261113184212 |
| `20261114120000_extend_admin_console_manage.sql` | applied | 20261114120000 |
| `20261115100000_create_cash_accounts.sql` | applied | 20261113222416 |
| `20261115100100_create_cash_days.sql` | applied | 20261113222426 |
| `20261115100200_link_payments_cash_day.sql` | no_entry_objects_present | مفيش entry باسمه، بس العمود `payments.cash_day_id` والـindex `payments_cash_day_idx` موجودين → اتطبق جوه migration تاني أو يدوي. |
| `20261115100300_extend_review_flags_cash.sql` | applied | 20261113222431 |
| `20261115100400_create_cash_views.sql` | applied | 20261113222439 |
| `20261115100500_extend_record_money_cash.sql` | applied | 20261113222459 |
| `20261115100600_extend_permissions_cash.sql` | applied | 20261113222515 |
| `20261115100700_extend_set_clinic_rules_cash.sql` | applied | 20261113222639 |
| `20261115100800_extend_merge_row_cash.sql` | applied | 20261113222610 |
| `20261115100900_extend_audit_log_cash.sql` | applied | 20261113222539 |
| `20261115101000_publication_cash.sql` | no_entry_objects_present | مفيش entry باسمه، بس جداول الخزنة موجودة في الـpublication `powersync` → اتطبق ضمنيًا. |
| `20261115101100_fix_cash_accounts_drawer_key.sql` | applied | 20261113222851 |
| `20261115101200_extend_decide_review_flag_cash.sql` | applied | 20261114001547 |
| `20261115101300_extend_admin_money_cash.sql` | applied | 20261114002141 |
| `20261115101400_brand_logo_version.sql` | applied | 20261114092753 |
| `20261115101500_create_clinic_exists.sql` | applied | 20261115101500 |
| `20261116100000_members_gender.sql` | applied | 20261114152247 |
| `20261117100000_visit_flow_columns.sql` | applied | 20261114152258 |
| `20261117100100_visit_flow_functions.sql` | applied | 20261114192737 |
| `20261118100000_roles_custom.sql` | applied | 20261116170349 |
| `20261118100100_permission_catalogue.sql` | applied | 20261116170410 |
| `20261118100200_approvals.sql` | applied | 20261116170412 |
| `20261118100300_audit_entity_check.sql` | applied | 20261116170429 |
| `20261118100400_audit_action_check.sql` | applied | 20261116170431 |
| `20261118100500_review_flags_rule_check.sql` | applied | 20261116170433 |
| `20261118100550_role_helpers.sql` | applied | 20261116170435 |
| `20261118100560_audit_log_publication.sql` | applied | 20261116233910 |
| `20261118100600_role_rpcs.sql` | applied | 20261116171433 |
| `20261118100650_approval_helpers.sql` | applied | 20261116173028 |
| `20261118100700_record_money_limits.sql` | applied | 20261116173220 |
| `20261118100800_merge_row_roles_approvals.sql` | applied | 20261116173450 |
| `20261118100900_expire_approvals_cron.sql` | applied | 20261116174349 |
| `20261118101000_admin_counts_007.sql` | applied | 20261116174631 |
| `20261118101100_roles_fill_limits_merge.sql` | applied | 20261116174158 |
| `20261118101200_extend_set_clinic_rules_roles.sql` | applied | 20261116174557 |
| `20261118101300_roles_escalation_guard.sql` | applied | 20261116185622 |
| `20261118101400_approvals_hardening.sql` | applied | 20261116185955 |
| `20261118101500_expire_approvals_tz.sql` | applied | 20261116190008 |
| `20261118101600_revoke_internal_helpers.sql` | applied | 20261116191104 |
| `20261119100000_licence_state.sql` | applied | 20261116210610 |
| `20261119100100_platform_settings.sql` | applied | 20261116210641 |
| `20261119100200_licence_sync.sql` | applied | 20261116210656 |
| `20261119100300_record_money_licence.sql` | applied | 20261116210722 |
| `20261119100400_licence_write_guards.sql` | applied | 20261116211625 |
| `20261119100500_admin_licence_state.sql` | applied | 20261116211652 |
| `20261119100600_revoke_licence_helper.sql` | applied | 20261116220908 |
| `20261119100700_licence_can_write_members_only.sql` | applied | 20261116234753 |
| `20261120100000_patient_helpers.sql` | applied | 20261117075446 |
| `20261120100100_contacts_profile_columns.sql` | applied | 20261117075518 |
| `20261120100200_payers_flags.sql` | applied | 20261117075653 |
| `20261120100300_contact_alerts.sql` | applied | 20261117075816 |
| `20261120100400_channel_consents.sql` | applied | 20261117075829 |
| `20261120100500_contact_merges.sql` | applied | 20261117075830 |
| `20261120100600_patient_permissions.sql` | applied | 20261117080025 |
| `20261120100700_patient_audit_checks.sql` | applied | 20261117080053 |
| `20261120100800_merge_contact_profile.sql` | applied | 20261117080852 |
| `20261120100900_merge_row_profile.sql` | applied | 20261117081627 |
| `20261120101000_merge_contacts.sql` | applied | 20261117081919 |
| `20261120101050_alert_added_audit_fix.sql` | applied | 20261117090615 |
| `20261120101100_patient_profile_sync.sql` | applied | 20261117091335 |
| `20261120101200_patient_security_hardening.sql` | applied | 20261117120947 |
| `20261120101300_append_only_and_search_text.sql` | applied | 20261117123542 |
| `20261121100000_booking_policy_settings.sql` | applied | 20261117154339 |
| `20261121100050_publication_booking_policy.sql` | applied | 20261117154614 |
| `20261121100100_appointments_policy_columns.sql` | applied | 20261117154749 |
| `20261121100200_members_doctor_link_and_role.sql` | applied | 20261117155134 |
| `20261121100300_permissions_overbook_booking_room.sql` | applied | 20261117155410 |
| `20261121100400_room_signals.sql` | applied | 20261117155741 |
| `20261121100500_booking_conflicts.sql` | applied | 20261117155742 |
| `20261121100600_detect_booking_conflicts.sql` | applied | 20261117160318 |
| `20261121100700_approvals_overbook.sql` | applied | 20261117160713 |
| `20261121100800_rpc_set_booking_policy.sql` | applied | 20261117161158 |
| `20261121100900_merge_row_booking.sql` | applied | 20261117163449 |
| `20261121101000_cron_close_past_conflicts.sql` | applied | 20261117163548 |
| `20261121101100_fix_set_booking_policy_validation.sql` | applied | 20261117163803 |
| `20261121101200_staff_set_doctor.sql` | applied | 20261117183955 |
| `20261121101300_fix_overbook_allow_over.sql` | applied | 20261117191435 |
| `20261121101400_audit_overbook.sql` | applied | 20261117192013 |
| `20261121101500_conflicts_finder_islands.sql` | applied | 20261117192313 |
| `20261121101600_booking_policy_branch_scope.sql` | applied | 20261117202023 |
| `20261121101700_cash_days_many_per_day.sql` | applied | 20261117205753 |
| `20261122100000_audit_flags_conflicts.sql` | applied | 20261117221010 |
| `20261122110000_follow_up_fee_full.sql` | applied | 20261118081606 |
| `20261122120000_walk_in_only_guard.sql` | applied | 20261118082404 |
| `20261123100000_staff_tasks.sql` | applied | 20261118084527 |
| `20261123100100_tasks_permission.sql` | applied | 20261118084845 |
| `20261123100200_merge_row_tasks.sql` | applied | 20261118085006 |
| `20261123100300_clinic_rules_call_reminders.sql` | applied | 20261118085120 |
| `20261123100400_merge_row_tasks_same_values.sql` | applied | 20261118085334 |
| `20261123200000_calling_patients_rules.sql` | applied | 20261118085210 |
| `20261123300000_doctor_day_status.sql` | applied | 20261118085011 |
| `20261123400000_set_my_gender.sql` | applied | 20261118084406 |
| `20261124100000_doctor_day_late_offline.sql` | applied | 20261118111744 |
| `20261124200000_call_items.sql` | applied | 20261118111633 |
| `20261125100000_doctor_day_blocked_since.sql` | applied | 20261118121529 |
| `20261125100001_moved_patient_period.sql` | applied | 20261118121531 |
| `20261125100002_record_money_approved_permission.sql` | applied | 20261118121533 |
| `20261125200000_call_items_was_and_closed.sql` | applied | 20261118121107 |
| `20261125200100_task_branch_guard.sql` | applied | 20261118121108 |
| `20261125300000_when_closed_rule.sql` | applied | 20261118121515 |
| `20261126100000_money_tasks.sql` | applied | 20261118130404 |
| `20261126100001_collect_approval.sql` | applied | 20261118130431 |
| `20261126100002_arrivals_stopped_guard.sql` | applied | 20261118130718 |
| `20261127100000_queue_not_here.sql` | applied | 20261118212156 |
| `20261127100100_queue_step_history.sql` | applied | 20261118231332 |
| `20261128100000_member_language.sql` | applied | 20261119002016 |
| `20261128100100_queue_moves_snapshot_text.sql` | applied | 20261119001641 |
| `20261129100000_doctor_absences.sql` | applied | 20261119081505 |
| `20261129100100_day_status_window.sql` | applied | 20261119081520 |
| `20261129100200_day_guard_window.sql` | applied | 20261119081544 |
| `20261129100300_absence_decisions.sql` | applied | 20261119092502 |
| `20261129100400_covered_for.sql` | applied | 20261119092528 |
| `20261129100500_call_items_groups.sql` | applied | 20261119092533 |
| `20261129100700_shift_change_audit.sql` | applied | 20261119095000 |
| `20261129100800_arrivals_absent_guard.sql` | applied | 20261119095939 |
| `20261129100900_detect_update_alias.sql` | applied | 20261119124532 |
| `20261130100000_branches_owner.sql` | applied | 20261119163406 |
| `20261130100100_payment_destinations.sql` | applied | 20261119163441 |
| `20261130100200_role_presets_assistant_cashier.sql` | applied | 20261119163459 |
| `20261130100300_staff_readiness.sql` | applied | 20261119163502 |
| `20261130100400_clinic_rules_setup.sql` | applied_other_name | 20261119152732 باسم `20261130100400_clinic_rules_setup` |
| `20261130100500_gulf_country_profiles.sql` | applied | 20261119163508 |
| `20261201100000_guide_marks.sql` | applied | 20261119171901 |
| `20261201100050_guide_marks_permission.sql` | applied | 20261119172036 |
| `20261201100100_help_and_guide_rules.sql` | applied | 20261119171930 |
| `20261202100000_expenses_tables.sql` | applied | 20261119195026 |
| `20261202100100_expense_rules.sql` | applied | 20261119195308 |
| `20261202100200_clinic_files_bucket.sql` | applied | 20261119195344 |
| `20261202100300_record_expense_flags_fix.sql` | applied | 20261119195458 |
| `20261202100400_expenses_bad_reversal_check.sql` | applied | 20261119195535 |
| `20261202100500_expenses_fk_indexes.sql` | applied | 20261119195647 |
| `20261210100000_doctor_pay_tables.sql` | applied | 20261120045201 |
| `20261210100100_doctor_pay_rules.sql` | applied | 20261120045349 |
| `20261210100200_doctor_pay_audit.sql` | applied | 20261120054158 |
| `20261215100000_growth_tables.sql` | applied | 20261123181135 |
| `20261215100100_growth_rules.sql` | applied | 20261123184011 |
| `20261215100150_growth_rules_b.sql` | applied | 20261123185514 |
| `20261215100160_growth_untag_row.sql` | applied | 20261123190407 |
| `20261215100200_growth_jobs.sql` | applied | 20261123185656 |
| `20261215100300_growth_platform.sql` | applied | 20261123204213 |
| `20261215100310_growth_admin_lookup.sql` | applied | 20261123204347 |
| `20261215100400_growth_fk_indexes.sql` | applied | 20261123220636 |
| `20261215100410_growth_reconnect_keeps_address.sql` | applied | 20261123230937 |
| `20261215100500_growth_bsuid.sql` | applied | 20261123231951 |
| `20261215100510_growth_bsuid_link.sql` | applied | 20261123232037 |
| `20261215100520_growth_send_heals_status.sql` | applied | 20261124011244 |
| `20261215100600_growth_flags_to_tags.sql` | applied | 20261124094307 |
| `20261215100700_growth_temperature_recompute.sql` | applied_other_name | 20261124102220 مدموج في `growth_temperature_and_dnm_reason` (غالبًا) |
| `20261215100710_growth_do_not_message_reason.sql` | applied_other_name | 20261124102220 مدموج في `growth_temperature_and_dnm_reason` (غالبًا) |
| `20261220100000_engine_tables.sql` | applied | 20261124160359 |
| `20261220100100_engine_rules.sql` | applied_other_name | engine_rules_1..4 (4 أجزاء) |
| `20261220100200_engine_jobs.sql` | applied | 20261124161718 |
| `20261220100300_engine_ingest.sql` | applied | 20261124165449 |
| `20261220100350_engine_flows.sql` | applied | 20261124185354 |
| `20261220100370_engine_safety.sql` | applied | 20261124192936 |
| `20261220100380_engine_rules_actions.sql` | applied | (متطبق بالاسم) |
| `20261220100400_engine_station4.sql` | applied | 20261124203923 |
| `20261220100450_engine_coach.sql` | applied | 20261124210143 |
| `20261220100500_engine_ai.sql` | applied | 20261124222722 |
| `20261220100600_engine_platform.sql` | applied | 20261124214626 |
| `20261220100700_engine_polish.sql` | applied | 20261124224932 |
| `20261230100000_ads_tables.sql` | applied | 20261125084915 |
| `20261230100100_ads_connect.sql` | applied | 20261125085207 |
| `20261230100200_ads_pull.sql` | applied | 20261125085305 |
| `20261230100300_ads_pull_jobs.sql` | applied | 20261125085325 |
| `20261230100400_ads_report.sql` | applied | 20261125085421 |
| `20261230100500_ads_outcomes.sql` | applied | 20261125085552 |
| `20261230100600_ads_send_wake.sql` | applied | 20261125085601 |
| `20261230100700_ads_checks.sql` | applied | 20261125085651 |
| `20261230100800_ads_console.sql` | applied | 20261125085721 |
| `20261230100900_ads_owner_choices.sql` | applied | 20261125090212 |
| `20261230101000_ads_sample_store.sql` | applied | 20261125091958 |
| `20261230101100_ads_sample_data.sql` | applied | 20261125092218 |
| `20261230101110_ads_sample_data_2.sql` | applied | 20261125092411 |
| `20261230101120_ads_sample_data_3.sql` | applied | 20261125092600 |
| `20261230101130_ads_sample_data_4.sql` | applied | 20261125092803 |
| `20261230101140_ads_sample_data_5.sql` | applied | 20261125092952 |
| `20270105100000_growth_tables.sql` | applied | 20261125112019 |
| `20270105100100_growth_marks.sql` | applied | 20261125112204 |
| `20270105100110_growth_audit_actions.sql` | applied | 20261125120842 |
| `20270105100200_growth_earned.sql` | applied | 20261125122933 |
| `20270105100210_growth_earned_speed.sql` | applied | 20261125123319 |
| `20270105100300_growth_report.sql` | applied | 20261125131729 |
| `20270105100400_growth_quality.sql` | applied | 20261125140246 |
| `20270105100500_growth_checks.sql` | applied | 20261125140357 |
| `20270105100600_growth_jobs.sql` | applied | 20261125140419 |
| `20270105100610_growth_nightly.sql` | applied | 20261125151246 |
| `20270105100700_growth_suggestions.sql` | applied | 20261125155129 |
| `20270105100800_growth_weekly.sql` | applied | 20261125155221 |
| `20270105100810_growth_weekly_cron.sql` | applied | 20261125165105 |
| `20270105100900_growth_console.sql` | applied | 20261125170235 |
| `20270110100000_ai_log.sql` | applied | 20261125151714 |
| `20270110100100_ai_log_audit.sql` | applied | 20261125153718 |
| `20270120100000_review_fixes.sql` | applied | 20261125213914 |
| `20270201100000_meta_value_checks.sql` | applied | 20261126113929 |
| `20270201100100_meta_value_consent.sql` | applied | 20261126105825 |
| `20270201100200_meta_value_outcomes.sql` | applied | 20261126105858 |
| `20270201100300_meta_value_nightly.sql` | applied | 20261126105911 |
| `20270210100000_pin_hash_private.sql` | applied | 20261127103312 |
| `20270210100100_undo_orphan_walk_ins.sql` | applied | 20261127104401 |
| `20270210100200_one_fold_routine.sql` | applied | 20261127113052 |
| `20270210100300_whatsapp_state_precedence.sql` | applied | 20261127112948 |
| `20270210100400_bill_photos_private.sql` | applied | 20261127112933 |
| `20270210100500_reception_payout_limit.sql` | applied | 20261127112937 |
| `20270215100000_permission_matrix.sql` | applied | 20261127114716 |
| `20270215100100_review_flags_clock_rules.sql` | applied | 20261127130340 |
| `20270215100200_clock_flags.sql` | applied | 20261127115933 |
| `20270215100300_sign_in_security.sql` | applied | 20261127121016 |
| `20270215100400_devices_manage.sql` | applied | 20261127122850 |
| `20270215100500_device_sessions_end.sql` | applied | 20261127130343 |
| `20270220100000_scheduling_model.sql` | applied | 20261127131226 |
| `20270220100100_scheduling_constraints.sql` | applied | 20261127141515 |
| `20270225100000_people_voice_country.sql` | applied | 20261127142052 |
| `20270225100100_exclusive_tag_groups.sql` | applied | 20261127144128 |
| `20270225100200_engine_gender_words.sql` | applied | 20261127142850 |
| `20270227100000_pay_schedule_orders_cash_in.sql` | applied | 20261127145113 |
| `20270301100000_meta_inbox.sql` | applied | 20261128164244 |
| `20270301100100_lead_becomes_patient.sql` | applied | 20261128164404 |
| `20270301100200_disconnect_whatsapp_only.sql` | applied | 20261128170823 |
| `20270301100300_meta_stored_page_token.sql` | applied | 20261128165758 |
| `20270305100000_sites_tables.sql` | applied | 20261201114816 |
| `20270305100010_sites_task_kind.sql` | applied | 20261201120305 |
| `20270305100100_sites_permissions.sql` | applied | 20261201114839 |
| `20270305100200_sites_functions.sql` | applied | 20261201115029 |
| `20270305100300_sites_form.sql` | applied | 20261201115120 |
| `20270305100400_sites_platform.sql` | applied | 20261201115146 |
| `20270305100500_sites_life_rule.sql` | applied | 20261201124445 |
| `20270305100600_sites_data_shape.sql` | applied | 20261201120123 |
| `20270305100610_sites_page_kind.sql` | applied | 20261201120306 |
| `20270305100700_sites_appointment_source_website.sql` | applied | 20261201122146 |
| `20270305100800_sites_close.sql` | applied | 20261201125804 |
| `20270305100810_sites_templates_description.sql` | applied | 20261201132811 |
| `20270310100000_sites_editor.sql` | applied | 20261201210903 |
| `20270320100000_online_booking_keys.sql` | applied | 20261201210705 |
| `20270320100100_online_booking_constraints.sql` | applied | 20261201212720 |
| `20270320100200_online_booking_permission.sql` | applied | 20261201210731 |
| `20270320100300_online_booking_holds.sql` | applied | 20261201210753 |
| `20270321010000_requested_status_rule.sql` | applied | 20261201214312 |
| `20270322010000_site_booking_core.sql` | applied | 20261201214058 |
| `20270322010100_site_booking_keys_cleanup.sql` | not_applied | مش متطبق: الدالة `site_booking_keys_clean()` وcron `site-booking-keys-clean` مش موجودين. الملف بيقول إن فيه DELETE والـmain session هي اللي تطبقه. أثره: جدول `site_booking_keys` هيكبر من غير تنظيف. |
| `20270322010200_site_booking_templates.sql` | applied | 20261201214821 |
| `20270322010300_site_booking_hold_rule.sql` | applied | 20261201215201 |
| `20270323010000_site_reports_core.sql` | applied_other_name | 20261201220247 باسم `20270323010000_site_reports_core` |
| `20270323010100_site_reports_report.sql` | applied_other_name | 20261201220337 باسم `20270323010100_site_reports_report` |
| `20270323010200_site_reports_templates.sql` | applied_other_name | 20261201220408 باسم `20270323010200_site_reports_templates` |
| `20270323010300_site_reports_capi.sql` | not_applied | مش متطبق (موثّق في `docs/SUPABASE.md` إنه مستني صاحب المشروع لأنه فيه DROP CONSTRAINT): `_site_outcome_queue()` والـtrigger `site_submissions_outcome` مش موجودين؛ الموقع بيبعت pixel من المتصفح بس. |
| `20270323010400_site_reports_wa_campaign.sql` | applied_other_name | 20261201221932 باسم `20270323010400_site_reports_wa_campaign` |
| `20270324010000_sites_more_consents.sql` | applied | 20261201223906 |
| `20270324010100_sites_more_hints.sql` | applied | 20261201224051 |
| `20270324010200_sites_more_ai.sql` | applied | 20261201224516 |
| `20270324010300_sites_more_urgent_keys.sql` | applied | 20261201231103 |
| `20270324010400_sites_more_urgent.sql` | applied | 20261201230012 |
| `20270324010500_sites_more_urgent_eval.sql` | applied | 20261201230052 |
| `20270325010000_sites_sec_neutral_answer.sql` | applied | 20261201234542 |
| `20270325010100_sites_sec_caps.sql` | applied | 20261201234610 |
| `20270325010200_sites_sec_no_show_answer.sql` | applied | 20261202100623 |
| `20270401010000_builder_v2_core.sql` | applied | 20261202163256 |
| `20270401010050_builder_v2_seed.sql` | applied_other_name | builder_v2_seed_lists / _library / _template_general / _template_dental / _template_landing |
| `20270401010100_builder_v2_platform.sql` | applied_other_name | builder_v2_platform_org_set / _site_set / _sites |
| `20270401010200_builder_v2_permission.sql` | applied | 20261202163931 |
| `20270401010300_builder_v2_storage_policy.sql` | applied | (متطبق بالاسم) |
| `20270403010000_builder_v2_c_media.sql` | applied | 20261202203914 |
| `20270403010100_builder_v2_c_library.sql` | applied | 20261202211724 |
| `20270403010200_builder_v2_c_history.sql` | applied | 20261202210618 |
| `20270403010300_builder_v2_c_limits.sql` | applied | 20261202211017 |
| `20270403010400_builder_v2_c_ai.sql` | applied | 20261202211338 |
| `20270404010100_builder_v2_library_refresh.sql` | applied | 20261202215800 |
| `20270501010000_design_language_schema.sql` | applied | 20261203091422 |
| `20270501010100_design_language_seed.sql` | applied_other_name | design_language_seed_library / _retire_library / _template_atelier / _templates |
| `20270502010000_design_gaps_profiles.sql` | applied | 20261203094840 |
| `20270502010100_design_gaps_catalog.sql` | applied | 20261203102527 |
| `20270502010200_design_gaps_stock_fix.sql` | applied | 20261203103235 |
| `20270503010100_design_library_seed.sql` | applied_other_name | design_library_seed_p01..p13 |
| `20270504010000_design_fix_proof.sql` | applied | 20261203135623 |
| `20270504010100_design_library_seed_v2.sql` | applied_other_name | design_library_seed_v2_p01..p19 |
| `20270505010000_design_fix2_proof_promises.sql` | applied | 20261203161513 |
| `20270505010100_design_library_seed_v3.sql` | applied_other_name | design_library_seed_v3_p01..p20 |
| `20270506010000_design_fix3_proof_equipment.sql` | applied | 20261203182145 |
| `20270506010100_design_library_seed_v4.sql` | applied_other_name | design_library_seed_v4_p01..p09 (+p02a..j) |
| `20270507010100_design_library_seed_v5.sql` | applied_other_name | design_library_seed_v5_p01..p09 (+p02a..j, resend x2) |
| `20270508010100_design_library_seed_v6.sql` | applied_other_name | design_library_seed_v6_p01..p05 |
| `20270509010100_design_library_seed_v7.sql` | applied_other_name | design_library_seed_v7_p01..p06 (الـcommit e10d68d بيقول "not applied" بس هو متطبق على أجزاء) |

</details>


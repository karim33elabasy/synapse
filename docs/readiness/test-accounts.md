# حسابات الاختبار (QA) — المرحلة 0

> كل البيانات هنا وهمية، على مشروع Supabase `cusbnavrvygblecvqlcj` (الـstaging الفعلي). الباسوردات والـPINs **مش مكتوبة هنا ولا في أي ملف**:
> موجودة بس في Supabase Vault في secret واحد اسمه `qa_test_accounts` (JSON فيه role, clinic, sign_in_name, email, password, pin).
> اقراه من SQL editor كـ`postgres`: `select decrypted_secret from vault.decrypted_secrets where name = 'qa_test_accounts';`

## العيادات

| العيادة | النوع | الفروع (code) | البيانات |
| --- | --- | --- | --- |
| QA عيادة أ | أسنان | `QAA` (جهاز واحد `QA PC 1`) | 60 مريض، 2 دكتور، 69 حجز، 23 زيارة/فاتورة، 20 دفعة، يوم خزنة واحد |
| QA عيادة ب | متعددة التخصصات (باطنة، أطفال، جلدية) | `QBA`, `QBB` (جهاز لكل فرع) | 45 مريض، 3 دكاترة، 99 حجز، 33 زيارة/فاتورة، 28 دفعة، يوم خزنة واحد |

البيانات اتعملت بالسكريبت `supabase/qa/seed_qa.sql` (بيعدي من نفس الـRPCs بتاعة التطبيق، ويتعاد تشغيله من غير ما يكرر حاجة).

## الحسابات

اسم الدخول في التطبيق هو الجزء اللي قبل `@` (مثلًا `qa-a-owner`). الدومين لازم يكون `staff.synapse.invalid` لأن باب الدخول في التطبيق (`staff-sign-in`) مش بيقبل غيره؛ وهو دومين `.invalid` محجوز ومستحيل يستقبل إيميل.
كل الحسابات `must_change_password = false`، وكل حساب ليه PIN (6 أرقام) متسجل بنفس طريقة التطبيق، ومسجّل على أجهزة عيادته.

| الدور (`roles.key`) | العيادة | الإيميل | الباسورد |
| --- | --- | --- | --- |
| owner | QA عيادة أ | `qa-a-owner@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| branch_manager | QA عيادة أ | `qa-a-manager@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| receptionist | QA عيادة أ | `qa-a-reception@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| accountant | QA عيادة أ | `qa-a-accountant@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| cashier | QA عيادة أ | `qa-a-cashier@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| doctor (مربوط بـ د. أحمد عبد الرحمن الشرقاوي) | QA عيادة أ | `qa-a-doctor@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| room_assistant | QA عيادة أ | `qa-a-assistant@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| owner | QA عيادة ب | `qa-b-owner@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| branch_manager | QA عيادة ب | `qa-b-manager@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| receptionist | QA عيادة ب | `qa-b-reception@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| accountant | QA عيادة ب | `qa-b-accountant@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| cashier | QA عيادة ب | `qa-b-cashier@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| doctor (مربوط بـ د. محمود عبد العزيز) | QA عيادة ب | `qa-b-doctor@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |
| room_assistant | QA عيادة ب | `qa-b-assistant@staff.synapse.invalid` | password: in Vault `qa_test_accounts` |

مفيش حساب platform admin للاختبار (متعملش عن قصد؛ ده صلاحية عالية ومحتاج قرار من صاحب المشروع).

## Smoke test (2026-12-06)

كل حساب من الـ14 عمل sign-in على `POST /auth/v1/token?grant_type=password` بالـpublishable key ونجح (200)، وبالـJWT بتاعه
عمل `GET /rest/v1/<table>?select=org_id` على `contacts`, `appointments`, `payments`, `members`, `expenses`, `doctor_earnings`, `audit_log`:

| العيادة | contacts | appointments | payments | members | صفوف من عيادة تانية |
| --- | --- | --- | --- | --- | --- |
| QA عيادة أ (الـ7 أدوار) | 60 | 69 | 20 | 7 | 0 |
| QA عيادة ب (الـ7 أدوار) | 45 | 99 | 28 | 7 | 0 |

ده smoke test بس (كل دور شاف صفوف عيادته ومشافش صفوف عيادة تانية). مصفوفة الصلاحيات الكاملة لكل دور في المرحلة 3.
الاختبار اتعمل من جوه قاعدة البيانات (`pg_net`) عشان الباسوردات متطلعش برا الـVault.

## ملاحظات للمختبر

- كل الأرقام وهمية في النطاق `0100000xxxx` / `+20100000xxxx`. مرضى رقم 31–34 في كل عيادة متسجلين بصيغ أرقام "زي ما اتكتبت" (`010 0000 xxxx`, `+20 100 ...`, `0020...`) عن قصد لاختبار البحث.
- مرضى 12 و13 نفس الاسم بهمزة ومن غير (`أحمد محمد علي الجمال` / `احمد محمد على الجمال`) ونفس الرقم — لاختبار الدمج والبحث.
- مرضى 21–23 عيلة على رقم واحد (أم + ابن + بنت).
- كل خامس مريض "ملف فاضي" (اسم ورقم بس).
- فيه حجزين في نفس الميعاد لنفس الدكتور في أول يوم شغل بعد 2026-12-06 (اتسجل `booking_conflicts`).
- الفواتير: كل 11 فاتورة واحدة بخصم 100% (من المالك)، وكل 5 فواتير خصم 10%، وكل 6 فواتير دفع نص المبلغ، وكل 13 فاتورة مدفوعتش.
- الفواتير اتسجلت بأثر رجعي، فطلعت `review_flags` من نوع `late_entry`، وأول تشغيل سجّل الفواتير باسم الكاشير (مالوش `visits.record`) فطلعت كمان `no_permission` — موجودين كبنود مراجعة للمالك.

# ربط واتساب عيادة بـ Synapse — دليل فريق Synapse
# Connecting a clinic's WhatsApp to Synapse — Synapse team guide

> **للفريق فقط.** الدليل ده بيشرح ازاي نربط رقم واتساب عيادة واحدة بـ Synapse عن طريق WhatsApp Cloud API من Meta.
> العربي الأول، والإنجليزي بعده (نفس الخطوات ونفس الصور).
>
> **Team only.** How to connect one clinic's WhatsApp number to Synapse through Meta's WhatsApp Cloud API.
> Arabic first, then English (same steps, same screenshots).

**ممنوع في الدليل ده وفي أي رسالة للعميل:** أرقام تليفونات حقيقية، أو توكنات، أو app secret، أو إيميلات شخصية.
التوكن والـ app secret بيتكتبوا **في لوحة التحكم بس** (تبويب WhatsApp)، ومحدش يبعتهم على واتساب أو إيميل.

**Never in this guide or in any message to a clinic:** real phone numbers, tokens, app secrets or personal e-mails.
The token and app secret are typed **only in the admin console** (WhatsApp tab); nobody sends them by chat or e-mail.

---

## العربي

### قبل ما نبدأ — المطلوب من العيادة

- **بيزنس على Meta باسم العيادة وبأوراقها هي** (سجل تجاري، بطاقة ضريبية، فاتورة مرافق أو عقد باسم العيادة).
  الحساب ملك العيادة مش ملك Synapse. لو العيادة سابتنا، رقمها وحسابها بيفضلوا معاها.
- **رقم تليفون جديد** مش متسجل على تطبيق واتساب العادي ولا واتساب بيزنس. لو الرقم عليه واتساب لازم يتمسح
  الحساب من التطبيق الأول (Settings › Account › Delete account)، وده بيمسح المحادثات القديمة.
  الرقم لازم يقدر يستقبل SMS أو مكالمة عشان كود التفعيل.
- **رابط سياسة خصوصية** للعيادة (صفحة على موقعها، أو صفحة بسيطة نعملها لها).
- **كارت أو وسيلة دفع** باسم العيادة (الخطوة 8).
- حد من العيادة معاه صلاحية **Admin** على الـ Business Portfolio يبقى معانا وإحنا بنعمل الخطوات (شاشة مشتركة أو في العيادة).

### 1. البيزنس بتاع العيادة على Meta

1. ادخل على `business.facebook.com` بحساب صاحب العيادة واعمل **Business Portfolio** باسم العيادة القانوني.
2. من **Settings › Business info** كمّل البيانات: الاسم القانوني، العنوان، الموقع، تليفون العيادة الأرضي.
3. من **Security Center › Business verification** ارفع أوراق العيادة. التوثيق ممكن ياخد من يوم لكام يوم؛
   نقدر نكمل باقي الخطوات وإحنا مستنيين، بس من غير توثيق Meta بتحط حد صغير للرسايل.

![screenshot: Business Portfolio باسم العيادة](images/whatsapp-setup/01-business-portfolio.png)
![screenshot: Business verification ورفع الأوراق](images/whatsapp-setup/02-business-verification.png)

### 2. نعمل الـ App على Meta (نوع Business)

1. ادخل على `developers.facebook.com` › **My Apps › Create app**.
2. اختار **Other** ثم نوع **Business**، واكتب اسم زي «Synapse – اسم العيادة»، واربطه بالـ Business Portfolio بتاع العيادة.
3. من **App settings › Basic**: حط **Privacy Policy URL** ورابط الشروط لو موجود، واختار **Category**، واحفظ.
4. خلّي الـ App في وضع **Live** (الزرار فوق في الصفحة: App mode › Live). من غير Live مش هتوصل رسايل من أرقام حقيقية.

![screenshot: Create app ونوع Business](images/whatsapp-setup/03-create-app-business.png)
![screenshot: App settings › Basic مع Privacy Policy URL](images/whatsapp-setup/04-app-basic-privacy.png)
![screenshot: App mode على Live](images/whatsapp-setup/05-app-live-mode.png)

### 3. نضيف منتج WhatsApp

1. في الـ App › **Add products** › **WhatsApp › Set up**.
2. اختار الـ Business Portfolio بتاع العيادة. Meta هتعمل **WhatsApp Business Account** (WABA) ورقم تجريبي؛ مش هنستخدم الرقم التجريبي.
3. من **WhatsApp › API Setup › Add phone number**: اكتب **اسم العرض** (اسم العيادة زي ما الناس هتشوفه)، والفئة،
   والرقم الجديد، وفعّله بالكود اللي هيوصل SMS أو مكالمة.
4. اسم العرض بيتراجع من Meta؛ لو اترفض عدّله بحيث يطابق اسم العيادة في الأوراق.

![screenshot: Add products › WhatsApp](images/whatsapp-setup/06-add-whatsapp-product.png)
![screenshot: Add phone number واسم العرض](images/whatsapp-setup/07-add-phone-number.png)

### 4. System user وتوكن طويل الأجل

التوكن المؤقت اللي في صفحة API Setup بيخلص بعد 24 ساعة، **ماتستخدموش**.

1. `business.facebook.com` › **Settings › Users › System users › Add** — اسم زي «synapse-api»، والدور **Admin**.
2. **Assign assets**:
   - **Apps** › الـ App اللي عملناه › **Full control**.
   - **WhatsApp accounts** › الـ WABA بتاع العيادة › **Full control**.
3. **Generate new token** › اختار الـ App › **Token expiration: Never** › وعلّم الصلاحيات التلاتة:
   - `whatsapp_business_messaging`
   - `whatsapp_business_management`
   - `business_management`
4. انسخ التوكن **مرة واحدة** والصقه على طول في لوحة التحكم (خطوة 6). ماتحفظهوش في ملف ولا في شات.
   لو ضاع، اعمل توكن جديد.

![screenshot: System users › Add بدور Admin](images/whatsapp-setup/08-system-user-add.png)
![screenshot: Assign assets للـ App والـ WABA](images/whatsapp-setup/09-system-user-assets.png)
![screenshot: Generate token — Never والصلاحيات التلاتة](images/whatsapp-setup/10-generate-token.png)

### 5. نقرا الـ IDs والـ App secret

- **Phone number ID**: من **WhatsApp › API Setup**، تحت الرقم الجديد (أرقام بس).
- **WhatsApp Business account ID**: في نفس الصفحة (أرقام بس).
- **App secret**: من **App settings › Basic › App secret › Show** (هيطلب باسورد فيسبوك).

![screenshot: Phone number ID و WhatsApp Business account ID](images/whatsapp-setup/11-ids-api-setup.png)
![screenshot: App secret في App settings › Basic](images/whatsapp-setup/12-app-secret.png)

### 6. نربط من لوحة التحكم (تبويب WhatsApp)

لوحة تحكم Synapse › **Clinics** › افتح العيادة › تبويب **WhatsApp** › املا الفورم:

| الخانة | إيه هي |
|---|---|
| **Phone number ID** | رقم الـ ID من خطوة 5 (مش رقم التليفون). |
| **WhatsApp Business account ID** | رقم الـ WABA من خطوة 5. |
| **Display phone** | الرقم زي ما الريسبشن هتشوفه، بالصيغة الدولية `+20 …`. للعرض بس. |
| **Access token** | توكن الـ system user من خطوة 4. |
| **App secret** | من خطوة 5. بيستخدم عشان نتأكد إن الرسايل جاية من Meta فعلاً. |
| **Token expiry date** | سيبها فاضية لو التوكن Never. لو حطيت تاريخ، اللوحة هتنبهك قبلها بـ 14 يوم. |

اضغط **Connect**. التوكن والـ secret بيتحفظوا متشفرين على السيرفر وبيتمسحوا من الفورم.
هيظهر **مرة واحدة بس**: **Receiving address** و **Verify token** — سيب الصفحة مفتوحة لحد ما تخلص خطوة 7.
لو قفلتها قبل ما تنسخهم، اعمل **Connect again with new keys** (هيطلع عنوان وتوكن جداد).

![screenshot: تبويب WhatsApp وفورم الربط](images/whatsapp-setup/13-console-connect-form.png)
![screenshot: Receiving address و Verify token مع زرار Copy](images/whatsapp-setup/14-console-issued-values.png)

### 7. الـ Webhook في الـ App

1. في الـ App › **WhatsApp › Configuration › Webhook › Edit**.
2. **Callback URL** = الـ Receiving address، و **Verify token** = الـ Verify token. اضغط **Verify and save**.
3. تحت **Webhook fields** دوّر على **`messages`** واضغط **Subscribe**.
4. اربط الـ App بالـ WABA (مرة واحدة لكل عيادة) من أي جهاز عليه `curl`، بالتوكن مكان `<TOKEN>`:

   ```bash
   curl -X POST "https://graph.facebook.com/v21.0/<WABA_ID>/subscribed_apps" \
     -H "Authorization: Bearer <TOKEN>"
   ```

   الرد المفروض يبقى `{"success": true}`.
5. لو حالة الرقم في **WhatsApp Manager** مش **Connected**، سجّله برقم سري من 6 أرقام (تختاره العيادة وتحتفظ بيه):

   ```bash
   curl -X POST "https://graph.facebook.com/v21.0/<PHONE_NUMBER_ID>/register" \
     -H "Authorization: Bearer <TOKEN>" -H "Content-Type: application/json" \
     -d '{"messaging_product":"whatsapp","pin":"<6_DIGITS>"}'
   ```

   امسح الأوامر دي من الـ history بعدها (`history -c`) عشان التوكن.

![screenshot: Webhook — Callback URL و Verify token](images/whatsapp-setup/15-webhook-callback.png)
![screenshot: Webhook fields — messages Subscribed](images/whatsapp-setup/16-webhook-messages-field.png)

### 8. وسيلة الدفع

1. `business.facebook.com` › **WhatsApp Manager › Overview** (أو **Billing & payments**) › **Add payment method** — كارت العيادة، باسمها.
2. ليه: من غيرها Meta بتقفل الإرسال بعد الحد المجاني. لوحة التحكم بتعد **رسايل الخدمة المجانية** (الردود على
   رسايل الناس) لحد **1,000 في الشهر**؛ بعدها ورسايل القوالب (Templates) محتاجين وسيلة دفع.
   الأسعار والحدود دي بتاعة Meta وبتتغير — راجع صفحة الأسعار بتاعتهم قبل ما تكلم العيادة عن أرقام.
3. **نافذة مجانية من الإعلانات:** لما حد يدوس على إعلان «Click to WhatsApp» ويكتب للعيادة، المحادثة دي مجانية
   لمدة **72 ساعة** (Free entry point). Synapse بيعلّم المحادثة دي إنها جاية من إعلان.

![screenshot: Add payment method في WhatsApp Manager](images/whatsapp-setup/17-payment-method.png)

### 9. التجربة

1. من موبايل تاني (مش رقم العيادة) ابعت «مرحبا» لرقم العيادة الجديد.
2. في تطبيق Synapse على كمبيوتر العيادة: الرسالة لازم تظهر في **Inbox** خلال ثواني، والكمبيوتر يعمل تنبيه.
3. رد من Synapse، واتأكد إن الرد وصل الموبايل وعليه علامتين.
4. في لوحة التحكم › تبويب WhatsApp: اضغط على العيادة تاني وشوف الحالة والجودة وحد الرسايل.
5. لو الرسالة موصلتش: راجع خطوة 7 (Callback URL، `messages` Subscribed، `subscribed_apps`)، وإن الـ App **Live**.
   لو الحالة **broken · signature failed**: الـ App secret غلط — اربط تاني بالـ secret الصح.

![screenshot: رسالة التجربة في Inbox](images/whatsapp-setup/18-test-inbox.png)
![screenshot: الرد واصل على الموبايل](images/whatsapp-setup/19-test-reply-phone.png)

### 10. القوالب (Templates) — للـ flows والإرسال والشباك مقفول (specs/017)

1. **نشترك في حقول القوالب:** في نفس صفحة **WhatsApp › Configuration › Webhook fields** (خطوة 7) اضغط
   **Subscribe** على التلاتة دول كمان:
   - `message_template_status_update` — قبول، رفض (ومعاه السبب)، إيقاف، تعطيل.
   - `template_category_update` — لما Meta تنقل قالب لفئة تانية (مثلًا من خدمي لتسويقي).
   - `message_template_quality_update` — جودة القالب (أخضر، أصفر، أحمر).

   أول إشعار قالب يوصل بيعلّم الربط في لوحة التحكم إن الحقول دي شغالة. لو العيادة لسه مش مشتركة، القرارات مش
   هتوصل لوحدها؛ ساعتها في التطبيق: **الأتمتة › الرسايل › شوف قرارات Meta** بيقراها بإيده.
2. **صلاحية التوكن:** التوكن (خطوة 4) لازم يكون فيه `whatsapp_business_management` عشان Synapse تعمل القوالب
   وتمسحها، و`whatsapp_business_messaging` عشان تبعت.
3. **الحدود بتاعة Meta:**
   - **250 قالب** للبيزنس اللي مش موثّق، و**6,000** للبيزنس الموثّق (Business verification).
   - **100 قالب جديد في الساعة** بالكتير لكل حساب.
   - كل لغة قالب لوحدها (العربي قالب والإنجليزي قالب تاني).
   - اسم القالب عند Meta هو `<key>_v<الإصدار>` (زي `crown_reminder_v2`). تعديل قالب مقبول بيعمل إصدار جديد
     بيتراجع لوحده، والقديم بيفضل يتبعت لحد ما الجديد يتقبل، وبعدها القديم بيتأرشف.
   - القالب اللي يتمسح عند Meta، اسمه مينفعش يترجع يتستخدم **30 يوم**.
   - القالب اللي ميتبعتش **12 شهر** Meta ممكن تأرشفه.
4. **لما قالب يترفض — يعني إيه وإزاي نتصرف:**
   - السبب بيظهر في **الأتمتة › الرسايل** جنب كلمة «مرفوض»، وفي سطر تحت اسم الرسالة.
   - أشهر الأسباب: متغير في أول أو آخر النص، متغيرات كتير قصاد كلام قليل، لينك مبيفتحش، كلام تسويقي في
     قالب «خدمي»، أو محتوى ممنوع في سياسات Meta (Commerce / Business policy).
   - الحل الطبيعي: **عدّل وابعت تاني** من نفس الشاشة؛ نفس القالب بيرجع للمراجعة بنفس الاسم.
   - **الاستئناف (Appeal):** لو شايفين إن الرفض غلط — `business.facebook.com` › **WhatsApp Manager › Message templates**
     › نختار القالب › **Request review** (أو من **Business Support Home** › الحساب › القالب المرفوض). القرار عادة
     خلال يوم لـ 3 أيام، ولما يتقبل بيوصلنا لوحده.
   - **الإيقاف والتعطيل:** لو الناس عملت بلوك أو ريبورت كتير، Meta بتوقف القالب مؤقتًا (Paused) وبعدين ممكن تعطّله
     (Disabled). الـ flows ساعتها بتروح للبديل (إرسال بالإيد أو مكالمة). نعدّل الكلام ونبعت إصدار جديد.
5. **وسيلة الدفع للرسايل التسويقية:** رسايل القوالب **التسويقية** (والخدمية برّه الشبابيك المجانية) بتتحاسب، ومن
   غير وسيلة دفع (خطوة 8) Meta بترفض إرسالها. كمان Synapse عندها **حد صرف يومي لكل عيادة** (افتراضي 5 دولار)
   بيتغيّر من لوحة التحكم بس؛ لما يخلص، الرسايل المدفوعة بتستنى لليوم اللي بعده والمجانية بتمشي.
6. **رقم تجربة:** في التطبيق › **الإعدادات › الرسايل** حط رقم تليفون (لحد 5 أرقام) عشان تجرّب الـ flows عليه
   قبل ما تشغّلها.

### 11. حساب الإعلانات ومكان استلام النتايج (Ad account و dataset) — specs/018

الهدف: صاحب العيادة يشوف في **التقارير › من الإعلان للخزنة** كل إعلان صرف كام وجاب كام، وMeta تعرف مين من الإعلانات حجز
وجه ودفع. ده كله على نفس البيزنس ونفس الـ system user بتوع الخطوات 1–4. الوقت المتوقع: أقل من 20 دقيقة.

1. **نربط الـ system user بحساب الإعلانات:** `business.facebook.com` › **Business settings › Users › System users** ›
   نختار الـ system user › **Assign assets** › **Ad accounts** › نختار حساب إعلانات العيادة › صلاحية
   **View performance** (كفاية؛ مش محتاجين Manage). لو العيادة عندها أكتر من حساب إعلانات (لحد 5) نربطهم كلهم.
2. **مكان استلام النتايج (Dataset):** في **Events Manager** › **Connect data sources** › **WhatsApp** نربط dataset
   بحساب الواتساب بتاع العيادة (لو مش موجود؛ Synapse مبتعملوش لوحدها). بعدين نرجع لـ **System users › Assign assets** ›
   **Datasets** (أو Pixels) › نختار الـ dataset › صلاحية **Manage**.
3. **توكن جديد للإعلانات:** على نفس الـ system user › **Generate new token** › نختار الـ App › الصلاحيات:
   `ads_read`، `whatsapp_business_management`، `whatsapp_business_manage_events` › مدة **Never** لو متاحة.
   ننسخ التوكن مرة واحدة ونحطه في لوحة التحكم على طول (ميتحفظش في أي مكان تاني).
4. **قيود مشاركة البيانات:** في **Events Manager** › الـ dataset › **Settings** › لو فيه تنبيه «Data sharing
   restrictions» أو «restricted events» (بيحصل مع العيادات والصحة) **ناخد صورة للشاشة** ونبعتها لصاحب Synapse؛
   الأحداث الممنوعة بتتقفل للعيادة دي ومبتتبعتش.
5. **الأحداث التلقائية مقفولة:** في **Business Suite › WhatsApp accounts › Privacy and data sharing** نتأكد إن
   **Automatic events** **مقفولة** (بتقرا المحادثات وبتعدّ الدفع مرتين جنب اللي Synapse بتبعته).
6. **كود التجربة (Test event code):** في **Events Manager** › الـ dataset › **Test events** ننسخ الكود (زي `TEST12345`).
7. **في لوحة التحكم:** العيادة › تبويب **Ads**:
   - **Ad account IDs:** من Ads Manager (رقم الحساب، `act_` ممكن يتشال). لحد 5 مفصولين بفاصلة.
   - **Dataset ID:** اختياري؛ لو فاضي Synapse بتقرا الـ dataset المربوط بحساب الواتساب.
   - **Facebook page ID:** اختياري؛ للنتايج اللي ملهاش click id (إعلانات الـ Status).
   - **Access token:** التوكن بتاع خطوة 3 › **Check and connect**. Synapse بتتأكد من الصلاحيات والحساب والـ dataset،
     وبعدين بتقرا صرف الإعلانات (لحد 12 شهر لورا من أول لمسة إعلان) في الخلفية.
   - **Test mode…:** نحط كود التجربة ونشغّل وضع التجربة لحد ما نشوف الأحداث في **Test events**، وبعدين نقفله.
   - عيادة لسه ملهاش حساب إعلانات: **Connect sample account** بيوصّل الحساب التجريبي المسجّل (أكتوبر 2026) عشان
     نجرّب كل حاجة؛ ولما الحساب الحقيقي يجهز: **Go live** (بيمسح بيانات التجربة) وبعدين الربط العادي.
8. **العيادات في الخليج:** إرسال النتايج لـ Meta **مقفول** لحد ما صاحب العيادة يشغّله من **الإعدادات › الإعلانات**
   (أو فريق Synapse من اللوحة بعد موافقته).
9. **لما الربط يترفض — يعني إيه:**
   - `no_ads_read` — التوكن من غير `ads_read`: نعمل توكن جديد (خطوة 3).
   - `no_events_permission` — التوكن من غير `whatsapp_business_manage_events`: توكن جديد؛ لو Meta مش بتديها من غير
     App Review، الصرف والتقرير بيشتغلوا عادي والنتايج بتستنى.
   - `account_not_assigned` — حساب الإعلانات مش مربوط بالـ system user (خطوة 1)، أو الرقم غلط.
   - `dataset_not_found` — الـ dataset مش مربوط بالواتساب أو مش متاح للـ system user (خطوة 2)، أو الرقم غلط.
   - `account_in_other_clinic` — الحساب ده متوصّل بعيادة تانية في Synapse؛ لازم يتفصل منها الأول.
   - `no_whatsapp` — العيادة لسه ملهاش واتساب متوصّل: نوصّله الأول أو نكتب الـ Dataset ID.
   - `token_expired` / `token_revoked` — نعمل توكن جديد ونستخدم **Reconnect** (الأيام اللي فاتت بترجع مع السحب الجاي).

### لما Synapse تتسجل كشركة / Tech Provider — إيه اللي هيتغير

- **ربط بضغطة واحدة (Embedded Signup):** العيادة تدوس «Connect WhatsApp» جوه Synapse، تدخل بحساب فيسبوك،
  تختار أو تعمل البيزنس والرقم، وخلاص. مفيش App لكل عيادة، ولا system user، ولا نسخ توكن أو secret؛
  الـ webhook بيبقى واحد على الـ App بتاعنا.
- **Coexistence:** العيادة تقدر تفضل تستخدم **تطبيق واتساب بيزنس** على **نفس الرقم** اللي عليه دلوقتي، والرسايل
  تتزامن بين التطبيق و Synapse. يعني مش لازم رقم جديد، ومحادثات آخر كام شهر بتتنقل.
- **المطلوب مننا:** Business Portfolio موثّق باسم Synapse، App بتاعنا عدّى **App Review** لصلاحيات
  `whatsapp_business_messaging` و `whatsapp_business_management`، والتسجيل كـ **Tech Provider** عند Meta.
- العيادات اللي اتربطت بالطريقة اليدوية دي تفضل شغالة؛ ننقلها على مهلنا.

---

## English

### Before we start — what the clinic needs

- **A Meta business in the clinic's own name, with its own papers** (commercial register, tax card, a utility bill
  or lease in the clinic's name). The account belongs to the clinic, not to Synapse. If the clinic leaves us, it keeps
  its number and account.
- **A new phone number** that is not on the WhatsApp app or the WhatsApp Business app. If it is, delete that account
  in the app first (Settings › Account › Delete account); this removes its old chats. The number must receive an SMS
  or a call for the code.
- **A privacy policy URL** for the clinic (a page on its site, or a simple page we make for it).
- **A card or payment method** in the clinic's name (step 8).
- Someone from the clinic with **Admin** rights on the Business Portfolio, with us while we do the steps (shared screen or on site).

### 1. The clinic's business on Meta

1. Go to `business.facebook.com` with the clinic owner's account and create a **Business Portfolio** under the clinic's legal name.
2. In **Settings › Business info** fill in the legal name, address, website and the clinic's landline.
3. In **Security Center › Business verification** upload the clinic's papers. It takes from a day to a few days; we can
   go on meanwhile, but until it is verified Meta keeps a low messaging limit.

![screenshot: Business Portfolio in the clinic's name](images/whatsapp-setup/01-business-portfolio.png)
![screenshot: Business verification and papers](images/whatsapp-setup/02-business-verification.png)

### 2. Create the Meta app (Business type)

1. `developers.facebook.com` › **My Apps › Create app**.
2. Choose **Other**, then type **Business**; name it like "Synapse – clinic name" and link it to the clinic's Business Portfolio.
3. **App settings › Basic**: set the **Privacy Policy URL** (and terms if any), pick a **Category**, save.
4. Put the app in **Live** mode (App mode toggle at the top). Without Live, messages from real numbers do not arrive.

![screenshot: Create app, Business type](images/whatsapp-setup/03-create-app-business.png)
![screenshot: App settings › Basic with Privacy Policy URL](images/whatsapp-setup/04-app-basic-privacy.png)
![screenshot: App mode set to Live](images/whatsapp-setup/05-app-live-mode.png)

### 3. Add the WhatsApp product

1. In the app › **Add products** › **WhatsApp › Set up**.
2. Pick the clinic's Business Portfolio. Meta creates a **WhatsApp Business Account** (WABA) and a test number; we do not use the test number.
3. **WhatsApp › API Setup › Add phone number**: the **display name** (the clinic's name as people will see it), the
   category, the new number; verify it with the code by SMS or call.
4. Meta reviews the display name; if it is refused, change it to match the clinic's name on its papers.

![screenshot: Add products › WhatsApp](images/whatsapp-setup/06-add-whatsapp-product.png)
![screenshot: Add phone number and display name](images/whatsapp-setup/07-add-phone-number.png)

### 4. A system user and a long-lived token

The temporary token on the API Setup page ends after 24 hours. **Do not use it.**

1. `business.facebook.com` › **Settings › Users › System users › Add** — a name like "synapse-api", role **Admin**.
2. **Assign assets**:
   - **Apps** › the app we made › **Full control**.
   - **WhatsApp accounts** › the clinic's WABA › **Full control**.
3. **Generate new token** › pick the app › **Token expiration: Never** › tick the three permissions:
   - `whatsapp_business_messaging`
   - `whatsapp_business_management`
   - `business_management`
4. Copy the token **once** and paste it straight into the admin console (step 6). Do not save it in a file or a chat.
   If it is lost, generate a new one.

![screenshot: System users › Add, Admin role](images/whatsapp-setup/08-system-user-add.png)
![screenshot: Assign assets: the app and the WABA](images/whatsapp-setup/09-system-user-assets.png)
![screenshot: Generate token — Never and the three permissions](images/whatsapp-setup/10-generate-token.png)

### 5. Read the IDs and the app secret

- **Phone number ID**: **WhatsApp › API Setup**, under the new number (digits only).
- **WhatsApp Business account ID**: same page (digits only).
- **App secret**: **App settings › Basic › App secret › Show** (asks for the Facebook password).

![screenshot: Phone number ID and WhatsApp Business account ID](images/whatsapp-setup/11-ids-api-setup.png)
![screenshot: App secret in App settings › Basic](images/whatsapp-setup/12-app-secret.png)

### 6. Connect from the admin console (WhatsApp tab)

Synapse Control Center › **Clinics** › open the clinic › **WhatsApp** tab › fill in the form:

| Field | What it is |
|---|---|
| **Phone number ID** | The ID from step 5 (not the phone number). |
| **WhatsApp Business account ID** | The WABA ID from step 5. |
| **Display phone** | The number as reception sees it, international form `+20 …`. Display only. |
| **Access token** | The system user's token from step 4. |
| **App secret** | From step 5. Used to check that each notice really comes from Meta. |
| **Token expiry date** | Leave empty for a "Never" token. With a date, the console warns 14 days before. |

Press **Connect**. The token and secret are stored encrypted on the server and cleared from the form.
The console then shows, **once only**, the **Receiving address** and the **Verify token** — keep the page open until
step 7 is done. If it was closed before copying them, use **Connect again with new keys** (it issues new ones).

![screenshot: WhatsApp tab and the connect form](images/whatsapp-setup/13-console-connect-form.png)
![screenshot: Receiving address and Verify token with Copy buttons](images/whatsapp-setup/14-console-issued-values.png)

### 7. The app's webhook

1. In the app › **WhatsApp › Configuration › Webhook › Edit**.
2. **Callback URL** = the Receiving address; **Verify token** = the Verify token. Press **Verify and save**.
3. Under **Webhook fields**, find **`messages`** and press **Subscribe**.
4. Subscribe the app to the WABA (once per clinic) from any machine with `curl`, with the token in place of `<TOKEN>`:

   ```bash
   curl -X POST "https://graph.facebook.com/v21.0/<WABA_ID>/subscribed_apps" \
     -H "Authorization: Bearer <TOKEN>"
   ```

   The answer should be `{"success": true}`.
5. If the number's status in **WhatsApp Manager** is not **Connected**, register it with a 6-digit PIN (the clinic chooses it and keeps it):

   ```bash
   curl -X POST "https://graph.facebook.com/v21.0/<PHONE_NUMBER_ID>/register" \
     -H "Authorization: Bearer <TOKEN>" -H "Content-Type: application/json" \
     -d '{"messaging_product":"whatsapp","pin":"<6_DIGITS>"}'
   ```

   Clear the shell history afterwards (`history -c`) because of the token.

![screenshot: Webhook — Callback URL and Verify token](images/whatsapp-setup/15-webhook-callback.png)
![screenshot: Webhook fields — messages subscribed](images/whatsapp-setup/16-webhook-messages-field.png)

### 8. Payment method

1. `business.facebook.com` › **WhatsApp Manager › Overview** (or **Billing & payments**) › **Add payment method** — the clinic's card, in its name.
2. Why: without it Meta stops sending past the free allowance. The console counts the **free service messages**
   (replies to people who wrote) up to **1,000 a month**; beyond that, and for template messages, a payment method is
   needed. These prices and limits are Meta's and they change — check Meta's pricing page before quoting numbers to a clinic.
3. **Free window from ads:** when someone taps a "Click to WhatsApp" ad and writes to the clinic, that conversation is
   free for **72 hours** (free entry point). Synapse marks such conversations as coming from an ad.

![screenshot: Add payment method in WhatsApp Manager](images/whatsapp-setup/17-payment-method.png)

### 9. Test

1. From another phone (not the clinic's number) send "Hello" to the clinic's new number.
2. In the Synapse app on a clinic PC the message must show in the **Inbox** within seconds, with a notice.
3. Reply from Synapse and check that the reply reaches the phone with two ticks.
4. In the admin console › WhatsApp tab: open the clinic again and check the state, quality and messaging limit.
5. If nothing arrives: check step 7 (Callback URL, `messages` subscribed, `subscribed_apps`) and that the app is **Live**.
   If the state is **broken · signature failed**, the app secret is wrong — connect again with the right one.

![screenshot: the test message in the Inbox](images/whatsapp-setup/18-test-inbox.png)
![screenshot: the reply on the phone](images/whatsapp-setup/19-test-reply-phone.png)

### 10. Templates — for flows and for sending when the window is closed (specs/017)

1. **Subscribe the template fields:** on the same **WhatsApp › Configuration › Webhook fields** page (step 7), press
   **Subscribe** on these three as well:
   - `message_template_status_update` — approved, rejected (with the reason), paused, disabled.
   - `template_category_update` — Meta moved a template to another category (e.g. utility to marketing).
   - `message_template_quality_update` — the template's quality (green, yellow, red).

   The first template notice that arrives marks the connection in the console as having these fields. Until a clinic
   is subscribed, decisions do not arrive by themselves; in the app, **Automation › Messages › Check Meta's decisions**
   reads them on demand.
2. **Token permissions:** the token (step 4) needs `whatsapp_business_management` so Synapse can create and delete
   templates, and `whatsapp_business_messaging` to send.
3. **Meta's limits:**
   - **250 templates** for an unverified business, **6,000** for a verified one (Business verification).
   - At most **100 new templates an hour** per account.
   - Every language is its own template (Arabic is one, English another).
   - Meta's name of a template is `<key>_v<version>` (e.g. `crown_reminder_v2`). Editing an approved template submits
     a new version for review; the old one keeps being sent until the new one is approved, then it is archived.
   - A name deleted at Meta cannot be used again for **30 days**.
   - Meta may archive a template that has not been sent for **12 months**.
4. **When a template is rejected — what it means and what to do:**
   - The reason shows in **Automation › Messages** next to "Rejected", and on a line under the message's name.
   - Common reasons: a variable at the very start or end, many variables and few words, a link that does not open,
     marketing words in a "utility" template, or content against Meta's Commerce or Business policy.
   - The usual fix: **Edit and submit again** from the same screen; the same template goes back to review under the
     same name.
   - **Appeal:** when the rejection looks wrong — `business.facebook.com` › **WhatsApp Manager › Message templates** ›
     choose the template › **Request review** (or **Business Support Home** › the account › the rejected template).
     A decision usually comes in one to three days and reaches Synapse by itself once approved.
   - **Paused and disabled:** after many blocks or reports Meta pauses a template, and may then disable it. Flows then
     take their fallback (send by hand, or a call). Change the wording and submit a new version.
5. **Payment method for marketing:** **marketing** template messages (and utility ones outside the free windows) are
   charged, and without a payment method (step 8) Meta refuses to send them. Synapse also has a **daily spending cap
   per clinic** (USD 5 by default), changed only in the admin console; once reached, paid messages wait for the next
   day and free ones still go.
6. **A test number:** in the app › **Settings › Messages**, add a phone number (up to five) to try flows on before
   activating them.

### 11. The ad account and the events dataset — specs/018

The goal: the clinic owner sees in **Reports › From ad to cash** what each ad cost and what it brought, and Meta learns
which people from the ads booked, came and paid. Everything uses the business and the system user of steps 1–4.
Expected time: under 20 minutes.

1. **Assign the ad account to the system user:** `business.facebook.com` › **Business settings › Users › System users**
   › choose the system user › **Assign assets** › **Ad accounts** › the clinic's ad account › **View performance**
   (enough; Manage is not needed). A clinic with several ad accounts (up to 5) assigns each.
2. **The events dataset:** in **Events Manager** › **Connect data sources** › **WhatsApp**, link a dataset to the
   clinic's WhatsApp account (if there is none; Synapse never creates one by itself). Then **System users › Assign
   assets** › **Datasets** (or Pixels) › the dataset › **Manage**.
3. **A new token for ads:** on the same system user › **Generate new token** › the app › permissions `ads_read`,
   `whatsapp_business_management`, `whatsapp_business_manage_events` › expiry **Never** when offered. Copy it once and
   paste it in the console straight away (never keep it anywhere else).
4. **Data-sharing restrictions:** in **Events Manager** › the dataset › **Settings**, if a "Data sharing restrictions"
   or "restricted events" notice shows (common for clinics and health), **take a screenshot** and send it to the
   Synapse owner; the restricted events are turned off for that clinic and never sent.
5. **Automatic events off:** in **Business Suite › WhatsApp accounts › Privacy and data sharing**, make sure
   **Automatic events** is **off** (it reads the chats and would count payments twice beside Synapse's).
6. **The test event code:** in **Events Manager** › the dataset › **Test events**, copy the code (like `TEST12345`).
7. **In the admin console:** the clinic › **Ads** tab:
   - **Ad account IDs:** from Ads Manager (the account number; `act_` may be left out), up to 5, separated by commas.
   - **Dataset ID:** optional; empty means the dataset linked to the WhatsApp account.
   - **Facebook page ID:** optional; for outcomes without a click id (Status ads).
   - **Access token:** the token of step 3 › **Check and connect**. Synapse checks the permissions, the accounts and
     the dataset, then reads the ads' spend (up to 12 months back from the first ad touch) in the background.
   - **Test mode…:** enter the test code and turn test mode on until the events show in **Test events**, then off.
   - A clinic without an ad account yet: **Connect sample account** connects the recorded sample (October 2026) so
     everything can be tried; when the real account is ready: **Go live** (deletes the sample data), then the usual
     connect.
8. **Gulf clinics:** sending outcomes to Meta stays **off** until the clinic owner turns it on in **Settings › Ads**
   (or the Synapse team in the console, with the owner's agreement).
9. **When the connect is refused — what it means:**
   - `no_ads_read` — the token lacks `ads_read`: make a new token (step 3).
   - `no_events_permission` — the token lacks `whatsapp_business_manage_events`: a new token; if Meta does not grant
     it without App Review, spend and the report still work and the outcomes wait.
   - `account_not_assigned` — the ad account is not assigned to the system user (step 1), or the number is wrong.
   - `dataset_not_found` — the dataset is not linked to WhatsApp or not assigned to the system user (step 2), or the
     number is wrong.
   - `account_in_other_clinic` — the account is connected to another Synapse clinic; disconnect it there first.
   - `no_whatsapp` — the clinic has no WhatsApp connected yet: connect it first, or type the dataset ID.
   - `token_expired` / `token_revoked` — make a new token and use **Reconnect** (the missed days come back with the
     next pull).

### What changes when Synapse registers as a company / Tech Provider

- **One-click connect (Embedded Signup):** the clinic presses "Connect WhatsApp" inside Synapse, signs in with
  Facebook, picks or creates its business and number, and that is all. No app per clinic, no system user, no token or
  secret to copy; one webhook on our own app.
- **Coexistence:** the clinic can keep using the **WhatsApp Business app** on the **same number** it uses today, and
  messages stay in step between the app and Synapse. No new number is needed, and recent months of chats come across.
- **What we need:** a verified Business Portfolio in Synapse's name, our own app approved in **App Review** for
  `whatsapp_business_messaging` and `whatsapp_business_management`, and enrolment as a **Tech Provider** with Meta.
- Clinics connected the manual way keep working; we move them over in our own time.

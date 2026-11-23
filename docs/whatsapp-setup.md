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

### What changes when Synapse registers as a company / Tech Provider

- **One-click connect (Embedded Signup):** the clinic presses "Connect WhatsApp" inside Synapse, signs in with
  Facebook, picks or creates its business and number, and that is all. No app per clinic, no system user, no token or
  secret to copy; one webhook on our own app.
- **Coexistence:** the clinic can keep using the **WhatsApp Business app** on the **same number** it uses today, and
  messages stay in step between the app and Synapse. No new number is needed, and recent months of chats come across.
- **What we need:** a verified Business Portfolio in Synapse's name, our own app approved in **App Review** for
  `whatsapp_business_messaging` and `whatsapp_business_management`, and enrolment as a **Tech Provider** with Meta.
- Clinics connected the manual way keep working; we move them over in our own time.

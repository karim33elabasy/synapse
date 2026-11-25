# macOS: keychain prompts and code signing

[English](#english) · [العربية](#arabic)

<a id="english"></a>

## English

### Why the app kept asking for the password

macOS showed "SYNAPSE wants to access key 'flutter_secure_storage_service' in your keychain" many
times at launch and twice at sign-out. Two causes:

1. **One keychain item per secret.** The database key, every signed-in member's session, the
   "clinic closed" notice and an index of them were each a separate item, and the index was
   rewritten on every change. On the macOS login (file-based) keychain, each access to an item
   whose access list does not name the running app asks for the password: N items, N prompts.
2. **Ad-hoc signing.** Debug, Profile and Release were signed with `-` (ad-hoc). Every build
   gets a new signature, so the keychain sees a new app each time and "Always Allow" is
   forgotten at the next build.

### What changed

- `lib/core/utils/secure_store.dart`: every secret now lives in **one** keychain item named
  **SYNAPSE** (service and label; account `secure-data`, a JSON object), so a prompt reads
  "SYNAPSE wants to use your confidential information stored in "SYNAPSE"". The first vault
  builds used `synapse.vault.v1` under `flutter_secure_storage_service`; that item is copied
  once (no other old item is read then) and left in place for those builds.
- **Debug builds on macOS use no keychain at all**: they keep the same vault in
  `debug-secrets.json` in the app's Application Support folder (inside its sandbox container,
  private to the user and the app). An ad-hoc signed debug build gets a new signature on every
  rebuild, so the keychain would ask after each one. The first debug launch copies the keychain
  vault into the file (the last prompt). Release and profile builds never use the file
  (`kDebugMode` is a compile-time constant). To test the keychain in a debug build:
  `flutter run -d macos --dart-define=SYNAPSE_DEV_SECRETS=keychain`.
- Either way the vault is read once per launch and kept in memory; a change
  rewrites that one item (changes are queued so none is lost, and a change that changes
  nothing writes nothing). An item that cannot be read is an error, never "empty", so the
  database key can never be wiped by a passing failure.
- The signing identity is a setting, `SYNAPSE_CODE_SIGN_IDENTITY`, defaulting to ad-hoc (`-`)
  in `macos/Runner/Configs/Debug.xcconfig` and `Release.xcconfig`. A git-ignored
  `macos/Runner/Configs/Signing.xcconfig` overrides it.
- Windows and Linux behave as before, except that they also use the single vault item.

### One-time migration

The first launch after the update moves the old items into the vault, checks that the vault
reads back, and only then deletes the old items. If any old item cannot be read (for example
a prompt is refused), or the old index item exists but cannot be understood (the saved sessions
it lists could not be found), nothing is written or deleted and the next launch tries again.

The old database key item (`db_key_v1`) is copied into the vault but **not deleted**: an older
build, after a downgrade, still reads it to open the encrypted database. Keeping it costs no
prompt at a normal launch: the migration runs only while the vault item is missing, so once the
vault exists the old item is never read again. The other old items (the index, each saved
session, the clinic notice) are deleted.

### How many prompts to expect

Debug builds (`flutter run`): one prompt at the first launch after this change (copying the
keychain vault into the debug file), then **none, ever**, whatever the signing.

Release and profile builds:

| Moment | Ad-hoc signing (default) | Stable signing (Signing.xcconfig) |
|---|---|---|
| First launch after the update | One per old item (index, database key, each saved session, the clinic notice). Once only. | The same, once only. |
| Normal launch, same build | 0 | 0 |
| First launch after a rebuild | 1 (the vault). Choose **Always Allow** and that build asks no more. | 0 |
| Sign-out | 0 once the build is allowed; at most 1 otherwise (one write). | 0 |

### Stop the prompts for good: sign with your team

Needs an Apple Developer account (the free personal team works for development builds).

1. `cp macos/Runner/Configs/Signing.xcconfig.example macos/Runner/Configs/Signing.xcconfig`
2. In `Signing.xcconfig` set `DEVELOPMENT_TEAM` to your team id (Xcode > Settings > Accounts,
   or developer.apple.com > Membership) and keep
   `SYNAPSE_CODE_SIGN_IDENTITY = Apple Development`.
3. Open `macos/Runner.xcworkspace` once in Xcode, select the Runner target > Signing &
   Capabilities, and let Xcode create the certificate if it asks.
4. `flutter run -d macos`. The first launch shows the one-time migration prompts (choose
   **Always Allow**); after that, rebuilds keep the same signature and nothing is asked.

For builds handed out outside the App Store use `Developer ID Application` and notarise them.

### Release builds without any prompt: the data protection keychain

The data protection keychain never prompts, but needs a team-signed build with the
`keychain-access-groups` entitlement. Ad-hoc builds with that entitlement are killed at launch,
so it is opt-in:

1. In `Signing.xcconfig` also set
   `SYNAPSE_RELEASE_ENTITLEMENTS = Runner/ReleaseSigned.entitlements`.
2. Build with `flutter build macos --release --dart-define=SYNAPSE_MAC_KEYCHAIN=data_protection`.

Both are needed: without the entitlement every keychain call fails (error -34018). The first
launch copies the vault from the login keychain and leaves the original there, so a later
development build (same app container, same database) still finds the database key.

The project changes cannot be built on Linux: the first build on a Mac is the check.

---

<a id="arabic"></a>

<div dir="rtl">

## العربية

### لماذا كان التطبيق يطلب كلمة السر كثيرًا

كان macOS يعرض رسالة «SYNAPSE wants to access key 'flutter_secure_storage_service' in your
keychain» مرات كثيرة عند التشغيل ومرتين عند تسجيل الخروج. والسبب أمران:

1. **عنصر مستقل في سلسلة المفاتيح لكل سر**: مفتاح قاعدة البيانات، وجلسة كل عضو، وتنبيه
   «العيادة مغلقة»، وفهرس لها يُعاد كتابته مع كل تغيير. وفي سلسلة مفاتيح الدخول يطلب النظام كلمة
   السر عند كل وصول إلى عنصر لا يعرف التطبيقَ الحالي: عدد العناصر = عدد الطلبات.
2. **توقيع مؤقت (ad-hoc)**: كل بناء جديد له توقيع جديد، فيراه النظام تطبيقًا آخر وينسى
   «Always Allow».

### ما الذي تغيّر

- **نسخ التطوير (debug) على الماك لا تستخدم keychain إطلاقًا**: تحفظ الأسرار في ملف
  `debug-secrets.json` داخل مجلد التطبيق الخاص (Application Support داخل الـ sandbox). أول تشغيل
  ينقل الأسرار من keychain إلى الملف (آخر طلب)، وبعدها لا طلبات أبدًا مهما أعدت البناء. نسخ
  الإصدار لا تستخدم الملف أبدًا. لتجربة keychain في نسخة تطوير:
  `--dart-define=SYNAPSE_DEV_SECRETS=keychain`.
- كل الأسرار في نسخ الإصدار في **عنصر واحد** اسمه **SYNAPSE**، فتظهر الرسالة باسم SYNAPSE بدل
  `flutter_secure_storage_service`. العنصر السابق `synapse.vault.v1` يُنسخ مرة واحدة ويُترك. يُقرأ مرة واحدة في كل تشغيل ويُحفظ
  في الذاكرة، وكل تغيير يكتب هذا العنصر فقط (بالترتيب، ولا كتابة إن لم يتغير شيء). وإذا تعذّرت
  القراءة يظهر خطأ ولا يُعامل المخزن كأنه فارغ، فلا يضيع مفتاح قاعدة البيانات أبدًا.
- هوية التوقيع صارت إعدادًا (`SYNAPSE_CODE_SIGN_IDENTITY`) قيمته الافتراضية `-`، ويمكن تغييره
  بملف `Signing.xcconfig` محلي لا يُرفع إلى git.
- لا تغيير على Windows وLinux سوى استخدام العنصر الواحد نفسه.

### الترحيل لمرة واحدة

أول تشغيل بعد التحديث ينقل العناصر القديمة إلى العنصر الجديد، ويتأكد من قراءته، ثم يحذف القديمة.
وإن تعذّرت قراءة أي عنصر قديم (مثل رفض الطلب) لا يُكتب ولا يُحذف شيء ويُعاد المحاولة في التشغيل
التالي.

### عدد الطلبات المتوقع

نسخ التطوير (`flutter run`): طلب واحد في أول تشغيل بعد هذا التغيير، ثم صفر دائمًا.

نسخ الإصدار:

| الموقف | توقيع مؤقت (الافتراضي) | توقيع ثابت (Signing.xcconfig) |
|---|---|---|
| أول تشغيل بعد التحديث | طلب لكل عنصر قديم، مرة واحدة فقط | مثله، مرة واحدة فقط |
| تشغيل عادي بالبناء نفسه | 0 | 0 |
| أول تشغيل بعد بناء جديد | 1 (اختر **Always Allow**) | 0 |
| تسجيل الخروج | 0 بعد السماح، وإلا 1 على الأكثر | 0 |

### لإيقاف الطلبات نهائيًا: التوقيع بحساب المطوّر

1. انسخ `macos/Runner/Configs/Signing.xcconfig.example` إلى `Signing.xcconfig` في المجلد نفسه.
2. ضع رقم الفريق في `DEVELOPMENT_TEAM` واترك `SYNAPSE_CODE_SIGN_IDENTITY = Apple Development`.
3. افتح `macos/Runner.xcworkspace` في Xcode مرة واحدة ودعه ينشئ الشهادة إن طلب.
4. شغّل `flutter run -d macos`، واختر **Always Allow** في طلبات الترحيل الأولى؛ بعدها لا طلبات.

### نسخ الإصدار بلا أي طلب

سلسلة مفاتيح «حماية البيانات» لا تطلب كلمة سر أبدًا، لكنها تحتاج توقيعًا بحساب مطوّر وصلاحية
`keychain-access-groups`. ضع `SYNAPSE_RELEASE_ENTITLEMENTS = Runner/ReleaseSigned.entitlements`
في `Signing.xcconfig` وابنِ بـ
`flutter build macos --release --dart-define=SYNAPSE_MAC_KEYCHAIN=data_protection`.

ملاحظة: لا يمكن بناء نسخة macOS على Linux؛ أول بناء على جهاز Mac هو الاختبار الفعلي.

</div>

# Releasing SYNAPSE: Windows (Microsoft Store) and Android

## What every build contains

`lib/core/config/app_env.dart` holds the clinic project's PUBLIC values as defaults:
- the Supabase URL;
- the publishable key;
- the PowerSync URL.

So `flutter run`, `flutter build windows` and `flutter build apk` work with no extra flags. They are not secrets: every
copy of the app carries them, and the data is protected by RLS and permissions. Never put the `service_role` key in
the app. To point a build at another project, pass `--dart-define-from-file=env/<name>.json`.

## Platforms

| Platform | Supported | Why |
|---|---|---|
| Windows 10 and 11, 64-bit (x64; ARM64 PCs run it too) | Yes | Flutter's supported Windows targets |
| Windows 7 and 8 / 8.1 | No | Flutter dropped them in Flutter 3.19 / Dart 3.3; newer engines call Windows 8+ APIs |
| 32-bit Windows | No | Flutter has never built 32-bit Windows apps |
| Android 32-bit (armeabi-v7a), 64-bit (arm64-v8a), x86_64 | Yes | `flutter build apk --split-per-abi` makes one APK each |

## Windows: signing for free through the Microsoft Store

The Store signs the MSIX package with Microsoft's own certificate, at no cost:
- Windows trusts it at once (no SmartScreen warning);
- updates reach the clinics by themselves;
- the listing can be hidden from search, so only clinics with the link install it.

### Status (20 Nov 2026)

Partner Center is set up as an individual developer account:
- **App:** "Synapse Medical", product 9PJR50P7J2P4.
- **Identity:** `KarimElabasy.SynapseMedical` / `CN=4DC6CF97-765F-41A8-8A73-D2FD0641EAC8` / `Karim Elabasy`. It is
  now also in `pubspec.yaml` (`msix_config`), so a Windows PC builds the package with no flags.
- **Done:** pricing (free, link only), properties and age ratings are saved.
- **Left:** the package, the store listing, then Submit.

### Build the package on a Windows PC (no CI needed)

```powershell
flutter build windows --release
dart run msix:create --build-windows false
```

The `.msix` lands in `build\windows\x64\runner\Release\`. Upload it in Partner Center › the submission ›
Packages. For every later upload, raise `msix_version` in `pubspec.yaml` (for example to 1.0.1.0); the last part
must stay 0.

### Privacy answers to correct before submitting

The policy made on freeprivacypolicy.com does not match the app:
- **Health data:** the app keeps patients' names, phones, birth dates, visits, diagnoses, invoices and payments. The
  policy must say it handles health information on behalf of the clinic.
- **Location and contacts:** the app does **not** read GPS location or the phone's contacts. Remove them.
- **Camera:** the camera is used only to photograph a bill (expenses), on Android and iPad.
- **Third-party providers:** the data is stored with Supabase (database and files) and synced with PowerSync. Name
  them as service providers ("none" is wrong).
- **E-mail:** no marketing e-mails; WhatsApp messages come in Phase 2.

### What the owner does once

1. Create a free **company** developer account in Partner Center (the $99 company fee was removed in May 2026).
2. Reserve the app name "SYNAPSE" (or the name you want in the Store).
3. Open the app › **Product management › Product identity** and copy three values:
   - `Package/Identity/Name` (like `12345Company.SYNAPSE`);
   - `Package/Identity/Publisher` (like `CN=XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX`);
   - `Package/Properties/PublisherDisplayName`.
4. In GitHub, go to the repository › **Settings › Secrets and variables › Actions › Variables** and add:

   | Variable | Value from step 3 |
   |---|---|
   | `MSIX_IDENTITY_NAME` | Package/Identity/Name |
   | `MSIX_PUBLISHER` | Package/Identity/Publisher |
   | `MSIX_PUBLISHER_DISPLAY_NAME` | PublisherDisplayName |

5. Push. The **Build** workflow then adds the artifact **SYNAPSE-msix-store** (`SYNAPSE.msix`).
6. In Partner Center, create a submission:
   - upload the `.msix`;
   - fill in the store listing (Arabic and English), age rating and privacy policy URL;
   - under **Discoverability**, choose "Make this product available but not discoverable in the Store" if only
     clinics with the link should find it;
   - submit for certification (usually 1–3 days).

The Inno Setup installer (`SYNAPSE-windows-installer`) is still built for PCs without the Store. It is unsigned, so
Windows shows a SmartScreen warning ("More info › Run anyway"). Signing it needs an OV certificate (about $200–230 a
year, with a cloud HSM for CI). Buy one only if clinics need the `.exe` route.

### Prompt for Claude in the browser (Partner Center set-up)

Paste this into Claude in Chrome after signing in to your Microsoft account:

> I am publishing a Windows desktop app called SYNAPSE (a clinic management app, Flutter, packaged as MSIX) to the
> Microsoft Store as a company. Please guide me through Partner Center step by step, doing the clicks with me where
> you can:
> 1. Go to https://partner.microsoft.com/dashboard and start the Windows & Xbox (apps) developer registration as a
>    **company** account (it is free now). Stop and ask me whenever my own details are needed (legal company name,
>    address, phone, the verification e-mail, identity checks). Never invent them.
> 2. When the account is ready, create a new app and reserve the name "SYNAPSE". If it is taken, suggest close
>    alternatives and ask me which to use.
> 3. Open the app's Product management › Product identity page. Copy for me, exactly: Package/Identity/Name,
>    Package/Identity/Publisher and Package/Properties/PublisherDisplayName.
> 4. Open my GitHub repository karim33elabasy/synapse › Settings › Secrets and variables › Actions › Variables and
>    add three repository variables: MSIX_IDENTITY_NAME, MSIX_PUBLISHER and MSIX_PUBLISHER_DISPLAY_NAME, with those
>    three values.
> 5. Start (do not submit) a new submission. Under Pricing and availability, set Discoverability to "Make this
>    product available but not discoverable in the Store", markets: Egypt, Saudi Arabia, the United Arab Emirates,
>    Kuwait, Qatar, Bahrain and Oman, and price Free. Under Properties, choose category Business. Under Age ratings,
>    complete the questionnaire for a business app with no user-generated content. Leave Packages empty (I will
>    upload the .msix from GitHub's build artifacts) and tell me what is still missing before I can submit.
> Ask me before anything that costs money, accepts a legal agreement on my behalf, or publishes.

## Android

`flutter build apk --release --split-per-abi` (in CI: artifact **SYNAPSE-android-apks**) makes:
- `app-armeabi-v7a-release.apk`: 32-bit phones and tablets;
- `app-arm64-v8a-release.apk`: most phones and tablets;
- `app-x86_64-release.apk`.

They are signed with the debug key for now. For Google Play:
1. Make an upload keystore (`keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000
   -alias upload`).
2. Keep it out of git; store it as a GitHub secret (base64).
3. Add a release `signingConfig` to `android/app/build.gradle.kts`.
4. Build `flutter build appbundle`.


## Store listing text (paste into Partner Center › Store listings)

**English: Synapse Medical**

Short description: Clinic management for polyclinics in Egypt and the Gulf: patients, bookings, queue, billing,
cash, expenses, doctor pay and reports. Works offline.

Description:
Synapse Medical runs the reception of a polyclinic from one screen.
- Patients and families, with alerts, guardians and payers.
- Bookings for every way a clinic works: by time, by period, by order of arrival, walk-ins.
- The queue with patient calling by voice, in Arabic and English.
- Visits, invoices, discounts with approval, payments, refunds and deposits.
- The cash drawer: open, blind count, close, transfers.
- Clinic expenses with bill photos.
- Doctor pay: per shift, percent, percent after lab, per visit, salary + percent, or a guaranteed minimum.
- Statements, payouts and advances.
- Reports and a daily summary for the owner.
- Roles and limits for every member of staff.

Works without the internet and syncs when it is back. Arabic and English, right to left.

**Arabic: Synapse Medical**

وصف مختصر: إدارة العيادات والمجمعات الطبية في مصر والخليج: المرضى والحجز والدور والفواتير والخزنة والمصروفات
وحسابات الدكاترة والتقارير. يعمل بدون إنترنت.

الوصف:
Synapse Medical يدير استقبال المجمع الطبي من شاشة واحدة.
- المرضى والعائلات، مع التنبيهات وولي الأمر وجهة الدفع.
- الحجز بكل طرق العيادات: بالمعاد، بالفترة، بأسبقية الحضور، أو من غير حجز.
- الدور مع نداء المرضى بالصوت بالعربي والإنجليزي.
- الكشوفات والفواتير، والخصومات بموافقة، والتحصيل والمرتجع والعربون.
- الخزنة: فتح اليوم، العد، القفل، والتحويلات.
- مصروفات العيادة مع صورة الفاتورة.
- حسابات الدكاترة: بالشيفت، بالنسبة، نسبة بعد المعمل، بالكشف، مرتب ونسبة، أو حد أدنى مضمون.
- كشوف الحساب والقبض والسلف.
- التقارير وملخص اليوم لصاحب العيادة.
- صلاحيات وحدود لكل موظف.

يعمل بدون إنترنت ويتزامن لما النت يرجع. عربي وإنجليزي.

Screenshots: at least one 1366×768 or larger, from the real app (desk, queue, a report). Search terms: clinic,
polyclinic, dental, reception, queue, عيادة, مجمع طبي.

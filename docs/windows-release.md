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

# SYNAPSE Glossary

Words come from here. Every label in the app uses the approved Arabic and English term below,
in everyday language a receptionist uses. A new label is added here in the same change that
adds it. Arabic is written for a female receptionist ("سجّلي") as the default voice of the
product; the wording is plain Egyptian Arabic, not formal terms.

**Male and female Egyptian.** The Arabic column below is `ar-EG.json`, spoken to a woman
("اختاري"، "تقدري"، "ليكي"، "إنتي"). `ar-EG-male.json` is a complete copy spoken to a man
("اختار"، "تقدر"، "ليك"، "إنت"), shown when the signed-in member's gender (`members.gender`, set
by the owner in Settings, Users, or by the member in "My panel" › "Address me as") is male. Only
words addressed to the user change: the patient and other people keep their own gender
("المريضة"، "موظفة الاستقبال"). The male file is generated, never edited by hand:
`python3 tool/make_male_arabic.py` rebuilds it from `ar-EG.json` with its word list plus the
per-key wordings in `tool/ar_eg_male_overrides.json`; `--check` fails when it is out of date.
`tool/add_strings.py` asks for an `"ar-EG-male"` value whenever the Egyptian text speaks to the
user, records it as an override and rebuilds the file. After merging work that touched the
Egyptian files, run `python3 tool/make_male_arabic.py --adopt`. Saudi (`ar-SA`) and standard
Arabic (`ar`) stay neutral (the usual masculine/neutral address) for everybody.

Generated from `assets/translations` for slice 001 and then edited by hand; the key column is
the translation key. The design gallery's test texts are left out.

## App

| Key | Arabic | English |
| --- | --- | --- |
| `common.app_name` | SYNAPSE | SYNAPSE |

## Errors

| Key | Arabic | English |
| --- | --- | --- |
| `errors.generic` | حصلت مشكلة. جرّب تاني. | Something went wrong. Please try again. |
| `errors.storage` | مقدرناش نحفظ أو نقرا البيانات على الجهاز. | We could not save or read the data on this device. |
| `errors.storage_locked` | البيانات على الجهاز مقفولة | The data on this device is locked |
| `errors.storage_locked_body` | مفتاح فتح البيانات مش موجود على الجهاز ده. متحاولش تعمل ملف جديد. كلّمنا علشان نساعدك نرجّع بياناتك. | The key that opens the data is missing on this device. Do not create a new file. Contact us and we will help you recover your data. |
| `errors.not_found` | مش لاقيين الصفحة دي | We could not find this page |
| `errors.try_again` | جرّب تاني | Try again |

## Frame and navigation

| Key | Arabic | English |
| --- | --- | --- |
| `shell.nav.today` | النهارده | Today |
| `shell.nav.patients` | المرضى | Patients |
| `shell.nav.calendar` | المواعيد | Calendar |
| `shell.nav.queue` | الدور | Queue |
| `shell.nav.money` | الفلوس | Money |
| `shell.nav.reports` | التقارير | Reports |
| `shell.nav.settings` | الإعدادات | Settings |
| `shell.nav.gallery` | معرض التصميم | Design gallery |
| `shell.soon_tag` | قريب | Soon |
| `shell.coming_soon.title` | الجزء ده جاي قريب | This part is coming soon |
| `shell.coming_soon.body` | لسه بنجهّزه. تقدري تكمّلي شغلك في المرضى دلوقتي. | We are still building it. You can keep working in Patients for now. |
| `shell.coming_soon.back` | ارجعي للمرضى | Back to Patients |
| `shell.status.saved_on_device` | متحفّظ على الجهاز | Saved on this device |
| `shell.status.saved_on_device_hint` | كل اللي بتكتبيه بيتحفظ على الجهاز ده فوراً، حتى من غير نت. | Everything you enter is saved on this device at once, even with no internet. |
| `shell.language.switch_to` | English | العربية |
| `shell.theme.light` | الوضع الفاتح | Light mode |
| `shell.theme.dark` | الوضع الغامق | Dark mode |
| `shell.search.placeholder` | دوّري على مريض بالاسم أو التليفون أو الرقم | Find a patient by name, phone or number |
| `shell.alerts.title` | التنبيهات | Alerts |
| `shell.alerts.empty` | مفيش تنبيهات جديدة | No new alerts |
| `shell.alerts.test_title` | تنبيه تجريبي | Test alert |
| `shell.alerts.test_body` | ده تنبيه للتأكد إن الإشعارات شغالة على الجهاز. | This alert checks that notifications work on this device. |
| `shell.alerts.mark_read` | علّمي الكل مقروء | Mark all as read |

## Patients

| Key | Arabic | English |
| --- | --- | --- |
| `patients.title` | المرضى | Patients |
| `patients.new_patient` | مريض جديد | New patient |
| `patients.empty.title` | لسه مفيش مرضى | No patients yet |
| `patients.empty.body` | أول ما تسجّلي مريض هيظهر هنا، وتقدري تدوّري عليه بالاسم أو التليفون. | As soon as you register a patient they appear here, and you can find them by name or phone. |
| `patients.columns.name` | الاسم | Name |
| `patients.columns.code` | رقم المريض | Patient number |
| `patients.columns.phone` | التليفون | Phone |
| `patients.columns.age` | السن | Age |
| `patients.columns.changed` | آخر تعديل | Last changed |
| `patients.age_years` | {} سنة | {} y |
| `patients.search.placeholder` | دوّري بالاسم أو التليفون أو رقم المريض | Search by name, phone or patient number |
| `patients.search.no_results` | مش لاقيين مريض بالاسم ده | No patient found |
| `patients.search.no_results_body` | اتأكدي من الكتابة، أو سجّليه كمريض جديد. | Check the spelling, or register them as a new patient. |
| `patients.search.register_typed` | سجّلي «{text}» كمريض جديد | Register “{text}” as a new patient |
| `patients.quick_register.title` | مريض جديد | New patient |
| `patients.quick_register.name_label` | اسم المريض | Patient name |
| `patients.quick_register.name_hint` | الاسم زي ما المريض بيقوله | The name as the patient says it |
| `patients.quick_register.phone_label` | رقم التليفون | Phone number |
| `patients.quick_register.phone_hint` | مثال: {} | Example: {} |
| `patients.quick_register.phone_help` | لو المريض معندوش تليفون، اكتبي رقم حد من أهله. نفس الرقم ينفع لأكتر من مريض. | If the patient has no phone, enter a relative's number. One number can belong to several patients. |
| `patients.quick_register.save` | سجّلي المريض | Register patient |
| `patients.quick_register.cancel` | إلغاء | Cancel |
| `patients.quick_register.close` | اقفلي | Close |
| `patients.registered_toast` | اتسجّل {name} · {code} | {name} registered · {code} |
| `patients.open` | افتحي الملف | Open file |
| `patients.discard.title` | تسيبي اللي كتبتيه؟ | Discard what you typed? |
| `patients.discard.body` | البيانات اللي كتبتيها مش هتتحفظ. | What you entered will not be saved. |
| `patients.discard.discard` | أيوه، امسحيها | Yes, discard |
| `patients.discard.keep` | كمّلي كتابة | Keep typing |
| `patients.same_phone.question` | الرقم ده متسجّل قبل كده. نفس الشخص ولا حد من الأسرة؟ | This number is already registered. Same person, or a family member? |
| `patients.same_phone.explain` | لو هو نفس الشخص افتحي ملفه. لو حد تاني من الأسرة سجّليه مريض جديد وهنربطهم ببعض. | If it is the same person, open their file. If it is someone else in the family, register them and we will link them. |
| `patients.same_phone.same_person` | نفس الشخص | Same person |
| `patients.same_phone.family_member` | حد من الأسرة · سجّليه | Family member · register |
| `patients.same_phone.same_name_confirm_title` | نفس الاسم ونفس الرقم | Same name and same number |
| `patients.same_phone.same_name_confirm_body` | فيه مريض متسجّل بنفس الاسم والرقم. متأكدة إنه شخص تاني؟ | A patient with this name and number is already registered. Are you sure this is a different person? |
| `patients.same_phone.same_name_confirm_yes` | أيوه، شخص تاني | Yes, a different person |
| `patients.validation.name_required` | اكتبي اسم المريض | Enter the patient's name |
| `patients.validation.name_too_short` | الاسم قصير أوي. اكتبي حرفين على الأقل | The name is too short. Enter at least 2 letters |
| `patients.validation.name_too_long` | الاسم طويل أوي | The name is too long |
| `patients.validation.phone_invalid` | رقم التليفون مش مظبوط. مثال: {} | This phone number is not valid. Example: {} |
| `patients.validation.phone2_invalid` | الرقم التاني مش مظبوط | The second number is not valid |
| `patients.validation.phone2_same` | الرقم التاني هو نفس الرقم الأول | The second number is the same as the first |
| `patients.validation.birth_date_future` | تاريخ الميلاد لسه مجاش | The birth date is in the future |
| `patients.validation.birth_date_too_old` | تاريخ الميلاد قديم أوي | The birth date is too far back |
| `patients.validation.age_invalid` | السن لازم يبقى من 0 لـ 120 | Age must be between 0 and 120 |
| `patients.validation.age_or_birth_date` | اكتبي السن أو تاريخ الميلاد، مش الاتنين | Enter the age or the birth date, not both |
| `patients.validation.too_long` | الكلام طويل أوي | This text is too long |
| `patients.validation.birth_date_format` | اكتبي التاريخ كده: يوم/شهر/سنة | Enter the date as day/month/year |
| `patients.profile.edit` | عدّلي البيانات | Edit details |
| `patients.profile.back` | رجوع | Back |
| `patients.profile.details` | البيانات | Details |
| `patients.profile.family` | الأسرة | Family |
| `patients.profile.family_empty` | مفيش حد من الأسرة متسجّل | No family members registered |
| `patients.profile.history` | اللي حصل | History |
| `patients.profile.not_set` | مش مكتوب | Not set |
| `patients.profile.copy_code` | انسخي الرقم | Copy number |
| `patients.profile.code_copied` | اتنسخ رقم المريض | Patient number copied |
| `patients.profile.not_found` | مش لاقيين المريض ده | We could not find this patient |
| `patients.fields.phone2` | تليفون تاني | Second phone |
| `patients.fields.gender` | النوع | Gender |
| `patients.fields.birth_date` | تاريخ الميلاد | Birth date |
| `patients.fields.age` | السن | Age |
| `patients.fields.area` | المنطقة | Area |
| `patients.fields.notes` | ملاحظات | Notes |
| `patients.fields.code` | رقم المريض | Patient number |
| `patients.fields.code_hint` | رقم المريض ثابت ومبيتغيرش | The patient number is permanent and cannot be changed |
| `patients.gender.male` | ذكر | Male |
| `patients.gender.female` | أنثى | Female |
| `patients.gender.not_set` | مش مكتوب | Not set |
| `patients.approximate` | تقريبي | approximate |
| `patients.optional` | اختياري | optional |
| `patients.edit.title` | تعديل بيانات المريض | Edit patient details |
| `patients.edit.save` | احفظي | Save |
| `patients.edit.saved_toast` | اتحفظت بيانات {name} | {name}'s details saved |
| `patients.edit.birth_date_hint` | يوم/شهر/سنة، مثال: 5/3/1992 | Day/month/year, example: 5/3/1992 |
| `patients.edit.age_hint` | لو مش عارفة تاريخ الميلاد اكتبي السن بالسنين | If the birth date is unknown, enter the age in years |
| `patients.edit.use_birth_date` | تاريخ الميلاد | Birth date |
| `patients.edit.use_age` | السن | Age |
| `patients.history.registered` | اتسجّل | Registered |
| `patients.history.details_changed` | اتعدّلت البيانات | Details changed |
| `patients.history.family_linked` | اتربط بالأسرة | Linked to family |

## Sign-in, PC and sync (slice 002)

| Key | Arabic | English |
| --- | --- | --- |
| `errors.needs_internet` | ده محتاج نت. وصّلي النت وجرّبي تاني. | This needs the internet. Connect and try again. |
| `errors.not_allowed` | مش مسموح ليكي بالحاجة دي. اسألي صاحب العيادة. | You are not allowed to do this. Ask the clinic owner. |
| `errors.not_configured` | النسخة دي مش متوصّلة بسيرفر العيادة. | This build is not connected to a clinic server. |
| `common.validation.reason_required` | اكتبي السبب (200 حرف بالكتير). | Write the reason (up to 200 characters). |
| `auth.errors.wrong_credentials` | اسم الدخول أو كلمة السر غلط. | The sign-in name or password is wrong. |
| `auth.errors.account_disabled` | الحساب ده متوقّف. اسألي صاحب العيادة. | This account is turned off. Ask the clinic owner. |
| `auth.errors.wrong_pin` | الرقم السري غلط. فاضل {} محاولات. | Wrong PIN. {} tries left. |
| `auth.errors.pin_blocked` | اتقفل الدخول بالرقم السري بعد ٥ محاولات غلط. ادخلي باسمك وكلمة السر. | PIN unlock is off after 5 wrong tries. Sign in with your name and password. |
| `auth.errors.waiting_changes` | لسه فيه {} تعديلات مستنية تتبعت. اخرجي بعد ما الجهاز يتوصّل بالنت. | {} changes are still waiting to be sent. Sign out once this PC has been online. |
| `auth.validation.sign_in_name_invalid` | استخدمي من 3 لـ 32 حرف إنجليزي أو رقم أو نقطة أو شرطة، وابدئي بحرف. | Use 3 to 32 English letters, digits, dots or hyphens, starting with a letter. |
| `auth.validation.keyboard_language` | اتأكدي من لغة الكيبورد: اسم الدخول بحروف إنجليزي. | Check the keyboard language: sign-in names use English letters. |
| `auth.validation.password_too_short` | كلمة السر لازم تبقى 8 حروف على الأقل. | The password must be at least 8 characters. |
| `auth.validation.password_too_long` | كلمة السر طويلة أوي (72 حرف بالكتير). | The password is too long (72 characters at most). |
| `auth.validation.password_same_as_name` | كلمة السر مينفعش تبقى زي اسم الدخول. | The password cannot be the same as the sign-in name. |
| `auth.validation.password_invalid` | كلمة السر دي مش مقبولة. | This password is not accepted. |
| `auth.validation.pin_length` | الرقم السري لازم يبقى من 4 لـ 6 أرقام. | The PIN must be 4 to 6 digits. |
| `auth.validation.pin_mismatch` | الرقمين مش زي بعض. | The two PINs are not the same. |
| `auth.validation.pin_too_simple` | الرقم ده سهل يتخمّن. متستخدميش 0000 أو 1234. | This PIN is too easy to guess. Avoid 0000 or 1234. |
| `devices.errors.owner_must_register` | صاحب العيادة لازم يجهّز الجهاز ده الأول. | The clinic owner must set up this PC first. |
| `devices.validation.name_length` | اسم الجهاز لازم يبقى من 2 لـ 40 حرف. | The PC name must be 2 to 40 characters. |
| `staff.errors.last_owner` | لازم العيادة يفضل فيها صاحب عيادة واحد شغّال على الأقل. | The clinic must keep at least one active owner. |
| `staff.errors.name_taken` | اسم الدخول ده مستخدم. اختاري اسم تاني. | This sign-in name is already used. Choose another. |
| `staff.validation.name_length` | الاسم لازم يبقى من 2 لـ 60 حرف. | The name must be 2 to 60 characters. |
| `settings.validation.idle_minutes_range` | اكتبي عدد دقايق صحيح من 1 لـ 30. | Enter a whole number of minutes from 1 to 30. |
| `catalog.title` | الخدمات والأسعار | Services and prices |
| `catalog.choose.title` | ابدئي بتخصصات العيادة | Start from your specialties |
| `catalog.choose.add` | أضيفي {} خدمة | Add {} services |
| `catalog.price.needs` | محتاجة سعر | Needs a price |
| `catalog.price.free` | مجاني | Free |
| `catalog.columns.specialty` | التخصص | Specialty |
| `staff.title` | الفريق | Staff |
| `staff.intro` | ضيفي الناس اللي بتشتغل في العيادة، أو غيّري كلمة سر، أو اقفلي حساب. | Add the people who work in your clinic, reset a password, or turn an account off. |
| `staff.offline_hint` | تغيير الفريق محتاج نت. لسه تقدري تشوفي القايمة. | Changing staff needs the internet. You can still see the list. |
| `staff.add` | إضافة عضو | Add a member |
| `staff.status.active` | شغّال | Active |
| `staff.status.off` | مقفول | Turned off |
| `staff.status.must_change` | لازم يغيّر كلمة السر | Must change password |
| `staff.fields.display_name` | الاسم بالكامل | Full name |
| `staff.fields.sign_in_name` | اسم الدخول | Sign-in name |
| `staff.fields.sign_in_help` | حروف إنجليزي وأرقام ونقط أو شرطات. يبدأ بحرف. | Latin letters, numbers, dots or dashes. Starts with a letter. |
| `staff.fields.temporary_password` | كلمة سر مؤقتة | Temporary password |
| `staff.fields.temporary_password_help` | هيتطلب منه يختار كلمة سر بتاعته أول ما يدخل. | They will be asked to choose their own when they sign in. |
| `staff.fields.role` | الدور | Role |
| `staff.fields.reason` | ليه؟ | Why? |
| `staff.sheet.add_title` | إضافة عضو | Add a member |
| `staff.sheet.add_save` | أضيفي العضو | Add member |
| `staff.sheet.reset_title` | إعادة تعيين كلمة السر | Reset password |
| `staff.sheet.reset_help` | اديله كلمة سر مؤقتة. لازم يختار كلمة سر جديدة ورقم سري جديد أول ما يدخل. | Give them a temporary password. They must choose a new one, and a new PIN, when they sign in. |
| `staff.sheet.reset_save` | أعيدي تعيين كلمة السر | Reset password |
| `staff.sheet.disable_title` | قفل الحساب ده | Turn off this account |
| `staff.sheet.disable_help` | هيتسجّل خروجه من كل الأجهزة ومش هيقدر يدخل لحد ما تفتحي الحساب تاني. | They are signed out of every PC and cannot sign in until you turn the account back on. |
| `staff.sheet.disable_save` | اقفلي الحساب | Turn off account |
| `staff.sheet.enable` | افتحي الحساب | Turn account on |
| `staff.sheet.action_reset` | إعادة تعيين كلمة السر | Reset password |
| `staff.sheet.action_disable` | قفل الحساب | Turn account off |
| `staff.sheet.role_save` | غيّري الدور | Change role |
| `staff.sheet.back` | رجوع | Back |
| `staff.done.added` | اتضاف العضو. | Member added. |
| `staff.done.reset` | اتعمّل إعادة تعيين لكلمة السر. | Password reset. |
| `staff.done.disabled` | الحساب اتقفل. | Account turned off. |
| `staff.done.enabled` | الحساب اتفتح. | Account turned on. |
| `staff.done.role` | الدور اتغيّر. | Role changed. |
| `settings.staff` | الفريق | Staff |
| `settings.clinic` | العيادة | Clinic |
| `settings.clinic_title` | إعدادات العيادة | Clinic settings |
| `settings.clinic_intro` | إعدادات بتتطبق على كل أجهزة العيادة. | Settings that apply to every PC of the clinic. |
| `settings.idle_label` | اقفلي الجهاز بعد (دقايق) | Lock this PC after (minutes) |
| `settings.idle_help` | الجهاز بيتقفل لوحده بعد المدة دي من غير استخدام. من 1 لـ 30. | A PC locks itself after this many minutes without use. From 1 to 30. |
| `settings.idle_save` | حفظ | Save |
| `settings.idle_saved` | اتحفظ. كل الأجهزة هتطبّقه أول ما تتصل بالنت. | Saved. Every PC will use it once it is online. |
| `settings.needs_internet_hint` | تغيير ده محتاج نت. | Changing this needs the internet. |
| `sync.status.up_to_date` | كله متحدّث | Up to date |
| `sync.status.offline` | شغّالين من غير نت | Working offline |
| `sync.status.waiting` | {} تعديلات مستنية | {} changes waiting |
| `sync.status.needs_attention` | محتاج انتباه | Needs attention |
| `sync.status.updating` | بنحدّث من العيادة… | Updating from the clinic… |
| `sync.panel.title` | المزامنة مع العيادة | Sync with the clinic |
| `sync.panel.up_to_date` | كل اللي اتعمل على الجهاز ده وصل للعيادة، والجهاز ده فيه كل اللي عند العيادة. | Everything on this PC has reached the clinic, and this PC has everything the clinic has. |
| `sync.panel.offline` | الجهاز ده مش متّصل بالعيادة. تقدري تكملي شغل؛ التعديلات محفوظة هنا وهتتبعت أول ما النت يرجع. | This PC is not in touch with the clinic. You can keep working; changes are kept safe here and sent when the connection is back. |
| `sync.panel.waiting` | التعديلات اللي اتعملت هنا في طريقها للعيادة. مفيش حاجة هتضيع. | Changes made here are on their way to the clinic. Nothing is lost. |
| `sync.panel.attention` | فيه تعديلات معرفناش نحفظها في العيادة. افتحي القايمة وجرّبي تاني أو سيبيها على جنب. | Some changes could not be saved at the clinic. Open the list to retry or set them aside. |
| `sync.panel.last_contact` | آخر اتصال بالعيادة: {} | Last in touch with the clinic: {} |
| `sync.panel.never_contacted` | الجهاز ده لسه ما اتصلش بالعيادة. | This PC has not been in touch with the clinic yet. |
| `sync.panel.open_attention` | شوفي إيه اللي محتاج انتباه | See what needs attention |
| `sync.panel.close` | إغلاق | Close |
| `sync.reason.not_allowed` | دورك مش مسموح بالتعديل ده. اسألي صاحب العيادة. | Your role does not allow this change. Ask the clinic owner. |
| `sync.reason.invalid_value` | العيادة مقبلتش قيمة في التعديل ده. | The clinic did not accept a value in this change. |
| `sync.attention.title` | محتاج انتباه | Needs attention |
| `sync.attention.intro` | التعديلات دي ماوصلتش للعيادة. افتحي واحد منها تشوفي السبب وتعملي إيه. | These changes did not reach the clinic. Open one to see why and what you can do. |
| `sync.attention.empty_title` | مفيش حاجة محتاجة انتباه | Nothing needs attention |
| `sync.attention.empty_body` | كل اللي اتعمل على الجهاز ده وصل للعيادة. | Every change made on this PC has reached the clinic. |
| `sync.kind.contact_new` | مريض جديد | New patient |
| `sync.kind.contact_change` | تعديل على مريض | Change to a patient |
| `sync.kind.event` | ملاحظة في سجل مريض | Note in a patient's history |
| `sync.kind.audit` | سجل إجراء | Record of an action |
| `sync.kind.other` | تعديل | Change |
| `sync.reason.member_session_ended` | الحساب اتقفل أو خرج قبل ما التعديل يتبعت. | The account was turned off or signed out before this was sent. |
| `sync.reason.member_session_missing` | اللي عملت التعديل ده مبقتش مسجّلة دخول على الجهاز ده. | The person who made this is no longer signed in on this PC. |
| `sync.reason.refused_by_server` | العيادة مقبلتش التعديل ده. | The clinic did not accept this change. |
| `sync.reason.could_not_send` | التعديل ده معرفناش نبعته بعد محاولات كتير. | This could not be sent after many tries. |
| `sync.sheet.title` | تعديل ماتقبّلش | Change that was not accepted |
| `sync.sheet.what` | إيه هو | What |
| `sync.sheet.who` | اللي عملته | Made by |
| `sync.sheet.when` | اتعمل امتى | Made on |
| `sync.sheet.why` | ليه ماتقبّلش | Why it was not accepted |
| `sync.sheet.someone` | حد من الفريق | Someone on the team |
| `sync.sheet.new_patient_note` | المريض ده مش هيظهر في قايمة المرضى لحد ما التعديل يتبعت. | This patient is not in the patient list until the change is sent. |
| `sync.sheet.only_owner` | صاحب العيادة بس هو اللي يقدر يسيب تعديل على جنب. | Only an owner can set a change aside. |
| `sync.sheet.retry` | جرّبي تاني | Try again |
| `sync.sheet.retried` | اتبعت للعيادة. | Sent to the clinic. |
| `sync.sheet.discard` | سيبيه على جنب | Set aside |
| `sync.sheet.discarded` | التعديل اتحط على جنب. | Change set aside. |
| `sync.sheet.discard_reason_label` | ليه هتسيبيه على جنب؟ | Why are you setting this aside? |
| `sync.sheet.discard_reason_help` | السبب بيتحفظ في سجل العيادة. | The reason is kept in the clinic's record. |
| `sync.sheet.discard_confirm` | سيبيه على جنب نهائي | Set aside for good |
| `sync.errors.still_refused` | العيادة لسه مقبلتش التعديل. | The clinic still did not accept it. |
| `sync.validation.reason_required` | اكتبي ليه هتسيبيه على جنب. | Write why you are setting this aside. |
| `auth.validation.password_required` | اكتبي كلمة السر. | Enter your password. |
| `auth.welcome.title` | سجّلي دخول على سيناپس | Sign in to SYNAPSE |
| `auth.welcome.intro` | سجّلي دخول مرة علشان نجهّز الجهاز ده لعيادتك. | Sign in once to set this PC up for your clinic. |
| `auth.welcome.internet_once` | النت مطلوب المرة الأولى بس على الجهاز ده. | The internet is needed only this first time on this PC. |
| `auth.welcome.name_required` | اكتبي اسم الدخول | Enter your sign-in name |
| `auth.fields.sign_in_name` | اسم الدخول | Sign-in name |
| `auth.fields.sign_in_name_hint` | حروف إنجليزي وأرقام ونقط وشرط، مثال: mona.ali | Letters, digits, dots or hyphens, for example mona.ali |
| `auth.fields.password` | كلمة السر | Password |
| `auth.fields.show_password` | أظهري كلمة السر | Show password |
| `auth.fields.hide_password` | اخفي كلمة السر | Hide password |
| `auth.sign_in` | سجّلي دخول | Sign in |
| `devices.register.title` | جهّزي الجهاز ده | Set up this PC |
| `devices.register.intro` | اختاري الفرع اللي الجهاز ده فيه وسمّيه. | Choose the branch this PC is in and give it a name. |
| `devices.register.pc_name_hint` | علشان تفرّقي بين الأجهزة، مثال: الاستقبال 1 | So you can tell your PCs apart, for example Reception 1 |
| `devices.register.action` | جهّزي الجهاز | Set up this PC |
| `devices.register.pick_branch` | اختاري الفرع الأول | Choose a branch first |
| `devices.register.no_branches` | العيادة لسه معندهاش فروع. كلّمنا. | This clinic has no branches yet. Contact us. |
| `devices.practice.title` | بيانات التجربة هتتمسح | Practice data will be removed |
| `devices.practice.body` | المرضى اللي اتسجّلوا على الجهاز ده لحد دلوقتي كانوا للتجربة بس. هيتمسحوا علشان القايمة تبقى فيها مرضى العيادة الحقيقيين بس. التجربة على الجهاز ده عمرها ما بتتبعت للعيادة. التجربة على الجهاز ده عمرها ما بتتبعت للعيادة. | Patients registered on this PC until now were only for trying the app. They will be removed so the list shows only your clinic's real patients. Practice on this PC is never sent to the clinic. |
| `devices.practice.confirm` | امسحي وكمّلي | Remove and continue |
| `devices.practice.back` | ارجعي | Go back |
| `devices.fields.clinic` | العيادة | Clinic |
| `devices.fields.branch` | الفرع | Branch |
| `devices.fields.pc_name` | اسم الجهاز | PC name |
| `devices.fields.pc_code` | كود الجهاز | PC code |
| `devices.fields.version` | نسخة التطبيق | App version |
| `devices.this_pc.title` | الجهاز ده | This PC |
| `devices.this_pc.intro` | الجهاز ده تابع لأنهي عيادة وفرع. | Which clinic and branch this PC belongs to. |
| `settings.title` | الإعدادات | Settings |
| `errors.not_configured_body` | ابني التطبيق بالأمر --dart-define-from-file=env/dev.json (شوفي README). الرسالة دي بتظهر في نسخ التطوير بس. | Build the app with --dart-define-from-file=env/dev.json (see README). This message appears in development builds only. |
| `common.back` | رجوع | Back |
| `auth.errors.pin_not_set` | اختاري رقم سري الأول. ده محتاج نت. | Choose a PIN first. This needs the internet. |
| `auth.validation.password_mismatch` | كلمتين السر مش زي بعض. | The two passwords are not the same. |
| `auth.roles.owner` | صاحب العيادة | Owner |
| `auth.roles.receptionist` | موظفة الاستقبال | Receptionist |
| `auth.lock.title` | مين اللي شغّال؟ | Who is working? |
| `auth.lock.intro` | اختاري اسمك وبعدين اكتبي الرقم السري. | Choose your name, then type your PIN. |
| `auth.lock.pin_intro` | اكتبي الرقم السري علشان تكمّلي. | Type your PIN to continue. |
| `auth.lock.sign_in_new` | سجّلي دخول بحساب تاني | Sign in with another account |
| `auth.lock.forgot` | نسيتي الرقم السري؟ | Forgot your PIN? |
| `auth.lock.forgot_body` | سجّلي دخول تاني بكلمة السر (محتاج نت) وتختاري رقم سري جديد. | Sign in again with your password (this needs the internet) and you can choose a new PIN. |
| `auth.lock.sign_in_again` | سجّلي دخول تاني | Sign in again |
| `auth.lock.blocked_body` | جرّبتي رقم سري غلط كتير. سجّلي دخول تاني بكلمة السر علشان تكمّلي. | Too many wrong PINs. Sign in again with your password to continue. |
| `auth.lock.no_pin_body` | لسه مختارتيش رقم سري. اختاريه دلوقتي (محتاج نت). | You have not chosen a PIN yet. Choose one now (this needs the internet). |
| `auth.lock.unlock` | افتحي | Unlock |
| `auth.lock.switch_user_title` | غيّري المستخدم | Switch user |
| `auth.lock.sign_in_intro` | سجّلي دخول باسم الدخول وكلمة السر. ده محتاج نت. | Sign in with your sign-in name and password. This needs the internet. |
| `auth.pin.label` | الرقم السري | Your PIN |
| `auth.pin.backspace` | امسحي آخر رقم | Delete the last digit |
| `auth.pin.choose_title` | اختاري الرقم السري | Choose your PIN |
| `auth.pin.choose_intro` | من 4 لـ 6 أرقام. هتفتحي بيه الجهاز ده. | 4 to 6 digits. You will use it to unlock this PC. |
| `auth.pin.confirm_label` | اكتبيه تاني | Type it again |
| `auth.pin.save` | احفظي الرقم السري | Save PIN |
| `auth.pin.saved` | اتحفظ الرقم السري | PIN saved |
| `auth.password.change_title` | اختاري كلمة سر جديدة | Choose a new password |
| `auth.password.change_intro` | صاحب العيادة إداكي كلمة سر مؤقتة. اختاري كلمة سر بتاعتك. | The clinic owner gave you a temporary password. Choose your own. |
| `auth.password.new` | كلمة السر الجديدة | New password |
| `auth.password.confirm` | كلمة السر الجديدة تاني | New password again |
| `auth.password.save` | احفظي كلمة السر | Save password |
| `auth.menu.lock` | اقفلي الشاشة | Lock |
| `auth.menu.change_pin` | غيّري رقمي السري | Change my PIN |
| `auth.menu.user_menu` | قايمة الحساب | Account menu |
| `auth.menu.switch_user` | غيّري المستخدم | Switch user |
| `devices.this_pc.sign_out` | اخرجي من الجهاز ده | Sign out of this PC |
| `devices.this_pc.sign_out_title` | تخرجي من الجهاز ده؟ | Sign out of this PC? |
| `devices.this_pc.sign_out_body` | هتحتاجي كلمة السر والنت علشان تدخلي تاني. | You will need your password and the internet to sign in again. |
| `devices.this_pc.sign_out_confirm` | اخرجي | Sign out |
| `devices.this_pc.sign_out_cancel` | خليكي مسجّلة | Stay signed in |

Terms used across slice 002 screens: sign in = سجّلي دخول; sign-in name = اسم الدخول; password = كلمة السر; PIN = الرقم السري; lock = اقفلي الشاشة; switch user = غيّري المستخدم; this PC = الجهاز ده; staff = الموظفين; needs attention = محتاج انتباه; up to date = كله متحدّث; working offline = شغّالين من غير نت; changes waiting = تعديلات مستنية.


## Doctors (slice 003)

Keys added with the doctors screens (specs/003 T090). The rows come from `assets/translations/*.json`.

| Key | Arabic | English |
|---|---|---|
| `doctors.all_branches` | كل الفروع | All branches |
| `doctors.columns.name` | الدكتور | Doctor |
| `doctors.columns.phone` | التليفون | Phone |
| `doctors.columns.specialty` | التخصص | Specialty |
| `doctors.columns.state` | الحالة | State |
| `doctors.details.branches` | الفروع | Branches |
| `doctors.details.branches_some` | بعض الفروع | Some branches |
| `doctors.details.notes` | ملاحظات | Notes |
| `doctors.details.phone` | التليفون | Phone |
| `doctors.duplicate.body` | فيه دكتور تاني بنفس الاسم. تحبي تحفظيه برضه؟ | Another doctor has the same name. Save this one anyway? |
| `doctors.duplicate.save_anyway` | احفظي برضه | Save anyway |
| `doctors.duplicate.title` | فيه دكتور بنفس الاسم | A doctor has this name |
| `doctors.empty.body` | ضيفي الدكاترة اللي بيشتغلوا في العيادة. | Add the doctors who work in the clinic. |
| `doctors.empty.title` | مفيش دكاترة لسه | No doctors yet |
| `doctors.field.name` | الاسم | Name |
| `doctors.field.notes` | ملاحظات | Notes |
| `doctors.field.offers_all` | بيقدّم كل خدمات التخصص | Offers every service of the specialty |
| `doctors.field.phone` | التليفون | Phone |
| `doctors.field.specialty` | التخصص | Specialty |
| `doctors.field.specialty_placeholder` | اختاري التخصص | Choose a specialty |
| `doctors.field.title` | اللقب | Title |
| `doctors.field.title_hint` | د.، أ.د. | Dr., Prof. |
| `doctors.new_doctor` | دكتور جديد | New doctor |
| `doctors.profile.edit` | تعديل | Edit |
| `doctors.profile.hours_soon` | المواعيد هتيجي في التحديث الجاي. | Working hours come with the next update. |
| `doctors.profile.tab.details` | التفاصيل | Details |
| `doctors.profile.tab.hours` | مواعيد الشغل | Working hours |
| `doctors.profile.tab.services` | الخدمات والأسعار | Services and prices |
| `doctors.profile.turn_off` | علّمي إنه مش شغال هنا | Mark as no longer working |
| `doctors.profile.turn_off_body` | الدكتور هيفضل في السجلات وممكن يرجع يشتغل. | The doctor stays in the records and can be turned back on. |
| `doctors.profile.turn_off_title` | نعلّم إنه مش شغال هنا؟ | Mark as no longer working? |
| `doctors.profile.turn_on` | رجع يشتغل هنا | Working here again |
| `doctors.save` | حفظ | Save |
| `doctors.saved` | اتحفظ الدكتور | Doctor saved |
| `doctors.search_hint` | ابحثي عن دكتور | Search doctors |
| `doctors.services.add` | أضيفي خدمة من تخصص تاني | Add a service from another specialty |
| `doctors.services.add_placeholder` | اختاري خدمة | Choose a service |
| `doctors.services.clinic_price` | سعر العيادة | Clinic price |
| `doctors.services.empty` | مفيش خدمات لسه. | No services yet. |
| `doctors.services.offers_all` | بيقدّم كل خدمات {} | Offers every service of {} |
| `doctors.services.own_price` | سعره الخاص | Own price |
| `doctors.services.remove` | شيليها | Remove |
| `doctors.sheet.edit_title` | تعديل الدكتور | Edit doctor |
| `doctors.sheet.new_title` | دكتور جديد | New doctor |
| `doctors.show_inactive` | اعرضي الدكاترة اللي مش شغالين | Show doctors no longer working |
| `doctors.soon.body` | العرض ده هييجي مع مواعيد الشغل. | This view comes with the working hours. |
| `doctors.soon.title` | لسه مفيش حاجة تتعرض | Nothing to show yet |
| `doctors.state.active` | شغال | Working |
| `doctors.state.inactive` | مش شغال هنا | No longer working |
| `doctors.tab.all` | كل الدكاترة | All doctors |
| `doctors.tab.this_week` | الأسبوع ده | This week |
| `doctors.tab.today` | النهارده | Today |
| `doctors.title` | الأطباء | Doctors |
| `doctors.validation.name_length` | الاسم لازم يكون من 2 لحد 80 حرف. | The name must be 2 to 80 characters. |
| `doctors.validation.notes_length` | الملاحظات طويلة (لحد 1000 حرف). | The notes are too long (up to 1000 characters). |
| `doctors.validation.phone` | رقم التليفون ده مش صحيح. مثال: {} | This phone number is not valid. Example: {} |
| `doctors.validation.title_length` | اللقب طويل (لحد 20 حرف). | The title is too long (up to 20 characters). |


## Catalog, doctors and money: keys added in slice 003 (T116)

Rows for the keys of `CatalogStrings`, `DoctorsStrings` and `MoneyStrings` that the first glossary pass did not cover. Generated from `assets/translations/*.json`.

| Key | Arabic | English |
|---|---|---|
| `catalog.add_specialty` | إضافة تخصص | Add a specialty |
| `catalog.all_specialties` | كل التخصصات | All specialties |
| `catalog.branch_prices.add` | أضيفي سعر لفرع | Add a branch price |
| `catalog.branch_prices.none` | نفس سعر العيادة في كل الفروع. | Same as the clinic price in every branch. |
| `catalog.branch_prices.remove` | شيليه | Remove |
| `catalog.branch_prices.title` | أسعار الفروع | Branch prices |
| `catalog.bulk.apply` | طبّقي على {} خدمة | Apply to {} services |
| `catalog.bulk.column_new` | السعر الجديد | New price |
| `catalog.bulk.done` | اتغيّرت أسعار {} خدمة. | Prices changed for {} services. |
| `catalog.bulk.lower` | تخفيض | Lower |
| `catalog.bulk.note` | سبب التغيير | Why the change |
| `catalog.bulk.open` | تغيير الأسعار بالجملة | Change prices in bulk |
| `catalog.bulk.percent` | النسبة | Percent |
| `catalog.bulk.raise` | زيادة | Raise |
| `catalog.bulk.rounding` | تقريب لأقرب | Round to |
| `catalog.bulk.scope` | أي الخدمات | Which services |
| `catalog.bulk.scope_all` | كل الخدمات | All services |
| `catalog.bulk.scope_specialty` | تخصص واحد | One specialty |
| `catalog.bulk.skip_unpriced` | مفيش سعر لسه | no price yet |
| `catalog.bulk.skip_zero` | هتبقى صفر | would be zero |
| `catalog.bulk.title` | تغيير الأسعار بالجملة | Change prices in bulk |
| `catalog.choose.already` | مضافة قبل كده | Already added |
| `catalog.choose.back` | رجوع للتخصصات | Back to specialties |
| `catalog.choose.done` | اتضافت {} خدمة. | {} services added. |
| `catalog.choose.intro` | علّمي على التخصصات اللي بتشتغلي فيها. هنقترح عليكي خدماتها الشائعة، وتقدري تغيّريها بعدين. | Tick the specialties you work in. We will suggest their common services; you can change them later. |
| `catalog.choose.next` | اختاري الخدمات | Choose services |
| `catalog.choose.nothing` | علّمي على خدمة واحدة على الأقل. | Tick at least one service. |
| `catalog.choose.step_services` | الخدمات اللي هتتضاف | Services to add |
| `catalog.choose.step_specialties` | تخصصات العيادة | Your specialties |
| `catalog.columns.minutes` | الدقايق | Minutes |
| `catalog.columns.name` | الخدمة | Service |
| `catalog.columns.price` | السعر | Price |
| `catalog.detail.by` | بواسطة {} في {} | by {} on {} |
| `catalog.detail.edit` | غيّري السعر | Change price |
| `catalog.detail.from_to` | من {} لـ {} | From {} to {} |
| `catalog.detail.history` | سجل الأسعار | Price history |
| `catalog.detail.no_history` | مفيش تغييرات في السعر لسه. | No price changes yet. |
| `catalog.detail.note` | ملاحظة | Note |
| `catalog.detail.price` | سعر العيادة | Clinic price |
| `catalog.doctor_prices.none` | مفيش دكتور ليه سعر خاص للخدمة دي. | No doctor has an own price for this service. |
| `catalog.doctor_prices.open` | افتحي الدكتور | Open the doctor |
| `catalog.doctor_prices.title` | أسعار الدكاترة | Doctor prices |
| `catalog.duplicate.confirm` | احفظي برضه | Save anyway |
| `catalog.duplicate.title` | فيه اسم زي ده هنا | Same name already here |
| `catalog.empty_body` | ابدئي بتخصصات العيادة وهنقترح عليكي الخدمات الشائعة. | Start from your specialties and we will suggest the common services. |
| `catalog.empty_title` | مفيش خدمات لسه | No services yet |
| `catalog.errors.still_in_use` | لسه شغالة: {} دكتور و{} خدمة في التخصص ده. | Still in use: {} doctors and {} services work in this specialty. |
| `catalog.fields.code` | الكود (اختياري) | Code (optional) |
| `catalog.fields.color` | اللون | Colour |
| `catalog.fields.minutes` | الدقايق | Minutes |
| `catalog.fields.name` | اسم الخدمة | Service name |
| `catalog.fields.other_name` | الاسم بـ {} | Name in {} |
| `catalog.fields.price` | سعر العيادة (اختياري) | Clinic price (optional) |
| `catalog.fields.specialty` | التخصص | Specialty |
| `catalog.fields.type` | نوع الزيارة | Kind of visit |
| `catalog.minutes` | {} دقيقة | {} min |
| `catalog.needs_price_chip` | محتاجة سعر ({}) | Needs a price ({}) |
| `catalog.new_service` | خدمة جديدة | New service |
| `catalog.new_specialty` | تخصص جديد | New specialty |
| `catalog.no_search_results` | مفيش خدمة بتطابق البحث ده. | No service matches this search. |
| `catalog.price_entry.open` | إدخال الأسعار | Enter prices |
| `catalog.price_entry.remaining` | لسه {} محتاجين سعر | {} still need a price |
| `catalog.price_entry.title` | إدخال الأسعار | Enter prices |
| `catalog.price_reason.branch` | سعر الفرع | The branch price |
| `catalog.price_reason.clinic` | سعر العيادة | The clinic price |
| `catalog.price_reason.doctor` | سعر الدكتور الخاص | The doctor's own price |
| `catalog.price_reason.none` | مفيش سعر متحدد | No price set |
| `catalog.round.fifty` | 50 | 50 |
| `catalog.round.five` | 5 | 5 |
| `catalog.round.none` | بالظبط | Exact |
| `catalog.round.one` | 1 | 1 |
| `catalog.round.ten` | 10 | 10 |
| `catalog.save_service` | احفظي الخدمة | Save service |
| `catalog.save_specialty` | احفظي التخصص | Save specialty |
| `catalog.search_hint` | ابحثي عن خدمة | Search services |
| `catalog.services_count` | {} خدمة | {} services |
| `catalog.show_turned_off` | اعرضي المقفولة | Show turned off |
| `catalog.specialty_off` | {} (مقفول) | {} (turned off) |
| `catalog.turn_off` | اقفلي | Turn off |
| `catalog.turn_off_blocked.title` | التخصص ده مينفعش يتقفل لسه | This specialty cannot be turned off yet |
| `catalog.turn_off_specialty` | اقفلي التخصص | Turn off specialty |
| `catalog.turn_on` | افتحي | Turn on |
| `catalog.turn_on_specialty` | افتحي التخصص | Turn on specialty |
| `catalog.type.consultation` | كشف | Consultation |
| `catalog.type.follow_up` | متابعة | Follow-up |
| `catalog.type.other` | أخرى | Other |
| `catalog.type.procedure` | إجراء | Procedure |
| `catalog.type.session` | جلسة | Session |
| `catalog.validation.bulk_percent` | اكتبي نسبة من -90 لـ 300، مش صفر. | Enter a percent from -90 to 300, not zero. |
| `catalog.validation.code_length` | الكود ممكن يكون لحد 12 حرف. | The code can be up to 12 characters. |
| `catalog.validation.department_name_length` | الاسم لازم يكون من 2 لـ 60 حرف. | The name must be 2 to 60 characters. |
| `catalog.validation.duration` | الدقايق: من 5 لـ 480، بخطوات 5. | Minutes: 5 to 480, in steps of 5. |
| `catalog.validation.name_exists` | فيه خدمة بنفس الاسم في التخصص ده. | A service with this name already exists in this specialty. |
| `catalog.validation.name_length` | الاسم لازم يكون من 2 لـ 80 حرف. | The name must be 2 to 80 characters. |
| `catalog.validation.price_decimals` | أرقام عشرية كتير للعملة دي. | Too many decimals for this currency. |
| `catalog.validation.price_invalid` | اكتبي السعر رقم، مثلاً 250. | Enter the price as a number, for example 250. |
| `catalog.validation.price_negative` | السعر مينفعش يكون بالسالب. | A price cannot be negative. |
| `catalog.validation.price_too_high` | السعر ده كبير أوي. أكبر حاجة مليون. | That price is too high. The largest is 1,000,000. |
| `catalog.what_price.branch` | الفرع | Branch |
| `catalog.what_price.doctor` | الدكتور | Doctor |
| `catalog.what_price.no_doctor` | بدون دكتور: سعر الفرع أو العيادة | No doctor: the branch or clinic price |
| `catalog.what_price.none` | لسه مفيش سعر. | No price set yet. |
| `catalog.what_price.open` | المريض هيدفع كام؟ | What will the patient pay? |
| `catalog.what_price.save` | احفظي السعر | Save price |
| `catalog.what_price.service` | الخدمة | Service |
| `catalog.what_price.set_price` | حددي سعر | Set a price |
| `catalog.what_price.title` | المريض هيدفع كام؟ | What will the patient pay? |
| `doctors.branch.pick` | الفرع | Branch |
| `doctors.calendar.timezone` | التوقيت بتاع العيادة | Clinic time zone |
| `doctors.hours.empty` | مفيش مواعيد شغل لسه. | No working hours yet. |
| `doctors.period.add` | أضيفي فترة | Add period |
| `doctors.period.branch` | الفرع | Branch |
| `doctors.period.copied` | اتنسخت لـ {} أيام. | Copied to {} days. |
| `doctors.period.copy` | انسخيها لأيام تانية | Copy to other days |
| `doctors.period.copy_confirm` | انسخي | Copy |
| `doctors.period.copy_skipped` | متنسختش يوم {}: فيه تعارض. | Not copied on {}: it overlaps. |
| `doctors.period.copy_title` | تنسخيها لأنهي أيام؟ | Copy to which days? |
| `doctors.period.day` | اليوم | Day |
| `doctors.period.day_empty` | مفيش مواعيد في اليوم ده. | No hours on this day. |
| `doctors.period.edit` | عدّلي الفترة | Edit period |
| `doctors.period.end` | لحد | To |
| `doctors.period.label` | ملاحظة | Note |
| `doctors.period.overlapping` | الفترات دي متعارضة. عدّلي واحدة فيهم. | These periods overlap. Change one of them. |
| `doctors.period.remove` | شيليها | Remove |
| `doctors.period.room` | الغرفة | Room |
| `doctors.period.start` | من | From |
| `doctors.period.time_required` | اختاري وقت البداية ووقت النهاية. | Pick the start and the end time. |
| `doctors.reason.body` | المواعيد دي اتستخدمت قبل كده. | These hours are already in use. |
| `doctors.reason.confirm` | احفظي التغيير | Save change |
| `doctors.reason.correction` | تصحيح | Correction |
| `doctors.reason.new_contract` | عقد جديد | New contract |
| `doctors.reason.request` | طلب الدكتور | Doctor's request |
| `doctors.reason.season` | تغيير موسم | Season change |
| `doctors.reason.title` | ليه بتغيّري المواعيد دي؟ | Why are you changing these hours? |
| `doctors.schedule.add_dated` | أضيفي جدول بتاريخ | Add a dated schedule |
| `doctors.schedule.badge` | بتاريخ | Dated |
| `doctors.schedule.from` | من | From |
| `doctors.schedule.label` | الاسم (اختياري) | Name (optional) |
| `doctors.schedule.range` | من {} لحد {} | {} to {} |
| `doctors.schedule.regular` | الأسبوع العادي | Regular week |
| `doctors.schedule.save` | احفظي الجدول | Save schedule |
| `doctors.schedule.to` | لحد | To |
| `doctors.today.empty` | مفيش دكتور شغال في الفرع ده النهارده. | No doctor works in this branch today. |
| `doctors.today.finished` | خلصوا | Finished |
| `doctors.today.from` | من {} | from {} |
| `doctors.today.later` | بعدين النهارده | Later today |
| `doctors.today.now` | شغالين دلوقتي | Working now |
| `doctors.today.see_week` | شوفي الأسبوع | See the week |
| `doctors.today.until` | لحد {} | until {} |
| `doctors.validation.dated_overlap` | الفترة دي بتتعارض مع جدول تاريخ تاني. | This date range overlaps another dated schedule. |
| `doctors.validation.dated_range` | تاريخ النهاية قبل تاريخ البداية. | The end date is before the start date. |
| `doctors.validation.period_branch` | الدكتور ده مش بيشتغل في الفرع ده. | This doctor does not work in that branch. |
| `doctors.validation.period_length` | المدة لازم تكون من 15 دقيقة لحد 16 ساعة. | A period is 15 minutes to 16 hours long. |
| `doctors.validation.period_overlap` | بتتعارض مع فترة {} من {} لحد {}. | It overlaps the {} period from {} to {}. |
| `doctors.validation.period_step` | المواعيد لازم تكون كل 5 دقايق. | Use times in 5-minute steps. |
| `doctors.week.dated_here` | مواعيد بتاريخ في الأسبوع ده | Dated hours in this week |
| `doctors.week.empty` | مفيش دكتور شغال في الفرع ده الأسبوع ده. | No doctor works in this branch this week. |
| `doctors.week.synced_at` | اتحدّثت آخر مرة الساعة {} | Brought up to date at {} |
| `doctors.week.this_week` | الأسبوع ده | This week |
| `money.symbol.AED` | د.إ | AED |
| `money.symbol.BHD` | د.ب | BHD |
| `money.symbol.EGP` | ج.م | EGP |
| `money.symbol.KWD` | د.ك | KWD |
| `money.symbol.OMR` | ر.ع | OMR |
| `money.symbol.QAR` | ر.ق | QAR |
| `money.symbol.SAR` | ر.س | SAR |
| `booking.errors.time_taken` | المعاد ده محجوز خلاص مع الدكتور. | This time is already booked with this doctor. |
| `booking.errors.outside_hours` | الدكتور مش شغال في المعاد ده. | The doctor doesn't work at this time. |
| `booking.errors.period_full` | الفترة اتملت. | The period is full. |
| `booking.errors.same_day` | المريض ده محجوز النهارده مع نفس الدكتور. | This patient is already booked today with this doctor. |
| `queue.errors.not_callable` | مينفعش تعملي كده في المرحلة اللي المريض فيها دلوقتي. | This can't be done at the patient's current stage. |
| `settings.region.currency_locked` | مينفعش تغيري العملة بعد ما الأسعار اتحطت. | The currency can't change after prices are set. |
| `booking.book.title` | احجزي معاد | Book an appointment |
| `booking.book.action` | احجزي | Book |
| `booking.book.patient` | المريض | Patient |
| `booking.book.search_patient` | الاسم أو الموبايل أو الرقم | Name, phone or number |
| `booking.book.new_patient` | مريض جديد | New patient |
| `booking.book.change_patient` | غيّري | Change |
| `booking.book.service` | الخدمة | Service |
| `booking.book.service_minutes` | {} دقيقة | {} min |
| `booking.book.doctor` | الدكتور | Doctor |
| `booking.book.no_doctor` | مفيش دكتور بيقدم الخدمة دي في الفرع ده. | No doctor offers this service at this branch. |
| `booking.book.branch` | الفرع | Branch |
| `booking.book.day` | اليوم | Day |
| `booking.book.today` | النهارده | Today |
| `booking.book.other_day` | يوم تاني | Another day |
| `booking.book.time` | المعاد | Time |
| `booking.book.no_free_times` | مفيش مواعيد فاضية في اليوم ده. | No free times on this day. |
| `booking.book.not_working` | {} مش شغال يوم {}. | {} doesn't work on {}. |
| `booking.book.over_limit` | فوق الحد | Over the limit |
| `booking.book.part.morning` | الصبح | Morning |
| `booking.book.part.afternoon` | الضهر | Afternoon |
| `booking.book.part.evening` | بالليل | Evening |
| `booking.book.kind` | نوع الزيارة | Visit |
| `booking.kind.new` | جديد | New |
| `booking.kind.follow_up` | متابعة | Follow-up |
| `booking.kind.walk_in` | من غير حجز | Walk-in |
| `booking.kind.urgent` | مستعجل | Urgent |
| `booking.book.source` | الحجز | How |
| `booking.source.desk` | في الاستقبال | At the desk |
| `booking.source.phone` | بالتليفون | By phone |
| `booking.book.notes` | ملاحظات (اختياري) | Notes (optional) |
| `booking.book.save` | احفظي الحجز | Save the booking |
| `booking.book.saved` | {} — {} {} مع {} | {} — {} {} with {} |
| `booking.book.missing` | اختاري {} الأول. | Choose the {} first. |
| `booking.book.same_day_title` | محجوز النهارده خلاص | Booked already today |
| `booking.book.same_day_continue` | احجزي تاني | Book again |
| `booking.patient.title` | المواعيد | Appointments |
| `booking.patient.upcoming` | الجاية | Upcoming |
| `booking.patient.past` | اللي فاتت | Past |
| `booking.patient.none` | مفيش مواعيد لسه. دوسي Ctrl+B عشان تحجزي. | No appointments yet. Press Ctrl+B to book. |
| `booking.status.booked` | محجوز | Booked |
| `booking.status.confirmed` | متأكد | Confirmed |
| `booking.status.arrived` | وصل | Arrived |
| `booking.status.in_room` | جوه عند الدكتور | In the room |
| `booking.status.done` | خلص | Done |
| `booking.status.no_show` | مجاش | Didn't come |
| `booking.status.cancelled` | اتلغى | Cancelled |
| `queue.title` | الدور | Queue |
| `queue.tabs.arrivals` | الوصول | Arrivals |
| `queue.tabs.queue` | الدور | Queue |
| `queue.tabs.done` | خلصوا | Done |
| `queue.arrivals.search` | دوري على مريض محجوز | Find a booked patient |
| `queue.arrivals.arrived` | وصل | Arrived |
| `queue.arrivals.none` | مفيش حجوزات تانية النهارده. دوسي Ctrl+B عشان تحجزي. | No more bookings to check in today. Press Ctrl+B to book. |
| `queue.arrivals.ticket_line` | {} رقمه {} مع {} — قبله {} | {} is {} with {} — {} before |
| `queue.doctor` | الدكتور | Doctor |
| `queue.groups.waiting` | مستنيين | Waiting |
| `queue.groups.called` | اتنادى | Called |
| `queue.groups.in_room` | جوه عند الدكتور | In the room |
| `queue.groups.done` | خلصوا النهارده | Done today |
| `queue.empty` | مفيش حد مستني. | Nobody is waiting. |
| `queue.call_next` | نادي اللي بعده | Call next |
| `queue.actions.in_room` | دخل | In the room |
| `queue.actions.done` | خلص | Done |
| `queue.actions.called_later` | يتنادى بعدين | Called again later |
| `queue.actions.left` | مشي | Left |
| `queue.actions.move_up` | قدّميه | Move up |
| `queue.actions.move_down` | أخّريه | Move down |
| `queue.actions.urgent` | مستعجل | Urgent |
| `queue.actions.not_urgent` | مش مستعجل | Not urgent |
| `queue.actions.undo` | ألغي الوصول | Undo arrival |
| `queue.urgent_mark` | مستعجل | Urgent |
| `queue.due_at` | معاده {} | Due {} |
| `queue.reason.move_title` | ليه بتغيري دوره؟ | Why move this patient? |
| `queue.reason.urgent_title` | ليه المريض ده مستعجل؟ | Why is this patient urgent? |
| `queue.reason.undo_title` | ليه بتلغي الوصول؟ | Why undo the arrival? |
| `queue.reason.other` | سبب تاني | Another reason |
| `queue.reason.save` | احفظي | Save |
| `queue.walk_in.title` | ضيفي مريض من غير حجز | Add a walk-in |
| `queue.walk_in.add` | ضيفي | Add |
| `queue.walk_in.add_anyway` | ضيفي برضه | Add anyway |
| `queue.walk_in.busy` | {} مستنيين · أقرب معاد فاضي {} · {} محجوزين كمان النهارده | {} waiting · next free time {} · {} more booked today |
| `queue.walk_in.no_free` | مفيش | none |
| `queue.moves.link` | تغييرات النهارده ({}) | Changes today ({}) |
| `queue.moves.title` | تغييرات الدور النهارده | Changes to the queue today |
| `queue.moves.none` | مفيش تغييرات النهارده. | No changes today. |
| `queue.moves.row` | {} · {} · {} عن طريق {} | {} · {} · {} by {} |
| `queue.moves.move` | اتغير دوره | moved |
| `queue.moves.urgent` | بقى مستعجل | marked urgent |
| `queue.moves.not_urgent` | مبقاش مستعجل | no longer urgent |
| `queue.moves.called_later` | يتنادى بعدين | called again later |
| `queue.moves.undo_arrival` | اتلغى الوصول | arrival undone |
| `booking.reasons.move.urgent` | حالة مستعجلة | Urgent case |
| `booking.reasons.move.elderly` | مريض كبير في السن | Elderly patient |
| `booking.reasons.move.child` | طفل | Child |
| `booking.reasons.move.doctor_request` | الدكتور طلب | The doctor asked |
| `booking.reasons.move.back_from_test` | راجع من تحليل أو أشعة | Back from a test |
| `booking.reasons.cancel.patient_called` | المريض كلمنا يلغي | The patient called to cancel |
| `booking.reasons.cancel.doctor_away` | الدكتور مش موجود | The doctor is away |
| `booking.reasons.cancel.booked_by_mistake` | اتحجز بالغلط | Booked by mistake |
| `booking.calendar.title` | المواعيد | Calendar |
| `booking.calendar.tabs.day` | اليوم | Day |
| `booking.calendar.tabs.week` | الأسبوع | Week |
| `booking.calendar.tabs.confirm` | تأكيد بكره | Confirm tomorrow |
| `booking.calendar.previous` | اللي قبله | Previous |
| `booking.calendar.next` | اللي بعده | Next |
| `booking.calendar.today` | النهارده | Today |
| `booking.calendar.none` | مفيش حجوزات في اليوم ده — دوسي Ctrl+B عشان تحجزي. | No bookings on this day — press Ctrl+B to book. |
| `booking.calendar.doctor_none` | مفيش حجوزات | No bookings |
| `booking.calendar.clash` | تعارض في المعاد | Time clash |
| `booking.calendar.clash_title` | حجزين في نفس المعاد | Two bookings at the same time |
| `booking.calendar.clash_body` | {} و{} محجوزين الاتنين مع {} يوم {} الساعة {}. | {} and {} are both booked with {} on {} at {}. |
| `booking.calendar.late` | متأخر | Late |
| `booking.calendar.walk_in` | من غير حجز | Walk-in |
| `booking.calendar.actions.arrived` | وصل | Arrived |
| `booking.calendar.actions.change_time` | غيّري المعاد | Change time |
| `booking.calendar.actions.cancel` | ألغي الحجز | Cancel |
| `booking.calendar.actions.no_show` | مجاش | Didn't come |
| `booking.calendar.cancel_title` | ليه بتلغي الحجز؟ | Why cancel this booking? |
| `booking.calendar.mark_no_shows` | سجّلي {} مجوش | Mark {} as didn't come |
| `booking.calendar.details` | الحجز | Booking |
| `booking.calendar.reschedule_title` | غيّري المعاد | Change the time |
| `booking.calendar.reschedule_save` | احفظي المعاد الجديد | Save the new time |
| `booking.calendar.changed` | اتحفظ | Saved |
| `booking.calendar.week_doctor` | الدكتور | Doctor |
| `booking.confirm.heading` | حجوزات {} | Bookings for {} |
| `booking.confirm.none` | مفيش حاجة تتأكد: مفيش حجوزات في الأسبوعين الجايين. | Nothing to confirm: no bookings in the next two weeks. |
| `booking.confirm.confirmed` | أكّد | Confirmed |
| `booking.confirm.no_answer` | مردش | No answer |
| `booking.confirm.state.none` | لسه متكلمش | Not called |
| `booking.confirm.state.confirmed` | أكّد | Confirmed |
| `booking.confirm.state.no_answer` | مردش | No answer |
| `booking.calendar.clash_hint` | جهازين حجزوا نفس الدكتور في نفس المعاد. افتحي المواعيد وغيّري واحد منهم. | Two PCs booked the same doctor at the same time. Open the calendar to move one of them. |
| `booking.settings.tab` | الحجز | Booking |
| `booking.settings.mode` | طريقة استقبال المرضى | Way of taking patients |
| `booking.settings.mode_fixed` | بمعاد محدد | Fixed time |
| `booking.settings.mode_walk_in` | من غير حجز بس | Walk-in only |
| `booking.settings.mode_mixed` | الاتنين | Mixed |
| `booking.settings.queue_rule` | ترتيب الدور | Queue order |
| `booking.settings.rule_first_due` | اللي معاده الأول يدخل الأول | First due, first served |
| `booking.settings.rule_first_due_hint` | اللي جه من غير حجز 6:10 يدخل قبل المحجوز 6:30. | A walk-in at 18:10 goes before a booking at 18:30. |
| `booking.settings.rule_booked_when_due` | المحجوز يدخل الأول لما معاده ييجي | Booked patients first once their time comes |
| `booking.settings.rule_booked_when_due_hint` | الساعة 6:30 المحجوز 6:30 يدخل قبل اللي مستنيين من غير حجز. | At 18:30 the 18:30 booking goes before walk-ins still waiting. |
| `booking.settings.rule_booked_always` | المحجوزين دايماً الأول | Booked patients always first |
| `booking.settings.rule_booked_always_hint` | كل محجوز جه في معاده يدخل قبل اللي من غير حجز. | Every booked patient who came on time goes before walk-ins. |
| `booking.settings.default_minutes` | مدة الكشف (دقايق) | Default length (minutes) |
| `booking.settings.default_minutes_hint` | بتتاخد لو الخدمة ملهاش مدة. من 5 لـ 480، كل 5. | Used when the service has no length. 5 to 480, in steps of 5. |
| `booking.settings.max_per_period` | أقصى عدد مرضى في الفترة | Most patients per period |
| `booking.settings.max_per_period_hint` | سيبيها فاضية لو مفيش حد. | Leave empty for no limit. |
| `booking.settings.allow_over` | مسموح نزود عن الحد | Allow going over the limit |
| `booking.settings.late_after` | دقايق التأخير قبل ما يتحسب مجاش | Minutes late before "didn't come" |
| `booking.settings.late_after_hint` | من 0 لـ 240. | 0 to 240. |
| `booking.settings.follow_up_days` | مدة المتابعة (أيام) | Follow-up window (days) |
| `booking.settings.follow_up_days_hint` | الزيارة خلال الأيام دي من آخر زيارة تبقى متابعة. من 0 لـ 365. | A visit within this many days of the last one is a follow-up. 0 to 365. |
| `booking.settings.save` | احفظي | Save |
| `booking.settings.use_clinic` | استخدمي إعدادات العيادة | Use clinic defaults |
| `booking.settings.using_clinic` | الدكتور ده ماشي على إعدادات العيادة. | This doctor follows the clinic defaults. |
| `booking.settings.apply_all` | طبّقي على كل الدكاترة | Apply to all doctors |
| `booking.settings.saved` | إعدادات الحجز اتحفظت | Booking settings saved |
| `booking.settings.invalid` | راجعي الأرقام: فيه رقم برة الحدود المسموحة. | Check the numbers: one is outside its range. |
| `settings.region.title` | البلد والتقويم | Region and calendar |
| `settings.region.intro` | البلد بيملا باقي الخانات، وتقدري تغيري أي واحدة. الحفظ محتاج إنترنت. | The country fills the other fields; you can change each one. Saving needs the internet. |
| `settings.region.country` | البلد | Country |
| `settings.region.timezone` | المنطقة الزمنية | Time zone |
| `settings.region.week_start` | أول يوم في الأسبوع | First day of the week |
| `settings.region.clock` | الساعة | Clock |
| `settings.region.clock_12` | 12 ساعة (5:00 م) | 12 hours (5:00 pm) |
| `settings.region.clock_24` | 24 ساعة (17:00) | 24 hours (17:00) |
| `settings.region.currency` | العملة | Currency |
| `settings.region.currency_hint` | تتغير بس قبل ما أي سعر يتحط. | Can change only before any price is set. |
| `settings.region.save` | احفظي | Save |
| `settings.region.saved` | قواعد العيادة اتحفظت | Clinic rules saved |
| `settings.region.preview_title` | تغيري البلد؟ | Change the country? |
| `settings.region.preview_body` | ده هيخلي المنطقة الزمنية {}، والأسبوع يبدأ يوم {}، والعملة {}. | This will set the time zone to {}, the week to start on {} and the currency to {}. |
| `settings.region.preview_confirm` | غيّري | Change |
| `settings.region.countries.EG` | مصر | Egypt |
| `settings.region.countries.SA` | السعودية | Saudi Arabia |
| `settings.region.countries.AE` | الإمارات | United Arab Emirates |
| `settings.region.countries.KW` | الكويت | Kuwait |
| `settings.region.countries.QA` | قطر | Qatar |
| `settings.region.countries.BH` | البحرين | Bahrain |
| `settings.region.countries.OM` | عمان | Oman |
| `settings.booking.title` | الحجز والدور | Booking and queue |
| `settings.booking.intro` | الإعدادات الافتراضية للدكاترة اللي ملهمش إعدادات خاصة، والأسباب اللي بتظهر لتغيير الدور وإلغاء الحجز. | Clinic defaults for doctors without their own settings, and the reasons offered for moves and cancellations. |
| `settings.booking.save_defaults` | احفظي الإعدادات | Save the defaults |
| `settings.booking.apply_all` | طبّقي على كل الدكاترة | Apply to all doctors |
| `settings.booking.apply_all_title` | تطبّقي على كل الدكاترة؟ | Apply to every doctor? |
| `settings.booking.apply_all_body` | إعدادات الحجز الخاصة بكل دكتور هتتغير للإعدادات دي. | Every doctor's own booking settings will be replaced by these. |
| `settings.booking.applied` | اتطبقت على كل الدكاترة | Applied to all doctors |
| `settings.booking.reasons_move` | أسباب تغيير دور المريض | Reasons for moving a patient |
| `settings.booking.reasons_cancel` | أسباب إلغاء الحجز | Reasons for cancelling |
| `settings.booking.reason_add` | ضيفي سبب | Add a reason |
| `settings.booking.reason_rename` | غيّري الاسم | Rename |
| `settings.booking.reason_hide` | ظاهر | Shown |
| `settings.booking.reason_up` | فوق | Up |
| `settings.booking.reason_down` | تحت | Down |
| `settings.booking.reason_ar` | النص بالعربي | Arabic text |
| `settings.booking.reason_en` | النص بالإنجليزي | English text |
| `settings.booking.reasons_save` | احفظي الأسباب | Save the reasons |
| `settings.booking.reason_too_long` | اكتبي النصين، كل واحد لحد 60 حرف. | Write both texts, up to 60 characters each. |
| `catalog.v2.specialties` | التخصصات | Specialties |
| `catalog.v2.all_services` | كل الخدمات | All services |
| `catalog.v2.needs_price` | محتاجة سعر | Needs a price |
| `catalog.v2.add_specialty` | ضيفي تخصص | Add specialty |
| `catalog.v2.add_service` | ضيفي خدمة | Add service |
| `catalog.v2.rename_specialty` | غيّري الاسم | Rename |
| `catalog.v2.edit_specialty` | غيّري اسم التخصص | Rename the specialty |
| `catalog.v2.no_services` | مفيش خدمات في التخصص ده لسه. | No services in this specialty yet. |
| `catalog.v2.no_services_hint` | ضيفي الخدمات اللي التخصص ده بيقدمها، بمدتها وسعرها. | Add the services this specialty offers, with their length and price. |
| `catalog.v2.setup_title` | جهزي خدماتك | Set up your services |
| `catalog.v2.setup_body` | ابدئي بقائمة جاهزة فيها التخصصات والخدمات المشهورة، أو ضيفي بنفسك واحدة واحدة. تقدري تغيري كل حاجة بعدين. | Start from a ready list of common specialties and services, or add your own one by one. You can change everything later. |
| `catalog.v2.setup_ready` | استخدمي قائمة جاهزة | Use a ready list |
| `catalog.v2.setup_own` | ضيفي تخصص بنفسي | Add my own specialty |
| `catalog.v2.from_ready` | ضيفي من القائمة الجاهزة | Add from the ready list |
| `catalog.v2.price_saved` | السعر اتحفظ | Price saved |
| `catalog.v2.price_placeholder` | اكتبي السعر ودوسي Enter | Type the price, then Enter |
| `catalog.v2.more_details` | تفاصيل أكتر | More details |
| `catalog.v2.less_details` | تفاصيل أقل | Fewer details |
| `catalog.v2.length_other` | غير كده | Other |
| `catalog.v2.price_optional` | السعر (اختياري، ممكن يتحط بعدين) | Price (optional, can be added later) |
| `catalog.v2.service_saved` | {} اتحفظت | {} saved |
| `catalog.v2.specialty_saved` | {} اتحفظ | {} saved |
| `catalog.v2.other_name` | الاسم بالـ{} (اختياري) | Name in {} (optional) |
| `catalog.v2.open_details` | الأسعار حسب الفرع والدكتور | Prices per branch and doctor |
| `catalog.v2.more` | المزيد | More |
| `booking.book.no_services` | مفيش خدمات لسه. ضيفي التخصصات والخدمات الأول. | No services yet. Add your specialties and services first. |
| `booking.book.go_services` | افتحي الخدمات والأسعار | Open Services and prices |
| `booking.book.no_doctors` | مفيش دكاترة لسه. ضيفي دكتور الأول. | No doctors yet. Add a doctor first. |
| `booking.book.go_doctors` | افتحي الدكاترة | Open Doctors |
| `booking.book.no_hours` | الدكتور ده ملوش مواعيد شغل في الفرع ده لسه. | This doctor has no working hours at this branch yet. |
| `booking.book.day_free` | {} فاضي | {} free |
| `booking.book.day_full` | مليان | Full |
| `booking.book.day_off` | إجازة | Off |
| `booking.book.choose_doctor_first` | اختاري الدكتور عشان تشوفي الأيام الفاضية. | Choose the doctor to see the free days. |
| `gallery.fill_clinic` | املي عيادة تجريبية | Fill a test clinic |
| `gallery.fill_clinic_hint` | بتضيف تخصصات وخدمات بأسعارها، و4 دكاترة بمواعيدهم، ومرضى، وحجوزات أسبوع، ودور النهارده. شغليها تاني عشان تحجزي أكتر. | Adds specialties and services with prices, four doctors with hours, patients, a week of bookings and today's queue. Run it again to book more. |
| `gallery.clinic_filled` | العيادة التجريبية جاهزة: {} خدمة، {} دكتور، {} مريض، {} حجز، {} في الدور | Test clinic ready: {} services, {} doctors, {} patients, {} bookings, {} in the queue |
| `settings.booking.reason_drag` | اسحبي السبب من المقبض عشان تغيري الترتيب. | Drag a reason by its handle to change the order. |
| `setup.title` | جهزي عيادتك | Set up your clinic |
| `setup.intro` | خطوات بسيطة عشان العيادة تبقى جاهزة لأول مريض. اعمليها بأي ترتيب، وكل خطوة بتفتح الشاشة المناسبة. | A few steps to get the clinic ready for its first patient. Do them in any order; each one opens the right screen. |
| `setup.progress` | {} من {} خلصوا | {} of {} done |
| `setup.skip` | بعدين | Skip for now |
| `setup.skip_hint` | تقدري تفتحي الدليل ده في أي وقت من الإعدادات. | You can open this guide any time from Settings. |
| `setup.all_done` | العيادة جاهزة. تقدري تحجزي للمرضى دلوقتي. | The clinic is ready. You can book patients now. |
| `setup.done` | خلصت | Done |
| `setup.to_do` | لسه | To do |
| `setup.optional` | اختياري | Optional |
| `setup.open` | افتحي | Open |
| `setup.menu_entry` | دليل التجهيز | Setup guide |
| `setup.steps.region.title` | البلد والوقت والساعة | Country, time and clock |
| `setup.steps.region.body` | اختاري بلدك: بيملا المنطقة الزمنية وأول يوم في الأسبوع والعملة وشكل رقم الموبايل. | Choose your country: it fills the time zone, first day of the week, currency and phone format. |
| `setup.steps.services.title` | التخصصات والخدمات | Specialties and services |
| `setup.steps.services.body` | ضيفي اللي العيادة بتقدمه، من قائمة جاهزة أو واحدة واحدة. | Add what the clinic offers, from a ready list or one by one. |
| `setup.steps.prices.title` | الأسعار | Prices |
| `setup.steps.prices.body` | حطي سعر لكل خدمة. لسه {} من غير سعر. | Give every service its price. {} still need one. |
| `setup.steps.doctors.title` | الدكاترة | Doctors |
| `setup.steps.doctors.body` | ضيفي دكاترة العيادة وتخصص كل واحد. | Add the clinic's doctors and their specialty. |
| `setup.steps.hours.title` | مواعيد الشغل | Working hours |
| `setup.steps.hours.body` | حددي أيام ومواعيد كل دكتور عشان الحجز يعرف المواعيد الفاضية. لسه {} دكتور من غير مواعيد. | Set each doctor's days and hours, so bookings know the free times. {} doctors have none yet. |
| `setup.steps.staff.title` | الموظفين | Staff |
| `setup.steps.staff.body` | ضيفي موظفين الاستقبال اللي هيستخدموا البرنامج. | Add the receptionists who will use the app. |
| `setup.steps.booking.title` | أول حجز | First booking |
| `setup.steps.booking.body` | احجزي لأول مريض عشان تشوفي كل حاجة شغالة مع بعض. | Book a first patient to see everything work together. |
| `time.pick_date` | اختاري التاريخ | Choose a date |
| `time.pick_time` | اختاري المعاد | Choose a time |
| `time.today` | النهارده | Today |
| `time.prev_month` | الشهر اللي فات | Previous month |
| `time.next_month` | الشهر الجاي | Next month |
| `time.part.morning` | الصبح | Morning |
| `time.part.afternoon` | الضهر | Afternoon |
| `time.part.evening` | بالليل | Evening |
| `time.part.night` | بعد نص الليل | Night |
| `billing.errors.no_service` | اختاري خدمة واحدة على الأقل. | Choose at least one service. |
| `billing.errors.price_missing` | اكتبي سعر للخدمة دي. | Type a price for this service. |
| `billing.errors.over_limit` | الخصم ده أكبر من الحد المسموح لك. | This discount is above your limit. |
| `billing.errors.reason_required` | اختاري سبب أو اكتبيه. | Choose or write a reason. |
| `billing.errors.needs_refund` | الخدمة المدفوعة لازم تتردّ فلوسها الأول. | A paid service can only be removed by a refund first. |
| `billing.errors.reference_required` | طريقة الدفع دي محتاجة رقم مرجعي. | This method needs a reference number. |
| `billing.errors.method_off` | طريقة الدفع دي مقفولة. | This payment method is turned off. |
| `billing.errors.nothing_owed` | مفيش مبلغ مستحق. | Nothing is owed here. |
| `billing.errors.has_payments` | الفاتورة عليها مدفوعات. رجّعي الفلوس الأول. | This invoice has payments. Refund them first. |
| `billing.errors.already_void` | الفاتورة دي ملغية بالفعل. | This invoice is already void. |
| `billing.errors.refund_too_large` | المبلغ المرتجع أكبر من المدفوع. | The refund is more than what was paid. |
| `billing.errors.no_permission` | مش مسموح لك بالإجراء ده. | You don't have permission for this. |
| `billing.errors.last_cash_method` | لازم تفضل طريقة دفع نقدي واحدة شغّالة على الأقل. | The clinic needs at least one active cash method. |
| `billing.errors.print_failed` | الطباعة مانفعتش. جرّبي تاني أو احفظي PDF. | Printing did not work. Try again or save the PDF. |
| `billing.record.title` | سجّلي الزيارة | Record visit |
| `billing.record.services` | الخدمات | Services |
| `billing.record.search` | دوّري على خدمة | Search services |
| `billing.record.usually` | الأكتر استخدامًا | Usually |
| `billing.record.bill` | الفاتورة | Bill |
| `billing.record.empty_bill` | اختاري الخدمات اللي الدكتور عملها. | Tick the services the doctor did. |
| `billing.record.price` | السعر | Price |
| `billing.record.qty` | العدد | Qty |
| `billing.record.list_price` | سعر القائمة {} | List price {} |
| `billing.record.typed` | مكتوب | Typed |
| `billing.record.edited` | معدّل | Edited |
| `billing.record.type_price` | اكتبي السعر | Type a price |
| `billing.record.subtotal` | الإجمالي قبل الخصم | Subtotal |
| `billing.record.total` | الإجمالي | Total |
| `billing.record.amount` | المبلغ | Amount |
| `billing.record.method` | طريقة الدفع | Payment method |
| `billing.record.reference` | رقم مرجعي | Reference number |
| `billing.record.leaves_owed` | هيفضل {} مستحق | Leaves {} owed |
| `billing.record.goes_to_credit` | {} هتتحوّل رصيد للمريض | {} goes to the patient's credit |
| `billing.record.paid_in_full` | مدفوع بالكامل | Paid in full |
| `billing.record.save_print` | احفظي واطبعي | Save and print |
| `billing.record.save_no_pay` | احفظي من غير دفع | Save without paying |
| `billing.record.saved_receipt` | اتحفظ. إيصال {} | Saved. Receipt {} |
| `billing.record.saved` | اتحفظت الزيارة | Visit saved |
| `billing.record.reprint` | اطبعي تاني | Print again |
| `billing.record.close` | اقفلي | Close |
| `billing.record.no_services` | مفيش خدمات متاحة للدكتور ده لسه. | No services to offer for this doctor yet. |
| `billing.balance.owes` | عليه {} | Owes {} |
| `billing.balance.credit` | له رصيد {} | In credit {} |
| `billing.methods.cash` | كاش | Cash |
| `billing.methods.card` | كارت | Card |
| `billing.methods.instapay` | إنستاباي | InstaPay |
| `billing.methods.wallet` | محفظة موبايل | Mobile wallet |
| `billing.status.open` | مفتوحة | Open |
| `billing.status.partly_paid` | مدفوعة جزئيًا | Partly paid |
| `billing.status.paid` | مدفوعة | Paid |
| `billing.status.overpaid` | مدفوعة زيادة | Overpaid |
| `billing.status.void` | ملغية | Void |
| `billing.money.tab` | الحسابات | Money |
| `billing.money.empty` | لسه مفيش فواتير ولا مدفوعات. | No invoices or payments yet. |
| `billing.money.invoice` | فاتورة {} | Invoice {} |
| `billing.money.kind_payment` | دفعة | Payment |
| `billing.money.kind_deposit` | عربون | Deposit |
| `billing.money.kind_refund` | استرداد | Refund |
| `billing.money.kind_credit_use` | رصيد مستخدم | Credit used |
| `billing.money.paid_of` | مدفوع {} من {} | Paid {} of {} |
| `billing.actions.collect` | حصّلي | Collect |
| `billing.actions.deposit` | عربون | Deposit |
| `billing.actions.void` | ألغي الفاتورة | Void invoice |
| `billing.actions.refund` | استرداد | Refund |
| `billing.actions.record_visit` | سجّلي زيارة | Record visit |
| `billing.dialogs.collect_title` | تحصيل دفعة | Collect payment |
| `billing.dialogs.deposit_title` | استلام عربون | Take a deposit |
| `billing.dialogs.void_title` | إلغاء الفاتورة | Void invoice |
| `billing.dialogs.refund_title` | استرداد | Refund |
| `billing.dialogs.reason` | السبب | Reason |
| `billing.dialogs.use_credit` | استخدمي الرصيد ({}) | Use credit ({}) |
| `billing.dialogs.refund_to_patient` | ترجّعيها للمريض | Back to the patient |
| `billing.dialogs.refund_to_credit` | على رصيد المريض | Into the patient's credit |
| `billing.dialogs.max_refund` | لحد {} | Up to {} |
| `billing.dialogs.confirm_void` | ألغي | Void |
| `billing.dialogs.confirm_refund` | رجّعي | Refund |
| `billing.dialogs.split_pays` | بتسدّد {} بالكامل | Pays {} in full |
| `billing.dialogs.split_leaves` | {} فاضلين على {} | {} left on {} |
| `billing.dialogs.split_credit` | {} على الرصيد | {} goes to credit |
| `billing.receipt.title` | إيصال | Receipt |
| `billing.receipt.refund_title` | إيصال استرداد | Refund receipt |
| `billing.receipt.deposit_title` | إيصال عربون | Deposit receipt |
| `billing.receipt.number` | رقم الإيصال | Receipt no. |
| `billing.receipt.patient` | المريض | Patient |
| `billing.receipt.date` | التاريخ | Date |
| `billing.receipt.item` | الخدمة | Service |
| `billing.receipt.discount` | الخصم | Discount |
| `billing.receipt.paid` | المدفوع | Paid now |
| `billing.receipt.method` | طريقة الدفع | Method |
| `billing.receipt.balance` | المتبقي على المريض | Balance on the patient |
| `billing.receipt.received_by` | استلمت | Received by |
| `billing.receipt.copy` | نسخة | Copy |
| `billing.receipt.list_price` | القائمة {} | list {} |
| `billing.reasons.other` | سبب تاني | Other |
| `booking.reasons.void.wrong_patient` | مريض غلط | Wrong patient |
| `booking.reasons.void.wrong_service` | خدمة غلط | Wrong service |
| `booking.reasons.void.entered_twice` | اتسجلت مرتين | Entered twice |
| `booking.reasons.refund.patient_returned` | المريض رجّع الخدمة | Patient returned it |
| `booking.reasons.refund.overcharged` | اتحاسب زيادة | Overcharged |
| `booking.reasons.refund.not_done` | الخدمة ماتعملتش | Service not done |
| `billing.reasons.system.services_changed` | الخدمات اتغيّرت | Services changed |
| `billing.reasons.system.arrival_undone` | الوصول اتلغى | Arrival undone |
| `billing.reasons.system.review_reversed` | اتعكس من اللي محتاج مراجعة | Reversed from To review |
| `booking.reasons.discount.family` | عيلة | Family |
| `booking.reasons.discount.staff` | موظفين | Staff |
| `booking.reasons.discount.follow_up` | متابعة | Follow-up |
| `booking.reasons.discount.loyal` | مريض دائم | Loyal patient |
| `booking.reasons.discount.doctor_request` | طلب الدكتور | Doctor's request |
| `billing.errors.method_name` | طريقة الدفع محتاجة اسم من حرف لـ 40 حرف. | A method needs a name of 1 to 40 characters. |
| `money_settings.title` | الحسابات والإيصالات | Money and receipts |
| `money_settings.intro` | إزاي الزيارات بتتحاسب وتتدفع وتتطبع. | How visits are billed, paid and printed. |
| `money_settings.billing.title` | المحاسبة | Billing |
| `money_settings.billing.fee_due` | إمتى مبلغ الكشف بيبقى مستحق على المريض | When the visit fee is due |
| `money_settings.billing.on_visit` | لما الزيارة تتسجل | When the visit is recorded |
| `money_settings.billing.on_arrival` | أول ما المريض يوصل | On arrival |
| `money_settings.billing.ask_collect` | اسألي هتحصّلي ولا لأ أول ما المريض يوصل | Ask whether to collect when the patient arrives |
| `money_settings.billing.print_slip` | اطبعي ورقة الكشف أول ما المريض يوصل | Print the visit slip on arrival |
| `money_settings.billing.rounding` | قرّبي الخصم بالنسبة لأقرب | Round percent discounts to |
| `money_settings.billing.rounding_hint` | إجمالي المريض بيتقرّب لتحت لأقرب مبلغ من ده. | The patient's total rounds down to this step. |
| `money_settings.methods.title` | طرق الدفع | Payment methods |
| `money_settings.methods.add` | أضيفي طريقة دفع | Add a payment method |
| `money_settings.methods.name_ar` | الاسم بالعربي | Name in Arabic |
| `money_settings.methods.name_en` | الاسم بالإنجليزي | Name in English |
| `money_settings.methods.kind` | النوع | Type |
| `money_settings.methods.kind_cash` | كاش | Cash |
| `money_settings.methods.kind_card` | كارت | Card |
| `money_settings.methods.kind_transfer` | تحويل | Transfer |
| `money_settings.methods.kind_wallet` | محفظة | Wallet |
| `money_settings.methods.kind_other` | تاني | Other |
| `money_settings.methods.needs_reference` | اطلبي رقم مرجعي | Ask for a reference number |
| `money_settings.methods.active` | متاحة عند الاستقبال | Offered at the desk |
| `money_settings.methods.off` | مقفولة | Off |
| `money_settings.roles.title` | الخصومات والتصحيحات | Discounts and corrections |
| `money_settings.roles.owner` | المالك | Owner |
| `money_settings.roles.receptionist` | موظفة الاستقبال | Receptionist |
| `money_settings.roles.max_discount` | أعلى خصم (%)، سيبيه فاضي لو من غير حد | Highest discount (%), empty for no limit |
| `money_settings.roles.perm_visits` | تسجيل الزيارات | Record visits |
| `money_settings.roles.perm_collect` | تحصيل المدفوعات | Collect payments |
| `money_settings.roles.perm_void` | إلغاء الفواتير غير المدفوعة | Void unpaid invoices |
| `money_settings.roles.perm_refund` | استرداد المدفوعات | Refund payments |
| `money_settings.roles.perm_review` | البت في اللي محتاج مراجعة | Decide items in To review |
| `money_settings.reasons.discount` | أسباب الخصم | Discount reasons |
| `money_settings.reasons.void` | أسباب الإلغاء | Void reasons |
| `money_settings.reasons.refund` | أسباب الاسترداد | Refund reasons |
| `money_settings.receipts.title` | الإيصالات | Receipts |
| `money_settings.receipts.paper` | الورق | Paper |
| `money_settings.receipts.copies` | عدد النسخ للطباعة | Copies to print |
| `money_settings.receipts.header_ar` | نص أعلى الإيصال (عربي) | Top text (Arabic) |
| `money_settings.receipts.header_en` | نص أعلى الإيصال (إنجليزي) | Top text (English) |
| `money_settings.receipts.footer_ar` | نص أسفل الإيصال (عربي) | Bottom text (Arabic) |
| `money_settings.receipts.footer_en` | نص أسفل الإيصال (إنجليزي) | Bottom text (English) |
| `money_settings.receipts.show_balance` | اعرضي المتبقي على المريض | Show what the patient still owes |
| `money_settings.receipts.show_list_price` | اعرضي سعر القائمة لو السعر اتغيّر | Show the list price when a price was changed |
| `money_settings.save` | احفظي | Save |
| `money_settings.saved` | اتحفظ | Saved |
| `money_settings.needs_internet` | محتاجة إنترنت عشان تحفظي. | Needs the internet to save. |
| `money_settings.entry` | الحسابات والإيصالات | Money and receipts |
| `money_settings.methods.edit` | عدّلي | Edit |
| `billing.arrival.not_yet` | لسه | Not yet |
| `billing.arrival.collect_now` | حصّلي دلوقتي | Collect now |
| `billing.arrival.owes_body` | هتحصّلي دلوقتي ولا تفضل على حساب المريض؟ | Collect it now, or leave it on the patient's account? |
| `billing.discount.button` | خصم | Discount |
| `billing.discount.invoice` | خصم على الفاتورة | Invoice discount |
| `billing.discount.title` | إعطاء خصم | Give a discount |
| `billing.discount.amount` | مبلغ | Amount |
| `billing.discount.percent` | نسبة | Percent |
| `billing.discount.value_percent` | النسبة (%) | Percent (%) |
| `billing.discount.reason` | السبب | Reason |
| `billing.discount.apply` | طبّقي | Apply |
| `billing.discount.remove` | شيلي الخصم | Remove |
| `billing.discount.your_limit` | الحد المسموح لك: {}% | Your limit: {}% |
| `billing.discount.above_limit` | أعلى من الحد المسموح لك ({}%) | Above your limit ({}%) |
| `billing.discount.discounted_by` | خصم {} | Discount {} |
| `visits.record.diagnoses` | التشخيصات (اختياري) | Diagnoses (optional) |
| `visits.record.site` | السنّة أو مكان الجسم | Tooth or body part |
| `visits.record.site_hint` | مثلًا 36 أو الركبة الشمال | For example 36 or left knee |
| `billing.review.title` | محتاج مراجعة | To review |
| `billing.review.intro` | فلوس اتسجلت بس كسرت قاعدة. اقبليها أو اعكسيها بسبب. | Money the clinic kept but that broke a rule. Accept it or reverse it with a reason. |
| `billing.review.empty` | مفيش حاجة محتاجة مراجعة. | Nothing to review. |
| `billing.review.open` | مفتوحة | Open |
| `billing.review.decided` | اتبتّ فيها | Decided |
| `billing.review.accept` | اقبلي | Accept |
| `billing.review.reverse` | اعكسي | Reverse |
| `billing.review.reverse_title` | عكس العملية دي | Reverse this entry |
| `billing.review.accepted` | اتقبلت | Accepted |
| `billing.review.reversed` | اتعكست | Reversed |
| `billing.review.rule.over_discount_limit` | خصم أكبر من الحد | Discount above the limit |
| `billing.review.rule.no_permission` | اتعملت من غير صلاحية | Done without permission |
| `billing.review.rule.member_disabled` | اتعملت من موظفة اتقفل حسابها | Done by a member who was turned off |
| `billing.review.rule.over_refund` | استرداد أكبر من المدفوع | Refunds above what was paid |
| `billing.review.rule.void_with_payments` | اتلغت وعليها مدفوعات | Voided with payments on it |
| `billing.review.rule.licence_expired` | اتعملت بعد انتهاء الترخيص | Taken after the licence ended |
| `billing.review.rule.totals_mismatch` | إجماليات الفاتورة مش مظبوطة | Invoice totals do not add up |
| `billing.review.by` | بواسطة {} | By {} |
| `billing.review.needs_internet` | محتاجة إنترنت عشان تبتّي. | Needs the internet to decide. |
| `billing.errors.cannot_reverse` | العملية دي مينفعش تتعكس من هنا. رجّعي مدفوعاتها الأول أو اقبليها. | This entry cannot be reversed here. Refund its payments first, or accept it. |
| `visits.slip.title` | ورقة الكشف | Visit slip |
| `visits.slip.services` | الخدمات | Services |
| `visits.slip.diagnoses` | التشخيصات | Diagnoses |
| `visits.slip.notes` | السنّة أو ملاحظات | Tooth or notes |
| `visits.slip.doctor` | الدكتور | Doctor |
| `visits.slip.ticket` | رقم الدور | Ticket |
| `visits.slip.print` | اطبعي ورقة الكشف | Print slip |
| `setup.steps.money.title` | جهّزي الحسابات والإيصالات | Set up money and receipts |
| `setup.steps.money.body` | اختاري إمتى مبلغ الكشف يتحسب وطرق الدفع وحدود الخصم وشكل الإيصال. | Choose when the visit fee is due, your payment methods, discount limits and how receipts print. |
| `cash.errors.day_not_open` | افتحي يومية الخزنة الأول علشان تستلمي كاش. | Open the cash day to take cash. |
| `cash.errors.clock_behind` | تاريخ ووقت الجهاز شكلهم غلط. اضبطيهم وجرّبي تاني. | This PC's date and time look wrong. Set them, then try again. |
| `cash.errors.already_open` | الجهاز ده عنده يومية مفتوحة بالفعل. | This PC already has an open cash day. |
| `cash.errors.previous_open` | في يومية من تاريخ قديم لسه مفتوحة. اقفليها الأول. | A cash day from an earlier date is still open. Close it first. |
| `cash.errors.over_expected` | المبلغ ده أكتر من الكاش المتوقع في الدرج. | That is more than the cash expected in the drawer. |
| `cash.errors.day_closed` | اليومية دي اتقفلت بالفعل. | This cash day is already closed. |
| `cash.errors.already_reversed` | التحويل ده اتعكس قبل كده. | This transfer was already reversed. |
| `cash.errors.needs_reason` | اكتبي سبب الفرق. | Write the reason for the difference. |
| `cash.errors.no_day` | مفيش يومية مفتوحة على الجهاز ده. | There is no open cash day on this PC. |
| `cash.errors.bad_amount` | اكتبي مبلغ أكبر من صفر. | Enter an amount above zero. |
| `cash.errors.bad_account` | اختاري الكاش رايح فين. | Choose where the cash goes. |
| `cash.errors.no_permission` | مش مسموح لك تعملي ده في الخزنة. | You are not allowed to do this with cash. |
| `cash.open.title` | افتحي يومية الخزنة | Open the cash day |
| `cash.open.intro` | عدّي الكاش اللي في الدرج قبل ما تبدأي. | Count the cash in the drawer before you start. |
| `cash.open.working_date` | تاريخ اليوم | Working date |
| `cash.open.change_date` | غيّري التاريخ | Change date |
| `cash.count.counted` | اللي اتعد في الدرج | Counted in the drawer |
| `cash.count.with_notes` | عدّي الورق والفكة | Count notes and coins |
| `cash.count.type_total` | اكتبي الإجمالي بدل كده | Type the total instead |
| `cash.count.pieces` | قطعة | pieces |
| `cash.count.total` | الإجمالي | Total |
| `cash.continue` | كمّلي | Continue |
| `cash.open.last_closing` | آخر قفل: {} | Last closing: {} |
| `cash.open.same_as_last` | زي آخر قفل بالظبط. | Same as the last closing. |
| `cash.open.differs` | مختلف عن آخر قفل بـ {}. | Different from the last closing by {}. |
| `cash.reason` | سبب الفرق | Reason for the difference |
| `cash.open.button` | افتحي اليوم | Open the day |
| `cash.open.close_previous` | اقفليها | Close it |
| `cash.open.done` | اتفتحت يومية الخزنة. | Cash day opened. |
| `cash.chip.open` | اليومية مفتوحة | Cash day open |
| `cash.chip.none` | مفيش يومية | No cash day |
| `cash.open.to_take` | افتحي اليوم علشان تستلمي كاش | Open the day to take cash |
| `cash.close.title` | اقفلي يومية الخزنة | Close the cash day |
| `cash.close.step_count` | العدّ | Count |
| `cash.close.step_review` | المراجعة | Review |
| `cash.close.step_done` | تمّ | Done |
| `cash.close.count_intro` | عدّي الكاش اللي في الدرج. المبلغ المتوقع هيظهر بعد ما تكمّلي. | Count the cash in the drawer. The expected amount appears after you continue. |
| `cash.review.opening` | الافتتاح | Opening |
| `cash.review.cash_in` | كاش مستلم | Cash taken |
| `cash.review.cash_out` | كاش مرتجع | Cash refunded |
| `cash.review.transfers` | اتحوّل بره الدرج | Moved out of the drawer |
| `cash.review.expected` | المتوقع | Expected |
| `cash.review.counted` | اللي اتعد | Counted |
| `cash.review.difference` | الفرق | Difference |
| `cash.review.diff_none` | مفيش فرق | No difference |
| `cash.review.diff_short` | ناقص {} | Short by {} |
| `cash.review.diff_over` | زيادة {} | Over by {} |
| `cash.review.reason_needed` | اكتبي السبب قبل ما تقفلي. | Write why before closing. |
| `cash.review.other_methods` | طرق الدفع التانية | Other payment methods |
| `cash.review.matches` | مطابق لماكينة الكارت أو البنك | Matches the machine or bank |
| `cash.review.float_suggest` | سيبي {} فكة. تحوّلي {} بره الدرج؟ | Keep {} for change. Move {} out of the drawer? |
| `cash.review.float_move` | حوّليه | Move it |
| `cash.close.button` | اقفلي اليوم | Close the day |
| `cash.close.summary` | اليومية اتقفلت. الفرق: {} | Day closed. Difference: {} |
| `cash.close.print` | اطبعي تقرير القفل | Print the closing report |
| `cash.close.other_pc` | اقفلي يومية الجهاز ده | Close this PC's day |
| `cash.back` | رجوع | Back |
| `cash.report.title` | قفل يومية الخزنة | Cash day closing |
| `cash.report.pc` | الجهاز | PC |
| `cash.report.date` | التاريخ | Date |
| `cash.report.opened_by` | اتفتحت بواسطة | Opened by |
| `cash.report.closed_by` | اتقفلت بواسطة | Closed by |
| `cash.report.late` | عمليات متأخرة (وصلت العيادة بعد القفل) | Late entries (reached the clinic after closing) |
| `cash.report.methods` | المدفوعات حسب الطريقة | Payments by method |
| `cash.report.match` | مطابق | matches |
| `cash.report.no_match` | غير مطابق | does not match |
| `cash.report.transfers` | التحويلات | Transfers |
| `cash.report.reason` | السبب | Reason |
| `cash.report.elsewhere` | اتقفلت من المالك من جهاز تاني | Closed by the owner from another PC |
| `cash.account.owner` | المالك | Owner |
| `cash.account.safe` | الخزنة الحديد | Safe |
| `cash.account.bank` | البنك | Bank |
| `cash.account.wallet` | محفظة | Wallet |
| `cash.account.drawer` | درج · {} | Drawer · {} |
| `cash.count.times` | × | × |
| `today.title` | النهارده | Today |
| `today.tile.new_patient` | مريض جديد | New patient |
| `today.tile.book` | احجزي | Book |
| `today.tile.check_in` | سجّلي وصول | Check in |
| `today.tile.collect` | استلمي فلوس | Collect |
| `today.tile.queue` | الطابور | Queue |
| `today.appointments` | مواعيد النهارده | Today's appointments |
| `today.appointments_empty` | مفيش مواعيد النهارده. | No appointments today. |
| `today.walk_in` | من غير ميعاد | Walk-in |
| `today.queue` | الانتظار | Waiting room |
| `today.queue_empty` | مفيش حد مستني. | Nobody is waiting. |
| `today.waiting_count` | {} مستني | {} waiting |
| `today.in_room_now` | جوه عند الدكتور: {} | In the room: {} |
| `today.money` | فلوس النهارده | Money today |
| `today.money_no_day` | مفيش يومية مفتوحة على الجهاز ده. | No cash day is open on this PC. |
| `today.money_cash_in` | كاش مستلم | Cash taken |
| `today.money_expected` | المتوقع في الدرج | Expected in the drawer |
| `today.money_opened` | اتفتحت بـ {} | Opened with {} |
| `today.open_day` | افتحي اليوم | Open the day |
| `today.close_day` | اقفلي اليوم | Close the day |
| `today.arrive` | سجّلي وصول | Check in |
| `today.flow.arrived` | {} وصل | {} has arrived |
| `today.flow.left` | {} خرج من عند الدكتور | {} left the doctor |
| `today.flow.start` | بداية اليوم | Start of the day |
| `today.flow.end` | نهاية اليوم | End of the day |
| `today.step.phone` | اتأكدي من رقم التليفون | Confirm the phone number |
| `today.step.fee` | استلمي الكشف: {} | Collect the fee: {} |
| `today.step.queue` | رقم {} عند {}: قولي للمريض يستنى | Number {} for {}: ask the patient to wait |
| `today.step.visit` | اكتبي اللي الدكتور كتبه | Enter what the doctor wrote |
| `today.step.rest` | استلمي الباقي: {} | Collect what is left: {} |
| `today.step.next` | احجزي الزيارة الجاية | Book the next visit |
| `today.step.open_day` | افتحي يومية الخزنة | Open the cash day |
| `today.step.waiting` | لسه {} مرضى مستنيين | {} patients are still waiting |
| `today.step.close_day` | عدّي الدرج واقفلي اليوم | Count the drawer and close the day |
| `today.step.do` | نفّذي | Do it |
| `today.step.skip` | تخطّي | Skip |
| `today.act.open_file` | افتحي الملف | Open the file |
| `today.act.collect` | استلمي | Collect |
| `today.act.queue` | افتحي الطابور | Open the queue |
| `today.act.visit` | سجّلي الزيارة | Record the visit |
| `today.act.book` | احجزي | Book |
| `today.colleague` | زميلتك | Your colleague |
| `today.colleague_empty` | خلصتي كل حاجة دلوقتي. هقولك اللي بعده. | All done for now. I will tell you what is next. |
| `cash.kind.transfer` | تحويل بنكي | Bank transfer |
| `cash.kind.other` | طريقة تانية | Other |
| `cash.transfer.title` | حوّلي كاش بره الدرج | Move cash out of the drawer |
| `cash.transfer.to` | رايح فين؟ | Where does it go? |
| `cash.transfer.amount` | المبلغ | Amount |
| `cash.transfer.note` | ملاحظة (اختياري) | Note (optional) |
| `cash.transfer.button` | حوّليه | Move it |
| `cash.transfer.done` | اتحوّل الكاش. | Cash moved. |
| `cash.transfer.no_accounts` | مفيش وجهة لسه. المالك بيضيفها من الإعدادات. | No destination yet. The owner adds one in Settings. |
| `cash.transfer.over_title` | أكتر من الكاش المتوقع | More than the cash expected |
| `cash.transfer.over_body` | الدرج المفروض فيه {}. تحوّلي المبلغ ده برضه؟ | The drawer should hold {}. Move this amount anyway? |
| `cash.transfer.over_confirm` | حوّليه برضه | Move it anyway |
| `cash.transfer.action` | حوّلي كاش | Move cash |
| `cash.transfer.reverse` | اعكسي | Reverse |
| `cash.transfer.reverse_title` | اعكسي التحويل ده | Reverse this transfer |
| `cash.transfer.reverse_confirm` | اعكسيه | Reverse it |
| `cash.transfer.reverse_reason` | ليه بتعكسيه؟ | Why is it reversed? |
| `cash.transfer.reversed` | اتعكس التحويل. | Transfer reversed. |
| `cash.transfer.reversed_tag` | معكوس | Reversed |
| `cash.transfer.reason_mistake` | اتسجل بالغلط | Entered by mistake |
| `cash.transfer.reason_returned` | الكاش رجع | Cash came back |
| `cash.rules.late_entry` | وصل العيادة بعد قفل اليومية | Reached the clinic after the day was closed |
| `cash.rules.cash_difference` | فرق كاش أكبر من الحد | Cash difference above the limit |
| `cash.rules.expected_mismatch` | المتوقع مطابقش سجلات العيادة | The expected cash did not match the clinic's records |
| `cash.days.title` | يوميات الخزنة | Cash days |
| `cash.days.empty` | مفيش يوميات لسه. | No cash days yet. |
| `cash.days.open` | مفتوحة | Open |
| `cash.days.closed` | مقفولة | Closed |
| `cash.days.late` | {} متأخر | {} late |
| `cash.days.opening` | الافتتاح | Opening |
| `cash.days.detail` | تفاصيل اليومية | Day details |
| `cash.days.no_transfers` | مفيش تحويلات في اليوم ده. | No transfers on this day. |
| `cash.days.close_other` | اقفلي يومية {} | Close the day of {} |
| `cash.settings.title` | يومية الخزنة | Cash day |
| `cash.settings.threshold` | الفرق اللي يروح للمراجعة | Difference that goes to To review |
| `cash.settings.require_day` | لازم يومية مفتوحة قبل استلام الكاش | Require an open cash day before taking cash |
| `cash.settings.day_hour` | اليوم بيتغير الساعة (من 0 لـ 6) | The day changes at (hour, 0 to 6) |
| `cash.settings.float` | الفكة اللي تفضل في الدرج (اختياري) | Keep in the drawer for change (optional) |
| `cash.settings.helper` | العدّ بالورق والفكة | Count with notes and coins |
| `cash.settings.hidden` | اخفي الورق والفكة اللي مش بتشوفوها | Hide notes and coins the clinic never sees |
| `cash.settings.print_closing` | اطبعي تقرير القفل وقت قفل اليومية | Print the closing report when the day is closed |
| `cash.settings.check_methods` | اسألي عن "مطابق" وقت القفل لـ | Ask to tick "matches" at closing for |
| `cash.settings.home` | الشاشة الرئيسية | Home screen |
| `cash.settings.home_reception` | شاشة النهارده للاستقبال | Today screen for receptionists |
| `cash.settings.home_everyone` | شاشة النهارده للكل | Today screen for everyone |
| `cash.settings.save` | احفظي | Save |
| `cash.settings.destinations` | الكاش ممكن يروح فين | Where cash can go |
| `cash.settings.add_destination` | ضيفي وجهة | Add a destination |
| `cash.settings.dest_kind` | النوع | Type |
| `cash.settings.dest_name_ar` | الاسم بالعربي | Name in Arabic |
| `cash.settings.dest_name_en` | الاسم بالإنجليزي | Name in English |
| `cash.settings.dest_active` | شغّالة | In use |
| `cash.settings.needs_internet` | إعدادات يومية الخزنة محتاجة إنترنت. | Cash day settings need an internet connection. |
| `catalog.diagnoses.title` | التشخيصات | Diagnoses |
| `catalog.diagnoses.open` | التشخيصات | Diagnoses |
| `catalog.diagnoses.add` | ضيفي تشخيص | Add a diagnosis |
| `catalog.diagnoses.name_ar` | الاسم بالعربي | Name in Arabic |
| `catalog.diagnoses.name_en` | الاسم بالإنجليزي | Name in English |
| `catalog.diagnoses.active` | شغّال | In use |
| `catalog.diagnoses.empty` | مفيش تشخيصات لسه. | No diagnoses yet. |
| `catalog.diagnoses.save` | احفظي | Save |
| `catalog.diagnoses.no_department` | ضيفي تخصص الأول. | Add a specialty first. |
| `cash.logo.choose` | اختاري لوجو العيادة | Choose the clinic logo |
| `cash.logo.too_big` | اللوجو لازم يكون PNG أو JPG وحجمه 512 كيلوبايت أو أقل. | The logo must be a PNG or JPG of 512 KB or less. |
| `cash.logo.hint` | بيتطبع على الإيصالات وتقارير القفل. | Printed on receipts and closing reports. |
| `patients.history.balance_reminded` | اتبلّغ وقت الوصول بالمبلغ اللي عليه | Told at arrival what they owe |
| `catalog.diagnoses.name_invalid` | الاسم لازم يكون من 2 لـ 80 حرف. | A name has 2 to 80 characters. |
| `auth.lock.remove_tooltip` | شيليه من الجهاز ده | Remove from this PC |
| `auth.lock.remove_title` | تشيلي {} من الجهاز ده؟ | Remove {} from this PC? |
| `auth.lock.remove_body` | اسمه هيتشال من القايمة دي، والمرة الجاية هيدخل على الجهاز ده بكلمة السر. مفيش أي حاجة في العيادة هتتمسح. | Their name leaves this list. Next time they sign in here with their password. Nothing in the clinic is deleted. |
| `auth.lock.remove_confirm` | شيليه | Remove |
| `auth.lock.remove_me` | شيلي {} من الجهاز ده | Remove {} from this PC |
| `setup.finish` | خلّصت التجهيز | I finished the setup |
| `setup.finish_hint` | لحد ما تدوسي "خلّصت التجهيز"، فيه شريط فوق كل شاشة بيرجّعك هنا. وتقدري تفتحي الدليل ده تاني في أي وقت من الإعدادات. | Until you press "I finished the setup", a bar at the top of every screen brings you back here. You can always open this guide again from Settings. |
| `setup.banner_text` | تجهيز العيادة: خلص {} من {} خطوات | Clinic setup: {} of {} steps done |
| `setup.banner_continue` | كمّلي التجهيز | Continue setup |
| `setup.remind_again` | فكّريني تاني | Remind me again |
| `setup.finished_note` | إنتي قلتي إن التجهيز خلص. الخطوات موجودة هنا لو حبيتي تغيّري حاجة. | You marked the setup as finished. The steps stay here if you want to change anything. |
| `patients.phone_country.tooltip` | رقم من بلد تانية | Number from another country |
| `patients.phone_country.other` | بلد تانية: اكتبي الرقم وابدئي بـ + | Another country: type the number starting with + |
| `patients.phone_country.eg` | مصر | Egypt |
| `patients.phone_country.sa` | السعودية | Saudi Arabia |
| `patients.phone_country.ae` | الإمارات | UAE |
| `patients.phone_country.kw` | الكويت | Kuwait |
| `patients.phone_country.qa` | قطر | Qatar |
| `patients.phone_country.bh` | البحرين | Bahrain |
| `patients.phone_country.om` | عُمان | Oman |
| `patients.phone_country.jo` | الأردن | Jordan |
| `booking.book.specialty` | التخصص | Specialty |
| `booking.book.all_specialties` | كل الدكاترة | All doctors |
| `booking.book.doctor_next_free` | {} · فاضي {} | {} · free {} |
| `booking.book.no_doctor_specialty` | مفيش دكتور من التخصص ده شغال في الفرع ده. | No doctor of this specialty works at this branch. |
| `booking.book.opens_with` | هيبدأ بـ: {} | Opens with: {} |
| `booking.book.opens_with_none` | مفيش خدمة كشف متسجلة للدكتور ده؛ الخدمات بتتضاف بعد الزيارة. | No consultation service is set for this doctor; services are added after the visit. |
| `booking.advice.first` | أول زيارة عند {}. | First visit with {}. |
| `booking.advice.no_follow_ups` | آخر زيارة عند {} يوم {} (من {} يوم). التخصص ده مفيهوش متابعات: كشف جديد. | Last visit with {} on {} ({} days ago). This specialty has no follow-ups: a new visit. |
| `booking.advice.within` | آخر زيارة عند {} يوم {} (من {} يوم). المتابعة لحد {}. | Last visit with {} on {} ({} days ago). Follow-up until {}. |
| `booking.advice.ended` | آخر زيارة عند {} يوم {} (من {} يوم). المتابعة خلصت يوم {}: كشف جديد. | Last visit with {} on {} ({} days ago). The follow-up ended on {}: a new visit. |
| `booking.advice.doctor_gave_none` | آخر زيارة عند {} يوم {} (من {} يوم). الدكتور مدّاش متابعة: كشف جديد. | Last visit with {} on {} ({} days ago). The doctor gave no follow-up: a new visit. |
| `booking.advice.free_used_up` | آخر زيارة عند {} يوم {} (من {} يوم). المتابعة المجانية اتاخدت قبل كده: متابعة بسعر مخفض لحد {}. | Last visit with {} on {} ({} days ago). The free follow-up was already used: a reduced-fee follow-up until {}. |
| `booking.advice.free` | متابعة مجانية | Free follow-up |
| `booking.advice.paid` | متابعة بسعر مخفض | Follow-up, reduced fee |
| `booking.advice.new` | كشف جديد | New visit |
| `booking.advice.changed` | اخترتي نوع غير المقترح، وده بيتسجل لصاحب العيادة. | You chose another type than the suggestion. It is noted for the owner. |
| `visits.record.dx_search` | دوّري أو اكتبي تشخيص | Search or type a diagnosis |
| `visits.record.dx_add` | إضافة «{}» | Add “{}” |
| `visits.record.dx_all` | كل التخصصات | All specialties |
| `visits.record.dx_notes` | كلام الدكتور | Doctor's words |
| `visits.record.dx_notes_hint` | اللي الدكتور قاله زي ما هو | What the doctor said, as it was said |
| `visits.record.dx_ask` | مفيش تشخيص لسه. ممكن تحفظي برضه. | No diagnosis yet. You can still save. |
| `visits.record.dx_required` | ضيفي تشخيص أو كلام الدكتور قبل الحفظ. | Add a diagnosis or the doctor's words before saving. |
| `visits.record.fu_title` | المتابعة والزيارة الجاية | Follow-up and next visit |
| `visits.record.fu_question` | الدكتور إدّى متابعة؟ | Did the doctor give a follow-up? |
| `visits.record.fu_no` | لأ | No |
| `visits.record.fu_free` | مجانًا | Free |
| `visits.record.fu_paid` | بفلوس | Paid |
| `visits.record.fu_within` | خلال (أيام) | Within (days) |
| `visits.record.fu_auto_free` | متابعة مجانية خلال {} يوم من الزيارة دي. | Free follow-up within {} days of this visit. |
| `visits.record.fu_auto_paid` | متابعة بفلوس خلال {} يوم من الزيارة دي. | Paid follow-up within {} days of this visit. |
| `visits.record.fu_is_follow_up` | الزيارة دي متابعة. ممكن تتحفظ من غير خدمة. | This visit is a follow-up. It can be saved with no service. |
| `visits.record.book_next` | احجزي الزيارة الجاية بعد الحفظ | Book the next visit after saving |
| `visits.record.save_visit` | حفظ الزيارة | Save visit |
| `visits.profile.diagnoses` | التشخيصات | Diagnoses |
| `booking.settings.fu_mode` | زيارات المتابعة | Follow-up visits |
| `booking.settings.fu_inherit` | زي التخصص أو العيادة | Like the specialty or the clinic |
| `booking.settings.fu_auto` | تلقائي | Automatic |
| `booking.settings.fu_doctor` | الدكتور يحدد | The doctor decides |
| `booking.settings.fu_none` | مفيش متابعات | No follow-ups |
| `booking.settings.fu_inherit_hint` | بيمشي على قاعدة التخصص، ولو التخصص ملوش قاعدة يبقى على قاعدة العيادة. | Uses the specialty's rule, or the clinic's when the specialty has none. |
| `booking.settings.fu_auto_hint` | أي زيارة لنفس الدكتور خلال الأيام اللي تحت من آخر زيارة تبقى متابعة. | A visit within the days below after the last visit with the same doctor is a follow-up. |
| `booking.settings.fu_doctor_hint` | المتابعة بس لما الدكتور يديها وقت الحساب. القيم اللي تحت هي الاختيار المبدئي. | A follow-up only when the doctor gives one at checkout. The values below are the starting choice. |
| `booking.settings.fu_none_hint` | كل زيارة تبقى كشف جديد. | Every visit is a new visit. |
| `booking.settings.fu_fee` | سعر المتابعة | Follow-up fee |
| `booking.settings.fu_fee_free` | مجانًا | Free |
| `booking.settings.fu_fee_paid` | سعر مخفض | Reduced fee |
| `booking.settings.fu_max_free` | عدد المتابعات المجانية لكل زيارة | Free follow-ups per visit |
| `booking.settings.fu_max_free_hint` | سيبيها فاضية لو مفيش حد. بحد أقصى 20. | Leave empty for no limit. Up to 20. |
| `booking.settings.fu_specialty_title` | المتابعة لتخصص {} | Follow-up for {} |
| `booking.settings.fu_specialty_button` | قاعدة المتابعة | Follow-up rule |
| `booking.settings.fu_inherit_clinic` | زي العيادة | Like the clinic |
| `booking.settings.fu_inherit_clinic_hint` | التخصص ده ماشي على قاعدة العيادة. | This specialty uses the clinic's rule. |
| `settings.visit.title` | سير الزيارة | Visit flow |
| `settings.visit.intro` | الحجز بيبدأ إزاي والحساب بيسأل عن إيه. قاعدة المتابعة موجودة في «الحجز والدور» فوق. | How booking starts and what checkout asks for. The follow-up rule is in Booking and queue above. |
| `settings.visit.diagnosis` | التشخيص وقت الحساب | Diagnosis at checkout |
| `settings.visit.dx_off` | مش مطلوب | Not asked |
| `settings.visit.dx_ask` | بيتسأل وممكن يتخطى | Asked, can be skipped |
| `settings.visit.dx_required` | إجباري | Required |
| `settings.visit.ask_next` | اعرض حجز الزيارة الجاية وقت الحساب | Offer to book the next visit at checkout |
| `settings.visit.book_by` | الحجز بيبدأ بـ | Booking starts with |
| `settings.visit.book_by_both` | التخصص أو الدكتور | Specialty or doctor |
| `settings.visit.book_by_doctor` | الدكتور بس | Doctor only |
| `settings.visit.book_by_specialty` | التخصص الأول | Specialty first |
| `settings.visit.save` | حفظ سير الزيارة | Save visit flow |
| `permissions.patients.view.title` | تشوفي المرضى | See patients |
| `permissions.patients.view.hint` | فتح قائمة المرضى وملفاتهم. | Open the patient list and files. |
| `permissions.patients.create.title` | تضيفي مرضى جداد | Add patients |
| `permissions.patients.create.hint` | تسجيل مريض جديد. | Register a new patient. |
| `permissions.patients.edit.title` | تعدلي بيانات المرضى | Edit patients |
| `permissions.patients.edit.hint` | تغيير بيانات المريض. | Change a patient's details. |
| `permissions.appointments.manage.title` | تحجزي وتنقلي المواعيد | Book and move appointments |
| `permissions.appointments.manage.hint` | حجز المواعيد ونقلها وإلغاؤها. | Book, move and cancel appointments. |
| `permissions.queue.manage.title` | تديري الطابور | Run the queue |
| `permissions.queue.manage.hint` | تسجيل وصول المرضى والنداء عليهم. | Check patients in and call them. |
| `permissions.visits.record.title` | تسجلي الزيارات | Record visits |
| `permissions.visits.record.hint` | كتابة الزيارات والعلاجات. إصدار الفاتورة صلاحية تانية (إصدار الفواتير). | Write visits and treatments. Issuing the invoice is a separate permission (Issue invoices). |
| `permissions.billing.collect.title` | تحصّلي الدفعات | Collect payments |
| `permissions.billing.collect.hint` | استلام الدفعات ومنح الخصم ضمن الحد. | Take payments and give discounts within the limit. |
| `permissions.billing.void.title` | تلغي الدفعات | Cancel payments |
| `permissions.billing.void.hint` | إلغاء دفعة تم استلامها. | Cancel a payment that was taken. |
| `permissions.billing.refund.title` | ترجّعي فلوس | Give refunds |
| `permissions.billing.refund.hint` | إرجاع مبلغ للمريض. | Give money back to a patient. |
| `permissions.billing.review.title` | تراجعي تنبيهات الفلوس | Review money flags |
| `permissions.billing.review.hint` | عرض الصفوف المالية المعلّمة وإغلاقها. | See and close flagged money rows. |
| `permissions.cash.manage.title` | تفتحي وتقفلي يوم الكاش | Open and close the cash day |
| `permissions.cash.manage.hint` | عد الدرج وإقفال اليوم. | Count the drawer and close the day. |
| `permissions.cash.oversee.title` | تتابعي كل أيام الكاش | Oversee all cash days |
| `permissions.cash.oversee.hint` | عرض أي يوم صندوق وإعادة فتحه. | See and reopen any cash day. |
| `permissions.settings.clinic.title` | تغيري إعدادات العيادة | Change clinic settings |
| `permissions.settings.clinic.hint` | تعديل بيانات العيادة وقواعدها. | Edit clinic details and rules. |
| `permissions.catalog.manage.title` | تديري قائمة الأسعار | Manage the price list |
| `permissions.catalog.manage.hint` | تعديل العلاجات والأسعار. | Edit treatments and prices. |
| `permissions.doctors.manage.title` | تديري الأطباء | Manage doctors |
| `permissions.doctors.manage.hint` | إضافة الأطباء وجداولهم. | Add doctors and their schedules. |
| `permissions.staff.manage.title` | إدارة الفريق | Manage staff |
| `permissions.staff.manage.hint` | إضافة الموظفين واختيار دور كل واحد، وتغيير كلمة السر، وإيقاف حساب. | Add people, choose their role, reset a password, turn an account off. |
| `permissions.devices.register.title` | تسجلي الأجهزة | Register devices |
| `permissions.devices.register.hint` | السماح لجهاز جديد بالانضمام للعيادة. | Allow a new PC to join the clinic. |
| `permissions.sync.discard.title` | تتجاهلي مشاكل المزامنة | Discard sync problems |
| `permissions.sync.discard.hint` | حذف تغيير تعذرت مزامنته. | Throw away a change that could not sync. |
| `permissions.admin.approve_requests.title` | توافقي على الطلبات | Approve requests |
| `permissions.admin.approve_requests.hint` | الموافقة على الخصومات والمرتجعات والتعديلات المتأخرة. | Approve discounts, refunds and late changes. |
| `permissions.admin.view_audit_log.title` | تشوفي سجل التغييرات | See the audit log |
| `permissions.admin.view_audit_log.hint` | قراءة من غيّر ماذا. | Read who changed what. |
| `permission_groups.patients` | المرضى | Patients |
| `permission_groups.appointments` | المواعيد والطابور | Appointments and queue |
| `permission_groups.visits` | الزيارات | Visits |
| `permission_groups.billing` | الحسابات | Billing |
| `permission_groups.cash` | الكاش | Cash |
| `permission_groups.clinic_setup` | إعداد العيادة | Clinic setup |
| `permission_groups.staff_devices` | الفريق والأجهزة | Staff and devices |
| `permission_groups.approvals_audit` | الموافقات والسجل | Approvals and audit |
| `roles.title` | الأدوار | Roles |
| `roles.new` | دور جديد | New role |
| `roles.copy` | انسخي | Copy |
| `roles.edit` | عدّلي | Edit |
| `roles.delete` | احذفي | Delete |
| `roles.rename` | غيري الاسم | Rename |
| `roles.save` | احفظي الدور | Save role |
| `roles.cancel` | إلغاء | Cancel |
| `roles.name` | الاسم | Name |
| `roles.tab_permissions` | الصلاحيات | Permissions |
| `roles.tab_limits` | الحدود | Limits |
| `roles.tab_branches` | الفروع | Branches |
| `roles.members` | {} أعضاء | {} members |
| `roles.custom` | مخصص | Custom |
| `roles.copied_from` | منسوخ من {} | Copied from {} |
| `roles.owner_locked` | دور المالك دايمًا معاه كل الصلاحيات | The Owner role always has full access |
| `roles.empty_title` | اعملي دور للاستقبال | Make a role for your front desk |
| `roles.empty_action` | دور جديد | New role |
| `roles.group_all` | الكل | All |
| `roles.group_none` | ولا واحد | None |
| `roles.group_count` | {} من {} | {} of {} |
| `roles.also_turned_on` | اتفعّل كمان {} لأنه لازم له | Also turned on {}, which this needs |
| `roles.also_turned_off` | اتقفل كمان {} لأنه محتاج ده | Also turned off {}, which needs this |
| `roles.sensitive_hint` | حساسة: خدي بالك | Sensitive: handle with care |
| `roles.limit_discount` | الخصم لحد | Discount up to |
| `roles.limit_discount_amount` | الخصم لحد (مبلغ) | Discount up to (amount) |
| `roles.limit_days_back` | تعدلي | Can edit |
| `roles.days_today` | النهارده بس | today only |
| `roles.days_n` | آخر {} يوم | {} days back |
| `roles.days_unlimited` | بدون حد | unlimited |
| `roles.limit_approve` | توافقي على طلبات لحد | Can approve requests up to |
| `roles.branches_all` | كل الفروع | All branches |
| `roles.branches_only` | الفروع دي بس | Only these branches |
| `roles.summary_title` | تحفظي التغييرات على {}؟ | Save changes to {}? |
| `roles.summary_members` | {} أعضاء هيتأثروا | {} members will be affected |
| `roles.summary_added` | اتضاف | Added |
| `roles.summary_removed` | اتشال | Removed |
| `roles.summary_sensitive` | تغييرات حساسة | Sensitive changes |
| `roles.delete_title` | تحذفي {}؟ | Delete {}? |
| `roles.delete_move` | انقلي {} أعضاء إلى | Move {} members to |
| `roles.err_name_taken` | الاسم ده مستخدم | That name is already used |
| `roles.err_name_invalid` | الاسم من حرف لـ 40 حرف | Name must be 1 to 40 characters |
| `roles.err_no_branch` | اختاري فرع واحد على الأقل | Pick at least one branch |
| `roles.err_approve_limit` | حد الموافقة مينفعش يعدّي حد الخصم | Approval limit cannot be above the discount limit |
| `roles.err_role_in_use` | فيه أعضاء لسه على الدور ده | Some members still have this role |
| `roles.err_last_owner` | العيادة لازم يكون فيها مالك واحد على الأقل | The clinic needs at least one Owner |
| `roles.err_owner_locked` | دور المالك مينفعش يتغير | The Owner role cannot be changed |
| `roles.err_offline` | الأدوار بتتغير وانتي أونلاين بس | Roles can be changed only while online |
| `roles.err_generic` | معرفناش نحفظ الدور | Could not save the role |
| `roles.saved` | اتحفظ الدور | Role saved |
| `roles.changed_banner` | دورك اتغير. ممكن شوية إجراءات تحتاج موافقة. | Your role was changed. Some actions may now need approval. |
| `roles.no_access` | مفيش عندك صلاحية | You don't have access |
| `roles.back_today` | ارجعي لليوم | Back to Today |
| `roles.loading` | بنحمّل الأدوار | Loading roles |
| `roles.error` | معرفناش نحمّل الأدوار | Could not load roles |
| `roles.offline_stale` | أوفلاين: بنعرض الأدوار المحفوظة | Offline: showing saved roles |
| `roles.summary_limits` | الحدود | Limits |
| `roles.limit_no_discount` | من غير خصم | No discount |
| `roles.approves` | بتوافق | approves |
| `approvals.title` | الموافقات | Approvals |
| `approvals.needs_manager` | ده محتاج مدير | This needs a manager |
| `approvals.discount_over` | خصم {}٪ · حدك {}٪ | Discount {}% · your limit is {}% |
| `approvals.refund_over` | استرجاع {} | Refund of {} |
| `approvals.void_over` | إلغاء دفعة {} | Cancel a payment of {} |
| `approvals.late_change` | تعديل أقدم من حدك ({} يوم) | Change older than your {} day limit |
| `approvals.reason` | السبب | Reason |
| `approvals.reason_hint` | 3 حروف على الأقل | At least 3 characters |
| `approvals.approve_here` | وافقي هنا | Approve here |
| `approvals.manager` | المدير | Manager |
| `approvals.pin` | الرقم السري | PIN |
| `approvals.approve` | وافقي | Approve |
| `approvals.reject` | ارفضي | Reject |
| `approvals.reject_reason` | السبب (اختياري) | Reason (optional) |
| `approvals.send_request` | ابعتي الطلب | Send request |
| `approvals.send_title` | ابعتي لمدير | Send to a manager |
| `approvals.send_hint` | تقدري تكملي شغل، وهنقولك لما يتقرر. | You can keep working; we'll tell you when it's decided. |
| `approvals.wrong_pin` | الرقم غلط، فاضل {} محاولات | Wrong PIN, {} tries left |
| `approvals.pin_locked` | الرقم السري لـ {} اتقفل على الجهاز ده. ابعتي الطلب بدل كده. | {}'s PIN is locked on this PC. Send the request instead. |
| `approvals.waiting` | مستنية الموافقة | Waiting for approval |
| `approvals.status_pending` | مستني | Waiting |
| `approvals.status_approved` | اتوافق عليه | Approved |
| `approvals.status_rejected` | اترفض | Rejected |
| `approvals.status_expired` | انتهى | Expired |
| `approvals.status_no_longer_needed` | مبقاش لازم | No longer needed |
| `approvals.empty` | مفيش حاجة مستنياكي | Nothing waiting for you |
| `approvals.loading` | بنحمّل الطلبات | Loading requests |
| `approvals.error` | معرفناش نحمّل الطلبات | Could not load requests |
| `approvals.offline_stale` | أوفلاين: بنعرض الطلبات المحفوظة | Offline: showing saved requests |
| `approvals.requested_by` | طلب من {} | Asked by {} |
| `approvals.waiting_since` | مستني من {} | Waiting {} |
| `approvals.new_request_toast` | {} محتاج موافقتك | {} needs your approval |
| `approvals.decided_approved` | طلبك اتوافق عليه | Your request was approved |
| `approvals.decided_rejected` | طلبك اترفض | Your request was rejected |
| `approvals.err_self` | مينفعش توافقي على طلبك | You can't approve your own request |
| `approvals.err_limit` | ده أعلى من حد الموافق | This is above the approver's limit |
| `approvals.err_branch` | الموافق مش مغطي الفرع ده | The approver does not cover this branch |
| `approvals.err_not_pending` | الطلب ده اتقرر قبل كده | This request was already decided |
| `approvals.err_reason` | اكتبي سبب 3 حروف على الأقل | Add a reason of at least 3 characters |
| `approvals.err_mode` | طريقة الموافقة دي مقفولة من الإعدادات | This way of approving is turned off in settings |
| `approvals.err_generic` | معرفناش نكمّل الموافقة | Could not complete the approval |
| `approvals.by_pin` | بالرقم السري | by PIN |
| `approvals.remote` | من جهاز تاني | from another PC |
| `approvals.reason_used` | بتتستخدم مرة واحدة | Used once only |
| `audit.title` | سجل التغييرات | Audit log |
| `audit.empty` | مفيش نشاط في الفترة دي | No activity in this range |
| `audit.loading` | بنحمّل السجل | Loading history |
| `audit.error` | معرفناش نحمّل السجل | Could not load the audit log |
| `audit.offline_stale` | أوفلاين: بنعرض السجل المحفوظ | Offline: showing saved history |
| `audit.filter_who` | مين | Who |
| `audit.filter_what` | إيه | What |
| `audit.filter_range` | التواريخ | Dates |
| `audit.filter_all` | الكل | All |
| `audit.group_roles` | الأدوار | Roles |
| `audit.group_approvals` | الموافقات | Approvals |
| `audit.group_money` | الفلوس | Money |
| `audit.search` | بحث | Search |
| `audit.role_created` | عمل دور {} | Created role {} |
| `audit.role_saved` | حفظ دور {} | Saved role {} |
| `audit.role_copied` | نسخ دور {} | Copied role {} |
| `audit.role_deleted` | حذف دور {} | Deleted role {} |
| `audit.member_role_reassigned` | نقل {} لدور تاني | Moved {} to another role |
| `audit.approval_requested` | طلب الموافقة على {} | Asked to approve {} |
| `audit.approval_decided` | {} الطلب | {} the request |
| `audit.approval_expired` | طلب انتهت صلاحيته | A request expired |
| `audit.approval_pin_locked` | رقم موافق اتقفل على جهاز | Approver PIN locked on a PC |
| `audit.approval_policy_changed` | غيّر سياسة الموافقات | Changed the approvals policy |
| `audit.added` | اتضاف | Added |
| `audit.removed` | اتشال | Removed |
| `audit.limits_before` | قبل | Before |
| `audit.limits_after` | بعد | After |
| `audit.details` | التفاصيل | Details |
| `audit.load_more` | اعرضي أكتر | Show more |
| `audit.visibility_switch` | تشوفي سجل التغييرات | See the audit log |
| `policy.title` | سياسة الموافقات والحدود | Approvals and limits policy |
| `policy.save` | احفظي السياسة | Save policy |
| `policy.saved` | اتحفظت السياسة | Policy saved |
| `policy.expiry` | الطلب بينتهي إمتى | When a request expires |
| `policy.expiry_hint` | بيتطبق على طلبات الموافقة، زي خصم كبير: بتنتهي لوحدها امتى. | Applies to approval requests, like a big discount: when they end by themselves. |
| `policy.expiry_day_change` | عند تغيير اليوم | At the day change |
| `policy.expiry_after_hours` | بعد {} ساعة | After {} hours |
| `policy.expiry_hours` | الساعات (من 1 لـ 72) | Hours (1 to 72) |
| `policy.mode` | الموافقات بتتم إزاي | How approvals are given |
| `policy.mode_hint` | بيتطبق لما المدير يوافق على طلب: بالرقم السري على نفس الجهاز، من جهاز تاني، أو الاتنين. | Applies when a manager approves a request: PIN on this PC, another PC, or both. |
| `policy.mode_both` | رقم سري أو عن بعد | PIN or remote |
| `policy.mode_pin_only` | رقم سري بس | PIN only |
| `policy.mode_remote_only` | عن بعد بس | Remote only |
| `policy.audit_visibility` | مين يشوف سجل التغييرات | Who sees the change history |
| `policy.audit_visibility_hint` | بيتطبق على سجل التغييرات: مين يقدر يفتحه. | Applies to the change history: who may open it. |
| `policy.audit_by_permission` | الأعضاء اللي دورهم يسمح | Members whose role allows it |
| `policy.audit_owner_only` | المالك بس | Owner only |
| `policy.days_back_mode` | "آخر كام يوم" بتتحسب | "Days back" counts |
| `policy.days_back_hint` | بيتطبق على حد الأيام اللي يرجع لها كل دور: أيام الشغل بتتخطى أيام الإجازة. | Applies to each role's days-back limit: working days skip the days off. |
| `policy.days_working` | أيام العمل | Working days |
| `policy.days_calendar` | أيام التقويم | Calendar days |
| `policy.weekly_off` | الإجازة الأسبوعية | Weekly days off |
| `policy.weekly_off_hint` | الأيام اللي العيادة بتقفل فيها. بتتخطّى لما أيام الشغل بتتعد. | The days the clinic is closed. Skipped when working days are counted. |
| `policy.preset_egypt` | مصر (الجمعة) | Egypt (Friday) |
| `policy.preset_gulf` | الخليج (الجمعة + السبت) | Gulf (Friday + Saturday) |
| `policy.discount_mode` | حد الخصم | Discount limit is |
| `policy.discount_mode_hint` | بيتطبق على حد الخصم لكل دور: نسبة مئوية ولا مبلغ ثابت. | Applies to every role's discount limit: a percent or a fixed amount. |
| `policy.discount_percent` | نسبة | A percent |
| `policy.discount_amount` | مبلغ ثابت | A fixed amount |
| `policy.amount_step_title` | حددي المبلغ لكل دور | Set the amount for each role |
| `policy.new_role_defaults` | الحدود الابتدائية للأدوار الجديدة | Starting limits for new roles |
| `policy.new_role_defaults_hint` | الأدوار الجديدة بتبدأ بالحدود دي. | New roles start with these limits. |
| `policy.err_amount_missing` | حددي مبلغ لكل دور عنده خصم | Set an amount for every role with a discount |
| `policy.err_hours` | الساعات لازم تكون من 1 لـ 72 | Hours must be between 1 and 72 |
| `policy.err_generic` | معرفناش نحفظ السياسة | Could not save the policy |
| `policy.loading` | بنحمّل السياسة | Loading policy |
| `policy.error` | معرفناش نحمّل السياسة | Could not load the policy |
| `policy.offline_stale` | أوفلاين: بنعرض السياسة المحفوظة | Offline: showing the saved policy |
| `licence.strip.suspended` | تم إيقاف حساب العيادة. تواصل مع Synapse. | Your clinic's account is suspended. Contact Synapse. |
| `licence.strip.expired` | انتهى الترخيص في {}. يمكنك العرض والطباعة والتصدير. جدّد الترخيص للتعديل. | Your licence ended on {}. You can view, print and export. Renew to make changes. |
| `licence.strip.expired_trial` | انتهت الفترة التجريبية في {}. يمكنك العرض والطباعة والتصدير. جدّد الترخيص للتعديل. | Your trial ended on {}. You can view, print and export. Renew to make changes. |
| `licence.strip.offline_read_only` | لم يتصل هذا الجهاز بالإنترنت منذ {}. اتصل بالإنترنت لتتمكن من التعديل. | This PC has not connected for {}. Connect to the internet to make changes. |
| `licence.strip.pending_suspension` | سيتم إيقاف حساب العيادة اعتبارًا من الغد. | This clinic's account will be suspended from tomorrow. |
| `licence.strip.pending_expiry` | ينتهي ترخيصك الليلة. من الغد تصبح العيادة للقراءة فقط. | Your licence ends tonight. From tomorrow the clinic is read-only. |
| `licence.strip.offline_warn` | لم يتصل هذا الجهاز منذ {}. اتصل بالإنترنت خلال {} لتستمر في التعديل. | This PC has not connected for {}. Connect to the internet within {} to keep making changes. |
| `licence.strip.grace` | انتهى ترخيصك. كل شيء يعمل حتى {}. جدّد الآن. | Your licence ended. Everything works until {}. Renew now. |
| `licence.strip.grace_trial` | انتهت الفترة التجريبية. كل شيء يعمل حتى {}. جدّد الآن. | Your trial ended. Everything works until {}. Renew now. |
| `licence.strip.ending` | ينتهي ترخيصك خلال {}، في {}. | Your licence ends in {}, on {}. |
| `licence.strip.ending_trial` | تنتهي الفترة التجريبية خلال {}، في {}. | Your trial ends in {}, on {}. |
| `licence.strip.ends_today` | ينتهي ترخيصك اليوم. | Your licence ends today. |
| `licence.strip.ends_today_trial` | تنتهي الفترة التجريبية اليوم. | Your trial ends today. |
| `licence.strip.clock_wrong` | يبدو أن تاريخ الجهاز غير صحيح. راجع التاريخ والوقت في Windows. | This PC's date looks wrong. Check the date and time in Windows. |
| `licence.action.renew` | جدّد | Renew |
| `licence.action.contact` | تواصل | Contact |
| `licence.read_only.title` | العيادة في وضع القراءة فقط | This clinic is read-only |
| `licence.read_only.ended` | انتهى ترخيصك في {}. | Your licence ended on {}. |
| `licence.read_only.suspended` | حساب العيادة موقوف. | This clinic's account is suspended. |
| `licence.read_only.offline` | لم يتصل هذا الجهاز بالإنترنت منذ فترة. | This PC has not connected to the internet for a while. |
| `licence.read_only.body` | يمكنك عرض كل البيانات وطباعتها وتصديرها. | You can still view, print and export everything. |
| `licence.read_only.body_suspended` | يمكنك عرض كل البيانات وتصديرها. الطباعة متوقفة. | You can still view and export everything. Printing is off. |
| `licence.read_only.call` | اتصل بـ Synapse | Call Synapse |
| `licence.read_only.whatsapp` | واتساب | WhatsApp |
| `licence.read_only.details` | تفاصيل الترخيص | Licence details |
| `licence.read_only.back` | رجوع | Back |
| `licence.reminder.title` | انتهى ترخيصك | Your licence has ended |
| `licence.reminder.body` | تظل العيادة تعمل حتى {}. بعد ذلك تصبح للقراءة فقط. | The clinic keeps working until {}. After that it becomes read-only. |
| `licence.reminder.left` | متبقي {}. | {} left. |
| `licence.reminder.later` | ذكّرني غدًا | Remind me tomorrow |
| `licence.reminder.renew` | جدّد الآن | Renew now |
| `licence.renew.title` | جدّد ترخيصك | Renew your licence |
| `licence.renew.phone` | الهاتف | Phone |
| `licence.renew.whatsapp` | واتساب | WhatsApp |
| `licence.renew.hours` | ساعات العمل | Hours |
| `licence.renew.call` | اتصل | Call |
| `licence.renew.open` | افتح | Open |
| `licence.renew.ways_to_pay` | طرق الدفع | Ways to pay |
| `licence.renew.clinic_code` | رمز العيادة | Clinic code |
| `licence.renew.copy` | انسخ | Copy |
| `licence.renew.copied` | تم النسخ | Copied |
| `licence.renew.cannot_open` | تعذر فتح الرابط. استخدم الرقم للتواصل معنا. | Could not open the link. Use the number to contact us. |
| `licence.renew.message` | مرحبًا، أريد تجديد ترخيص {} ({}). | Hello, I want to renew the licence for {} ({}). |
| `licence.pay.bank_transfer` | تحويل بنكي | Bank transfer |
| `licence.pay.instapay` | إنستاباي | InstaPay |
| `licence.pay.vodafone_cash` | فودافون كاش | Vodafone Cash |
| `licence.pay.fawry` | فوري | Fawry |
| `licence.pay.cash_office` | نقدًا في مكتبنا | Cash at our office |
| `licence.pay.other` | أخرى | Other |
| `licence.page.title` | الترخيص | Licence |
| `licence.page.state` | الحالة | State |
| `licence.page.plan` | الخطة | Plan |
| `licence.page.ends` | ينتهي | Ends |
| `licence.page.days_left` | (متبقي {}) | ({} left) |
| `licence.page.next_starts` | تبدأ الفترة التالية في {} | Next period starts {} |
| `licence.page.last_connected` | آخر اتصال لهذا الجهاز | This PC last connected |
| `licence.page.never_connected` | لم يتصل بعد | Not yet |
| `licence.page.history` | السجل | History |
| `licence.page.col_period` | الفترة | Period |
| `licence.page.col_status` | الحالة | Status |
| `licence.page.col_amount` | المبلغ | Amount |
| `licence.page.no_history` | لا توجد فترات ترخيص بعد | No licence periods yet |
| `licence.page.no_history_body` | تعمل عيادتك بشكل طبيعي حتى يتم تسجيل ترخيص. | Your clinic works normally until a licence is recorded. |
| `licence.page.entry` | الترخيص | Licence |
| `licence.page.state_line` | الترخيص: {} | Licence: {} |
| `licence.state.trial` | تجريبي | Trial |
| `licence.state.active` | فعّال | Active |
| `licence.state.grace` | فترة سماح | Grace |
| `licence.state.expired` | منتهي | Expired |
| `licence.state.suspended` | موقوف | Suspended |
| `licence.state.none` | بدون ترخيص | No licence |
| `licence.plan.monthly` | شهري | Monthly |
| `licence.plan.yearly` | سنوي | Yearly |
| `licence.plan.trial` | تجريبي | Trial |
| `licence.plan.custom` | مخصص | Custom |
| `licence.print_blocked` | الطباعة متوقفة أثناء إيقاف الحساب. يمكنك التصدير. | Printing is off while the account is suspended. You can still export. |
| `licence.read_only_failure` | الترخيص لا يسمح بالتعديل الآن. | The licence does not allow changes right now. |
| `licence.sync_ended` | كان الترخيص منتهيًا | The licence had ended |
| `licence.flag_expired` | تم تحصيله بعد انتهاء الترخيص | Taken after the licence ended |
| `licence.save_disabled_hint` | الحفظ متوقف أثناء وضع القراءة فقط. | Saving is off while the clinic is read-only. |
| `licence.days.one` | يوم واحد | 1 day |
| `licence.days.two` | يومان | 2 days |
| `licence.days.few` | {} أيام | {} days |
| `licence.days.many` | {} يومًا | {} days |
| `licence.days.other` | {} يوم | {} days |
| `licence.error.read_only` | الاشتراك دلوقتي للعرض بس، فمش هينفع نحفظ ده. لسه تقدر تشوف وتطبع وتصدّر. | Your licence is read-only, so this can't be saved. You can still view, print and export. |
| `licence.print_off` | الطباعة متوقفة أثناء إيقاف الحساب. تقدر تصدّر. | Printing is off while the account is suspended. You can still export. |
| `sync.reason.licence_ended` | الترخيص كان منتهي | The licence had ended |
| `sync.sheet.retry_needs_licence` | جدّد الترخيص علشان تبعت التغيير ده تاني. | Renew the licence to send this change again. |
| `licence.page_no_amount` | — | — |
| `gallery.clinic_filled_money` | الفلوس: {} زيارة، {} فاتورة، {} دفعة، {} تشخيص، {} تحويل خزنة | Money: {} visits, {} invoices, {} payments, {} diagnoses, {} cash moves |
| `patients.alerts.title` | تنبيهات | Alerts |
| `patients.alerts.add` | إضافة تنبيه | Add alert |
| `patients.alerts.kind.allergy` | حساسية | Allergy |
| `patients.alerts.kind.medical` | حالة طبية | Medical condition |
| `patients.alerts.kind.behaviour` | سلوك | Behaviour |
| `patients.alerts.kind.financial` | مالي | Financial |
| `patients.alerts.kind.other` | أخرى | Other |
| `patients.alerts.text` | إيه اللي لازم الموظفين يعرفوه؟ | What should staff know? |
| `patients.alerts.remove` | حذف التنبيه | Remove alert |
| `patients.family.no_guardian` | لا يوجد ولي أمر · إضافة | No guardian · Add |
| `patients.family.title` | الأسرة | Family |
| `patients.family.add` | إضافة فرد من الأسرة | Add family member |
| `patients.family.owes` | على الأسرة {} | Family owes {} |
| `patients.family.empty` | لا يوجد أفراد أسرة بعد | No family members yet |
| `patients.family.role.mother` | الأم | Mother |
| `patients.family.role.father` | الأب | Father |
| `patients.family.role.guardian` | ولي الأمر | Guardian |
| `patients.family.role.spouse` | الزوج / الزوجة | Spouse |
| `patients.family.role.child` | ابن / ابنة | Child |
| `patients.family.role.sibling` | أخ / أخت | Sibling |
| `patients.family.role.grandparent` | الجد / الجدة | Grandparent |
| `patients.family.role.grandchild` | حفيد / حفيدة | Grandchild |
| `patients.family.role.relative` | قريب | Relative |
| `patients.family.role.friend` | صديق | Friend |
| `patients.family.role.other` | أخرى | Other |
| `patients.payer.title` | جهة الدفع | Payer |
| `patients.payer.none` | دفع شخصي | Self-pay |
| `patients.payer.choose` | اختاري جهة الدفع | Choose payer |
| `patients.payer.member_no` | رقم العضوية | Member number |
| `patients.payer.kind.insurance` | تأمين | Insurance |
| `patients.payer.kind.company` | شركة | Company |
| `patients.payer.kind.syndicate` | نقابة | Syndicate |
| `patients.payer.kind.government` | جهة حكومية | Government |
| `patients.flags.title` | علامات | Flags |
| `patients.flags.add` | إضافة علامة | Add flag |
| `patients.consent.title` | موافقة التواصل | Contact consent |
| `patients.consent.channel.sms` | رسالة نصية | SMS |
| `patients.consent.channel.whatsapp` | واتساب | WhatsApp |
| `patients.consent.channel.call` | مكالمة | Phone call |
| `patients.consent.channel.email` | بريد إلكتروني | Email |
| `patients.consent.value.allowed` | موافق | Allowed |
| `patients.consent.value.denied` | غير موافق | Not allowed |
| `patients.consent.value.unknown` | لم يُسأل بعد | Not asked |
| `patients.consent.source.verbal` | قال شفهيًا | Said so in person |
| `patients.consent.source.written` | نموذج موقّع | Signed form |
| `patients.consent.source.portal` | عبر الإنترنت | Online |
| `patients.consent.source.import` | مستورد | Imported |
| `patients.heard_from.label` | عرفنا عن طريق | Heard about us from |
| `patients.heard_from.walk_in` | زيارة مباشرة | Walk-in |
| `patients.heard_from.referral` | ترشيح | Referral |
| `patients.heard_from.ad` | إعلان | Ad |
| `patients.heard_from.website` | الموقع الإلكتروني | Website |
| `patients.heard_from.other` | أخرى | Other |
| `patients.registered_at` | سُجّل في {} | Registered at {} |
| `patients.pregnancy.title` | الحمل | Pregnancy |
| `patients.pregnancy.add` | إضافة حمل | Add pregnancy |
| `patients.pregnancy.still_pregnant` | هل ما زالت حاملاً؟ | Is she still pregnant? |
| `patients.pregnancy.yes` | نعم، ما زالت حاملاً | Yes, still pregnant |
| `patients.pregnancy.no` | لا، إزالة | No, remove |
| `patients.national_id.label` | الرقم القومي | National ID |
| `patients.national_id.label_sa` | الرقم القومي | National ID / Iqama |
| `patients.national_id.invalid` | الرقم ده شكله مش صح | This ID does not look right |
| `patients.national_id.warn` | راجعي الرقم ده: {} | Check this ID: {} |
| `patients.national_id.filled` | تم ملء تاريخ الميلاد والنوع من الرقم | Birth date and sex filled from the ID |
| `patients.national_id.duplicate` | مريض تاني عنده نفس الرقم: {} | Another patient has this ID: {} |
| `patients.timeline.title` | السجل الزمني | Timeline |
| `patients.timeline.today` | اليوم | Today |
| `patients.timeline.week` | هذا الأسبوع | This week |
| `patients.timeline.month` | هذا الشهر | This month |
| `patients.timeline.earlier` | أقدم | Earlier |
| `patients.timeline.empty` | لا يوجد شيء بعد | Nothing here yet |
| `patients.timeline.more` | عرض المزيد | Show more |
| `patients.merge.title` | دمج المرضى | Merge patients |
| `patients.merge.action` | دمج مع مريض آخر | Merge with another patient |
| `patients.merge.pick` | ابحثي عن المريض المكرر | Find the duplicate |
| `patients.merge.keep` | الاحتفاظ بهذا السجل | Keep this record |
| `patients.merge.compare` | قارني واختاري | Compare and choose |
| `patients.merge.warning` | لا يمكن التراجع عن الدمج. | This cannot be undone. |
| `patients.merge.confirm_word` | دمج | MERGE |
| `patients.merge.confirm_hint` | اكتبي {} للتأكيد | Type {} to confirm |
| `patients.merge.done` | تم دمج المرضى | Patients merged |
| `patients.merge.merged_into` | تم دمج هذا المريض في {}. افتحي {}. | This patient was merged into {}. Open {}. |
| `patients.merge.chain_too_long` | هذا الدمج يحتاج مراجعة | This merge needs attention |
| `patients.merge.ticket_open` | أنهي تذكرة الانتظار لليوم أو احذفيها أولاً. | Finish or remove today's queue ticket first. |
| `patients.errors.pregnancy_needs_female` | الحمل يُضاف للمريضة الأنثى فقط. | Pregnancy can only be added for a female patient. |
| `patients.errors.invalid_rules` | قواعد المرضى دي مش صحيحة | These patient rules are not valid |
| `patients.settings.rules_title` | البلد وقواعد المرضى | Country & patient rules |
| `patients.settings.country` | البلد | Country |
| `patients.settings.id_check` | فحص الرقم القومي | ID check |
| `patients.settings.strict` | صارم | Strict |
| `patients.settings.warn_only` | تحذير فقط | Warn only |
| `patients.settings.off` | متوقف | Off |
| `patients.settings.id_label` | اسم الحقل | ID label |
| `patients.settings.adult_age` | سن البلوغ | Adult age |
| `patients.settings.hijri` | التاريخ الهجري | Hijri dates |
| `patients.settings.hijri_help` | عرض التاريخ الهجري تحت كل تاريخ | Show the Hijri date under every date |
| `patients.settings.payer_kinds` | أنواع جهات الدفع | Payer kinds |
| `patients.settings.pregnancy_after` | مراجعة الحمل بعد (شهور) | Pregnancy check after (months) |
| `patients.settings.heard_list` | قائمة "عرفنا عن طريق" | "Heard from" list |
| `patients.settings.changed` | تم تغيير: {} | Changed: {} |
| `patients.settings.undo` | تراجع | Undo |
| `patients.settings.example` | مثال: {} | Example: {} |
| `patients.settings.saved` | تم حفظ القواعد | Rules saved |
| `patients.settings.entry` | البلد وقواعد المرضى | Country & patient rules |
| `patients.settings.payers_title` | جهات الدفع | Payers |
| `patients.settings.payers_entry` | جهات الدفع | Payers |
| `patients.settings.payer_name` | الاسم | Name |
| `patients.settings.payer_name_ar` | الاسم بالعربية | Name (Arabic) |
| `patients.settings.payer_name_en` | الاسم بالإنجليزية | Name (English) |
| `patients.settings.payer_add` | إضافة جهة دفع | Add payer |
| `patients.settings.payers_empty` | لا توجد جهات دفع بعد | No payers yet |
| `patients.settings.using` | {} مريض | {} patients |
| `patients.settings.flags_title` | علامات المرضى | Patient flags |
| `patients.settings.flags_entry` | علامات المرضى | Patient flags |
| `patients.settings.flag_colour` | اللون | Colour |
| `patients.settings.flags_empty` | لا توجد علامات بعد | No flags yet |
| `patients.settings.on` | مفعّل | On |
| `patients.settings.off_switch` | متوقف | Off |
| `patients.settings.list_empty` | لا يوجد شيء للعرض | Nothing to show |
| `permissions.patients.alerts.view.title` | تشوفي تنبيهات المريض | See patient alerts |
| `permissions.patients.alerts.view.hint` | الحساسية والأمراض المزمنة والأدوية والحمل اللي بتظهر في ملف المريض. | Allergies, chronic conditions, medications and pregnancy shown on the patient file. |
| `permissions.patients.merge.title` | دمج ملفات المرضى المكررة | Merge duplicate patients |
| `permissions.patients.merge.hint` | دمج ملفين لنفس الشخص في ملف واحد. مش ممكن التراجع عنه. | Combine two files of the same person into one. This cannot be undone. |
| `sync.reason.contact_merged` | المريض ده اتدمج في ملف تاني. افتحي الملف الأساسي وعدّلي هناك. | This patient was merged into another record. Open the main record and make the change there. |
| `sync.reason.pregnancy_needs_female` | الحمل بيتسجل لمريضة أنثى بس. | Pregnancy can only be added for a female patient. |
| `sync.reason.merge_ticket_open` | خلّصي أو شيلي تذكرة الطابور بتاعة النهارده الأول، وبعدين جرّبي تاني. | Finish or remove today's queue ticket first, then try again. |
| `patients.profile.alerts` | التنبيهات ({count}) | Alerts ({count}) |
| `patients.profile.no_alerts` | مفيش تنبيهات | No alerts |
| `family_self` | المريض مينفعش يبقى قريب نفسه. | A patient can't be their own relative. |
| `family_conflict` | المريضين دول كل واحد في عيلة مختلفة. | These two patients already belong to different families. |
| `guardian_self` | المريض مينفعش يبقى ولي أمر نفسه. | A patient can't be their own guardian. |
| `guardian_incomplete` | اكتبي اسم ولي الأمر ورقمه وصلته مع بعض. | Enter the guardian's name, phone and relation together. |
| `family.add_title` | ضيفي فرد من العيلة | Add a family member |
| `family.search_label` | دوري على مريض | Find a patient |
| `family.search_hint` | الاسم أو التليفون أو الكود | Name, phone or code |
| `family.no_results` | مفيش حد بالاسم ده. تقدري تسجليه كمريض جديد. | Nobody found. You can register them as a new patient. |
| `family.register_new` | سجليه كمريض جديد | Register as new patient |
| `family.role_label` | صلة القرابة | Relation |
| `family.picked` | بتضيفي {} | Adding {} |
| `family.change` | غيّري | Change |
| `family.added` | اتضاف للعيلة. | Added to the family. |
| `family.save_add` | ضيفيه للعيلة | Add to family |
| `patients.guardian.title` | ولي الأمر | Guardian |
| `patients.guardian.help` | لو المريض طفل، سجّلي مين اللي بييجي بيه. تقدري تحفظي من غيره. | For a child, add who brings them. You can save without it. |
| `patients.guardian.name` | اسم ولي الأمر | Guardian name |
| `patients.guardian.phone` | تليفون ولي الأمر | Guardian phone |
| `patients.guardian.relation` | صلة القرابة (مثلاً الأم) | Relation (e.g. mother) |
| `patients.alerts.kind.chronic` | مرض مزمن | Chronic condition |
| `patients.alerts.kind.medication` | أدوية | Medication |
| `patients.alerts.kind.pregnancy` | حمل | Pregnancy |
| `patients.alerts.more` | +{count} أخرى | +{count} more |
| `patients.alerts.view` | شوفي التنبيهات | View alerts |
| `patients.alerts.hidden_note` | تقدري تشوفي أنواع التنبيهات بس. التفاصيل للموظفين اللي معاهم صلاحية طبية. | You can see the alert types only. Details are for staff with clinical access. |
| `patients.alerts.kind_label` | النوع | Type |
| `patients.alerts.recheck_on` | راجعي بتاريخ {} | Check again by {} |
| `patients.alerts.added_on` | اتضاف {} | Added {} |
| `patients.alerts.recheck_due` | محتاج مراجعة | Check needed |
| `patients.alerts.empty_hint` | مفيش حاجة للتنبيه. ضيفي حساسية أو مرض أو دوا عشان كل الشاشات تنبّه الفريق. | Nothing to flag. Add an allergy, condition or medication so every screen warns staff. |
| `patients.alerts.saved_toast` | اتحفظ التنبيه | Alert saved |
| `patients.alerts.removed_toast` | اتشال التنبيه | Alert removed |
| `visits.slip.alerts` | تنبيه | Alert |
| `patients.merge.same` | اختاري مريضين مختلفين للدمج. | Pick two different patients to merge. |
| `patients.merge.step1` | ١. دوّري | 1. Find |
| `patients.merge.step2` | ٢. قارني | 2. Compare |
| `patients.merge.step3` | ٣. أكّدي | 3. Confirm |
| `patients.merge.next` | التالي | Next |
| `patients.merge.back` | رجوع | Back |
| `patients.merge.confirm_action` | ادمجي دلوقتي | Merge now |
| `patients.merge.keep_survivor` | احتفظي بـ {} | Keep {} |
| `patients.merge.keep_merged` | استخدمي ده | Use this |
| `patients.merge.no_differences` | السجلّين متطابقين. مفيش حاجة تختاريها. | Both records match. Nothing to choose. |
| `patients.merge.reason_label` | ليه بتدمجي الملفين؟ | Why are you merging the two files? |
| `patients.merge.moves_title` | اللي هيتنقل | What moves across |
| `patients.merge.visits` | الزيارات | Visits |
| `patients.merge.invoices` | الفواتير | Invoices |
| `patients.merge.payments` | المدفوعات | Payments |
| `patients.merge.appointments` | المواعيد | Appointments |
| `patients.merge.already_merged` | واحد من المريضين اتدمج قبل كده. | One of these patients was already merged. |
| `patients.merge.field_name` | الاسم بالكامل | Full name |
| `patients.merge.field_phone` | التليفون | Phone |
| `patients.merge.field_email` | الإيميل | Email |
| `patients.merge.kept_record` | هيفضل: {} | Stays: {} |
| `patients.merge.folded_record` | هيتدمج: {} | Folded in: {} |
| `patients.merge.merged_banner` | الملف ده اتدمج في مريض تاني. بقى سجل للقراءة بس. | This file was merged into another patient. It is read-only history now. |
| `patients.merge.open_survivor` | افتحي الملف الأساسي | Open the kept file |
| `patients.timeline.f_all` | الكل | All |
| `patients.timeline.f_visits` | الزيارات | Visits |
| `patients.timeline.f_money` | الفلوس | Money |
| `patients.timeline.f_appointments` | المواعيد | Appointments |
| `patients.timeline.f_changes` | التعديلات | Changes |
| `patients.timeline.t_visit` | زيارة | Visit |
| `patients.timeline.t_invoice` | فاتورة {} | Invoice {} |
| `patients.timeline.t_payment` | دفعة مستلمة {} | Payment received {} |
| `patients.timeline.t_deposit` | عربون مستلم {} | Deposit received {} |
| `patients.timeline.t_refund` | استرداد {} | Refund {} |
| `patients.timeline.t_void` | فاتورة {} اتلغت | Invoice {} voided |
| `patients.timeline.t_booked` | تم حجز موعد | Appointment booked |
| `patients.timeline.t_cancelled` | اتلغى موعد | Appointment cancelled |
| `patients.timeline.t_no_show` | ماجاش للموعد | Did not show up |
| `patients.timeline.t_arrived` | وصل العيادة | Arrived at the clinic |
| `patients.timeline.t_edited` | بيانات الملف اتعدلت | File details changed |
| `patients.timeline.t_family` | رابط العيلة اتغير | Family link changed |
| `patients.timeline.t_consent` | موافقة الرسايل اتغيرت | Message consent changed |
| `patients.timeline.t_merged` | ملف تاني اتدمج | Another file merged in |
| `patients.timeline.t_other` | نشاط | Activity |
| `patients.timeline.from_code` | من {} | from {} |
| `patients.timeline.start` | بداية الملف | Start of record |
| `patients.timeline.error` | مقدرناش نحمّل السجل. | Could not load the history. |
| `patients.email.label` | الإيميل | Email |
| `patients.validation.email_invalid` | الإيميل ده شكله مش مظبوط | This email does not look right |
| `patients.national_id.keep_both` | سيبهم الاتنين | Keep both |
| `patients.national_id.open` | افتح | Open |
| `patients.payer.name_bad` | اسم الجهة لازم يكون من ١ لـ ٨٠ حرف. | Payer name must be 1 to 80 characters. |
| `patients.flag.name_bad` | اسم العلامة لازم يكون من ١ لـ ٣٠ حرف، ولون من القائمة. | Flag name must be 1 to 30 characters, with a colour from the palette. |
| `patients.payer.member_bad` | رقم العضوية مينفعش يزيد عن ٤٠ حرف. | Member number can be at most 40 characters. |
| `patients.payer.add_new` | ضيفي جهة جديدة | Add a new payer |
| `patients.payer.kind` | النوع | Type |
| `patients.payer.saved` | اتحفظت الجهة | Payer saved |
| `patients.payer.change` | تغيير | Change |
| `patients.payer.remove` | شيلي الجهة | Remove payer |
| `patients.flag.toggle_fail` | معرفناش نغيّر العلامة. جرّبي تاني. | Could not change the flag. Try again. |
| `patients.merge.valueEmpty` | مش متسجّل | Not set |
| `common.save` | حفظ | Save |
| `desk.title` | الاستقبال | Reception |
| `desk.walk_in.title` | مريض من غير حجز (F2) | Walk-in (F2) |
| `desk.phone_booking` | حجز بالتليفون (F3) | Phone booking (F3) |
| `desk.search` | دوّري على مريض (Ctrl+F) | Search patients (Ctrl+F) |
| `desk.next_in` | دخّلي اللي بعده | Next in |
| `desk.out` | خرج | Out |
| `desk.in_room` | في الكشف | In room |
| `desk.next` | التالي: {} | Next: {} |
| `desk.waiting` | مستني {} | waiting {} |
| `desk.ready` | جاهز | Ready |
| `desk.period_load` | {}/{} | {}/{} |
| `desk.arriving_now` | جايين دلوقتي | Arriving now |
| `desk.arrived` | وصل | Arrived |
| `desk.do_now.title` | المطلوب دلوقتي | Do now |
| `desk.show_all` | اعرضي الكل | Show all |
| `desk.day_strip` | النهارده | Today |
| `desk.empty` | مفيش دكاترة شغالين دلوقتي — افتحي المواعيد | No doctors working now — open schedules |
| `desk.already_changed` | اتغيرت قبل كده — اتحدّثت | Already changed — refreshed |
| `desk.undo` | تراجع | Undo |
| `desk.queue_empty` | مفيش حد مستني | No one is waiting |
| `desk.to_pay` | للدفع | To pay |
| `desk.waiting_doctor_services` | في انتظار خدمات الدكتور | Waiting for doctor's services |
| `desk.do_now.doctor_ready` | د. {} جاهز — دخّلي اللي بعده | Dr {} is ready — send the next patient |
| `desk.do_now.room_empty` | أوضة د. {} فاضية | Dr {}'s room is empty |
| `desk.do_now.to_pay` | {} عليه {} | {} has to pay {} |
| `desk.do_now.long_wait` | {} مستني بقاله {} دقيقة | {} has waited {} min |
| `desk.do_now.late_arrival` | {} وصل متأخر | {} arrived late |
| `desk.do_now.complete_on_arrival` | كمّلي ملف {} | Complete {}'s file |
| `desk.do_now.conflict_open` | تعارض حجز: {} | Booking conflict: {} |
| `desk.do_now.approval_pending` | مستني موافقة: {} | Approval waiting: {} |
| `desk.do_now.confirm_tomorrow` | أكّدي حجوزات بكرة ({}) | Confirm tomorrow's {} bookings |
| `desk.do_now.sync_issue` | {} تعديل ما اتحفظش في العيادة | {} items did not sync |
| `desk.do_now.cash_not_opened` | افتحي يومية الخزنة | Open the cash drawer |
| `desk.walk_in.fee` | سعر الكشف | Fee |
| `desk.walk_in.doctor` | الدكتور | Doctor |
| `desk.walk_in.create` | ضيفيه للدور | Add to queue |
| `desk.phone.name` | الاسم | Name |
| `desk.phone.phone` | التليفون | Phone |
| `desk.phone.day` | اليوم | Day |
| `desk.phone.next_no` | الرقم الجاي #{} | Next number #{} |
| `desk.complete.title` | كمّلي ملف المريض | Complete patient file |
| `desk.offline_policy` | تغيير السياسات محتاج إنترنت | Policies can be changed only online |
| `room.title` | أوضة الكشف | Room |
| `room.current` | دلوقتي | Now |
| `room.next` | اللي بعده | Next |
| `room.ready_for_next` | جاهز للي بعده | Ready for next |
| `room.ready_sent` | الاستقبال اتبلغ | Reception was told |
| `room.no_patient` | مفيش مريض في الأوضة | No patient in the room |
| `room.age` | {} سنة | {} years |
| `room.alerts` | تنبيهات | Alerts |
| `room.record_services` | سجّلي الخدمات | Record services |
| `room.not_linked` | حسابك مش مربوط بدكتور. اطلبي من صاحب العيادة يختار دكتورك من الإعدادات › الفريق. | Your account is not linked to a doctor. Ask the owner to pick your doctor for you in Settings › Team. |
| `booking_policy.title` | سياسات الحجز | Booking policies |
| `booking_policy.level.institution` | المؤسسة | Institution |
| `booking_policy.level.branch` | الفرع | Branch |
| `booking_policy.level.department` | التخصص | Department |
| `booking_policy.level.doctor` | الدكتور | Doctor |
| `booking_policy.from` | من {} | from {} |
| `booking_policy.from_default` | الافتراضي | default |
| `booking_policy.apply_down.title` | تطبّقيها على المستويات اللي تحت؟ | Apply to lower levels? |
| `booking_policy.apply_down.none` | سيبي إعداداتهم | Keep theirs |
| `booking_policy.apply_down.all` | طبّقي على الكل | Apply to all |
| `booking_policy.apply_down.choose` | اختاري… | Choose… |
| `booking_policy.follow` | ارجعي للمستوى اللي فوق | Go back to following |
| `booking_policy.saved` | اتحفظت | Saved |
| `booking_policy.key.policy` | طريقة الحجز | How patients book |
| `booking_policy.policy.fixed_time` | المريض ياخد ميعاد | Patients get a time |
| `booking_policy.policy.mixed` | بمواعيد، ومن غير حجز كمان | Times and walk-ins |
| `booking_policy.policy.period` | بالفترة: اللي ييجي الأول يدخل الأول | Patients come in a period, first come first served |
| `booking_policy.policy.booking_order` | بالفترة ورقم الدور | Patients come by number |
| `booking_policy.policy.walk_in` | من غير حجز بس | Walk-in only |
| `booking_policy.key.slot_minutes` | مدة الخانة (دقيقة) | Slot length (minutes) |
| `booking_policy.key.period_max` | أقصى عدد في الفترة | Most patients in a period |
| `booking_policy.no_limit` | من غير حد | No limit |
| `booking_policy.key.allow_over` | السماح بحالات زيادة | Allow extra patients |
| `booking_policy.key.over_max` | أقصى عدد حالات زيادة | Most extra patients |
| `booking_policy.key.late_after_min` | متأخر بعد (دقيقة) | Late after (minutes) |
| `booking_policy.key.follow_up_days` | أيام المتابعة | Follow-up days |
| `booking_policy.key.queue_rule` | ترتيب الدور | Queue order |
| `booking_policy.queue_rule.first_due` | الأقرب ميعاده يدخل الأول | First due goes first |
| `booking_policy.queue_rule.booked_when_due` | المحجوز يدخل الأول لما ييجي ميعاده | Booked patients first when due |
| `booking_policy.queue_rule.booked_always` | المحجوز دايمًا الأول | Booked patients always first |
| `booking_policy.key.walk_ins_between` | اللي من غير حجز بين الحجوزات | Walk-ins between bookings |
| `booking_policy.key.work_mode` | مين يسجّل الخدمات | Who records services |
| `booking_policy.work_mode.reception_all` | الاستقبال يسجّل كل حاجة | Reception records everything |
| `booking_policy.work_mode.doctor_records` | الدكتور يسجّل الخدمات | The doctor records services |
| `booking_policy.key.wait_limit_min` | انتظار طويل بعد (دقيقة) | Long wait after (minutes) |
| `booking.period` | الفترة | Period |
| `booking.period_load` | {}/{} محجوز | {}/{} booked |
| `booking.no` | #{} | #{} |
| `booking.full_add_extra` | مكتمل — ضيفي زيادة | Full — Add extra |
| `booking.full_ask_approval` | مكتمل — اطلبي موافقة | Full — Ask approval |
| `booking.full_off` | مكتمل — الزيادة مقفولة | Full — extras are off |
| `booking.over_max_reached` | وصل لأقصى زيادة | Most extras reached |
| `booking.extra` | زيادة | Extra |
| `booking.extra_reason.label` | ليه زيادة؟ | Why extra? |
| `booking.extra_reason.vip` | شخصية مهمة | VIP |
| `booking.extra_reason.emergency` | طوارئ | Emergency |
| `booking.extra_reason.doctor_asked` | الدكتور طلب | Doctor asked |
| `booking.extra_reason.follow_up` | متابعة | Follow-up |
| `booking.extra_reason.other` | سبب تاني | Other |
| `booking.extra_reason.other_text` | اكتبي السبب | Write the reason |
| `booking.arrived_late` | وصل متأخر | Arrived late |
| `booking.tell_patient` | بلّغي المريض: {} | Tell the patient: {} |
| `conflict.title` | التعارضات | Conflicts |
| `conflict.kind.time_clash` | نفس الميعاد | Same time |
| `conflict.kind.same_number` | نفس الرقم #{} | Same number #{} |
| `conflict.kind.over_limit` | الفترة زادت {}/{} | Period over limit {}/{} |
| `conflict.kind.patient_twice` | المريض محجوز مرتين | Patient booked twice |
| `conflict.kind.period_gone` | الفترة اتلغت | Period no longer exists |
| `conflict.move` | انقلي | Move |
| `conflict.next_number` | اديه الرقم الجاي | Give next number |
| `conflict.cancel` | الغي | Cancel |
| `conflict.keep_both` | سيبي الاتنين | Keep both |
| `conflict.suggested` | مقترح | Suggested |
| `conflict.booked_by` | حجزه {} من {} الساعة {} | Booked by {} on {} at {} |
| `error.overbook_forbidden` | محتاجة صلاحية "إضافة حالات زيادة" أو موافقة عشان تضيفي زيادة. | You need "Add extra patients" or an approval to add an extra patient. |
| `error.overbook_off` | الزيادة مقفولة للدكتور ده. | Extra patients are off for this doctor. |
| `error.immutable_field` | نوع الحجز ده مايتغيرش. انقليه بدل كده. | This booking's type can't be changed. Move it instead. |
| `error.stale_transition` | اتغيرت قبل كده — اتحدّثت | Already changed — refreshed |
| `error.not_your_room` | دي مش أوضتك. | This is not your room. |
| `error.forbidden` | معندكيش صلاحية للحاجة دي. | You don't have permission for this. |
| `error.bad_key` | الإعداد ده مايتعملش على المستوى ده. | This setting can't be set at this level. |
| `error.bad_value` | القيمة دي مش مسموحة. | This value is not allowed. |
| `error.bad_scope` | الفرع أو التخصص أو الدكتور ده مش في عيادتك. | This branch, department or doctor is not in your clinic. |
| `approval.kind.overbook` | حالة زيادة | Extra patient |
| `approval.overbook.subject` | زيادة لـ د. {} يوم {} | Extra for Dr {} on {} |
| `roles.preset.doctor` | دكتور | Doctor |
| `roles.link_doctor` | الدكتور المربوط | Linked doctor |
| `permissions.appointments.overbook.title` | إضافة حالات زيادة | Add extra patients |
| `permissions.appointments.overbook.hint` | إضافة مريض فوق حد الفترة من غير طلب موافقة. | Add a patient beyond the period limit without asking for approval. |
| `permissions.booking.settings.title` | تغيير سياسات الحجز | Change booking policies |
| `permissions.booking.settings.hint` | ضبط طريقة الحجز للعيادة أو الفرع أو التخصص أو الدكتور. | Set how booking works for the clinic, a branch, a department or a doctor. |
| `permissions.room.use.title` | استخدام شاشة الأوضة | Use the room screen |
| `permissions.room.use.hint` | فتح شاشة أوضة الدكتور لنداء المريض اللي بعده. | Open the doctor room screen to call the next patient. |
| `error.out_of_scope` | ده برّه الفروع بتاعتك. | This is outside your branches. |
| `booking_policy.spread.action` | طبّقي على فروع تانية | Apply to other branches |
| `booking_policy.spread.title` | طبّقي {} على الفروع | Apply {} to branches |
| `booking_policy.spread.body` | كل فرع تختاريه هياخد نفس القيمة. الفروع اللي مش هتختاريها هتفضل زي ما هي. | Each chosen branch gets the same value. Branches you leave out keep theirs. |
| `booking_policy.spread.apply` | طبّقي | Apply |
| `booking_policy.spread.done` | اتظبط في {} فروع | Set in {} branches |
| `booking_policy.scoped_note` | تقدري تظبطي السياسات لفروعك ودكاترتها بس. | You can set policies only for your branches and their doctors. |
| `auth.errors.session_ended` | تسجيل دخولك على الجهاز ده انتهى. سجّلي دخول بكلمة السر علشان تكمّلي. | Your sign-in on this computer has ended. Sign in with your password to continue. |
| `auth.lock.session_ended_body` | كلمة السر اتغيّرت أو تسجيل دخولك انتهى، فالجهاز ده مش هيقدر يحفظ شغلك في العيادة. سجّلي دخول مرة واحدة بكلمة السر، وبعدها كمّلي بالرقم السري. | Your password was changed or your sign-in ended, so this computer can no longer save your work to the clinic. Sign in once with your password, then carry on with your PIN. |
| `sync.toast.change_set_aside` | فيه تغيير ما اتحفظش في العيادة. افتحي «محتاج انتباه» علشان تعرفي السبب. | A change was not saved to the clinic. Open "Needs attention" to see why. |
| `booking.calendar.show_all` | اعرضي كل الأدوات | Show all controls |
| `booking.calendar.show_less` | اعرضي أقل | Show less |
| `desk.bar.walk_in` | مريض من غير حجز | Walk-in |
| `desk.bar.phone` | احجزي ميعاد | Book an appointment |
| `desk.bar.find` | دوّري على مريض | Find patient |
| `desk.do_now.late` | {} اتأخر — ميعاده {} | {} is late — booked at {} |
| `desk.do_now.checkout` | {} خرج من الكشف — مستني الحساب | {} is out — waiting to pay |
| `desk.do_now.collect` | {} عليه {} | {} has to pay {} |
| `desk.do_now.confirm_one` | كلّمي {} لتأكيد ميعاد بكرة | Call {} to confirm tomorrow |
| `desk.do_now.empty` | مفيش حاجة مطلوبة دلوقتي | Nothing to do now |
| `desk.age_min` | {} دقيقة | {} min |
| `desk.act.checkout` | الحساب | Checkout |
| `desk.act.collect_amount` | حصّلي {} | Collect {} |
| `desk.act.see_queue` | شوفي الدور | See queue |
| `desk.act.record_here` | سجّليها هنا | Enter it here |
| `desk.act.phone` | اتصلي | Call |
| `desk.arriving_empty` | مفيش حد ميعاده في النص ساعة الجاية | No one is due in the next 30 minutes |
| `desk.to_pay_empty` | مفيش حد عليه حساب دلوقتي | No one has to pay now |
| `desk.late_chip` | متأخر | Late |
| `desk.room_free` | الأوضة فاضية | Room is free |
| `desk.card_today` | قايمة النهارده | Today's list |
| `desk.doctor_today` | {} النهارده | {} today |
| `desk.day_empty` | مفيش مرضى للدكتور ده النهارده | No patients for this doctor today |
| `desk.st.waiting` | مستني | Waiting |
| `desk.st.booked` | لسه ماجاش | Not here yet |
| `desk.st.done` | خلص | Done |
| `desk.st.no_show` | ماجاش | Did not come |
| `desk.st.left` | مشي | Left |
| `desk.turn` | دور {} | Turn {} |
| `desk.waited_min` | مستني بقاله {} دقيقة | waiting {} min |
| `desk.moved_out` | خرج من الكشف — هتلاقيه في «للدفع» | Out of the room — now in To pay |
| `desk.call.title` | اتصلي بـ {} | Call {} |
| `desk.call.no_phone` | مفيش رقم تليفون متسجل | No phone number saved |
| `desk.call.copy` | دوسي على الرقم عشان تنسخيه | Tap the number to copy it |
| `desk.call.copied` | الرقم اتنسخ | Number copied |
| `desk.call.dial` | اتصال | Dial |
| `desk.call.today` | النهارده | Today |
| `desk.call.tomorrow` | بكرة | Tomorrow |
| `desk.call.coming` | جاي | Coming |
| `desk.call.change_time` | غيّري الميعاد | Change time |
| `desk.call.cancel` | إلغاء الحجز | Cancel booking |
| `desk.call.no_answer` | مابيردش | No answer |
| `desk.call.open_file` | افتحي ملف المريض | Open patient file |
| `desk.call.cancel_why` | الحجز اتلغى ليه؟ | Why is the booking cancelled? |
| `desk.call.confirmed` | الحجز اتأكد | Booking confirmed |
| `desk.call.cancelled` | الحجز اتلغى | Booking cancelled |
| `desk.action_failed` | ماقدرناش نعمل ده. جرّبي تاني | Could not do this. Try again |
| `desk.change.save` | احفظي الميعاد الجديد | Save new time |
| `desk.change.no_times` | مفيش مواعيد فاضية في اليوم ده | No free times on this day |
| `desk.change.done` | الميعاد اتغيّر | Time changed |
| `desk.walk_in.added` | {} اتضاف — دور {} | {} added — turn {} |
| `desk.walk_in.fee_title` | تاخدي تمن الكشف دلوقتي؟ | Take the fee now? |
| `desk.walk_in.fee_body` | المريض اللي من غير حجز بيدفع أول ما يتسجل. الفلوس بتتحط في حسابه وبتتخصم وقت الحساب. | A walk-in pays when added. The money is kept on the patient's account and used at checkout. |
| `desk.walk_in.fee_take` | خدي الفلوس | Take payment |
| `desk.walk_in.fee_later` | بعدين | Later |
| `desk.close` | قفل | Close |
| `booking.pick.today_doctors` | دكاترة النهارده | Today's doctors |
| `booking.pick.first_free` | أول واحد فاضي | First free |
| `booking.pick.search_doctor` | دوّري باسم الدكتور | Search by the doctor's name |
| `booking.pick.works_today` | شغال النهارده | Works today |
| `booking.pick.next_work_day` | مش النهارده. أقرب يوم: {} | Not today. Next day: {} |
| `booking.pick.no_work_days` | ملوش أيام شغل لسه | No working days yet |
| `booking.pick.free_today` | أقرب ميعاد فاضي: النهارده {} | First free time: today {} |
| `booking.pick.free_on` | أقرب ميعاد فاضي: {} {} | First free time: {} {} |
| `booking.pick.no_free_soon` | مفيش ميعاد فاضي في الأسبوعين الجايين | No free time in the next two weeks |
| `booking.pick.waiting_now` | {} مستنيين دلوقتي | {} waiting now |
| `booking.pick.choose_specialty` | اختاري التخصص، والبرنامج يختار أول دكتور فاضي. | Choose the specialty. The app picks the first free doctor. |
| `booking.pick.no_doctor_today` | مفيش دكتور شغال النهارده. | No doctor works today. |
| `booking.pick.no_doctor_named` | مفيش دكتور بالاسم ده. | No doctor with this name. |
| `booking.pick.show_all` | اعرضي كل الدكاترة ({}) | Show all doctors ({}) |
| `booking.pick.picked_by_app` | البرنامج اختار أول دكتور فاضي. دوسي على دكتور تاني لو عايزة تغيّري. | The app chose the first free doctor. Tap another doctor to change. |
| `booking.pick.not_today` | مش شغال النهارده | Not working today |
| `booking.pick.day_title` | {} يوم {}: {} محجوزين | {} on {}: {} booked |
| `booking.pick.day_none` | {} معندوش حجوزات يوم {}. | {} has no bookings on {}. |
| `booking.pick.day_show` | اعرضي الحجوزات | Show the bookings |
| `booking.pick.day_hide` | اقفلي الحجوزات | Hide the bookings |
| `booking.need.patient` | اختاري المريض الأول. | Choose the patient first. |
| `booking.need.specialty` | اختاري التخصص أو الدكتور. | Choose the specialty or the doctor. |
| `booking.need.doctor` | اختاري الدكتور. | Choose the doctor. |
| `booking.need.time` | اختاري الميعاد. | Choose a time. |
| `booking.need.period` | اختاري الفترة. | Choose a period. |
| `common.info.about` | شرح: {} | About: {} |
| `common.info.open` | شرح | Explanation |
| `settings.info.idle` | البرنامج بيتقفل لوحده لو محدش لمس الجهاز المدة دي، عشان محدش يشتغل باسم حد تاني. كل واحد بيفتحه تاني بالرقم السري بتاعه. مثال: 10 دقايق مناسبة لاستقبال زحمة. | The app locks by itself when nobody touches this PC for this many minutes, so nobody works under another person's name. Each person opens it again with their own PIN. Example: 10 minutes suits a busy reception desk. |
| `settings.info.country` | البلد اللي فيها العيادة. لما تختاريها بتتملى المنطقة الزمنية وأول يوم في الأسبوع والعملة لوحدهم. وتقدري تغيري أي واحدة منهم بعد كده. | The country your clinic is in. Choosing it fills the time zone, the first day of the week and the currency for you. You can still change each of them. |
| `settings.info.timezone` | توقيت مدينتك. مواعيد الحجز وبداية كل يوم شغل ماشيين عليه. مثال: Africa/Cairo لعيادة في مصر. | The clock of your city. Appointment times and the start of each working day follow it. Example: Africa/Cairo for a clinic in Egypt. |
| `settings.info.week_start` | اليوم اللي الأسبوع بيبدأ بيه في التقويم وفي جدول أسبوع الدكاترة. مثال: السبت في مصر، والأحد في السعودية. | The day the week starts with in the calendar and in the doctors' week view. Example: Saturday in Egypt, Sunday in Saudi Arabia. |
| `settings.info.clock` | شكل الوقت في كل البرنامج: 5:00 م ولا 17:00. ده بيغير طريقة كتابة الوقت بس، مش المواعيد نفسها. | How times look everywhere in the app: 5:00 pm or 17:00. It changes only how the time is written, not the appointments themselves. |
| `settings.info.currency` | العملة اللي كل الأسعار والفواتير والإيصالات بتتكتب بيها. اختاريها قبل ما تكتبي أي سعر: بعد ما أول سعر يتحفظ العملة مش بتتغير. | The money that all prices, invoices and receipts use. Choose it before entering any price: once a price is saved the currency cannot be changed. |
| `settings.info.reasons_move` | الأسباب الجاهزة اللي موظفة الاستقبال بتختار منها لما تنقل ميعاد، عشان متكتبش كل مرة. شيلي علامة الصح من السبب عشان يختفي، أو ضيفي سبب من عندك. مثال: "الدكتور اتأخر". | The ready reasons the receptionist picks from when she moves an appointment, so she does not type every time. Untick a reason to hide it, or add your own. Example: "The doctor is late". |
| `settings.info.reasons_cancel` | الأسباب الجاهزة اللي بتظهر لما ميعاد يتلغي. بعد كده بتعرفك المرضى بيلغوا ليه. شيلي علامة الصح من السبب عشان يختفي، أو ضيفي سبب من عندك. مثال: "المريض طلب". | The ready reasons offered when an appointment is cancelled. They show you later why patients cancel. Untick a reason to hide it, or add your own. Example: "Patient asked". |
| `settings.info.book_by` | أول حاجة شاشة الحجز بتسأل عنها. "التخصص الأول" مناسبة لعيادة فيها كذا دكتور في كل تخصص. "الدكتور بس" مناسبة لما المريض بيطلب دكتور باسمه. "التخصص أو الدكتور" بتعرض الطريقتين. | What the booking window asks for first. "Specialty first" suits a clinic with several doctors in each specialty. "Doctor only" suits patients who ask for a doctor by name. "Specialty or doctor" shows both ways. |
| `settings.info.diagnosis` | هل تسجيل الزيارة بيسأل عن التشخيص. "مش مطلوب" بيخفيه. "بيتسأل وممكن يتخطى" بيظهره بس الزيارة تتحفظ من غيره. "إجباري" الزيارة مش بتتحفظ غير لما التشخيص يتختار أو يتكتب. | Whether recording a visit asks for the diagnosis. "Not asked" hides it. "Asked, can be skipped" shows it but lets the visit be saved without it. "Required" does not save the visit until a diagnosis is chosen or written. |
| `settings.info.ask_next` | لما تبقى شغالة، أول ما الزيارة تتسجل البرنامج بيعرض حجز الزيارة الجاية للمريض. اقفليها لو المرضى عندك بيحجزوا بعدين بالتليفون. | When on, right after a visit is recorded the app offers to book the patient's next visit. Turn it off if your patients usually book later by phone. |
| `settings.info.rules_country` | بتملا قواعد المرضى المعتادة في البلد دي: اسم رقم الهوية وطريقة مراجعته، وسن البلوغ. وتقدري تغيري أي واحدة منهم تحت. مفيش حاجة بتتحفظ غير لما تدوسي حفظ. | Fills the usual patient rules of that country: the name and the check of the ID number, and the adult age. You can still change each one below. Nothing is saved until you press Save. |
| `settings.info.id_check` | البرنامج بيدقق في رقم الهوية قد إيه وقت تسجيل المريض. صارم: الرقم الغلط مش بيتحفظ. تحذير فقط: موظفة الاستقبال بتشوف تحذير وتقدر تحفظ. متوقف: أي رقم بيتقبل. | How strictly the ID number is checked when a patient is registered. Strict: a wrong number cannot be saved. Warn only: the receptionist sees a warning but can save. Off: any number is accepted. |
| `settings.info.id_label` | اسم خانة رقم الهوية زي ما الفريق بيشوفه في ملف المريض. سيبيه فاضي عشان يتستخدم الاسم المعتاد في بلدك. مثال: الرقم القومي، الإقامة. | The name of the ID field as your staff see it on the patient file. Leave it empty to use the usual name of your country. Example: National ID, Iqama. |
| `settings.info.adult_age` | من السن ده المريض بيتحسب بالغ. الأصغر من كده طفل، والبرنامج بيفكّر الفريق يضيفوا ولي أمر (اللي بييجي معاه) في الملف. مثال: 18. | From this age a patient counts as an adult. A younger patient is a child, and the app reminds staff to add a guardian (the parent who brings them) to the file. Example: 18. |
| `settings.info.hijri` | لما تبقى شغالة، التاريخ الهجري بيظهر تحت كل تاريخ في ملف المريض. مفيدة لما المرضى بيعرفوا تواريخهم بالهجري، زي السعودية. | When on, the Hijri date is shown under every date on the patient file. Useful where patients know their dates in the Hijri calendar, as in Saudi Arabia. |
| `settings.info.pregnancy` | تنبيه الحمل في ملف المريضة بيسأل "لسه حامل؟" بعد عدد الشهور ده، عشان التنبيه القديم ميفضلش على طول. مثال: 10 شهور. | A pregnancy alert on a patient file asks "Is she still pregnant?" after this many months, so an old alert does not stay forever. Example: 10 months. |
| `settings.info.payer_kinds` | أنواع الجهات اللي بتدفع عن المرضى في عيادتك. الأنواع اللي عليها علامة صح بس هي اللي بتتعرض وقت إضافة جهة جديدة من ملف المريض. مثال: علّمي على "تأمين" لو بتتعاملي مع شركات تأمين. | The kinds of bodies that pay for patients at your clinic. Only the ticked kinds are offered when a new payer is added from a patient file. Example: tick "Insurance" if you deal with insurance companies. |
| `settings.info.heard_from` | الإجابات اللي بتظهر في "عرفنا عن طريق" وقت تسجيل المريض. شيلي علامة الصح من اللي مش محتاجاه. بعد كده بتعرفك المرضى بييجوا منين. | The answers offered for "Heard about us from" when a patient is registered. Untick the ones you do not need. They show you later where your patients come from. |
| `settings.info.flags` | علامات ملونة الفريق يقدر يحطها على ملف المريض. بتظهر جنب المريض عشان الكل ياخد باله. مثال: "VIP" أو "محتاج كرسي متحرك". اسحبي عشان تغيري الترتيب. | Coloured tags that staff can put on a patient file. They appear beside the patient so everyone notices. Example: "VIP" or "Needs a wheelchair". Drag to change the order. |
| `settings.info.flag_name` | الكلمة القصيرة اللي بتتكتب على العلامة، لحد 30 حرف. الاسم العربي والإنجليزي اختياريين: بيظهروا لما البرنامج يبقى باللغة دي. | The short word written on the tag, up to 30 letters. The Arabic and English names are optional: they are shown when the app is in that language. |
| `settings.info.flag_colour` | لون العلامة. خلّي كل لون ليه معنى واحد عشان الفريق يحفظه بسرعة. مثال: الأحمر لـ "عليه فلوس". | The colour of the tag. Use one colour for one meaning so staff learn it quickly. Example: red for "Owes money". |
| `settings.info.payers` | شركات التأمين وجهات الشغل وأي جهة بتدفع عن بعض المرضى. ضيفيهم هنا مرة واحدة، وبعدين موظفة الاستقبال تختار منهم في ملف المريض. الجهة المقفولة مش بتتعرض تاني. | Insurance companies, employers and other bodies that pay for some patients. Add them here once, then the receptionist picks one on the patient file. A payer that is turned off is no longer offered. |
| `settings.info.payer_kind` | نوع الجهة دي. مثال: "تأمين" لشركة تأمين، و"شركة" لجهة شغل بتدفع عن موظفينها. | What kind of body this payer is. Example: "Insurance" for an insurance company, "Company" for an employer that pays for its staff. |
| `settings.info.payer_name` | اسم الجهة زي ما الفريق هيدوّر عليه، لحد 80 حرف. الاسم العربي والإنجليزي اختياريين. مثال: "مصر للتأمين". | The payer's name as staff will search for it, up to 80 letters. The Arabic and English names are optional. Example: "Misr Insurance". |
| `money_settings.info.fee_due` | المريض بيبقى عليه تمن الكشف إمتى. "أول ما المريض يوصل": التمن بيتحسب عليه أول ما يتسجل حضوره، فالاستقبال يقدر يحصّل قبل الدكتور. "لما الزيارة تتسجل": مفيش حاجة عليه لحد ما الزيارة وخدماتها تتكتب بعد الدكتور. | When the patient starts to owe the visit fee. "On arrival": the fee is put on the patient as soon as she is checked in, so reception can collect before the doctor. "When the visit is recorded": nothing is owed until the visit and its services are written down after the doctor. |
| `money_settings.info.ask_collect` | لما تبقى شغالة، أول ما حضور المريض يتسجل البرنامج بيسأل موظفة الاستقبال: تحصّل التمن دلوقتي ولا يفضل على حساب المريض. اقفليها لو المرضى عندك بيدفعوا وهما خارجين. | When on, checking a patient in asks the receptionist whether to collect the fee now or leave it on the patient's account. Turn it off if your patients pay on the way out. |
| `money_settings.info.print_slip` | لما تبقى شغالة، أول ما حضور المريض يتسجل ورقة الكشف بتتطبع: الورقة اللي المريض بيدخل بيها للدكتور. اقفليها لو الدكتور مش بيستخدم ورقة. | When on, checking a patient in prints the visit slip: the paper the patient takes in to the doctor. Turn it off if the doctor does not use a paper slip. |
| `money_settings.info.rounding` | الخصم بالنسبة ممكن يطلّع مبلغ بكسور. البرنامج بيقرّب اللي المريض هيدفعه لتحت لأقرب مضاعف للمبلغ ده، لصالح المريض. مثال: خصم 10% من 255 يبقى 229.50، ومع تقريب 5 المريض يدفع 225. الخصم المكتوب كمبلغ مش بيتقرّب. | A percent discount can leave an awkward amount. The app rounds what the patient pays down to this step, in the patient's favour. Example: 10% off 255 leaves 229.50; with a step of 5 the patient pays 225. Discounts typed as an amount are never rounded. |
| `money_settings.info.methods` | الطرق اللي المريض يقدر يدفع بيها عندك: كاش، كارت، محفظة وغيرها. موظفة الاستقبال بتشوفهم بالترتيب ده وقت التحصيل، فاسحبي الأكتر استخدامًا لفوق. | The ways a patient can pay at your desk: cash, card, wallet and so on. The receptionist sees them in this order when she collects, so drag the one you use most to the top. |
| `money_settings.info.method_name` | الاسم اللي موظفة الاستقبال بتشوفه وقت التحصيل وبيتطبع على الإيصال. اكتبيه باللغتين. مثال: "فودافون كاش". | The name the receptionist sees when she collects and that is printed on the receipt. Write it in both languages. Example: "Vodafone Cash". |
| `money_settings.info.method_kind` | نوع الفلوس دي. "كاش" بس هو اللي بيدخل الدرج وبيتعد وقت قفل يومية الخزنة. الكارت والتحويل والمحفظة بيظهروا لوحدهم وقت القفل عشان تقارنيهم بالماكينة أو البنك. | What kind of money this is. Only "Cash" goes into the drawer and is counted when the cash day is closed. Card, transfer and wallet are listed separately at closing so you can compare them with the machine or the bank. |
| `money_settings.info.needs_ref` | لما تبقى شغالة، الدفع بالطريقة دي مش بيتحفظ من غير رقم مرجعي. مفيدة للتحويلات والمحافظ عشان تلاقي الدفعة في كشف البنك. مثال: آخر أرقام من رقم التحويل. | When on, a payment with this method cannot be saved without a reference number. Useful for transfers and wallets, so you can find the payment in the bank statement. Example: the last digits of the transfer number. |
| `money_settings.info.method_active` | لما تبقى شغالة، موظفة الاستقبال تقدر تختار الطريقة دي وقت التحصيل. اقفليها عشان توقفي استخدام طريقة من غير ما مدفوعاتها القديمة تضيع. | When on, the receptionist can choose this method when she collects. Turn it off to stop using a method without losing its old payments. |
| `money_settings.info.roles` | صاحب العيادة وموظفة الاستقبال مسموح لهم بإيه في الفلوس، والأسباب الجاهزة اللي بيختاروا منها وقت الخصم أو إلغاء فاتورة أو ترجيع فلوس. | What the owner and the receptionist may do with money, and the ready reasons they pick when they give a discount, cancel an invoice or give money back. |
| `money_settings.info.max_discount` | أكبر خصم الدور ده يقدر يديه لوحده، كنسبة من السعر. الخصم الأكبر من كده محتاج موافقة. سيبيها فاضية عشان ميبقاش فيه حد. مثال: 10 يعني موظفة الاستقبال تدي خصم لحد 10%. | The biggest discount this role can give by itself, as a percent of the price. A bigger discount needs an approval. Leave it empty for no limit. Example: 10 lets the receptionist give up to 10% off. |
| `money_settings.info.perm_visits` | بتسمح للدور ده يسجّل الزيارة وخدماتها وملاحظاتها وتشخيصها بعد ما المريض يخرج من عند الدكتور. مش بتطلّع الفاتورة: دي صلاحية إصدار الفواتير. | Lets this role write down a visit, its services, notes and diagnosis after the patient sees the doctor. It does not issue the invoice: that is Issue invoices. |
| `money_settings.info.perm_collect` | بتسمح للدور ده ياخد فلوس من المرضى ويدي خصومات لحد الحد اللي فوق. | Lets this role take money from patients and give discounts up to the limit above. |
| `money_settings.info.perm_void` | بتسمح للدور ده يلغي فاتورة مفيش عليها مدفوعات، زي فاتورة اتعملت بالغلط. السبب بيتسأل وبيتحفظ دايمًا. | Lets this role cancel an invoice that has no payments on it, for example one made by mistake. A reason is always asked and kept. |
| `money_settings.info.perm_refund` | بتسمح للدور ده يرجّع فلوس لمريض. السبب بيتسأل وبيتحفظ دايمًا، والمبلغ المرتجع بيظهر في يومية الخزنة. | Lets this role give money back to a patient. A reason is always asked and kept, and the refund shows in the cash day. |
| `money_settings.info.perm_review` | بتسمح للدور ده يفتح "محتاج مراجعة" ويقرر في قيود الفلوس اللي البرنامج علّم عليها، زي فرق في الخزنة أكبر من الحد. صاحب العيادة دايمًا معاه الصلاحية دي. | Lets this role open "To review" and decide the money entries the app flagged, such as a cash difference above the limit. The owner always keeps this. |
| `money_settings.info.reasons_discount` | الأسباب الجاهزة اللي بتتختار وقت الخصم. بعد كده بتعرفك الخصومات اتعملت ليه. مثال: "قريب دكتور". | The ready reasons picked when a discount is given. They show you later why discounts were given. Example: "Relative of a doctor". |
| `money_settings.info.reasons_void` | الأسباب الجاهزة اللي بتتختار وقت إلغاء فاتورة. مثال: "اتكتبت بالغلط". | The ready reasons picked when an invoice is cancelled. Example: "Entered by mistake". |
| `money_settings.info.reasons_refund` | الأسباب الجاهزة اللي بتتختار وقت ترجيع فلوس لمريض. مثال: "الخدمة متعملتش". | The ready reasons picked when money is given back to a patient. Example: "Service not done". |
| `money_settings.info.paper` | مقاس الورق اللي الطابعة بتطبع عليه الإيصالات. A5 نص الورقة العادية ومناسب لأغلب العيادات، و A4 الورقة الكاملة. | The paper size your printer uses for receipts. A5 is half a normal sheet and suits most clinics; A4 is the full sheet. |
| `money_settings.info.copies` | كام نسخة بتتطبع من كل إيصال. اختاري 2 لو العيادة بتحتفظ بنسخة ورق وبتدي نسخة للمريض. | How many copies of each receipt are printed. Choose 2 if the clinic keeps a paper copy and gives one to the patient. |
| `money_settings.info.header` | سطر بيتطبع فوق في كل إيصال، لحد 200 حرف. مثال: عنوان العيادة ورقم التليفون. | A line printed at the top of every receipt, up to 200 letters. Example: the clinic's address and phone number. |
| `money_settings.info.footer` | سطر بيتطبع تحت في كل إيصال، لحد 200 حرف. مثال: "مع تمنياتنا بالشفاء" أو مواعيد العيادة. | A line printed at the bottom of every receipt, up to 200 letters. Example: "We wish you good health" or your working hours. |
| `money_settings.info.logo` | لوجو العيادة، بيتطبع على الإيصالات وعلى تقرير قفل يومية الخزنة. استخدمي صورة PNG أو JPG حجمها 512 كيلوبايت أو أقل. | Your clinic's logo, printed on receipts and on the cash day closing report. Use a PNG or JPG picture of 512 KB or less. |
| `money_settings.info.show_balance` | لما تبقى شغالة، الإيصال بيطبع كمان الباقي على المريض للعيادة بعد الدفعة دي. اقفليها لو مش عايزة المديونيات تتطبع. | When on, the receipt also prints what the patient still owes the clinic after this payment. Turn it off if you prefer not to print debts. |
| `money_settings.info.show_list_price` | لما تبقى شغالة والخدمة اتحسبت بسعر غير سعرها في القايمة، الإيصال بيطبع سعر القايمة كمان عشان المريض يشوف الفرق. | When on and a service was charged at a price different from its list price, the receipt prints the list price too, so the patient sees the difference. |
| `cash.info.threshold` | وقت قفل يومية الخزنة، الكاش اللي اتعد بيتقارن باللي البرنامج متوقعه. الفرق لحد المبلغ ده بيتحسب بسيط، والفرق الأكبر بيتعلّم عليه إنه كبير وبيروح "محتاج مراجعة" لصاحب العيادة. مثال: 20. | When the cash day is closed, the counted cash is compared with what the app expects. A difference up to this amount is a small one; a bigger difference is marked as large and goes to "To review" for the owner. Example: 20. |
| `cash.info.require_day` | لما تبقى شغالة، مينفعش ياخدوا كاش على الجهاز غير لما يومية الخزنة تتفتح بعدّ الدرج. لما تبقى مقفولة، اليومية بتتفتح لوحدها برصيد افتتاحي صفر مع أول كاش ييجي. | When on, cash cannot be taken on a PC until its cash day is opened with a count of the drawer. When off, a cash day opens by itself with an opening of zero when the first cash comes in. |
| `cash.info.day_hour` | الساعة اللي بالليل اللي يوم الشغل الجديد بيبدأ عندها. الشغل اللي بعد نص الليل وقبل الساعة دي بيتحسب على اليوم اللي قبله. مثال: عيادة بتشتغل لحد 1 الصبح تختار 3، وعيادة بتقفل بالليل بدري تسيبها 0. | The hour at night when a new working day starts. Work done after midnight but before this hour still belongs to the day before. Example: a clinic that works until 1 am chooses 3; a clinic that closes in the evening keeps 0. |
| `cash.info.float` | الفكة اللي عايزاها تفضل في الدرج لتاني يوم. وقت قفل اليومية لو الدرج فيه أكتر من كده، البرنامج بيقترح تطلّعي الباقي. سيبيها فاضية لو مش عايزة اقتراح. مثال: 200. | The change you want to stay in the drawer for the next day. When the day is closed and the drawer holds more, the app suggests moving the rest out. Leave it empty for no suggestion. Example: 200. |
| `cash.info.helper` | لما تبقى شغالة، اللي بيعدّ بيكتب عدد الورق والعملات من كل فئة والبرنامج بيجمعهم. لما تبقى مقفولة، بيكتب الإجمالي بس. | When on, the person counting types how many notes and coins of each value there are and the app adds them up. When off, she types the total only. |
| `cash.info.hidden` | علّمي على الورق والعملات اللي مش بتيجي العيادة خالص، عشان قايمة العدّ تبقى أقصر. مثال: أصغر العملات. | Tick the notes and coins your clinic never sees, so the counting list is shorter. Example: hide the smallest coins. |
| `cash.info.print_closing` | تقرير القفل صفحة واحدة فيها الرصيد الافتتاحي والكاش اللي دخل واللي خرج والفرق. زرار "اطبعي تقرير القفل" بيظهر دايمًا بعد القفل. الاختيار ده بيتحفظ مع إعداداتك، بس لسه مش بيطبع لوحده. | The closing report is one page with the opening, the cash taken, the cash moved out and the difference. A "Print the closing report" button is always shown after closing. This choice is saved with your settings; it does not print by itself yet. |
| `cash.info.check_methods` | للأنواع اللي عليها علامة صح، قفل اليومية بيعرض خانة "مطابق لماكينة الكارت أو البنك" جنب إجمالي النوع ده، عشان اللي بيقفل يأكد إنه قارنه. مثال: علّمي على "كارت" عشان يتقارن بورقة ماكينة الكارت. | For the ticked kinds, closing the day shows a "Matches the machine or bank" box beside the total of that kind, so the person closing confirms she compared it. Example: tick "Card" to compare with the card machine's slip. |
| `cash.info.home` | مين المفروض يبدأ على شاشة النهارده. الاختيار ده بيتحفظ مع إعداداتك، بس البرنامج لسه مش بيستخدمه، فمفيش حاجة هتتغير على الشاشة دلوقتي. | Who should start on the Today screen. This choice is saved with your settings; the app does not use it yet, so nothing changes on screen today. |
| `cash.info.destinations` | الأماكن اللي الكاش بيروحها لما يطلع من الدرج: البنك، الخزنة، صاحب العيادة أو محفظة. اللي على الاستقبال بيختار واحد منهم في "حوّلي كاش بره الدرج". شيلي علامة "شغّالة" عشان المكان ميتعرضش. | The places cash goes when it leaves the drawer: the bank, the safe, the owner or a wallet. The person at the desk picks one in "Move cash out of the drawer". Untick "In use" to stop offering a place. |
| `cash.info.dest_kind` | نوع المكان ده. بيظهر جنب الاسم عشان محدش يلخبط بين مكانين. مثال: "بنك" لحساب العيادة في البنك. | What kind of place this is. It is shown beside the name so nobody confuses two places. Example: "Bank" for the clinic's bank account. |
| `cash.info.dest_name` | الاسم اللي الفريق بيشوفه وقت نقل الكاش. اكتبي لغة واحدة على الأقل. مثال: "حساب CIB" أو "د. أحمد". | The name staff see when they move cash. Write at least one of the two languages. Example: "CIB account" or "Dr Ahmed". |
| `policy.info.expiry` | الطلب بيستنى حد يوافق عليه، زي خصم أكبر من الحد. ده بيحدد يستنى قد إيه قبل ما ينتهي لوحده. "عند تغيير اليوم" بينهيه لما يوم الشغل يخلص، و"بعد عدد ساعات" بينهيه بعد عدد ساعات من وقت ما اتطلب. | A request waits for someone to approve it, for example a discount above the limit. This sets how long it waits before it ends by itself. "At the day change" ends it when the working day ends; "After a number of hours" ends it a number of hours after it was asked. |
| `policy.info.expiry_hours` | الطلب بيفضل مفتوح كام ساعة، من 1 لـ 72. مثال: 4 يعني طلب اتطلب الساعة 10:00 بينتهي الساعة 14:00 لو محدش قرر فيه. | How many hours a request stays open, from 1 to 72. Example: 4 means a request asked at 10:00 ends at 14:00 if nobody decided it. |
| `policy.info.mode` | المدير بيوافق على الطلب إزاي. "رقم سري بس": المدير ييجي على نفس الجهاز ويكتب رقمه السري. "عن بعد بس": المدير يوافق من جهازه. "رقم سري أو عن بعد": الاتنين شغالين، وده مناسب لأغلب العيادات. | How a manager approves a request. "PIN only": the manager comes to the same PC and types their PIN. "Remote only": the manager approves from their own PC. "PIN or remote": both work, which suits most clinics. |
| `policy.info.discount_mode` | حد الخصم لكل دور بيتكتب إزاي: نسبة من السعر ولا مبلغ ثابت. مثال: "لحد 10%" أو "لحد 50". مع المبلغ الثابت لازم بعدها تحددي المبلغ لكل دور من الأدوار. | How each role's discount limit is written: as a percent of the price or as a fixed amount of money. Example: "up to 10%" or "up to 50". With a fixed amount you must then set the amount for each role in Roles. |
| `policy.info.days_back` | الدور ممكن يتسمح له يعدّل في السجلات لحد كام يوم ورا بس. ده بيحدد أنهي أيام بتتحسب. "أيام العمل" بتتخطى الإجازة الأسبوعية، و"أيام التقويم" بتحسب كل الأيام. مثال: لو الجمعة إجازة، يومين عمل ورا من الأحد يوصلوا للخميس. | A role can be allowed to change records only a few days back. This says which days are counted. "Working days" skips the weekly days off; "Calendar days" counts every day. Example: with Friday off, 2 working days back from Sunday reaches Thursday. |
| `policy.info.weekly_off` | أيام الأسبوع اللي العيادة قافلة فيها. مش بتتحسب لما الأيام اللي فاتت بتتعدّ بأيام العمل. مثال: الجمعة في مصر، والجمعة والسبت في الخليج. | The days of the week your clinic is closed. They are skipped when "days back" counts working days. Example: Friday in Egypt, Friday and Saturday in the Gulf. |
| `policy.info.audit_visibility` | سجل التغييرات بيبيّن مين غيّر إيه وإمتى. اختاري: كل عضو دوره فيه صلاحية سجل التغييرات يقدر يفتحه، ولا صاحب العيادة بس. | The change history lists who changed what and when. Choose whether every member whose role allows it can open it, or only the owner. |
| `booking_policy.info.levels` | قاعدة الحجز ممكن تتحدد للعيادة كلها، أو لفرع، أو لتخصص، أو لدكتور واحد. الأخص هو اللي بيتطبق: قيمة الدكتور بتغلب قيمة التخصص، والتخصص يغلب الفرع، والفرع يغلب العيادة. العلامة اللي جنب كل قاعدة بتقول القيمة جاية منين. | A booking rule can be set for the whole clinic, for one branch, for one department or for one doctor. The most specific one wins: a doctor's own value beats the department's, which beats the branch's, which beats the clinic's. The tag beside each rule says where its value comes from. |
| `booking_policy.info.policy` | المرضى بيتحجز لهم إزاي. "المريض ياخد ميعاد": كل حجز ليه ساعة محددة، زي 6:30. "بمواعيد، ومن غير حجز كمان": حجوزات بميعاد، ومعاهم مرضى بييجوا من غير حجز. "بالفترة: اللي ييجي الأول يدخل الأول": المريض يحجز فترة، زي فترة بالليل، ويدخل بترتيب وصوله. "بالفترة ورقم الدور": المريض يحجز فترة وياخد رقم، ويدخل بترتيب الأرقام. "من غير حجز بس": مفيش حجز مسبق. | How patients are booked. "Patients get a time": every booking has a clock time, like 6:30. "Times and walk-ins": timed bookings, plus patients who come without booking. "Patients come in a period, first come first served": patients book a period, like the evening, and are seen in the order they arrive. "Patients come by number": patients book a period and get a number, and are seen in number order. "Walk-in only": nothing is booked ahead. |
| `booking_policy.info.slot_minutes` | الميعاد الواحد بياخد قد إيه لما الخدمة ملهاش مدة محددة. المواعيد الفاضية اللي بتتعرض في الحجز بتتقسم بالمدة دي. مثال: 15 يعني 6:00، 6:15، 6:30. | How long one appointment takes when the service has no length of its own. The free times offered in booking are cut in steps of this length. Example: 15 gives 6:00, 6:15, 6:30. |
| `booking_policy.info.period_max` | أقصى عدد مرضى الفترة الواحدة تاخده. لما الفترة تكمل، الحجز فيها بيقف غير لو مسموح بحالات زيادة. "من غير حد" يعني أي عدد يحجز. مثال: 20 مريض في فترة بالليل. | The most patients one working period takes. When a period is full, booking it stops unless extra patients are allowed. "No limit" lets any number book. Example: 20 patients in the evening period. |
| `booking_policy.info.allow_over` | لما تبقى شغالة، الفترة اللي كملت تقدر تاخد كام حالة زيادة. العضو اللي دوره فيه "إضافة حالات زيادة" بيضيفهم على طول، وغيره محتاج موافقة. لما تبقى مقفولة، الفترة اللي كملت مش بتاخد حد. | When on, a full period can still take a few extra patients. A member whose role has "Add extra patients" adds them directly; anyone else needs an approval. When off, a full period takes nobody else. |
| `booking_policy.info.over_max` | أقصى عدد حالات زيادة الفترة تاخده فوق الحد بتاعها. مثال: حد 20 و3 حالات زيادة يعني الفترة عمرها ما تزيد عن 23. | The most extra patients one period takes above its limit. Example: a limit of 20 with 3 extras means the period never has more than 23. |
| `booking_policy.info.late_after_min` | المريض اللي حاجز لو وصل في خلال الدقايق دي بعد ميعاده بيفضل مكانه في الدور. لو اتأخر أكتر، بيستنى بوقت وصوله زي اللي من غير حجز. ولو الحاجز موصلش بعد ميعاده بالدقايق دي، شاشة الاستقبال بتحطه في "المطلوب دلوقتي" عشان الاستقبال يكلمه. مثال: 15. | A booked patient who arrives up to this many minutes after her time keeps her place in the queue. If she comes later, she waits by her arrival time like a walk-in. When a booked patient has not arrived this many minutes after her time, the Desk lists her under "Do now" so reception can call her. Example: 15. |
| `booking_policy.info.follow_up_days` | بعد الزيارة بكام يوم الرجوع بيتحسب متابعة. القيمة دي بتتحفظ هنا، بس دلوقتي البرنامج بيحدد المتابعة من قاعدة المتابعة بتاعة العيادة وقاعدة كل تخصص، ودي بتتحدد من الخدمات والأسعار، على التخصص، في "قاعدة المتابعة". | How many days after a visit a return visit counts as a follow-up. This value is saved here, but today the app decides follow-ups from the clinic's follow-up rule and each specialty's own rule, which you set in Services and prices, on the specialty, under "Follow-up rule". |
| `booking_policy.info.queue_rule` | ترتيب قايمة الانتظار لما الحاجزين واللي من غير حجز يستنوا مع بعض. "الأقرب ميعاده يدخل الأول": كل واحد بوقته، ميعاد الحجز أو وقت الوصول؛ اللي جه من غير حجز الساعة 6:10 يدخل قبل حجز 6:30. "المحجوز يدخل الأول لما ييجي ميعاده": الساعة 6:30 حجز 6:30 يدخل قبل اللي من غير حجز ولسه مستنيين. "المحجوز دايمًا الأول": كل حاجز جه في ميعاده يدخل قبل اللي من غير حجز. | The order of the waiting list when booked patients and walk-ins wait together. "First due goes first": everyone by their time, booked or arrived; a walk-in at 6:10 goes before a booking at 6:30. "Booked patients first when due": at 6:30 the 6:30 booking goes before walk-ins still waiting. "Booked patients always first": every booked patient who came on time goes before walk-ins. |
| `booking_policy.info.walk_ins_between` | هل اللي من غير حجز ممكن يدخلوا بين الحاجزين. الاختيار ده بيتحفظ هنا، بس قايمة الانتظار لسه مش بتستخدمه، فالترتيب لسه ماشي على "ترتيب الدور". | Whether walk-in patients may be seen between booked patients. This choice is saved here; the waiting list does not use it yet, so its order still follows "Queue order". |
| `booking_policy.info.work_mode` | مين بيسجّل اللي اتعمل في الزيارة. "الاستقبال يسجّل كل حاجة": موظفة الاستقبال بتسجّل الزيارة وخدماتها من ورقة الدكتور، وده مناسب لأغلب العيادات. "الدكتور يسجّل الخدمات": الدكتور، أو المساعد على جهاز الأوضة، بيسجّل الخدمات ويدوس "جاهز للي بعده"، ولحد ما ده يحصل شاشة الاستقبال بتكتب "في انتظار خدمات الدكتور" على الدكتور ده. | Who writes down what was done in the visit. "Reception records everything": the receptionist records the visit and its services from the doctor's slip; this suits most clinics. "The doctor records services": the doctor, or the assistant at the room PC, records the services and presses "Ready for next"; until then the Desk shows "Waiting for doctor's services" on that doctor. |
| `booking_policy.info.wait_limit_min` | لما المريض يستنى أكتر من كده، شاشة الاستقبال بتحطه في "المطلوب دلوقتي" عشان الاستقبال يدخّله أو يوضّح له سبب التأخير. مثال: 30 دقيقة. | When a patient has been waiting longer than this, the Desk lists her under "Do now" so reception can call her in or explain the delay. Example: 30 minutes. |
| `roles.info.name` | اسم الفريق يفهمه، لحد 40 حرف. مثال: "الاستقبال" أو "المحاسب". | A name your team understands, up to 40 letters. Example: "Front desk" or "Accountant". |
| `roles.info.discount` | أكبر خصم أعضاء الدور ده يقدروا يدوه لوحدهم. الخصم الأكبر محتاج موافقة من حد مسموح له يوافق. 0 يعني ميقدروش يدوا أي خصم. مثال: 10. | The biggest discount members with this role can give by themselves. A bigger discount needs an approval from someone allowed to approve. 0 means they cannot give any discount. Example: 10. |
| `roles.info.days_back` | أعضاء الدور ده يقدروا يعدّلوا في السجلات لحد كام يوم ورا. 0 يعني النهارده بس، وسيبيها فاضية عشان ميبقاش فيه حد. مثال: 2 يعني يصلّحوا قيود آخر يومين. | How many days back members with this role can change records. 0 means today only; leave it empty for no limit. Example: 2 lets them correct entries of the last two days. |
| `roles.info.approve` | أكبر خصم، بالنسبة، أعضاء الدور ده يقدروا يوافقوا عليه لما حد تاني يطلب. مينفعش يبقى أعلى من حد الخصم بتاعهم. مثال: 30. | The biggest discount, in percent, that members with this role can approve when someone else asks. It cannot be higher than their own discount limit. Example: 30. |
| `roles.info.branches` | أعضاء الدور ده بيشتغلوا فين. "كل الفروع"، أو الفروع اللي تعلّمي عليها بس: ساعتها يقدروا يوافقوا على الطلبات ويحددوا سياسات الحجز للفروع دي بس. | Where members with this role work. "All branches", or only the branches you tick: they can then approve requests and set booking policies only for those branches. |
| `staff.info.name` | اسم الشخص زي ما بيظهر في قايمة الفريق، وعلى شاشة القفل، وجنب اللي بيعمله في البرنامج. من 2 لـ 60 حرف. | The person's name as it appears in the staff list, on the lock screen and beside what they do in the app. 2 to 60 letters. |
| `staff.info.sign_in` | الاسم القصير اللي الشخص ده بيكتبه مع كلمة السر عشان يدخل. حروف إنجليزي وأرقام ونقط أو شرط، ويبدأ بحرف. مثال: mona.reception | The short name this person types, with the password, to sign in. Latin letters, numbers, dots or dashes, and it starts with a letter. Example: mona.reception |
| `staff.info.password` | كلمة سر بتديها له لأول دخول بس. أول ما يدخل بيتطلب منه يختار كلمة سر بتاعته، فانتي مش بتعرفيها. | A password you give them for the first sign-in only. They are asked to choose their own password as soon as they sign in, so you never know it. |
| `staff.info.role` | بيحدد الشخص ده يشوف ويعمل إيه. موظفة الاستقبال بتعمل شغل الاستقبال اليومي: المرضى والحجز والدور والتحصيل. صاحب العيادة يقدر كمان يغيّر الإعدادات والفريق. صلاحيات كل دور بتتحدد من الإعدادات، في الأدوار. | Decides what this person may see and do. A receptionist does the daily desk work: patients, bookings, the queue and collecting. An owner can also change settings and staff. What each role may do is set in Settings, under Roles. |
| `staff.info.gender` | بيحدد بس البرنامج يكلّم الشخص ده إزاي بالمصري: بصيغة المؤنث ولا المذكر. مش بيغيّر أي حاجة تانية. | Only chooses how the app speaks to this person in Egyptian Arabic: feminine or masculine words. It changes nothing else. |
| `staff.info.doctor` | اربطي الحساب ده بدكتور لو الدكتور أو مساعده هيدخل بيه على شاشة الأوضة. الحساب ساعتها بيشتغل على يوم الدكتور ده. لموظفين الاستقبال سيبيها "مش مربوط". | Link this account to a doctor when the doctor, or the doctor's assistant, signs in to use the room screen: the account then works with that doctor's day. Keep "Not linked" for reception staff. |
| `staff.info.reason` | الحساب اتقفل ليه. بيتحفظ مع التغيير عشان تشوفيه بعدين. مثال: "ساب العيادة". | Why the account is turned off. It is saved with the change so you can see it later. Example: "Left the clinic". |
| `doctors.info.name` | اسم الدكتور زي ما الفريق والمرضى يعرفوه، من غير اللقب. بيظهر في أي مكان بيتختار فيه دكتور: الحجز والدور وشاشة الاستقبال. من 2 لـ 80 حرف. | The doctor's name as staff and patients know it, without the title. It appears wherever a doctor is chosen: booking, the queue and the Desk. 2 to 80 letters. |
| `doctors.info.title` | الكلمة اللي بتتكتب قبل الاسم، لحد 20 حرف. مثال: د.، أ.د. | The word written before the name, up to 20 letters. Example: Dr., Prof. |
| `doctors.info.specialty` | تخصص الدكتور. بيحدد الخدمات اللي الدكتور بيقدمها، والدكتور بيظهر تحت أنهي تخصص لما الحجز يبدأ بالتخصص. | The doctor's specialty. It decides which services the doctor offers, and under which specialty the doctor appears when a booking starts with the specialty. |
| `doctors.info.phone` | رقم الدكتور نفسه، عشان الاستقبال يعرف يوصله. الفريق بس هو اللي بيشوفه. اختياري. | The doctor's own number, so reception can reach them. Only staff see it. Optional. |
| `doctors.info.notes` | أي حاجة الفريق لازم يعرفها عن الدكتور ده. الفريق بس هو اللي بيشوفها. مثال: "مش بيكشف على أطفال أقل من سنتين". | Anything the team should know about this doctor. Only staff see it. Example: "Does not see children under 2 years". |
| `doctors.info.offers_all` | لما تبقى شغالة، الدكتور بيقدم كل خدمات التخصص، ومعاهم أي خدمة تتضاف بعدين. اقفليها عشان تختاري خدمات الدكتور ده واحدة واحدة من "الخدمات والأسعار" في صفحة الدكتور. | When on, the doctor offers every service of the specialty, including services you add later. Turn it off to choose this doctor's services one by one in "Services and prices" on the doctor's page. |
| `doctors.info.own_price` | سعر للدكتور ده بس. سيبيه فاضي عشان يتستخدم سعر العيادة. مثال: كشف استشاري بـ 400 وسعر العيادة 300. اكتبي السعر ودوسي Enter. | A price only for this doctor. Leave it empty to use the clinic price. Example: a senior doctor's consultation at 400 when the clinic price is 300. Type the price, then press Enter. |
| `doctors.info.period_day` | الفترة هي مدة شغل واحدة، زي الأحد من 5 لـ 9 بالليل. المرضى بيتحجز لهم جوه فترات الدكتور بس. ده يوم الأسبوع اللي الفترة فيه. | A period is one block of working time, like Sunday from 5 pm to 9 pm. Patients can be booked only inside the doctor's periods. This is the day of the week the period is on. |
| `doctors.info.period_start` | الدكتور بيبدأ يكشف إمتى في الفترة دي. الوقت بيتكتب كل 5 دقايق. مثال: 17:00. | When the doctor starts seeing patients in this period. Times go in 5-minute steps. Example: 17:00. |
| `doctors.info.period_end` | الفترة بتخلص إمتى. الفترة من 15 دقيقة لـ 16 ساعة، ومينفعش تتداخل مع فترة تانية في نفس اليوم. | When the period ends. A period is 15 minutes to 16 hours long and cannot overlap another period of the same day. |
| `doctors.info.period_branch` | الفرع اللي الدكتور بيشتغل فيه في الفترة دي. حجوزات الفترة دي بتتعمل في الفرع ده. | The branch where the doctor works in this period. Bookings for this period are made in that branch. |
| `doctors.info.period_room` | الغرفة اللي الدكتور بيستخدمها في الفترة دي. بتظهر جنب الدكتور في شاشة الاستقبال وفي دكاترة النهارده، عشان الاستقبال يعرف يبعت المريض فين. مثال: غرفة 2. | The room the doctor uses in this period. It is shown beside the doctor on the Desk and in today's doctors, so reception knows where to send the patient. Example: Room 2. |
| `doctors.info.period_label` | كلمة قصيرة تسمّي الفترة عشان تتعرف بسهولة. اختياري. مثال: "الصبح" أو "بالليل". | A short word that names the period so it is easy to tell apart. Optional. Example: "Morning" or "Evening". |
| `doctors.info.schedule_from` | الجدول بتاريخ بياخد مكان الأسبوع العادي بين تاريخين، زي مواعيد رمضان أو جدول الصيف. ده أول يوم يتطبق فيه. | A dated schedule replaces the regular week between two dates, for example Ramadan hours or a summer timetable. This is the first day it applies. |
| `doctors.info.schedule_to` | آخر يوم في الجدول بتاريخ. من اليوم اللي بعده الأسبوع العادي بيرجع. | The last day of the dated schedule. From the next day the regular week is used again. |
| `doctors.info.schedule_label` | اسم للجدول ده عشان تعرفيه بعدين. اختياري. مثال: "رمضان". | A name for this schedule so you recognise it later. Optional. Example: "Ramadan". |
| `catalog.info.name` | الاسم اللي الفريق بيشوفه وقت الحجز وتسجيل الزيارة. من 2 لـ 80 حرف. مثال: "كشف" أو "تنظيف جير". | The name staff see when they book and record a visit. 2 to 80 letters. Example: "Consultation" or "Scaling". |
| `catalog.info.specialty` | التخصص اللي الخدمة دي تبعه. دكاترة التخصص ده هم اللي بيقدموها. | The specialty this service belongs to. Doctors of that specialty offer it. |
| `catalog.info.minutes` | الخدمة بتاخد قد إيه في العادي. حجزها بيحجز الوقت ده من وقت الدكتور. من 5 لـ 480 دقيقة، كل 5 دقايق. مثال: 15 دقيقة للكشف. | How long the service usually takes. Booking it reserves this much of the doctor's time. From 5 to 480 minutes, in steps of 5. Example: 15 minutes for a consultation. |
| `catalog.info.price` | اللي المريض بيدفعه في الخدمة دي، بعملة العيادة. ممكن تسيبيه فاضي وتضيفيه بعدين: الخدمة ساعتها بيتكتب عليها "محتاجة سعر". والفرع أو الدكتور ممكن يبقى ليه سعر لوحده. | What the patient pays for this service, in the clinic's currency. You can leave it empty and add it later: the service is then marked "Needs a price". A branch or a doctor can have its own price. |
| `catalog.info.other_name` | نفس الاسم باللغة التانية. بيظهر لما البرنامج يتستخدم باللغة دي. اختياري. | The same name in the other language. It is shown when the app is used in that language. Optional. |
| `catalog.info.type` | الخدمة دي نوعها إيه. "كشف" هو أول زيارة و"متابعة" هي زيارة الرجوع: البرنامج بيستخدم الاتنين دول عشان يعرض الصح لما المريض يرجع. استخدمي إجراء أو جلسة أو أخرى لأي حاجة تانية. | What kind of visit this service is. "Consultation" is the first visit and "Follow-up" is the return visit: the app uses these two to offer the right one when a patient comes back. Use Procedure, Session or Other for everything else. |
| `catalog.info.code` | كود قصير من عندك للخدمة دي، لحد 12 حرف. اختياري. مثال: CONS. | A short code of your own for this service, up to 12 characters. Optional. Example: CONS. |
| `catalog.info.specialty_name` | اسم التخصص زي ما الفريق بيشوفه في الحجز وفي القوايم. من 2 لـ 60 حرف. مثال: "أسنان". | The specialty's name as staff see it in booking and in the lists. 2 to 60 letters. Example: "Dentistry". |
| `catalog.info.color` | اللون اللي بيميّز التخصص ده، عشان يتعرف بسهولة وسط الباقي. | The colour that marks this specialty, so it is easy to spot among the others. |
| `catalog.info.clinic_price` | السعر اللي كل الفروع والدكاترة ماشيين عليه غير لو ليهم سعر لوحدهم. لما تغيّريه، السعر القديم بيفضل في سجل الأسعار تحت. | The price every branch and doctor uses unless they have their own. When you change it, the old price stays in the price history below. |
| `catalog.info.branch_prices` | سعر مختلف للخدمة دي في فرع معيّن. الفرع اللي تسيبيه فاضي بيمشي على سعر العيادة. اكتبي السعر ودوسي Enter. | A different price for this service in one branch. Leave a branch empty and it uses the clinic price. Type the price, then press Enter. |
| `catalog.info.doctor_prices` | الدكاترة اللي ليهم سعر لوحدهم للخدمة دي. سعر الدكتور بيغلب سعر الفرع وسعر العيادة. وبيتحدد من صفحة الدكتور. | Doctors who have their own price for this service. A doctor's price wins over the branch price and the clinic price. It is set on the doctor's page. |
| `catalog.info.bulk_percent` | الأسعار هتزيد أو تقل بنسبة كام. مثال: زيادة 10 بتخلي 200 تبقى 220. الخدمات اللي من غير سعر مش بتتغير. | By how many percent the prices go up or down. Example: raising by 10 turns 200 into 220. Services without a price are left out. |
| `catalog.info.bulk_rounding` | بيقرّب كل سعر جديد لرقم مظبوط، عشان ميطلعش سعر زي 221.5. "بالظبط" بيسيب السعر المحسوب زي ما هو. القايمة اللي تحت بتوريكي كل سعر جديد قبل ما تطبّقي. | Rounds every new price to a tidy number, so you do not get prices like 221.5. "Exact" keeps the calculated price. The list below shows each new price before you apply. |
| `catalog.info.bulk_note` | الأسعار بتتغير ليه. بيتحفظ في سجل أسعار كل خدمة اتغيرت. مثال: "الزيادة السنوية". | Why the prices are changing. It is kept in the price history of every changed service. Example: "Yearly increase". |
| `catalog.info.diag_name` | تشخيص دكاترة التخصص ده بيكتبوه كتير. بيظهر كاختيار سريع وقت تسجيل الزيارة. مثال: "تسوس". | A diagnosis the doctors of this specialty give often. It appears as a quick choice when a visit is recorded. Example: "Tooth decay". |
| `catalog.info.diag_active` | شيلي علامة الصح عشان التشخيص ده ميتعرضش تاني من غير ما يتمسح. الزيارات اللي مستخدماه بتفضل زي ما هي. | Untick to stop offering this diagnosis without deleting it. Visits that already use it keep it. |
| `catalog.info.show_off` | بتعرض كمان الخدمات والتخصصات اللي اتقفلت، عشان تقدري ترجّعي واحدة منهم. | Also lists the services and specialties you turned off, so you can turn one back on. |
| `setup.wizard.step_of` | خطوة {} من {} | Step {} of {} |
| `setup.wizard.next` | التالي | Next |
| `setup.wizard.back` | رجوع | Back |
| `setup.wizard.why` | ليه ده مهم: {} | Why it matters: {} |
| `setup.wizard.recommended` | {} (مقترح) | {} (recommended) |
| `setup.wizard.recommended_hint` | الإعداد المقترح متختار جاهز. دوسي التالي عشان تسيبيه زي ما هو، أو غيّريه الأول. | The recommended setting is already chosen. Press Next to keep it, or change it first. |
| `setup.wizard.use_recommended` | استخدمي الإعداد المقترح | Use the recommended setting |
| `setup.wizard.skip_hint` | مش جاهزة للخطوة دي دلوقتي؟ دوسي التالي عشان تعدّيها. آخر خطوة بتوريكي إيه اللي لسه ناقص. | Not ready for this now? Press Next to skip it. The last step shows what is still missing. |
| `setup.wizard.opens_screen` | الزرار بيفتح الشاشة المناسبة. وفيه شريط فوق في الشاشة دي بيرجّعك للدليل ده. | The button opens the right screen. A bar at the top of that screen brings you back to this guide. |
| `setup.wizard.optional_tag` | اختياري | Optional |
| `setup.wizard.missing_tag` | لسه ناقص | Still missing |
| `setup.pages.basics.name` | البلد والوقت | Country and time |
| `setup.pages.specialties.name` | التخصصات والخدمات | Specialties and services |
| `setup.pages.doctors.name` | الدكاترة ومواعيدهم | Doctors and working hours |
| `setup.pages.prices.name` | الأسعار | Prices |
| `setup.pages.work.name` | نظام شغل العيادة | How the clinic works |
| `setup.pages.money.name` | الدفع والخزنة | Payments and cash |
| `setup.pages.staff.name` | الفريق | Staff |
| `setup.pages.finish.name` | النهاية | Finish |
| `setup.pages.basics.question` | عيادتك فين، والوقت بيتكتب عندك إزاي؟ | Where is your clinic, and how do you write the time? |
| `setup.pages.basics.why` | مواعيد الحجز والتقويم وعملة كل الأسعار ماشيين على دول. | Appointment times, the calendar and the currency of every price follow these. |
| `setup.pages.basics.info` | اختاري البلد الأول: بتملا المنطقة الزمنية وأول يوم في الأسبوع والعملة. راجعيهم، واختاري الساعة 12 ولا 24، وبعدين دوسي حفظ. لو كله مظبوط من الأول دوسي التالي على طول. العملة مش بتتغير بعد ما أول سعر يتحفظ. | Choose the country first: it fills the time zone, the first day of the week and the currency. Check them, choose the 12 or 24 hour clock, then press Save. If everything is already right, just press Next. The currency cannot change after the first price is saved. |
| `setup.pages.specialties.question` | عيادتك بتقدم إيه؟ | What does your clinic offer? |
| `setup.pages.specialties.why` | الحجز والفواتير بيتعملوا من تخصصاتك وخدماتها. | Bookings and invoices are built from your specialties and their services. |
| `setup.pages.specialties.info` | علّمي على تخصصاتك في القايمة الجاهزة والبرنامج بيضيف خدماتها المشهورة، زي الكشف والمتابعة. كل تخصص محتاج الاتنين دول على الأقل. وتقدري تغيّري الاسم أو تضيفي أو تقفلي أي حاجة بعدين. | Tick your specialties in the ready list and the app adds their common services, such as Consultation and Follow-up. Every specialty needs at least these two. You can rename, add or turn off anything later. |
| `setup.pages.specialties.none` | لسه مفيش خدمات. | No services yet. |
| `setup.pages.specialties.count` | اتضاف {} خدمة. | {} services added. |
| `setup.pages.specialties.open` | افتحي الخدمات والأسعار | Open Services and prices |
| `setup.pages.doctors.question` | مين الدكاترة عندك، وبيشتغلوا إمتى؟ | Who are your doctors, and when do they work? |
| `setup.pages.doctors.why` | المريض بيتحجز له مع دكتور، وجوه مواعيد شغل الدكتور ده بس. | A patient is booked with a doctor, and only inside that doctor's working hours. |
| `setup.pages.doctors.info` | ضيفي كل دكتور باسمه وتخصصه. وبعدين افتحي الدكتور، وروحي على مواعيد العمل وضيفي فترة لكل يوم: بداية ونهاية، ولو حبيتي الغرفة. مثال: الأحد من 17:00 لـ 21:00، غرفة 2. | Add each doctor with a name and a specialty. Then open the doctor, go to Working hours and add a period for each day: a start, an end and, if you like, the room. Example: Sunday 17:00 to 21:00, Room 2. |
| `setup.pages.doctors.none` | لسه مفيش دكاترة. | No doctors yet. |
| `setup.pages.doctors.count` | اتضاف {} دكتور. | {} doctors added. |
| `setup.pages.doctors.hours_missing` | {} دكتور لسه من غير مواعيد عمل. | {} doctors have no working hours yet. |
| `setup.pages.doctors.hours_done` | كل الدكاترة ليهم مواعيد عمل. | Every doctor has working hours. |
| `setup.pages.doctors.open` | افتحي الدكاترة | Open Doctors |
| `setup.pages.prices.question` | كل خدمة بكام؟ | How much does each service cost? |
| `setup.pages.prices.why` | البرنامج بيكتب السعر في الفاتورة لوحده، فالاستقبال مش بيكتب مبالغ. | The app writes the price on the invoice by itself, so reception never types an amount. |
| `setup.pages.prices.info` | اكتبي سعر الخدمة ودوسي Enter عشان تروحي للي بعدها. حطي سعر الكشف والمتابعة على الأقل. الخدمة اللي من غير سعر بيفضل مكتوب عليها "محتاجة سعر". | Type the price of a service and press Enter to jump to the next one. Give at least Consultation and Follow-up their prices. A service without a price stays marked "Needs a price". |
| `setup.pages.prices.missing` | {} خدمة لسه محتاجة سعر. | {} services still need a price. |
| `setup.pages.prices.done` | كل الخدمات ليها سعر. | Every service has a price. |
| `setup.pages.prices.no_services` | ضيفي الخدمات الأول (خطوة 2). | Add your services first (step 2). |
| `setup.pages.prices.open` | اكتبي الأسعار | Enter prices |
| `setup.pages.work.question` | العيادة بتشتغل إزاي كل يوم؟ | How does your clinic work day to day? |
| `setup.pages.work.why` | الاختيارات الأربعة دي بتحدد الاستقبال بيشوف ويعمل إيه مع كل مريض. | These four choices shape what reception sees and does with every patient. |
| `setup.pages.work.info` | كل سؤال جنبه علامة "i" بتشرحه. الإجابات المقترحة مناسبة لأغلب العيادات ومتختارة جاهزة، فتقدري تدوسي التالي على طول. حفظ أي تغيير محتاج نت. | Each question has an "i" that explains it. The recommended answers suit most clinics and are already chosen, so you can simply press Next. Saving a change needs the internet. |
| `setup.pages.work.who` | مين بيسجّل الزيارة؟ | Who records the visit? |
| `setup.pages.work.fee` | المريض بيبقى عليه تمن الكشف إمتى؟ | When does the patient owe the visit fee? |
| `setup.pages.work.booking` | المرضى بيحجزوا إزاي؟ | How do patients book? |
| `setup.pages.work.follow_up` | زيارات المتابعة ماشية إزاي؟ | How do follow-up visits work? |
| `setup.pages.work.follow_up_info` | المتابعة هي رجوع المريض لنفس الدكتور بعد الزيارة بفترة قصيرة، وغالبًا بتبقى ببلاش أو أرخص. "تلقائي": أي رجوع في خلال الأيام اللي تحت يبقى متابعة. "الدكتور يحدد": بس لما الدكتور يدي متابعة وقت تسجيل الزيارة. "مفيش متابعات": كل زيارة تتحسب زيارة جديدة. والتخصص ممكن يبقى ليه قاعدة لوحده في الخدمات والأسعار. | A follow-up is a return visit to the same doctor soon after a visit, usually free or cheaper. "Automatic": a return within the days below is a follow-up. "The doctor decides": only when the doctor gives one while the visit is recorded. "No follow-ups": every visit is a new visit. A specialty can have its own rule in Services and prices. |
| `setup.pages.work.follow_up_days` | عدد الأيام بعد الزيارة | Days after the visit |
| `setup.pages.work.follow_up_days_info` | بعد الزيارة بكام يوم الرجوع لسه بيتحسب متابعة. من 1 لـ 365. مثال: 14 يعني مريض كشف يوم 1 يقدر يرجع متابعة لحد يوم 15. | How many days after a visit a return still counts as a follow-up. From 1 to 365. Example: 14 means a patient seen on the 1st can come back as a follow-up until the 15th. |
| `setup.pages.work.follow_up_fee_info` | "مجانًا": المتابعة ببلاش. "سعر مخفض": المريض بيدفع سعر خدمة المتابعة بتاعة التخصص. | "Free": the follow-up costs nothing. "Reduced fee": the patient pays the price of the specialty's Follow-up service. |
| `setup.pages.work.follow_up_save` | احفظي قاعدة المتابعة | Save the follow-up rule |
| `setup.pages.work.days_invalid` | اكتبي عدد أيام من 1 لـ 365. | Type a number of days from 1 to 365. |
| `setup.pages.money.question` | المرضى بيدفعوا إزاي، ومين بيعدّ الدرج؟ | How do patients pay, and who counts the drawer? |
| `setup.pages.money.why` | كل دفعة بتتحفظ بطريقتها، والكاش اللي في الدرج بيتراجع وقت قفل اليومية. | Every payment is saved with its method, and the cash in the drawer is checked when the day is closed. |
| `setup.pages.money.info` | العيادة الجديدة فيها طرق دفع وقواعد يومية خزنة جاهزة. افتحي الحسابات والإيصالات عشان تضيفي طريقة من عندك (زي محفظة)، وتحددي حدود الخصم وكلام الإيصال وطريقة عدّ الدرج. لو الإعدادات الجاهزة كفاية دوسي التالي على طول. | A new clinic already has ready payment methods and cash day rules. Open Money and receipts to add your own method (for example a wallet), set the discount limits, the receipt text and how the drawer is counted. If the ready settings are enough, just press Next. |
| `setup.pages.money.methods` | طرق الدفع المتاحة دلوقتي: {} | Payment methods offered now: {} |
| `setup.pages.money.no_methods` | لسه مفيش طريقة دفع متاحة. | No payment method is offered yet. |
| `setup.pages.money.day_required` | الدرج: يومية الخزنة لازم تتفتح بعدّ الدرج قبل ما ياخدوا كاش. | Cash drawer: the cash day must be opened, with a count, before cash is taken. |
| `setup.pages.money.day_auto` | الدرج: يومية الخزنة بتتفتح لوحدها مع أول كاش ييجي. | Cash drawer: a cash day opens by itself when the first cash comes in. |
| `setup.pages.money.open` | افتحي الحسابات والإيصالات | Open Money and receipts |
| `setup.pages.staff.question` | مين كمان هيستخدم البرنامج؟ | Who else will use the app? |
| `setup.pages.staff.why` | كل واحد بيدخل باسمه، فدايمًا تعرفي مين عمل إيه. | Each person signs in with their own name, so you always know who did what. |
| `setup.pages.staff.info` | ضيفي موظفة الاستقبال باسمها الكامل واسم دخول وكلمة سر مؤقتة، واختاري دورها. هي بتختار كلمة السر والرقم السري بتوعها أول مرة تدخل. بتشتغلي لوحدك؟ عدّي الخطوة دي. | Add your receptionist with a full name, a sign-in name and a temporary password, and choose her role. She chooses her own password and PIN the first time she signs in. Working alone? Skip this step. |
| `setup.pages.staff.count` | {} يقدروا يدخلوا البرنامج. | {} people can sign in. |
| `setup.pages.staff.only_you` | لحد دلوقتي انتي بس اللي تقدري تدخلي. | Only you can sign in so far. |
| `setup.pages.staff.open` | افتحي الفريق | Open Staff |
| `setup.pages.finish.ready` | عيادتك جاهزة | Your clinic is ready |
| `setup.pages.finish.almost` | قرّبنا نخلص | Almost there |
| `setup.pages.finish.missing` | لسه فيه {} خطوة ناقصة. كمّليهم دلوقتي، أو خلّصي وارجعي بعدين من الإعدادات، "دليل التجهيز". | {} steps still need you. Complete them now, or finish and come back later from Settings, "Setup guide". |
| `setup.pages.finish.summary` | إيه اللي خلص وإيه اللي ناقص | What is done and what is missing |
| `setup.pages.finish.complete` | كمّليها | Complete it |
| `setup.pages.finish.change` | غيّري | Change |
| `setup.pages.finish.next_title` | تعملي إيه بعد كده | What to do next |
| `setup.pages.finish.desk` | افتحي الاستقبال | Open the Desk |
| `setup.pages.finish.desk_body` | شاشة الاستقبال ليوم الشغل: مين حاجز، ومين مستني، ومين عند الدكتور، وإيه المطلوب دلوقتي. | The reception screen for the working day: who is booked, who is waiting, who is with the doctor and what to do now. |
| `setup.pages.finish.book` | احجزي أول ميعاد | Book the first appointment |
| `setup.pages.finish.book_body` | احجزي لمريض واحد عشان تشوفي كل حاجة شغالة مع بعض: الحجز والدور والزيارة والدفع. | Book one patient to see everything work together: the booking, the queue, the visit and the payment. |
| `setup.pages.finish.book_done` | أول ميعاد اتحجز. | The first appointment is booked. |
| `setup.banner_next` | اللي بعده: {} | Next: {} |
| `setup.banner_missing` | لسه ناقص: {} | Still missing: {} |
| `desk.st.called` | اتنادى | Called |
| `desk.send_in` | دخّليه | Send in |
| `desk.marked_left` | اتسجل إنه مشي — الحجز اتحسب ماجاش | Marked as left — the booking counts as did not come |
| `desk.open_queue` | افتحي الدكتور ده في شاشة الدور | Open this doctor in the Queue screen |
| `billing.entry.paid` | {} – مدفوع قبل كده | {} – already paid |
| `billing.entry.billed` | {} – اتعملها فاتورة وقت الوصول، لسه مدفوعتش | {} – billed at arrival, not paid yet |
| `billing.entry.paid_chip` | مدفوع | Paid |
| `billing.entry.owed_chip` | لسه مش مدفوع | Not paid yet |
| `billing.entry.free_follow_up` | متابعة – مجانًا | Follow-up – free |
| `billing.entry.nothing_else` | مفيش حاجة تانية؟ دوسي حفظ وخلاص. اختاري خدمة بس لو الدكتور عمل حاجة زيادة. | Nothing else? Just press Save. Tick a service below only if the doctor did something more. |
| `billing.old_dues.one` | عليه {} من زيارة قبل كده (فاتورة {}) | Owes {} from an earlier visit (bill of {}) |
| `billing.old_dues.many` | عليه {} من زيارات قبل كده (عدد الفواتير {}، أقدمها {}) | Owes {} from earlier visits ({} bills, oldest {}) |
| `billing.old_dues.add` | ضيفيه على حساب النهارده | Add to today's payment |
| `billing.old_dues.setting` | وقت الحساب، اللي على المريض من زيارات قبل كده يتضاف على حساب النهارده | At checkout, add what the patient owes from earlier visits to today's payment |
| `billing.credit_strip.used` | ليه {} مدفوعين مقدم – هيتخصموا من النهارده | Has {} paid ahead – used for today |
| `billing.credit_strip.kept` | ليه {} مدفوعين مقدم – هيفضلوا لبعدين | Has {} paid ahead – kept for later |
| `billing.pay.today` | زيارة النهارده | Today's visit |
| `billing.pay.old_dues` | من زيارات قبل كده | From earlier visits |
| `billing.pay.credit_used` | المدفوع مقدم | Paid ahead, used now |
| `billing.pay.to_pay` | المطلوب | To pay |
| `billing.arrival.today` | زيارة النهارده: {}. | Today's visit: {}. |
| `billing.receipt.earlier_bills` | فواتير قديمة اتدفعت | Earlier bills paid |
| `billing.follow_up.reduced` | بسعر مخفض | Reduced fee |
| `billing.follow_up.full` | بسعر الكشف كامل | Full fee |
| `billing.follow_up.auto_reduced` | المتابعة خلال {} يوم بسعر مخفض. | A follow-up within {} days costs the reduced fee. |
| `billing.follow_up.auto_full` | المتابعة خلال {} يوم بسعر الكشف كامل. | A follow-up within {} days costs the full fee. |
| `booking.advice.full` | متابعة بسعر الكشف كامل | Follow-up, full fee |
| `booking.settings.fu_fee_full` | سعر الكشف كامل | Full fee |
| `booking.settings.fu_fee_free_hint` | المتابعة ببلاش: مفيش فاتورة ليها. | The follow-up costs nothing: nothing is billed for it. |
| `booking.settings.fu_fee_reduced_hint` | سعر خدمة المتابعة بتاعة التخصص (أقل من الكشف). | The price of the specialty's follow-up service (less than the consultation). |
| `booking.settings.fu_fee_full_hint` | زي الكشف الجديد: بسعر الكشف. | Same as a new visit: the consultation price. |
| `booking.settings.fu_fee_reduced_price` | سعر المتابعة: {} | Follow-up price: {} |
| `booking.settings.fu_fee_full_price` | سعر الكشف: {} | Consultation price: {} |
| `booking.settings.fu_fee_reduced_none` | التخصص ده لسه ملوش خدمة متابعة، فالمتابعة هتبقى بسعر الكشف كامل. | This specialty has no follow-up service yet, so a follow-up would cost the full fee. |
| `booking.settings.fu_fee_reduced_no_price` | خدمة المتابعة لسه ملهاش سعر. | The follow-up service has no price yet. |
| `booking.settings.fu_fee_set_price` | حددي سعر المتابعة | Set the follow-up price |
| `booking.settings.fu_fee_add_service` | ضيفي خدمة متابعة بسعرها | Add a follow-up service with its price |
| `booking.settings.fu_service_name` | متابعة | Follow-up |
| `booking.settings.fu_service_added` | اتضافت خدمة المتابعة | Follow-up service added |
| `booking.settings.fu_doctor_title` | المتابعة عند {} | Follow-up for {} |
| `booking.settings.fu_doctor_button` | غيّري قاعدة المتابعة | Change the follow-up rule |
| `booking.settings.fu_inherit_specialty` | زي التخصص | Like the specialty |
| `booking.settings.fu_inherit_specialty_hint` | الدكتور ده ماشي على قاعدة التخصص، ولو التخصص ملوش قاعدة يبقى على قاعدة العيادة. | This doctor uses the specialty's rule, or the clinic's when the specialty has none. |
| `booking.settings.fu_summary_days` | خلال {} يوم | within {} days |
| `settings.follow_up.title` | زيارات المتابعة | Follow-up visits |
| `settings.follow_up.intro` | دي قاعدة العيادة. التخصص (صفحة الخدمات) أو الدكتور (صفحة الدكتور) ممكن يبقى ليه قاعدة لوحده: قاعدة الدكتور الأول، بعدين التخصص، بعدين دي. | The clinic's rule. A specialty (Services page) or a doctor (doctor's page) can have its own: the doctor's wins, then the specialty's, then this one. |
| `settings.follow_up.reduced_clinic` | سعر خدمة المتابعة في كل تخصص. حدديه من صفحة الخدمات (التخصص، قاعدة المتابعة). | Each specialty's follow-up service price. Set it on the Services page (specialty, Follow-up rule). |
| `settings.follow_up.full_clinic` | زي الكشف الجديد: سعر الكشف في كل تخصص. | Same as a new visit: each specialty's consultation price. |
| `booking.errors.walk_in_only` | الدكتور ده بيكشف بالدور حسب الحضور: مفيش حجز مسبق. | This doctor sees patients in order of arrival: there is no booking ahead. |
| `booking.rules.title` | {} بيحجز إزاي | How {} takes bookings |
| `booking.rules.fixed` | بميعاد محدد، كل كشف {} دقيقة | By exact time, {}-minute slots |
| `booking.rules.mixed` | بميعاد محدد، كل كشف {} دقيقة، وبيكشف كمان على اللي ييجي من غير حجز | By exact time, {}-minute slots, and walk-ins are also seen |
| `booking.rules.period` | بالفترة من غير ميعاد محدد: اللي ييجي الأول يدخل الأول | By period, no exact time: first come, first served |
| `booking.rules.order` | بالفترة ورقم الدور: المرضى بيدخلوا بأرقامهم | By period and turn number: patients go in by their number |
| `booking.rules.walk_in` | اللي ييجي الأول يدخل الأول: مفيش حجز مسبق | First come, first served: no booking ahead |
| `booking.rules.max` | أقصى عدد {} مريض في الفترة | At most {} patients in a period |
| `booking.rules.no_max` | مفيش حد لعدد المرضى في الفترة | No limit on patients in a period |
| `booking.rules.extras_you` | مسموح بمرضى زيادة عن الحد، لحد {} | Extra patients over the limit allowed, up to {} |
| `booking.rules.extras_approval` | مسموح بمرضى زيادة عن الحد، لحد {}، بموافقة المدير | Extra patients over the limit allowed, up to {}, with a manager's approval |
| `booking.rules.extras_off` | مفيش مرضى زيادة عن الحد | No extra patients over the limit |
| `booking.rules.late` | يعتبر متأخر بعد {} دقيقة | Counted late after {} minutes |
| `booking.rules.walk_ins_yes` | اللي ييجي من غير حجز بيدخل بين الحجوزات | Walk-ins are seen between bookings |
| `booking.rules.walk_ins_no` | مفيش كشف من غير حجز: المحجوزين بس | No walk-ins: booked patients only |
| `booking.rules.from.doctor` | متحدد للدكتور ده | Set for this doctor |
| `booking.rules.from.department` | من تخصص {} | From the {} department |
| `booking.rules.from.department_any` | من تخصص الدكتور | From the doctor's department |
| `booking.rules.from.branch` | من فرع {} | From the {} branch |
| `booking.rules.from.branch_any` | من الفرع ده | From this branch |
| `booking.rules.from.institution` | من المؤسسة | From the institution |
| `booking.rules.from.default` | الافتراضي للعيادة | Clinic default |
| `booking.rules.order_help` | كل قاعدة بتيجي من أقرب مستوى متحددة فيه: الدكتور الأول، بعدين التخصص، بعدين الفرع، بعدين المؤسسة. صاحب العيادة بيحددها من الإعدادات، سياسات الحجز. | Each rule comes from the most specific place that sets it: the doctor first, then the department, then the branch, then the institution. The owner sets them in Settings, Booking policies. |
| `booking.rules.details` | التفاصيل | Details |
| `booking.rules.less` | أقل | Less |
| `booking.walk_in_only.body` | {} بيكشف بالدور حسب الحضور. مفيش حجز مسبق. | {} sees patients in order of arrival. There is no booking ahead. |
| `booking.walk_in_only.add` | ضيفي المريض لدور النهارده دلوقتي | Add the patient to today's queue now |
| `booking.walk_in_only.other_day` | ليوم تاني مفيش حاجة تتحجز: المريض ييجي اليوم ده ويدخل بالدور. | For another day there is nothing to book: the patient just comes that day and is seen in turn. |
| `booking.walk_in_only.footer` | مفيش حجز مسبق للدكتور ده | No booking ahead for this doctor |
| `booking.book.day_open` | متاح | Open |
| `booking.next_no` | الرقم الجاي {} | next number {} |
| `booking.order_hint` | المريض ياخد رقم الدور الجاي في الفترة اللي اخترتيها ويدخل بالرقم ده. | The patient gets the next turn number in the chosen period and goes in by that number. |
| `booking.period_hint` | من غير ميعاد محدد: المريض ييجي في الفترة ويدخل بالدور حسب الحضور. | No exact time: the patient comes during the period and is seen in order of arrival. |
| `booking.book.saved_period` | {} — {}، بين {} و{}، مع {} | {} — {}, between {} and {}, with {} |
| `booking.book.saved_order` | {} — {}، رقم {}، ييجي من {}، مع {} | {} — {}, number {}, come from {}, with {} |
| `queue.walk_in.no_walk_ins` | {} مش بيكشف من غير حجز: المحجوزين بس. احجزي للمريض بدل كده. | {} takes no walk-ins: booked patients only. Book the patient instead. |
| `queue.walk_in.book_instead` | احجزي بدل كده | Book instead |
| `booking_policy.order.line` | الدكتور، بعدين التخصص، بعدين الفرع، بعدين المؤسسة: أقرب مستوى متحددة فيه القيمة هو اللي بيتطبق. | Doctor, then Department, then Branch, then Institution: the most specific level that sets a value wins. |
| `booking_policy.order.help` | حددي كل قاعدة مرة واحدة في المؤسسة للكل. الفرع أو التخصص أو الدكتور يقدر يحدد قيمة خاصة بيه، وهي اللي بتتطبق بدل المستويات اللي فوقه. أي حاجة مش متحددة بتمشي على المستوى اللي فوقها. "ارجعي للمستوى اللي فوق" بتشيل القيمة الخاصة. | Set each rule once at the institution for everyone. A branch, a department or a doctor can set its own value, which wins over the levels above it. Everything that sets nothing follows the level above. "Go back to following" removes a level's own value. |
| `booking_policy.set_here` | متحدد هنا | Set here |
| `booking_policy.from_named` | من {}: {} | From {}: {} |
| `booking_policy.own_keys` | متحدد هنا: {} | Set here: {} |
| `booking_policy.group.branches` | الفروع | Branches |
| `booking_policy.group.departments` | التخصصات ودكاترتها | Departments and their doctors |
| `booking_policy.group.no_department` | دكاترة من غير تخصص | Doctors without a department |
| `booking_policy.back_to_default` | ارجعي للافتراضي | Go back to the default |
| `booking_policy.no_limit_help` | "من غير حد" هنا معناها إنك تمشي على المستوى اللي فوق، فبتتاح بس لما المستوى اللي فوق مالوش حد. | "No limit" here means following the level above, so it is open only when the level above has no limit. |
| `sync.reason.walk_in_only` | الدكتور ده بيكشف بالدور حسب الحضور ومش بياخد حجز مسبق. ضيفي المريض على الدور يوم الكشف. | This doctor sees patients in order of arrival and takes no booking ahead. Add the patient to the queue on the day instead. |

## Shared terms for messages, leads and tags (spec 016, 2026-11-24)

The same thing has one word in each Arabic file. Egyptian (ar-EG) / Saudi (ar-SA) / Modern Standard (ar). The keys are
under `inbox.terms`, `inbox.temperature`, `inbox.person` and `tags`.

| English | ar-EG | ar-SA | ar |
| --- | --- | --- | --- |
| Inbox | الرسائل | الرسائل | الرسائل |
| Conversation | محادثة | محادثة | محادثة |
| Lead (a person who wrote and is not a patient yet) | ليد | عميل محتمل | عميل محتمل |
| Came from (where a person first came from: an ad, a direct message, a walk-in) | المصدر | المصدر | المصدر |
| Journey (one need of one person, from the first message to the visit) | رحلة | رحلة | رحلة |
| Lost (journey stage) | مكمّلش | ما كمّل | لم يكمل |
| Tag | تاج | وسم | وسم |
| Engagement | التفاعل | التفاعل | التفاعل |
| Temperature | الحرارة | الحرارة | الحرارة |
| Ready / Interested / Quiet (temperature; codes `hot` / `warm` / `cold`, renamed by the owner 2026-11-24) | جاهز / مهتم / هادي | جاهز / مهتم / هادئ | جاهز / مهتم / هادئ |
| Not interested (code `not_interested`) | مش مهتم | غير مهتم | غير مهتم |
| Can't reach (code `unreachable`) | مش بنوصله | لا يمكن الوصول إليه | لا يمكن الوصول إليه |
| New (temperature with one message only; code `not_yet`) | جديد | جديد | جديد |
| Ready today (the ready list of people whose temperature is Ready) | جاهزين النهارده | الجاهزين اليوم | الجاهزون اليوم |
| Do not message | ممنوع الرسايل | عدم المراسلة | عدم المراسلة |
| Reply window (24 hours after the person's last message) | شباك الرد | نافذة الرد | نافذة الرد |
| Free window (72 hours after an ad, when the clinic answers within 24 hours) | شباك الرسايل المجانية | نافذة الرسائل المجانية | نافذة الرسائل المجانية |
| Send by hand (from the WhatsApp open on the PC) | الإرسال بالإيد | الإرسال اليدوي | الإرسال اليدوي |

Words the team uses but the screens do not show: **BSUID** (the business-scoped WhatsApp user id Meta sends for a
person with a username instead of the phone), **Vault** (where each clinic's WhatsApp keys are kept on the server),
**Synapse team** (our staff entering a clinic as its hidden member).

## Shared terms for rules, flows and AI scoring (spec 017, 2026-11-24)

The same thing has one word in each Arabic file. Egyptian (ar-EG) / Saudi (ar-SA) / Modern Standard (ar). The keys are
under `automation.term`, `automation.kind`, `automation.category`, `automation.settings` and `automation.rating`;
the explanations of every event, condition, step, action and variable are under `automation.help`.

| English | ar-EG | ar-SA | ar |
| --- | --- | --- | --- |
| Automation (the rail entry: messages, flows, rules, next steps, presets) | الأتمتة | الأتمتة | الأتمتة |
| Flow (steps a person goes through: messages, waits, branches, tasks) | flow | مسار | مسار |
| Rule (when an event happens and the conditions hold, do the actions) | قاعدة | قاعدة | قاعدة |
| Step | خطوة | خطوة | خطوة |
| Template (a message approved by Meta, needed outside the reply window) | قالب | قالب | قالب |
| Conversation message (a free text inside the reply window) | رسالة محادثة | رسالة محادثة | رسالة محادثة |
| Fallback (what is written when a variable has no value) | بديل | بديل | بديل |
| Run (a person inside a flow) | دخول شخص في flow | دخول شخص في مسار | دخول شخص في مسار |
| Goal (the event that ends a run as reached) | الهدف | الهدف | الهدف |
| Care / Sales (the two kinds of flow; care goes first) | رعاية / مبيعات | رعاية / مبيعات | رعاية / مبيعات |
| Marketing / Utility (Meta's template categories) | تسويقي / خدمي | تسويقية / خدمية | تسويقية / خدمية |
| Call task (a call a flow or rule gives a role) | مكالمة | مهمة اتصال | مهمة اتصال |
| Quiet hours | ساعات الهدوء | ساعات الهدوء | ساعات الهدوء |
| Test numbers (the only people a test run writes to) | أرقام التجربة | أرقام التجربة | أرقام التجربة |
| Daily spending cap (set by the Synapse team) | الحد اليومي للصرف | الحد اليومي للإنفاق | الحد اليومي للإنفاق |
| Stop all automatic messages | وقف كل الرسايل التلقائية | إيقاف كل الرسائل التلقائية | إيقاف جميع الرسائل التلقائية |
| Next steps (existing patients whose service has a next step) | الخطوة الجاية | الخطوة التالية | الخطوة التالية |
| Coach (the editor's panel: problems, cost, who would enter, suggestions) | المدرب | المدرب | المدرب |
| Preset (a ready flow with its templates, tags and rules) | preset جاهز | قالب جاهز | قالب جاهز |
| Rating (the AI's or a member's grade of a conversation) | التقييم | التقييم | التقييم |
| Rate now / Looks right | قيّمي دلوقتي / مظبوط | قيّم الآن / صحيح | قيّم الآن / صحيح |

Words the team uses but the screens do not show: **engine** (the SQL inside Postgres that runs rules and flows,
driven by `growth_tick`), **send** (one planned message of a run, `flow_sends`), **backfill** (entering the people an
activated rule would have caught in the last days), **claim** (`ai-rate` taking a batch of conversations for five
minutes), **intent weight** (how much the AI rating counts in the temperature; 0 until trial T5).

## Shared terms for ad spend and the ad-to-cash report (spec 018, 2026-11-25)

The same thing has one word in each Arabic file. Egyptian (ar-EG) / Saudi (ar-SA) / Modern Standard (ar). The keys are
under `adcash` (every figure has its explanation under `*_help`) and `permissions.reports.money_ads`. Spend, costs and
ROAS are shown only to the clinic owner and the Synapse team.

| English | ar-EG | ar-SA | ar |
| --- | --- | --- | --- |
| From ad to cash (the owner's report) | من الإعلان للخزنة | من الإعلان للخزنة | من الإعلان إلى الخزنة |
| Spend (what Meta charged for the ads) | الصرف | المصروف | الإنفاق |
| ROAS (money paid in the first 90 days ÷ spend, shown as ×2.4) | العائد على الإعلان | العائد على الإعلان | العائد على الإعلان |
| Cost per paying patient (spend ÷ new leads who paid) | تكلفة المريض اللي دفع | تكلفة المراجع اللي دفع | تكلفة المريض الذي دفع |
| Tracking rate (of the new people: known ad · direct message · unknown) | التتبع | التتبع | التتبع |
| First touch (the first ad a person came from; it gets the credit) | أول إعلان | أول إعلان | أول إعلان |
| Conversion rate (of the new leads, how many booked, came or paid) | نسبة التحويل | نسبة التحويل | نسبة التحويل |
| Outcome (qualified, booked, came or paid, told to Meta) | النتيجة | النتيجة | النتيجة |
| Dataset (where Meta receives the clinic's outcomes) | مجموعة الأحداث | مجموعة الأحداث | مجموعة الأحداث |
| Test mode (outcomes go to Meta's test page only; Synapse team) | وضع التجربة | وضع التجربة | وضع التجربة |
| Returning via ad (had a visit or payment before the ad) | رجعوا من إعلان | رجعوا عن طريق إعلان | العائدون عن طريق إعلان |

Words the team uses but the screens do not show: **pull** (the nightly read of spend from Meta's Insights, the last 28
days replaced each night), **sample account** (the recorded Meta answers used before a live account exists),
**Conversions API** (how outcomes reach Meta), **event map** (the Meta event name of each outcome, a platform setting).
In the admin console (English only): **alerts** (`ads_token_expiring`, `ads_token_broken`, `ads_pull_failed`,
`ads_spend_stale`, `ads_no_result`, `ads_tracking_broken`, `ads_outcomes_refused`; at most one of a kind per clinic
per day), **blocked event** (an event name Meta refuses for the clinic's category, no longer sent), **match quality**
(Meta's score of how well outcomes match its users; not read from Meta yet, shown as "not reported").

## Shared terms for the Growth reports (spec 019, 2026-11-25)

The same thing has one word in each Arabic file. Egyptian (ar-EG) / Saudi (ar-SA) / Modern Standard (ar). The keys are
under `growth` (every figure and tile has its explanation under `*_help`) and `permissions.reports.growth`. "Synapse
earned you", spend and weekly reports are shown only to the clinic owner and the Synapse team. The wording never says
"caused by" (FR-015).
The console's Growth card and clinic › Growth tab (start date with a reason, week start, thresholds, Prepare now)
are English only, for the Synapse team; they add no app wording.

| English | ar-EG | ar-SA | ar |
| --- | --- | --- | --- |
| Synapse earned you (money paid by people Synapse brought or brought back, each payment once) | Synapse كسّبك | Synapse كسّبك | ما حققه لك Synapse |
| Brought back (people who had visited and came again after a bring-back or next-treatment flow) | رجعوا | رجعوا | عادوا |
| Report group (new leads · bring back · next treatment · reminders and care) | مجموعة التقرير | مجموعة التقرير | مجموعة التقرير |
| Still counting (the 90 or 120 days of some people are not over) | لسه بيتحسب | لسا ينحسب | ما زال يُحتسب |
| Funnel (leads → talked → Ready → booked → came → paid) | القمع | القمع | مسار التحويل |
| Went quiet (no booking and no message for more than 30 days) | سكتوا | سكتوا | توقفوا عن الرد |
| Pending money (what patients owe + planned services not done) | فلوس معلقة | مبالغ معلّقة | مبالغ معلّقة |
| Recall not booked (reached by a bring-back flow, no booking since) | متابعة ما حجزوش | متابعة ما حجزوا | متابعة دون حجز |
| Money at stake (the amount, or people × the average paid; "estimate") | الفلوس اللي على المحك | المبالغ اللي على المحك | المبالغ المعرّضة |
| Weekly report (prepared on the week's first morning, then frozen) | التقرير الأسبوعي | التقرير الأسبوعي | التقرير الأسبوعي |

## Shared terms for the Desk, booking policies and setup (reviewed 2026-11-18)

The same thing has one word in each Arabic file. Egyptian (ar-EG) / Saudi (ar-SA) / Modern Standard (ar):

| English | ar-EG | ar-SA | ar |
| --- | --- | --- | --- |
| Queue | الدور | الدور | الدور |
| Turn number | رقم الدور | رقم الدور | رقم الدور |
| Walk-in | من غير حجز (مريض من غير حجز) | بدون حجز (مريض بدون حجز) | بدون حجز (مريض بدون حجز) |
| Follow-up (return visit) | متابعة | متابعة | متابعة |
| Follow the level above (policies) | المستوى اللي فوق | المستوى اللي فوق | المستوى الأعلى |
| Specialty, also the "department" level in booking policies | التخصص | التخصص | التخصص |
| Period | الفترة | الفترة | الفترة |
| Appointment time | ميعاد | موعد | موعد |
| Doctor | الدكتور | الدكتور | الطبيب |
| Room | الأوضة | الغرفة | الغرفة |
| Checkout | الحساب | الحساب | الحساب |
| Do now (Desk list) | المطلوب دلوقتي | المطلوب الحين | المطلوب الآن |
| Needs attention | محتاج انتباه | يحتاج انتباه | يحتاج إلى مراجعة |
| Extra patient (over the limit) | حالة زيادة | حالة زيادة | حالة إضافية |
| Cash day | يومية الخزنة | يومية الصندوق | يومية الصندوق |
| Owner | صاحب العيادة | صاحب العيادة | المالك |
| `queue.call.say_aloud` | نادي بصوت عالي | Call out loud |
| `queue.call.template` | {title} {name}، {please} عند {doctor} – {room} | {title} {name}, {please} to {doctor} – {room} |
| `queue.call.title_male` | أستاذ | Mr |
| `queue.call.title_female` | أستاذة | Mrs |
| `queue.call.please_male` | اتفضل | please go in |
| `queue.call.please_female` | اتفضلي | please go in |
| `queue.call.please_any` | اتفضلوا | please go in |
| `queue.call.room` | أوضة {} | Room {} |
| `queue.call.again` | نادي تاني | Call again |
| `queue.call.not_here` | مش موجود | Not here |
| `queue.call.hide` | إخفاء | Hide |
| `queue.call.pin` | تثبيت على الشاشة | Keep on screen |
| `queue.call.unpin` | إلغاء التثبيت | Let it hide |
| `queue.call.count` | عدد مرات النداء: {} | Calls: {} |
| `queue.call.back_in_line` | {} في الانتظار تاني | {} is waiting again |
| `queue.call.room_put_back` | الأوضة رجعت زي ما كانت | The room is back as it was |
| `queue.call.too_late` | دخول {} اتسجل وفات وقت التراجع. اطلبي من الدكتور يعمل خروج. | {} is already marked in the room and the Undo time is over. Ask the doctor to send them out. |
| `settings.calling.title` | مناداة المرضى | Calling patients |
| `settings.calling.intro` | لما تدخّلي مريض، بيظهر شريط كبير في الاستقبال والدور فيه الجملة اللي تقوليها بصوت عالي. | When a patient is sent in, a big bar on the Desk and the Queue shows the sentence to say aloud. |
| `settings.calling.info` | الجملة اللي الاستقبال بيقولها لما المريض يدخل. {title} هي أستاذ أو أستاذة (ومفيش للطفل تحت 12 سنة)، {please} هي اتفضل أو اتفضلي حسب المريض، و{room} أوضة الدكتور النهارده. مثال: أستاذ محمد أحمد، اتفضل عند د. هالة – أوضة 2. | What reception reads aloud when a patient goes in. {title} is Mr or Mrs (nothing for a child under 12), {please} is “please go in” in the patient's gender, {room} is the doctor's room today. Example: Mr Mohamed Ahmed, please go in to Dr Hala – Room 2. |
| `settings.calling.template_ar` | الجملة بالعربي | Sentence in Arabic |
| `settings.calling.template_en` | الجملة بالإنجليزي | Sentence in English |
| `settings.calling.template_hint` | سيبيها فاضية عشان تستخدمي جملة البرنامج. تقدري تستخدمي {title} {name} {please} {doctor} {room} {ticket}. | Leave it empty to use the app's sentence. You can use {title} {name} {please} {doctor} {room} {ticket}. |
| `settings.calling.too_long` | بحد أقصى {} حرف | At most {} letters |
| `settings.calling.name` | الاسم اللي يتنادى | Name to call |
| `settings.calling.name_first` | الاسم الأول | First name |
| `settings.calling.name_two` | أول اسمين | First two names |
| `settings.calling.name_full` | الاسم كامل | Full name |
| `settings.calling.name_info` | أول اسمين مناسبين لأغلب العيادات. الاسم الأول بس للعيادة الصغيرة، والاسم كامل لو الأسامي بتتكرر. | First two names suit most clinics. The first name alone suits a small clinic, the full name a clinic where names repeat. |
| `settings.calling.hide` | الشريط يختفي بعد | Hide the bar after |
| `settings.calling.hide_never` | مايختفيش | Never |
| `settings.calling.hide_sec` | {} ثانية | {} seconds |
| `settings.calling.hide_info` | الشريط بيختفي لوحده بعد الوقت ده إلا لو اتثبّت. مايختفيش: يفضل لحد ما يتقفل. للاستقبال الزحمة: 20 ثانية. | The bar hides by itself after this time unless it is kept on screen. Never: it stays until it is closed. A busy reception: 20 seconds. |
| `settings.calling.preview` | هتظهر كده | Preview |
| `settings.calling.sample_male` | محمد أحمد علي | Mohamed Ahmed Ali |
| `settings.calling.sample_female` | منى علي حسن | Mona Ali Hassan |
| `settings.calling.sample_doctor` | د. هالة | Dr. Hala |
| `settings.calling.save` | احفظي المناداة | Save calling |
| `settings.desc.home_setup` | دليل خطوة بخطوة بيجهّز العيادة للشغل. | A step-by-step guide that gets the clinic ready to work. |
| `settings.desc.home_this_pc` | عيادة الجهاز ده وفرعه واسمه وكوده ونسخة البرنامج. | This PC's clinic, branch, name, code and app version. |
| `settings.desc.home_licence` | اشتراك العيادة في SYNAPSE، بيخلص امتى وبيتجدّد إزاي. | The clinic's SYNAPSE plan, when it ends and how to renew it. |
| `settings.desc.home_catalog` | التخصصات والخدمات والأسعار والتشخيصات اللي بتتستخدم في الحجز والحساب. | Specialties, services, prices and diagnoses used in booking and checkout. |
| `settings.desc.home_staff` | مين بيشتغل في العيادة: إضافة موظفين واختيار دورهم وتغيير كلمة السر. | Who works here: add people, choose their role, reset a password. |
| `settings.desc.home_roles` | كل دور يقدر يشوف ويعمل إيه، وحدود الخصم والأيام اللي يرجع لها. | What each role may see and do, and its discount and days-back limits. |
| `settings.desc.home_audit` | مين غيّر إيه في بيانات العيادة، وامتى. | Who changed what in the clinic's records, and when. |
| `settings.desc.home_clinic` | القفل التلقائي، البلد والوقت، أسباب الحجز، وقواعد الزيارة والمتابعة. | Auto-lock, country and time, booking reasons, visit and follow-up rules. |
| `settings.desc.home_review` | حاجات في الفلوس البرنامج علّم عليها علشان تتقرر، زي فرق كبير في الخزنة. | Money entries the app flagged for a decision, like a large cash difference. |
| `settings.desc.home_money` | مبلغ الكشف وطرق الدفع والخصومات والإيصالات ويومية الخزنة. | Visit fees, payment methods, discounts, receipts and the cash day. |
| `settings.desc.home_booking` | الحجز لكل دكتور ماشي إزاي: مواعيد ولا فترات، الحدود، التأخير وترتيب الدور. | How each doctor is booked: times or periods, limits, lateness, queue order. |
| `settings.desc.home_policy` | طلبات الموافقة، حدود الخصم، الأيام اللي ينفع الرجوع لها، ومين يشوف سجل التغييرات. | Approval requests, discount limits, days back and who sees the change history. |
| `settings.desc.home_patient_rules` | فحص الرقم القومي، سن البلوغ، التاريخ الهجري وأنواع جهات الدفع لملفات المرضى. | ID number check, adult age, Hijri dates and payer kinds for patient files. |
| `settings.desc.home_payers` | شركات التأمين وجهات الشغل اللي بتدفع عن بعض المرضى. | Insurance companies and employers that pay for some patients. |
| `settings.desc.home_flags` | علامات ملوّنة بيحطها الموظفين على ملف المريض، زي VIP. | Coloured tags staff put on patient files, like VIP. |
| `settings.desc.idle` | بيتطبق على كل الأجهزة: الشاشة بتتقفل بعد الدقايق دي من غير استخدام. | Applies on every PC: the screen locks after this many idle minutes. |
| `settings.desc.country` | بيتستخدم في مراجعة أرقام التليفون، وبيملا المنطقة الزمنية وأول الأسبوع والعملة. | Used to check phone numbers. Fills the time zone, week start and currency. |
| `settings.desc.timezone` | بيتستخدم في مواعيد الحجز وفي بداية كل يوم شغل. | Used for appointment times and for when each working day starts. |
| `settings.desc.week_start` | بيتستخدم في المواعيد وفي عرض الأسبوع بتاع الدكاترة. | Used in the calendar and in the doctors' week view. |
| `settings.desc.clock` | بيغيّر شكل الوقت في كل البرنامج: 5:00 م أو 17:00. | Changes how times are written everywhere: 5:00 pm or 17:00. |
| `settings.desc.currency` | بتتستخدم في كل الأسعار والفواتير والإيصالات. بتتقفل بعد حفظ أول سعر. | Used for all prices, invoices and receipts. Locked once a price is saved. |
| `settings.desc.book_by` | بيتستخدم في الحجز وإضافة مريض من غير حجز: بنختار إيه الأول. | Used when booking and adding a walk-in: what is chosen first. |
| `settings.desc.diagnosis` | بيتطبق وقت تسجيل الزيارة: هل التشخيص مطلوب ولا لأ. | Applies when the visit is recorded: whether a diagnosis is asked for. |
| `settings.desc.ask_next` | بيتطبق بعد تسجيل الزيارة: بيعرض حجز الزيارة الجاية. | Applies after a visit is recorded: offers to book the next visit. |
| `settings.desc.reasons_move` | بتظهر لما ميعاد يتنقل لوقت تاني. | Offered when an appointment is moved to another time. |
| `settings.desc.reasons_cancel` | بتظهر لما ميعاد يتلغي. | Offered when an appointment is cancelled. |
| `settings.desc.rules_country` | بيملا القواعد اللي تحت بالمعتاد في البلد دي. | Fills the rules below with the usual ones of that country. |
| `settings.desc.id_check` | بيتطبق وقت تسجيل مريض أو تعديله: الرقم القومي بيتراجع إزاي. | Applies when a patient is registered or edited: how the ID number is checked. |
| `settings.desc.id_label` | اسم خانة الرقم القومي في ملف المريض. | The ID field's name on the patient file. |
| `settings.desc.adult_age` | بيتستخدم في ملف المريض: الأصغر من كده طفل ومحتاج ولي أمر. | Used on the patient file: younger patients are children and need a guardian. |
| `settings.desc.hijri` | بيظهر التاريخ الهجري تحت التواريخ في ملف المريض. | Shows the Hijri date under dates on the patient file. |
| `settings.desc.pregnancy` | بيتستخدم في تنبيه الحمل في ملف المريضة: امتى نسأل تاني. | Used by the pregnancy alert on the patient file: when to ask again. |
| `settings.desc.payer_kinds` | بتظهر لما جهة دفع تتضاف من ملف مريض. | Offered when a payer is added from a patient file. |
| `settings.desc.heard_from` | لسه مش مستخدمة: بتتحفظ، بس مفيش شاشة بتسأل السؤال ده دلوقتي. | Not used yet: saved, but no screen asks this question today. |
| `settings.desc.flags` | بتظهر في ملف المريض علشان الكل ياخد باله. | Shown on the patient file so everyone notices. |
| `settings.desc.flag_name` | الكلمة اللي بتتكتب على العلامة في ملف المريض. | The word written on the tag in the patient file. |
| `settings.desc.flag_colour` | لون العلامة في ملف المريض. | The tag's colour in the patient file. |
| `settings.desc.payers` | بتتختار في ملف المريض اللي حد تاني بيدفع عنه. | Picked on the patient file for patients someone else pays for. |
| `settings.desc.payer_kind` | بيظهر جنب اسم جهة الدفع في ملف المريض. | Shown beside the payer's name on the patient file. |
| `settings.desc.payer_name` | الاسم اللي الموظفين بيدوّروا عليه ويختاروه في ملف المريض. | The name staff search for and pick on the patient file. |
| `money_settings.desc.billing` | بيتطبق وقت تسجيل وصول المريض ووقت دفع الزيارة. | Applies when a patient is checked in and when the visit is paid. |
| `money_settings.desc.methods` | بتظهر بالترتيب ده وقت تحصيل الفلوس. | Offered in this order when money is collected. |
| `money_settings.desc.roles` | صاحب العيادة وموظفة الاستقبال يقدروا يعملوا إيه في الفلوس، والأسباب الجاهزة. | What the owner and the receptionist may do with money, and the ready reasons. |
| `money_settings.desc.receipts` | بيتستخدم كل مرة إيصال يتطبع. | Used every time a receipt is printed. |
| `money_settings.desc.fee_due` | بيتطبق وقت الوصول أو تسجيل الزيارة: المبلغ بيبقى مستحق امتى. | Applies at check-in or when the visit is recorded: when the fee is owed. |
| `money_settings.desc.ask_collect` | بيتطبق وقت تسجيل الوصول: بيسأل نحصّل المبلغ دلوقتي ولا لأ. | Applies at check-in: asks whether to collect the fee now. |
| `money_settings.desc.print_slip` | بيتطبق وقت تسجيل الوصول: بيطبع الورقة اللي المريض بيدخل بيها للدكتور. | Applies at check-in: prints the slip the patient takes to the doctor. |
| `money_settings.desc.method_name` | بيظهر وقت التحصيل وبيتطبع على الإيصال. | Shown when money is collected and printed on the receipt. |
| `money_settings.desc.method_kind` | بيتستخدم وقت قفل يومية الخزنة: الكاش بس هو اللي بيتعد في الدرج. | Used when the cash day is closed: only Cash is counted in the drawer. |
| `money_settings.desc.needs_ref` | بيتطبق وقت التحصيل: لازم يتكتب رقم مرجعي. | Applies when money is collected: a reference number must be typed. |
| `money_settings.desc.method_active` | لو مقفولة، الطريقة دي مش هتظهر وقت التحصيل. | When off, this method is no longer offered when money is collected. |
| `money_settings.desc.max_discount` | بيتطبق وقت الخصم: الخصم الأكبر محتاج موافقة. | Applies when a discount is given: a bigger one needs an approval. |
| `money_settings.desc.perm_visits` | تسجيل الزيارة وخدماتها. الفاتورة محتاجة صلاحية إصدار الفواتير. | Recording the visit and its services. The invoice needs Issue invoices. |
| `money_settings.desc.perm_collect` | تحصيل المدفوعات، وعمل خصم لحد الحد اللي فوق. | Taking payments, and giving discounts up to the limit above. |
| `money_settings.desc.perm_void` | إلغاء فاتورة مفيش عليها مدفوعات. السبب دايمًا مطلوب. | Cancelling an invoice with no payments on it. A reason is always asked. |
| `money_settings.desc.perm_refund` | رجوع فلوس للمريض. بيظهر في يومية الخزنة. | Giving money back to a patient. It shows in the cash day. |
| `money_settings.desc.perm_review` | فتح "محتاج مراجعة" والقرار في حاجات الفلوس اللي متعلّم عليها. | Opening "To review" and deciding the money entries flagged there. |
| `money_settings.desc.reasons_discount` | بتظهر وقت عمل خصم. | Offered when a discount is given. |
| `money_settings.desc.reasons_void` | بتظهر وقت إلغاء فاتورة. | Offered when an invoice is cancelled. |
| `money_settings.desc.reasons_refund` | بتظهر وقت رجوع فلوس للمريض. | Offered when money is given back to a patient. |
| `money_settings.desc.paper` | مقاس الورقة لكل إيصال بيتطبع. | The page size of every printed receipt. |
| `money_settings.desc.copies` | عدد الإيصالات اللي بتتطبع كل مرة. | How many receipts print each time. |
| `money_settings.desc.header` | بيتطبع فوق في كل إيصال. | Printed at the top of every receipt. |
| `money_settings.desc.footer` | بيتطبع تحت في كل إيصال. | Printed at the bottom of every receipt. |
| `money_settings.desc.logo` | بيتطبع على الإيصالات وعلى تقرير قفل يومية الخزنة. | Printed on receipts and on the cash day closing report. |
| `money_settings.desc.show_balance` | بيتطبع على الإيصال: الباقي على المريض. | Printed on the receipt: what the patient still owes. |
| `money_settings.desc.show_list_price` | بيتطبع على الإيصال لما خدمة تتحسب بسعر مختلف. | Printed on the receipt when a service was charged a different price. |
| `cash.desc.settings` | بيتستخدم وقت فتح يومية الخزنة وعدّها وقفلها. | Used when the cash day is opened, counted and closed. |
| `cash.desc.threshold` | بيتستخدم وقت القفل: الفرق الأكبر من كده بيروح لـ"محتاج مراجعة". | Used at closing: a bigger difference goes to "To review". |
| `cash.desc.require_day` | بيتطبق وقت أخذ كاش: لازم يومية الخزنة تتفتح الأول. | Applies when cash is taken: the cash day must be opened first. |
| `cash.desc.day_hour` | بيتستخدم في يومية الخزنة وطلبات الموافقة: اليوم الجديد بيبدأ امتى. | Used for the cash day and approval requests: when a new day starts. |
| `cash.desc.float` | بيتستخدم وقت القفل: بيقترح تطليع الكاش اللي زيادة عن المبلغ ده. | Used at closing: suggests moving out the cash above this amount. |
| `cash.desc.helper` | بيتستخدم وقت عدّ الدرج في الفتح والقفل. | Used when the drawer is counted at opening and closing. |
| `cash.desc.hidden` | مش بتظهر في قايمة العدّ وقت عدّ الدرج. | Left out of the count list when the drawer is counted. |
| `cash.desc.print_closing` | لسه مش مستخدم: بيتحفظ، بس التقرير مش بيتطبع لوحده. | Not used yet: saved, but the report does not print by itself. |
| `cash.desc.check_methods` | بيتستخدم وقت القفل: بيطلب تأكيد إن المجاميع دي مطابقة للماكينة أو البنك. | Used at closing: asks to confirm these totals match the machine or bank. |
| `cash.desc.home` | لسه مش مستخدم: بيتحفظ، بس مفيش حاجة بتتغير على الشاشة. | Not used yet: saved, but nothing changes on screen. |
| `cash.desc.destinations` | بتظهر في "حوّلي كاش بره الدرج". | Offered in "Move cash out of the drawer". |
| `cash.desc.dest_kind` | بيظهر جنب الاسم وقت تطليع الكاش. | Shown beside the name when cash is moved out. |
| `cash.desc.dest_name` | الاسم اللي بيتختار وقت تطليع كاش من الدرج. | The name picked when cash is moved out of the drawer. |
| `policy.desc.expiry_hours` | بيتستخدم لما الطلبات بتنتهي بعد عدد ساعات. | Used when requests end after a number of hours. |
| `booking_policy.desc.policy` | بيتستخدم في الحجز والدور: مواعيد، فترات، أرقام، أو من غير حجز بس. | Used in booking and the queue: times, periods, numbers or walk-ins only. |
| `booking_policy.desc.slot_minutes` | بيتستخدم في الحجز: الفرق بين المواعيد الفاضية اللي بتظهر. | Used in booking: the steps of the free times offered. |
| `booking_policy.desc.period_max` | بيتستخدم في الحجز: الفترة لما تتملي مش بتاخد حجوزات تانية. | Used in booking: a full period takes no more bookings. |
| `booking_policy.desc.allow_over` | بيتستخدم في الحجز واللي من غير حجز: بيخلي الفترة المليانة تاخد حالات زيادة. | Used in booking and walk-ins: lets a full period take extra patients. |
| `booking_policy.desc.over_max` | بيتستخدم في الحجز: أقصى عدد حالات زيادة فوق حد الفترة. | Used in booking: the most extra patients above the period's limit. |
| `booking_policy.desc.late_after_min` | بيتستخدم في الدور وفي قايمة "المطلوب دلوقتي" في الاستقبال. | Used in the queue and in Reception's "Do now" list. |
| `booking_policy.desc.follow_up_days` | لسه مش مستخدم: المتابعة ماشية بقاعدة المتابعة بتاعة العيادة والتخصص. | Not used yet: follow-ups follow the clinic's and specialty's follow-up rule. |
| `booking_policy.desc.queue_rule` | بيتستخدم في الدور: ترتيب المحجوزين واللي من غير حجز. | Used in the queue: the order of booked patients and walk-ins. |
| `booking_policy.desc.walk_ins_between` | بيتستخدم لما تتضاف حالة من غير حجز: بيخلي الدكتور ده ياخد حالات من غير حجز كمان. | Used when a walk-in is added: lets this doctor take walk-ins too. |
| `booking_policy.desc.work_mode` | بيتستخدم في شاشة الاستقبال: مين بيسجّل خدمات الزيارة. | Used on the Reception screen: who records the visit's services. |
| `booking_policy.desc.wait_limit_min` | بيتستخدم في قايمة "المطلوب دلوقتي" في الاستقبال للي مستنيين كتير. | Used in Reception's "Do now" list for patients waiting too long. |
| `roles.desc.name` | بيظهر في قايمة الموظفين وفي أي مكان بيتختار فيه دور. | Shown in the staff list and wherever a role is chosen. |
| `roles.desc.discount` | بيتطبق وقت الخصم: الخصم الأكبر محتاج موافقة. | Applies when a discount is given: a bigger one needs an approval. |
| `roles.desc.days_back` | بيتطبق وقت تعديل بيانات قديمة: الدور ده يقدر يرجع لحد امتى. | Applies when old records are changed: how far back this role may go. |
| `roles.desc.approve` | بيتطبق على طلبات الموافقة: أكبر خصم الدور ده يقدر يوافق عليه. | Applies to approval requests: the biggest discount this role can approve. |
| `roles.desc.branches` | الفروع اللي الدور ده يقدر يوافق فيها على الطلبات ويظبط سياسات الحجز. | Where this role can approve requests and set booking policies. |
| `staff.desc.name` | بيظهر في قايمة الموظفين وعلى شاشة القفل وجنب الشغل اللي بيعمله. | Shown in the staff list, on the lock screen and beside their work. |
| `staff.desc.role` | بيحدد الشخص ده يقدر يشوف ويعمل إيه في البرنامج. | Decides what this person may see and do in the app. |
| `staff.desc.gender` | بيغيّر بس طريقة كلام البرنامج مع الشخص ده بالمصري. | Only changes how the app speaks to them in Egyptian Arabic. |
| `staff.desc.doctor` | بيتستخدم في شاشة الأوضة: الحساب ده بيشتغل على يوم الدكتور ده. | Used on the room screen: this account works with that doctor's day. |
| `staff.desc.reason` | بيتحفظ مع التغيير، علشان تعرفي بعدين الحساب اتقفل ليه. | Saved with the change, so you can see later why the account was turned off. |
| `doctors.desc.name` | بيظهر في أي مكان بيتختار فيه دكتور: الحجز والدور والاستقبال. | Shown wherever a doctor is chosen: booking, the queue and Reception. |
| `doctors.desc.specialty` | بيحدد خدمات الدكتور وبيظهر فين في الحجز. | Decides the doctor's services and where they appear in booking. |
| `doctors.desc.phone` | بيظهر للموظفين في قايمة الدكاترة وصفحة الدكتور. | Shown to staff in the doctors list and on the doctor's page. |
| `doctors.desc.notes` | بتظهر للموظفين في صفحة الدكتور. | Shown to staff on the doctor's page. |
| `doctors.desc.offers_all` | بيتستخدم في الحجز: الدكتور ده بيقدّم أنهي خدمات. | Used in booking: which services this doctor offers. |
| `doctors.desc.own_price` | بيتستخدم في الحساب للدكتور ده بدل سعر العيادة. | Used at checkout for this doctor instead of the clinic price. |
| `doctors.desc.period_day` | بيتستخدم في الحجز: المرضى بيتحجزوا جوه فترات الدكتور بس. | Used in booking: patients are booked only inside the doctor's periods. |
| `doctors.desc.period_start` | بيتستخدم في الحجز: أول وقت بيظهر في الفترة دي. | Used in booking: the first time offered in this period. |
| `doctors.desc.period_end` | بيتستخدم في الحجز: مفيش مواعيد بتظهر بعده. | Used in booking: no time is offered after it. |
| `doctors.desc.period_branch` | حجوزات الفترة دي بتبقى في الفرع ده. | Bookings for this period are made in this branch. |
| `doctors.desc.period_room` | بتظهر جنب الدكتور في الاستقبال وفي دكاترة النهارده. | Shown beside the doctor on Reception and in today's doctors. |
| `doctors.desc.period_label` | لسه مش مستخدم: بيتحفظ مع الفترة، بس مش بيظهر في أي مكان. | Not used yet: saved with the period, but not shown anywhere. |
| `doctors.desc.schedule_from` | بيتستخدم في الحجز: من اليوم ده الجدول ده بياخد مكان الأسبوع العادي. | Used in booking: from this day the dated schedule replaces the regular week. |
| `doctors.desc.schedule_to` | بيتستخدم في الحجز: آخر يوم، وبعده الأسبوع العادي بيرجع. | Used in booking: the last day; the regular week comes back after it. |
| `doctors.desc.schedule_label` | لسه مش مستخدم: بيتحفظ مع الجدول، بس مش بيظهر في أي مكان. | Not used yet: saved with the schedule, but not shown anywhere. |
| `catalog.desc.name` | بيظهر في الحجز وفي تسجيل الزيارة. | Shown when booking and when the visit is recorded. |
| `catalog.desc.specialty` | دكاترة التخصص ده هم اللي بيقدّموا الخدمة. | Doctors of this specialty offer the service. |
| `catalog.desc.minutes` | بيتستخدم في الحجز: قد إيه من وقت الدكتور بيتحجز. | Used in booking: how much of the doctor's time is reserved. |
| `catalog.desc.price` | بيتستخدم في الحساب. سعر الفرع أو الدكتور ممكن ياخد مكانه. | Used at checkout. A branch or doctor price can replace it. |
| `catalog.desc.other_name` | بيظهر لما البرنامج يتستخدم باللغة التانية. | Shown when the app is used in the other language. |
| `catalog.desc.type` | بيتستخدم علشان يعرض كشف ولا متابعة لما المريض يرجع. | Used to offer Consultation or Follow-up when a patient comes back. |
| `catalog.desc.code` | بيتستخدم في البحث: تقدري تلاقي الخدمة بالكود بتاعها. | Used in search: the service can be found by its code. |
| `catalog.desc.specialty_name` | بيظهر في الحجز وفي القوايم. | Shown in booking and in the lists. |
| `catalog.desc.color` | بيميّز التخصص في قايمة الخدمات والأسعار. | Marks the specialty in the Services and prices list. |
| `catalog.desc.clinic_price` | بيتستخدم في الحساب لو مفيش سعر للفرع أو للدكتور. | Used at checkout when no branch or doctor price is set. |
| `catalog.desc.branch_prices` | بيتستخدم في الحساب في الفرع ده بدل سعر العيادة. | Used at checkout in that branch instead of the clinic price. |
| `catalog.desc.doctor_prices` | بيتستخدم في الحساب للدكتور ده. بيتظبط من صفحة الدكتور. | Used at checkout for that doctor. Set on the doctor's page. |
| `catalog.desc.bulk_percent` | بتتطبق على سعر كل خدمة في القايمة اللي تحت. | Applied to the price of every service in the list below. |
| `catalog.desc.bulk_rounding` | بيقرّب كل سعر جديد لرقم مظبوط. | Rounds each new price to a tidy number. |
| `catalog.desc.bulk_note` | بتتحفظ في سجل أسعار كل خدمة اتغيرت. | Kept in the price history of every changed service. |
| `catalog.desc.diag_name` | بيظهر كاختيار سريع وقت تسجيل الزيارة. | Offered as a quick choice when a visit is recorded. |
| `setup.desc.follow_up` | بيتطبق وقت تسجيل الزيارة: هل الزيارة اللي راجعة متابعة ولا لأ. | Applies when the visit is recorded: whether a return visit is a follow-up. |
| `setup.desc.follow_up_days` | بيتطبق وقت تسجيل الزيارة: الرجوع خلال الأيام دي بيتحسب متابعة. | Applies when the visit is recorded: a return within these days is a follow-up. |
| `setup.desc.follow_up_fee` | بيتطبق وقت دفع المتابعة: ببلاش ولا بسعر خدمة المتابعة. | Applies when a follow-up is paid: free or the Follow-up price. |
| `shell.menu.my_panel` | حسابي | My panel |
| `shell.menu.sign_out` | اخرجي من الجهاز ده | Sign out of this PC |
| `auth.panel.title` | حسابي | My panel |
| `auth.panel.intro` | بياناتك ولغتك وطريقة دخولك. أي تغيير بيتطبق على طول. | Your details, your language and your sign-in. Changes apply at once. |
| `auth.panel.about_title` | بياناتي | About me |
| `auth.panel.name` | الاسم | Name |
| `auth.panel.language_title` | اللغة | Language |
| `auth.panel.language_label` | لغة البرنامج | Screen language |
| `auth.panel.language_help` | كل واحد ليه لغته على الجهاز ده. شاشة الدخول بتظهر بآخر لغة اتستخدمت. | Each person keeps their own language on this PC. The sign-in screen shows the last language used. |
| `auth.panel.address_label` | البرنامج يكلّمني كـ | Address me as |
| `auth.panel.address_help` | بيغيّر بس طريقة كلام البرنامج معاكي بالمصري: «اختاري» ولا «اختار». مفيش حاجة تانية بتتغيّر. | Only changes how the Egyptian Arabic speaks to you, for a woman or for a man. Nothing else changes. |
| `auth.panel.address_female` | ست | A woman |
| `auth.panel.address_male` | راجل | A man |
| `auth.panel.gender_saved` | اتحفظ. البرنامج هيكلّمك كده من دلوقتي. | Saved. The app speaks to you this way from now on. |
| `auth.panel.sign_in_title` | الدخول والأمان | Sign-in and security |
| `auth.panel.change_password` | غيّري كلمة السر | Change my password |
| `auth.panel.password_help` | محتاج نت. كلمة السر بتستخدميها علشان تدخلي من جهاز تاني، أو لما رقمك السري يتقفل. | Needs the internet. You use the password to sign in on another PC, or when your PIN is blocked. |
| `auth.panel.password_saved` | اتحفظت كلمة السر الجديدة. | Your new password is saved. |
| `auth.panel.leave_title` | تبديل المستخدم أو الخروج | Switch user or sign out |
| `auth.panel.leave_help` | تبديل المستخدم: اللي بعدك يكتب رقمه السري. الخروج: اسمك يتشال من قايمة الدخول على الجهاز ده. | Switch user: the next person types their own PIN. Sign out: your name leaves this PC's sign-in list. |
| `patients.filter.button` | فلاتر | Filters |
| `patients.filter.button_count` | فلاتر ({}) | Filters ({}) |
| `patients.filter.title` | فلتري المرضى | Filter patients |
| `patients.filter.apply` | اعرضي المرضى | Show patients |
| `patients.filter.clear_all` | امسحي الكل | Clear all |
| `patients.filter.result_count` | {} مريض | {} patients |
| `patients.filter.show_more` | اعرضي أكتر | Show more |
| `patients.filter.showing` | ظاهر {} من {} | Showing {} of {} |
| `patients.filter.any` | الكل | Any |
| `patients.filter.remove` | شيلي الفلتر ده | Remove this filter |
| `patients.filter.sort.label` | الترتيب | Order |
| `patients.filter.sort.recent` | آخر تعديل | Recently changed |
| `patients.filter.sort.name` | الاسم (أ إلى ي) | Name (A to Z) |
| `patients.filter.sort.newest` | الأحدث تسجيلاً | Newest registered |
| `patients.filter.sort.last_visit` | آخر زيارة | Last visit |
| `patients.filter.sort.balance` | الأكتر في الحساب | Owes the most |
| `patients.filter.section.patient` | عن المريض | About the patient |
| `patients.filter.section.visits` | الزيارات | Visits |
| `patients.filter.section.bookings` | الحجوزات | Bookings |
| `patients.filter.section.money` | الفلوس | Money |
| `patients.filter.section.views` | الفلاتر المحفوظة | Saved views |
| `patients.filter.views_help` | محفوظة على الجهاز ده بس. دوسي على الاسم علشان تستخدميه. | Saved on this PC only. Tap a name to use it. |
| `patients.filter.age_from` | السن من | Age from |
| `patients.filter.age_to` | السن لحد | Age to |
| `patients.filter.age_estimated` | خلّي السن التقريبي معاهم | Include ages entered as "about" |
| `patients.filter.age_estimated_help` | فيه مرضى اتكتب سنهم كرقم مش تاريخ ميلاد. اقفليها علشان تشوفي اللي تاريخ ميلادهم معروف بس. | Some ages were typed as a number of years, not a birth date. Turn this off to see only patients whose birth date is known. |
| `patients.filter.age_bad` | اكتبي سن من 0 لـ 120. | Write an age from 0 to 120. |
| `patients.filter.first_branch` | أول فرع جه فيه | Branch first seen |
| `patients.filter.flags_help` | بيعرض المرضى اللي عليهم أي علامة من اللي اخترتيها. | Shows patients who have any of the chosen flags. |
| `patients.filter.alerts_help` | بيعرض المرضى اللي عندهم أي نوع تنبيه من اللي اخترتيها. | Shows patients who have any of the chosen alert kinds. |
| `patients.filter.payer_any` | ليه جهة دفع | Has a payer |
| `patients.filter.incomplete` | بياناته لسه ناقصة | Details still incomplete |
| `patients.filter.incomplete_help` | مرضى اتسجلوا بسرعة (زي اللي حجز بالتليفون) ولسه بياناتهم ماكملتش. | Patients registered quickly (for example booked by phone) whose details were not completed yet. |
| `patients.filter.last_visit_from` | آخر زيارة من | Last visit from |
| `patients.filter.last_visit_to` | آخر زيارة لحد | Last visit to |
| `patients.filter.not_seen` | ماجاش من أكتر من | Not seen for more than |
| `patients.filter.not_seen_help` | مرضى جم قبل كده بس مجوش في المدة دي. مفيدة علشان تكلّميهم. | Patients who came before but have had no visit in this time. Good for calling them back. |
| `patients.filter.months` | {} شهور | {} months |
| `patients.filter.doctor` | كشف عند الدكتور | Seen by doctor |
| `patients.filter.specialty` | التخصص | Specialty |
| `patients.filter.diagnosis` | عنده التشخيص | Has the diagnosis |
| `patients.filter.min_visits` | عدد الزيارات على الأقل | Visits at least |
| `patients.filter.registered_from` | اتسجل من | Registered from |
| `patients.filter.registered_to` | اتسجل لحد | Registered to |
| `patients.filter.number_bad` | اكتبي رقم صحيح من 1 لـ 999. | Write a whole number from 1 to 999. |
| `patients.filter.booking_has` | عنده حجز جاي | Has an upcoming booking |
| `patients.filter.booking_none` | مالوش حجز جاي | No upcoming booking |
| `patients.filter.min_no_shows` | مجاش لحجوزات على الأقل | Missed bookings at least |
| `patients.filter.owes` | عليه فلوس | Owes money |
| `patients.filter.credit` | له رصيد | Has credit |
| `patients.filter.owes_more_than` | عليه أكتر من (اختياري) | Owes more than (optional) |
| `patients.filter.chip.age_range` | السن {}–{} | Age {}–{} |
| `patients.filter.chip.age_from` | السن {} أو أكتر | Age {} or more |
| `patients.filter.chip.age_to` | السن لحد {} | Age up to {} |
| `patients.filter.chip.age_known` | تاريخ الميلاد المعروف بس | Known birth dates only |
| `patients.filter.chip.label_value` | {}: {} | {}: {} |
| `patients.filter.chip.date_range` | {} لـ {} | {} to {} |
| `patients.filter.chip.date_from` | من {} | from {} |
| `patients.filter.chip.date_to` | لحد {} | until {} |
| `patients.filter.chip.last_visit` | آخر زيارة | Last visit |
| `patients.filter.chip.registered` | اتسجل | Registered |
| `patients.filter.chip.not_seen` | ماجاش من {}+ شهور | Not seen for {}+ months |
| `patients.filter.chip.min_visits` | {}+ زيارات | {}+ visits |
| `patients.filter.chip.min_no_shows` | مجاش لـ {}+ حجوزات | Missed {}+ bookings |
| `patients.filter.chip.owes_more` | عليه أكتر من {} | Owes more than {} |
| `patients.filter.save_view` | احفظي الفلتر | Save view |
| `patients.filter.save_view_title` | احفظي الفلاتر دي | Save these filters |
| `patients.filter.view_name` | الاسم | Name |
| `patients.filter.view_name_hint` | مثلاً: مارجعوش من 6 شهور | For example: Didn't come back in 6 months |
| `patients.filter.view_name_bad` | اكتبي اسم لحد 40 حرف. | Write a name of up to 40 letters. |
| `patients.filter.view_saved` | اتحفظ على الجهاز ده | Saved on this PC |
| `patients.filter.view_delete` | امسحي «{}» | Delete "{}" |
| `patients.filter.view_deleted` | اتمسح الفلتر المحفوظ | Saved view deleted |
| `patients.columns.last_visit` | آخر زيارة | Last visit |
| `patients.columns.balance` | الحساب | Balance |
| `patients.filter.no_matches` | مفيش مريض مطابق للفلاتر دي | No patient matches these filters |
| `patients.filter.no_matches_body` | شيلي فلتر، أو امسحيهم كلهم. | Remove a filter, or clear them all. |
| `patients.heard_from.import` | متنقل من نظام قديم | Imported |
| `tasks.title` | المهام | Tasks |
| `tasks.subtitle` | شغل للفريق: مهام مرة واحدة ومهام كل يوم. بتظهر في الاستقبال تحت "المطلوب دلوقتي". | Jobs for the staff: one-off tasks and daily routines. They show on the Desk under "Do now". |
| `tasks.tab_open` | مفتوحة | Open |
| `tasks.tab_routines` | مهام كل يوم | Daily routines |
| `tasks.tab_history` | اللي اتعمل | History |
| `tasks.new_task` | مهمة جديدة | New task |
| `tasks.new_routine` | مهمة يومية جديدة | New daily routine |
| `tasks.edit_task` | تعديل المهمة | Change task |
| `tasks.edit_routine` | تعديل المهمة اليومية | Change daily routine |
| `tasks.empty_open` | مفيش مهام مفتوحة | No open tasks |
| `tasks.empty_routines` | لسه مفيش مهام يومية | No daily routines yet |
| `tasks.empty_history` | مفيش حاجة اتعلّمت في آخر 30 يوم | Nothing marked in the last 30 days |
| `tasks.field_title` | المطلوب | What to do |
| `tasks.field_note` | ملاحظة (اختياري) | Note (optional) |
| `tasks.field_for` | لمين | For |
| `tasks.field_for_help` | شخص واحد، أو كل اللي ليهم نفس الدور، أو كل اللي في الفرع ده. | One person, everyone with a role, or everyone at this branch. |
| `tasks.field_day` | اليوم | Day |
| `tasks.field_time` | الساعة (اختياري) | Time (optional) |
| `tasks.field_time_help` | سيبيها فاضية لو أي وقت في اليوم. | Leave it empty for any time that day. |
| `tasks.field_urgent` | مستعجل | Urgent |
| `tasks.field_days` | الأيام | Days |
| `tasks.every_day` | كل يوم | Every day |
| `tasks.some_days` | أيام معيّنة | Some days |
| `tasks.save` | احفظي | Save |
| `tasks.close` | اقفلي | Close |
| `tasks.saved` | اتحفظ | Saved |
| `tasks.take_off` | شيليها من القايمة | Take off the list |
| `tasks.turn_off` | وقّفيها | Turn off |
| `tasks.turn_on` | شغّليها | Turn on |
| `tasks.off` | متوقفة | Off |
| `tasks.status_done` | اتعملت | Done |
| `tasks.status_problem` | فيه مشكلة | Problem |
| `tasks.status_taken_off` | اتشالت | Taken off |
| `tasks.done_by` | {} · {} | {} · {} |
| `tasks.for_everyone` | كل اللي في الفرع | Everyone at this branch |
| `tasks.role_receptionist` | الاستقبال (كل موظفات الاستقبال) | Reception (all receptionists) |
| `tasks.role_branch_manager` | كل مديرين الفروع | All branch managers |
| `tasks.role_doctor` | كل الدكاترة | All doctors |
| `tasks.role_accountant` | كل المحاسبين | All accountants |
| `tasks.role_owner` | أصحاب العيادة | Owners |
| `tasks.role_other` | كل اللي دورهم: {} | Everyone with role: {} |
| `tasks.any_time` | أي وقت | Any time |
| `tasks.urgent_chip` | مستعجل | Urgent |
| `tasks.staff_link` | مهام للفريق | Tasks for the staff |
| `tasks.staff_link_body` | ادّي مهام ومهام يومية للاستقبال وللفريق. | Give tasks and daily routines to reception and the team. |
| `tasks.errors.title_missing` | اكتبي المطلوب (لحد 120 حرف) | Write what to do (up to 120 letters) |
| `tasks.errors.assignee_missing` | اختاري مين يعملها | Choose who does it |
| `tasks.errors.note_missing` | اكتبي اللي حصل | Write what happened |
| `tasks.desk.upcoming` | بعدين النهارده | Later today |
| `tasks.desk.done` | خلصت | Done |
| `tasks.desk.problem` | فيه مشكلة… | Problem… |
| `tasks.desk.problem_title` | إيه اللي حصل؟ | What happened? |
| `tasks.desk.problem_label` | اكتبي اللي حصل | Write what happened |
| `tasks.desk.cancel` | إلغاء | Cancel |
| `tasks.desk.at` | الساعة {} | At {} |
| `tasks.desk.any_time` | أي وقت النهارده | Any time today |
| `tasks.desk.late` | متأخرة · كانت {} | Late · was due {} |
| `tasks.desk.marked_done` | اتعلّمت إنها خلصت | Marked done |
| `tasks.desk.marked_problem` | المشكلة اتحفظت | Problem saved |
| `tasks.alert_task_due` | فيه مهمة مطلوبة في الاستقبال | A task is due on the Desk |
| `tasks.alert_call_due` | فيه مكالمة تذكير مطلوبة في الاستقبال | A reminder call is due on the Desk |
| `tasks.calls.line` | كلّمي {} | Call {} |
| `tasks.calls.before_default` | تأكيد الزيارة | Confirm the visit |
| `tasks.calls.after_default` | السؤال على المريض | Ask how the patient is |
| `tasks.calls.no_answer_before` | مردّش المرة اللي فاتت | No answer last time |
| `tasks.calls.answered` | ردّ | Answered |
| `tasks.calls.note` | ملاحظة (اختياري) | Note (optional) |
| `tasks.calls.saved` | المكالمة اتسجّلت | Call saved |
| `tasks.calls.visit_on` | الزيارة {} | Visit {} |
| `tasks.reminders.title` | مكالمات التذكير | Reminder calls |
| `tasks.reminders.help` | الاستقبال بيكلّم المرضى قبل الحجز أو بعده. كل مكالمة بتظهر في الاستقبال تحت "المطلوب دلوقتي" لما ييجي وقتها، وتحت "بعدين النهارده" قبلها. | Reception phones patients before or after their booking. Each call shows on the Desk under "Do now" when it is due, and under "Later today" before that. |
| `tasks.reminders.off` | مقفولة: الاستقبال بيأكّد حجوزات بكرة بعد الضهر. | Off: reception confirms tomorrow's bookings in the afternoon. |
| `tasks.reminders.add` | زوّدي مكالمة | Add a call |
| `tasks.reminders.recommended` | استخدمي المقترح: قبلها بيوم | Use the recommended: 1 day before |
| `tasks.reminders.recommended_info` | أغلب العيادات بتكلّم المريض قبلها بيوم تأكّد. مرضى أقل بينسوا، والمكان اللي يتلغي ينفع يتدّى لحد تاني. | Most clinics phone the day before to confirm. Fewer patients forget, and a cancelled place can be given to someone else. |
| `tasks.reminders.before` | قبل | Before |
| `tasks.reminders.after` | بعد | After |
| `tasks.reminders.amount` | كام | How many |
| `tasks.reminders.unit_minutes` | دقايق | Minutes |
| `tasks.reminders.unit_hours` | ساعات | Hours |
| `tasks.reminders.unit_days` | أيام | Days |
| `tasks.reminders.label` | السبب (اختياري) | Reason (optional) |
| `tasks.reminders.remove` | شيلي | Remove |
| `tasks.reminders.line_before` | قبل الحجز بـ{} {} | {} {} before the booking |
| `tasks.reminders.line_after` | بعد الزيارة بـ{} {} | {} {} after the visit |
| `tasks.reminders.after_note` | مكالمات بعد الزيارة للزيارات اللي اتعملت بس. | After-visit calls are for visits that took place. |
| `tasks.reminders.too_much` | لحد 600 دقيقة أو 72 ساعة أو 60 يوم | Up to 600 minutes, 72 hours or 60 days |
| `permissions.tasks.manage.title` | كتابة مهام للفريق | Write tasks for the staff |
| `permissions.tasks.manage.hint` | إدّي مهام مرة واحدة ومهام يومية للاستقبال وللفريق، وشوف اللي اتعمل. | Give one-off tasks and daily routines to reception and the team, and see what was done. |
| `doctors.day.state.working_now` | شغال دلوقتي | Working now |
| `doctors.day.state.not_started` | لسه مابدأش | Not started yet |
| `doctors.day.state.left` | مشي | Left |
| `doctors.day.state.unavailable` | مش متاح النهارده | Not available today |
| `doctors.day.state.closed` | الحجز مقفول | Bookings closed |
| `doctors.day.chip.max` | أقصى عدد {} | Max {} |
| `doctors.day.chip.leaves` | هيمشي {} | Leaves {} |
| `doctors.day.load` | {} محجوزين · {} مستنيين | {} booked · {} waiting |
| `doctors.day.act.stop` | وقّفي الحجز النهارده | Stop new bookings today |
| `doctors.day.act.stop_hint` | مفيش حجز تاني، أو أقصى عدد، أو ميعاد مشيه | No more bookings, a maximum, or a leaving time |
| `doctors.day.act.leaving` | هيمشي دلوقتي (طارئ) | Leaving now (emergency) |
| `doctors.day.act.leaving_hint` | ننقل أو نلغي مرضاه وبعدين نكلّمهم | Move or cancel his patients, then call them |
| `doctors.day.act.absent` | مش جاي النهارده | Not coming today |
| `doctors.day.act.profile` | افتحي صفحته | Open profile |
| `doctors.day.act.week` | جدول الأسبوع | Weekly schedule |
| `doctors.day.act.back` | رجّعي الحجز النهارده | Back today: take patients again |
| `doctors.day.stop.none` | مفيش حجز تاني | No more bookings |
| `doctors.day.stop.max` | أقصى عدد | A maximum |
| `doctors.day.stop.leaves` | هيمشي الساعة | Leaves at |
| `doctors.day.stop.max_label` | أقصى عدد مرضى النهارده | Patients today, at most |
| `doctors.day.stop.max_hint` | عنده {} النهارده | He already has {} today |
| `doctors.day.stop.help` | الحجز والكشف من غير حجز على كل الأجهزة هيمشوا على كده على طول. المحجوزين بيفضلوا محجوزين. | Booking and walk-ins on every PC follow this at once. Patients already booked stay booked. |
| `doctors.day.reason` | ليه؟ | Why? |
| `doctors.day.reason_emergency` | ظرف طارئ | Emergency |
| `doctors.day.reason_sick` | تعبان | Sick |
| `doctors.day.reason_other` | سبب تاني | Other |
| `doctors.day.reason_text` | السبب في كلمتين | The reason in a few words |
| `doctors.day.written` | الدكتور معتذر – {} | Doctor absent – {} |
| `doctors.day.affected_none` | مفيش مرضى باقيين النهارده. هنعلّم بس إن الدكتور مش متاح. | No patients are left today. The doctor is only marked not available. |
| `doctors.day.here_now` | موجودين دلوقتي ({}) | Here now ({}) |
| `doctors.day.to_come` | لسه جايين النهارده ({}) | Still to come today ({}) |
| `doctors.day.for_all` | للكل | For all of them |
| `doctors.day.dec.other` | دكتور تاني النهارده | Another doctor today |
| `doctors.day.dec.other_queue` | دور دكتور تاني | Another doctor's queue |
| `doctors.day.dec.later` | نفس الدكتور يوم تاني | Same doctor, another day |
| `doctors.day.dec.cancel` | إلغاء الحجز | Cancel the booking |
| `doctors.day.dec.home` | يروّح | Send home |
| `doctors.day.doctor_pick` | أنهي دكتور | Which doctor |
| `doctors.day.doctor_free` | {} · فاضي {} | {} · free {} |
| `doctors.day.doctor_waiting` | {} · {} مستنيين | {} · {} waiting |
| `doctors.day.doctor_none` | مفيش دكتور تاني شغال النهارده | No other doctor works today |
| `doctors.day.row_same` | زي الكل | As for all |
| `doctors.day.row_to` | لـ {} | To {} |
| `doctors.day.row_no_choice` | من غير قرار: المريض ده هيفضل زي ما هو | No decision: this patient stays as is |
| `doctors.day.no_places` | مفيش مواعيد فاضية في الأسبوعين الجايين | He has no free time in the next two weeks |
| `doctors.day.apply` | نفّذي على {} مريض | Apply to {} patients |
| `doctors.day.apply_none` | علّمي إنه مش متاح | Mark not available |
| `doctors.day.call_title` | كلّمي المرضى دول | Call these patients |
| `doctors.day.call_hint` | قولي لكل مريض اللي اتغيّر، وبعدين علّمي على المكالمة. | Tell each patient what changed, then mark the call. |
| `doctors.day.res.cancelled` | اتلغى: الدكتور مش موجود النهارده | Cancelled: the doctor is away today |
| `doctors.day.res.home` | روّح: الدكتور مش موجود النهارده | Sent home: the doctor is away today |
| `doctors.day.res.doctor` | بقى مع {} | Now with {} |
| `doctors.day.res.doctor_at` | بقى مع {} الساعة {} | Now with {} at {} |
| `doctors.day.res.later` | اتنقل لـ {} | Moved to {} |
| `doctors.day.res.failed` | ماتغيّرش: {} | Not changed: {} |
| `doctors.day.call` | اتصلي | Call |
| `doctors.day.told` | اتقاله | Told |
| `doctors.day.no_answer` | مابيردّش | No answer |
| `doctors.day.done` | تمام | Done |
| `doctors.day.absence.no_place` | مفيش ميعاد أو مكان فاضي مع الدكتور ده | No free time or place with that doctor |
| `booking.errors.doctor_day_closed` | الدكتور مش هياخد مرضى تاني النهارده. | The doctor takes no more patients today. |
| `booking.errors.doctor_day_full` | الدكتور وصل لأقصى عدد النهارده. | The doctor's maximum for today is reached. |
| `booking.errors.doctor_leaves_early` | الدكتور هيمشي قبل الميعاد ده النهارده. | The doctor leaves before that time today. |
| `sync.reason.doctor_day_closed` | الحجز مع الدكتور اتقفل اليوم ده، أو الدكتور اتعلّم إنه مش متاح. | The doctor's bookings were closed for that day, or the doctor was marked not available. |
| `sync.reason.doctor_day_full` | الدكتور كان وصل لأقصى عدد في اليوم ده. | The doctor's maximum for that day was already reached. |
| `sync.reason.doctor_leaves_early` | الدكتور بيمشي قبل الميعاد ده في اليوم ده. | The doctor leaves before that time on that day. |
| `room.away_today` | إنتي متسجلة غايبة النهارده | You are marked away today |
| `queue.doctor_away` | الدكتور ده متسجل غايب النهارده. مفيش حد بيتنادى أو بيدخل. | This doctor is marked away today. Nobody is called or sent in. |
| `tasks.calls.change_why` | {} مش موجود | {} is not available |
| `tasks.calls.change_not_changed` | ماتغيّرش: احجزي للمريض تاني | Not changed: book the patient again |
| `tasks.alert_change_call_due` | فيه مريض لازم يعرف إن ميعاده اتغيّر | A patient must be told about a change |
| `tasks.field_branch` | الفرع | Branch |
| `tasks.field_branch_help` | تظهر بس لموظفين فرع واحد، أو لكل الفروع. | Show it only to the staff of one branch, or to all branches. |
| `tasks.every_branch` | كل الفروع | All branches |
| `doctors.day.chip.late` | متأخر {} دقيقة | Late {} min |
| `doctors.day.act.late` | جاي متأخر | Coming late |
| `doctors.day.act.late_hint` | نأخّر حجوزاته وبعدين نكلّم المرضى | Push his bookings later, then call the patients |
| `doctors.day.late.how` | متأخر قد إيه؟ | How late? |
| `doctors.day.late.min` | {} دقيقة | {} min |
| `doctors.day.late.other` | غير كده | Other |
| `doctors.day.late.minutes` | عدد دقايق التأخير | Minutes late |
| `doctors.day.late.starts` | هيبدأ الساعة {}. اللي معاهم رقم دور مكانهم زي ما هو. | He will start at {}. Patients with a turn number keep their place. |
| `doctors.day.late.moves` | حجوزات هتتأخر ({}) | Bookings moved later ({}) |
| `doctors.day.late.from_to` | {} ← {} | {} → {} |
| `doctors.day.late.no_fit` | مفيش وقت ليهم النهارده ({}) | No time left today ({}) |
| `doctors.day.late.no_fit_hint` | دول هيخلصوا بعد آخر ميعاد ليه. اختاري ليهم. | These would end after his last hour. Choose for them. |
| `doctors.day.late.none` | مفيش حجز بميعاد يتأخر. | No booking with a time to move. |
| `doctors.day.late.apply` | احفظي وأخّري {} حجز | Save and move {} bookings |
| `doctors.day.late.written` | الدكتور متأخر – {} دقيقة | Doctor late – {} min |
| `doctors.day.from_late` | من {} (متأخر) | From {} (late) |
| `doctors.day.range.how_long` | لحد إمتى؟ | For how long? |
| `doctors.day.range.today` | النهارده بس | Today only |
| `doctors.day.range.until` | لحد يوم معيّن | Until a date |
| `doctors.day.range.last_day` | آخر يوم غايب | Last day away |
| `doctors.day.range.too_long` | اختاري يوم في خلال 60 يوم | Choose a day within 60 days |
| `doctors.day.range.where` | فين؟ | Where? |
| `doctors.day.range.this_branch` | الفرع ده | This branch |
| `doctors.day.range.all_branches` | كل فروعه | All his branches |
| `doctors.day.to_come_range` | لسه جايين ({}) | Still to come ({}) |
| `doctors.day.money.paid` | دفع {} لما وصل. | Paid {} on arrival. |
| `doctors.day.money.ask` | نعمل إيه في فلوسه؟ | What about his money? |
| `doctors.day.money.refund` | نرجّعله الفلوس | Give money back |
| `doctors.day.money.credit` | نخليها رصيد ليه | Keep as credit |
| `doctors.day.money.diff` | الدكتور الجديد بـ {}. الفرق {}. | The new doctor costs {}. Difference {}. |
| `doctors.day.money.collect` | ناخد {} زيادة دلوقتي | Take {} more now |
| `doctors.day.money.give_back` | نرجّعله {} دلوقتي | Give back {} now |
| `doctors.day.money.done` | الفلوس: تمام | Money: done |
| `tasks.calls.now_cancelled` | اتلغى | Cancelled |
| `tasks.calls.now_home` | روّح البيت | Sent home |
| `tasks.calls.was` | كان: {} | Was: {} |
| `sync.reason.branch_not_allowed` | المهمة دي لفرع إنتي مش شغالة فيه. | This task is for a branch you do not work in. |
| `sync.reason.assignee_not_in_branch` | الشخص أو الدور اللي اتختار للمهمة دي مش شغال في الفرع بتاعها. | The person or role chosen for this task does not work in its branch. |
| `settings.when_closed.title` | لما الحجز يتقفل | When bookings are closed |
| `settings.when_closed.intro` | الدكتور بيعمل إيه بعد ما الاستقبال يوقف الحجز الجديد بتاعه النهارده. | What a doctor still does after reception stops their new bookings for today. |
| `settings.when_closed.label` | الدكتور اللي حجزه اتقفل النهارده | A doctor whose bookings are closed today |
| `settings.when_closed.keep` | يكمّل يكشف على المحجوزين والمنتظرين | Keep seeing patients already booked and waiting |
| `settings.when_closed.finish` | يخلّص المنتظرين بس، ومفيش وصول جديد | Finish the patients already waiting, take no new arrivals |
| `settings.when_closed.stop` | يوقف استقبال المرضى خالص | Stop taking patients completely |
| `settings.when_closed.save` | حفظ | Save |
| `settings.info.when_closed` | يكمّل: الحجز الجديد والكشف من غير حجز بيقفوا، بس المحجوزين يقدروا يوصلوا ويتكشف عليهم. يخلّص المنتظرين: اللي في الدور بس هيتكشف عليهم، ومحدش جديد يتسجل إنه وصل أو يتضاف. يوقف خالص: الدكتور مش هيدخّل حد، زي الدكتور المتسجل غايب؛ مفيش حد بيتنادى أو بيدخل. | Keep seeing: new bookings and walk-ins stop, but booked patients can still arrive and are seen. Finish the waiting: the patients already in the queue are seen; nobody new can be marked Arrived or added. Stop completely: the doctor takes nobody in, like a doctor marked not available; nobody is called or sent in. |
| `settings.desc.when_closed` | بيتستخدم في الاستقبال والدور وأوضة الكشف لما حجز الدكتور يتقفل النهارده. | Used at reception, in the queue and in the doctor's room when a doctor's bookings are closed for today. |
| `room.closed_stopped` | الحجز مقفول — مش بيستقبل مرضى | Bookings closed — not taking patients |
| `queue.doctor_closed_stopped` | الحجز مقفول — مش بيستقبل مرضى | Bookings closed — not taking patients |
| `booking.errors.doctor_no_arrivals` | حجز الدكتور ده مقفول النهارده: هيكشف على المنتظرين بس. | This doctor's bookings are closed today: only the patients already waiting are seen. |
| `doctors.day.dec.other_same_day` | دكتور تاني نفس اليوم | Another doctor, same day |
| `doctors.day.money.needs_manager` | المدير بس اللي يقدر يرجّع فلوس. اختاري، وبعدين اطلبي من المدير. | Only a manager can give money back. Choose, then ask a manager. |
| `doctors.day.money.waiting` | مستنيين المدير. هتتعمل لوحدها لما يوافق. | Waiting for a manager. It is done by itself when he agrees. |
| `doctors.day.money.manager_summary` | فلوس المريض ({}): الدكتور مش موجود | Patient's money ({}): the doctor is away |
| `tts.section.title` | النداء بالصوت على الجهاز ده | Calling aloud on this PC |
| `tts.section.info` | الجهاز ده بيقول كل نداء في السماعة: جرس، وبعدين الجملة، مرتين. بيشتغل من غير إنترنت بعد ما الأصوات تتنزل. كل جهاز له إعدادات الصوت بتاعته، فسماعة الانتظار ليها ضبطها لوحدها. | This PC says every call over its speaker: a chime, then the sentence, twice. It works without the internet once the voices are downloaded. Each PC keeps its own voice settings, so the waiting room speaker can be set apart from the others. |
| `tts.status.ready` | الأصوات جاهزة: النداء بيتقال بالصوت | Voices ready: calls are said aloud |
| `tts.status.missing` | الأصوات لسه مش على الجهاز ده (حوالي {} ميجا، بتتنزل مرة واحدة). | The voices are not on this PC yet (about {} MB, downloaded once). |
| `tts.status.downloading` | بيتم تنزيل الأصوات… {}% | Downloading the voices… {}% |
| `tts.status.installing` | بيتم تثبيت الصوت… | Installing the voice… |
| `tts.status.loading` | بيتم تحميل الأصوات… | Loading the voices… |
| `tts.status.failed` | الأصوات ماشتغلتش. النداء لسه بيظهر على الشاشة وبيرن الجرس. | The voices could not be started. Calls still show on screen and ring the chime. |
| `tts.status.unsupported` | النسخة دي من البرنامج ماتقدرش تتكلم (ويب). النداء بيظهر على الشاشة بس. | This version of the app cannot speak (web). Calls show on screen only. |
| `tts.download` | نزّلي الأصوات | Download the voices |
| `tts.install_file` | تثبيت من ملف | Install from a file |
| `tts.install_file_info` | لجهاز من غير إنترنت: نزّلي ملفات الأصوات على كمبيوتر تاني (اللينكات في دليل الإعداد)، انسخيها على الجهاز ده، وبعدين اختاريها من هنا. | For a PC without internet: download the voice files on another computer (the links are in the setup guide), copy them to this PC, then choose them here. |
| `tts.retry` | جرّبي تاني | Try again |
| `tts.enabled` | قول النداء بالصوت | Say calls aloud |
| `tts.enabled_info` | لو مقفول: النداء بيظهر في شريط النداء بس من غير صوت. اقفليه في الأجهزة البعيدة عن الانتظار. | Off: calls only show on the call bar, with no sound. Turn it off on PCs far from the waiting room. |
| `tts.voice_ar` | الصوت العربي | Arabic voice |
| `tts.voice_ar_info` | سوبرتونيك (ست أو راجل) أوضح صوت في التجارب ومسموح في العيادة. كريم صوت راجل أخف (21 ميجا) للأجهزة البطيئة. ميرو وكريم (low) ودي متسابين للأجهزة اللي عليها هم أصلًا، وترخيصهم مش بيسمح بالاستخدام التجاري. | Supertonic (female or male) is the clearest in tests and is allowed in a clinic. Kareem is a lighter male voice (21 MB) for slow PCs. Miro, Kareem (low) and Dii are kept for PCs that already have them; their licences do not allow commercial use. |
| `tts.voice_en` | الصوت الإنجليزي | English voice |
| `tts.speed` | السرعة | Speed |
| `tts.speed_info` | 1 هي سرعة الصوت العادية. أبطأ شوية بيبقى أوضح في انتظار زحمة: ننصح بـ 0.9. | 1 is the voice's own pace. A little slower is clearer in a noisy waiting room: 0.9 is recommended. |
| `tts.volume` | علو الصوت | Volume |
| `tts.volume_info` | فوق صوت الجهاز نفسه. خلّي صوت الجهاز عالي ووطّي النداء من هنا لو عالي زيادة. | On top of the PC's own volume. Keep the PC loud and lower the calls here if they are too strong. |
| `tts.percent` | {}% | {}% |
| `tts.repeat` | كل نداء يتقال | Say each call |
| `tts.repeat_info` | الجملة بتتقال كام مرة، وبينهم وقفة صغيرة. مرتين مناسبين لأغلب أماكن الانتظار. | How many times the sentence is said, with a short pause between. Twice suits most waiting rooms. |
| `tts.repeat_once` | مرة واحدة | Once |
| `tts.repeat_times` | {} مرات | {} times |
| `tts.chime` | جرس قبل النداء | Chime before the call |
| `tts.chime_info` | جرس قصير بيخلّي الناس تنتبه قبل ما الاسم يتقال. | A short ding-dong makes people look up before the name is said. |
| `tts.english` | قوله كمان بالإنجليزي | Also say it in English |
| `tts.english_info` | بعد الجملة العربي بتتقال الإنجليزي كمان (والاسم بيفضل بالصوت العربي). للعيادات اللي فيها مرضى أجانب. | After the Arabic sentence, the English one is said too (the name stays in the Arabic voice). For clinics with foreign patients. |
| `tts.egyptian_jeem` | الجيم المصري (جرّبيه) | Egyptian G for ج (try it) |
| `tts.egyptian_jeem_info` | بيقول جمال بالجيم المصري مع كريم والأصوات القديمة (سوبرتونيك بيقول الجيم بطريقته). الأصوات دي اتعلمت لهجة تانية وبتبوّظ الجيم، علشان كده مقفول؛ جربيه بأسامي المرضى قبل ما تسيبيه. | Says جمال as Gamal with Kareem and the older voices (Supertonic says ج its own way). Those voices learnt another accent and blur the G, so it is off; try it with your patients' names before keeping it. |
| `tts.template_ar` | الجملة اللي تتقال بالعربي | Spoken sentence in Arabic |
| `tts.template_en` | الجملة اللي تتقال بالإنجليزي | Spoken sentence in English |
| `tts.template_hint` | سيبيها فاضية لجملة البرنامج. تقدري تستخدمي {title} {patient} {name} {please} {dr} {doctor} {room} {ticket}. | Leave it empty for the app's sentence. You can use {title} {patient} {name} {please} {dr} {doctor} {room} {ticket}. |
| `tts.template_info` | اللي بيتقال في السماعة. {title} هي الأستاذ أو الأستاذة و{please} هي اتفضل أو اتفضلي حسب نوع المريض، {dr} هي دكتور أو دكتورة حسب اسم الدكتور، {room} هي "أوضة رقم 3". النقطة بتعمل وقفة أطول من الفاصلة، والجزء اللي كل خاناته فاضية بيتشال. مثال: الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم ٣. | What the speaker says. {title} is الأستاذ or الأستاذة and {please} is اتفضل or اتفضلي by the patient's gender, {dr} is دكتور or دكتورة by the doctor's first name, {room} is "أوضة رقم 3". A full stop makes a longer pause than a comma; a part whose fields are all empty is left out. Example: الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم ٣. |
| `tts.test` | جرّبي الصوت | Test the voice |
| `tts.stop` | إيقاف | Stop |
| `tts.save` | احفظي إعدادات الصوت | Save voice settings |
| `tts.saved` | اتحفظ | Saved |
| `tts.pronunciation` | نطق الأسامي | Name pronunciation |
| `tts.pronunciation_info` | اسمعي الاسم بيتقال إزاي وصلّحيه لو غلط. التصليحات بتوصل لكل أجهزة العيادة. | Listen to how a name is said and fix it when it is wrong. Fixes reach every PC in the clinic. |
| `tts.pron.title` | نطق الأسامي | Name pronunciation |
| `tts.pron.intro` | اكتبي الاسم أو الكلمة زي ما هي مكتوبة، اسمعيها، وبعدين صلّحي نطقها بالتشكيل. التصليحات للعيادة كلها: كل الأجهزة هتنادي بيها، وبتتقدم على قايمة الأسامي المصرية اللي في البرنامج. | Type a name or word as it is written, listen, then fix how it is said with tashkeel. Fixes are the clinic's: every PC calls it the new way, and they win over the app's list of Egyptian names. |
| `tts.pron.name` | الاسم زي ما هو مكتوب | Name as written |
| `tts.pron.listen` | اسمعي | Listen |
| `tts.pron.spoken` | بيتقال إزاي (بالتشكيل) | How it is said (with tashkeel) |
| `tts.pron.spoken_info` | سوبرتونيك بيقرا الحروف بس: اكتبي الاسم زي ما بيتنطق (هبة → هبه، عمرو → عمر). كريم والأصوات القديمة كمان بيمشوا على التشكيل (مِنَّة، فَاطْمَة). وبعدين اسمعيه تاني واحفظي. | Supertonic reads the letters only: write the name the way it sounds (هبة → هبه, عمرو → عمر). Kareem and the older voices also follow tashkeel (مِنَّة، فَاطْمَة). Then listen again and save. |
| `tts.pron.listen_fix` | اسمعي التصليح | Listen to the fix |
| `tts.pron.save` | احفظي النطق ده | Save this pronunciation |
| `tts.pron.saved_toast` | اتحفظ. كل أجهزة العيادة هتقوله كده. | Saved. Every PC in the clinic will say it this way. |
| `tts.pron.list` | النطق المحفوظ | Saved pronunciations |
| `tts.pron.empty` | مفيش تصليحات لسه. البرنامج بيستخدم قايمة الأسامي المصرية بتاعته. | No fixes yet. The app's list of Egyptian names is used. |
| `tts.pron.remove` | إزالة | Remove |
| `tts.test_page.title` | تجربة الكلام | Speech test |
| `tts.test_page.intro` | اكتبي أي كلام أو اسم وشغّليه بالإعدادات اللي تحت. الأجزاء العربي والإنجليزي بتتعرف لوحدها وكل جزء بيروح لصوته. | Type any text or a name and play it with the settings below. Arabic and English parts are found by themselves and go to their own voice. |
| `tts.test_page.text` | الكلام اللي يتقال | Text to say |
| `tts.test_page.play` | تشغيل | Play |
| `tts.test_page.sent` | اللي اتبعت للصوت (بالتشكيل) | Sent to the voice (with tashkeel) |
| `tts.test_page.phonemes` | الأصوات (فونيمات) | Phonemes |
| `tts.test_page.samples` | نداءات للتجربة | Sample calls |
| `tts.test_page.voices` | الأصوات على الجهاز ده | Voices on this PC |
| `tts.test_page.preview` | اعرضي التشكيل بس | Show tashkeel only |
| `tts.installed` | على الجهاز | On this PC |
| `tts.not_installed` | مش متنزّل | Not downloaded |
| `tts.size_mb` | {} ميجا | {} MB |
| `tts.errors.no_voice` | الأصوات لسه مش على الجهاز ده. نزّليها من الإعدادات › مناداة المرضى. | The voices are not on this PC yet. Download them in Settings › Calling patients. |
| `tts.errors.download` | مقدرناش ننزّل الأصوات. اتأكدي من الإنترنت وجرّبي تاني، أو ثبّتيها من ملف. | Could not download the voices. Check the internet and try again, or install them from a file. |
| `tts.errors.checksum` | ملف الصوت بايظ أو مش هو المطلوب. نزّليه تاني. | The voice file is damaged or not the expected one. Download it again. |
| `tts.errors.unknown_file` | الملف ده مش من أصوات البرنامج. | This file is not one of the app's voices. |
| `tts.errors.load` | الأصوات ماشتغلتش على الجهاز ده. | The voices could not be started on this PC. |
| `tts.errors.speak` | مقدرناش نقول الكلام ده. | Could not say this text. |
| `tts.errors.unsupported` | الكلام مش متاح في النسخة دي من البرنامج. | Speaking is not available in this version of the app. |
| `gallery.test_tools` | أدوات الاختبار | Test tools |
| `gallery.test_tools_intro` | صفحات لتجربة أجزاء من البرنامج على الجهاز ده. | Pages for trying parts of the app on this PC. |
| `gallery.open_speech_test` | تجربة الكلام (النداء بالصوت) | Speech test (calling aloud) |
| `approvals.collect_over` | تحصيل {} من المريض | Take {} from the patient |
| `sync.reason.arrivals_stopped` | حجوزات الدكتور اتقفلت والعيادة مش بتستقبل وصول جديد ساعتها. المريض ما اتسجلش إنه وصل. | The doctor's bookings were closed and the clinic takes no new arrivals then. The patient was not marked Arrived. |
| `desk.do_now.finish_refund` | تكملة رجوع فلوس {} | Finish refund for {} |
| `desk.do_now.collect_difference` | تحصيل الفرق من {} | Collect difference from {} |
| `desk.do_now.money_approved` | المدير وافق | A manager said yes |
| `desk.act.finish` | تنفيذ | Finish |
| `doctors.day.money.waiting_anywhere` | اتبعت للمدير. ممكن تقفلي الشاشة: لما يوافق هتظهر في «المطلوب دلوقتي». | Sent to a manager. You can close this: when he agrees, it shows in Do now. |
| `doctors.day.money.step_title` | فلوس تغيير الدكتور: {} | Money after the doctor change: {} |
| `doctors.day.money.step_waiting` | مستنيين المدير | Waiting for a manager |
| `doctors.day.money.step_ready` | المدير وافق. اضغطي «تنفيذ دلوقتي». | A manager said yes. Press Finish now. |
| `doctors.day.money.step_ready_other` | المدير وافق. اللي طلبها أو مدير يقدر يكمّلها. | A manager said yes. The one who asked, or a manager, can finish it. |
| `doctors.day.money.step_refused` | المدير رفض. ما اتحركتش فلوس. | A manager said no. No money was moved. |
| `doctors.day.money.finish_now` | تنفيذ دلوقتي | Finish now |
| `doctors.day.money.leave_it` | قفل الطلب | Close it |
| `tts.voice_gender` | الصوت | Voice |
| `tts.voice_gender_info` | صوت ست أو صوت راجل، ونفس النوع في العربي والإنجليزي: الصوت الإنجليزي المناسب بيتختار معاه. الاتنين في تحميل واحد (حوالي 129 ميجا) ومسموح استخدامهم في العيادة. وتقدري برضه تختاري صوت كل لغة تحت. | A woman's or a man's voice, the same in Arabic and English: the matching English voice is chosen with it. Both come in one download (about 129 MB) and are free for use in a clinic. You can still pick each language's voice below. |
| `tts.gender_female` | صوت ست | Female |
| `tts.gender_male` | صوت راجل | Male |
| `tts.gender_mixed` | مختلط (متختار تحت) | Mixed (chosen below) |
| `tts.non_commercial` | الترخيص مش للاستخدام التجاري | licence not for commercial use |
| `tts.test_page.play_as` | شغّلي: {} | Play: {} |
| `desk.call_next` | نادي اللي بعده | Next |
| `desk.called_line` | اتنادى: {} | Called: {} |
| `desk.went_in` | دخل ✓ | Went in ✓ |
| `desk.not_here` | مش موجود ✗ | Not here ✗ |
| `desk.called_toast` | {} اتنادى | {} was called |
| `desk.went_in_toast` | {} دخل عند الدكتور | {} is in the room |
| `desk.not_here_back` | {} هيتنادى تاني بعد {} مرضى | {} will be called again after {} patients |
| `desk.not_here_end` | {} بقى آخر الدور | {} is now at the end of the line |
| `desk.second_miss.title` | {} اتنادى مرتين ومكانش موجود | {} was called twice and was not here |
| `desk.second_miss.end` | حطيه آخر الدور | Put at the end of the line |
| `desk.second_miss.left` | اعتبريه مشي | Mark as left |
| `settings.not_here.title` | لما المريض يتنادى ومايكونش موجود | When a called patient is not here |
| `settings.not_here.intro` | «مش موجود» بيرجّع المريض للدور وينادي اللي بعده. تاني مرة الاستقبال بتختار: آخر الدور ولا مشي. | "Not here" puts the patient back in the line and calls the next one. The second time, reception chooses: end of the line or left. |
| `settings.not_here.label` | ينادى تاني بعد | Call again after |
| `settings.not_here.option` | {} مرضى | {} patients |
| `settings.not_here.save` | حفظ | Save |
| `queue.moves.called` | اتنادى | called |
| `queue.moves.went_in` | دخل | went in |
| `queue.moves.done` | خلص | done |
| `queue.moves.not_here` | مكانش موجود ورجع للدور | not here, back in the line |
| `queue.moves.left` | مشي | left |
| `queue.moves.doctor_changed` | اتنقل لدكتور تاني | moved to another doctor |
| `queue.moves.step_undone` | اترجعت آخر خطوة | last step undone |
| `queue.errors.room_taken` | فيه مريض تاني جوه دلوقتي. رجّعي خطوته الأول. | Someone else is in the room now. Undo their step first. |
| `queue.errors.money_on_visit` | فيه فلوس اتدفعت على الزيارة دي. رجّعيها الأول من فلوس المريض (المدير بيوافق لو محتاج). | Money was paid for this visit. Refund it first from the patient's money (a manager approves when needed). |
| `desk.undo_last.button` | رجّعي آخر خطوة | Undo last step |
| `desk.undo_last.title` | نرجّع آخر خطوة لـ {}؟ | Undo the last step for {}? |
| `desk.undo_last.body` | آخر خطوة: {}. هيرجع: {}. | Last step: {}. Goes back to: {}. |
| `desk.undo_last.confirm` | رجّعي | Undo |
| `desk.undo_last.done` | {} رجع: {} | {} is back: {} |
| `desk.undo_last.step.arrived` | اتسجل وصوله | marked arrived |
| `desk.undo_last.step.called` | اتنادى | called |
| `desk.undo_last.step.went_in` | دخل عند الدكتور | went in |
| `desk.undo_last.step.done` | اتسجل إنه خلص | marked done |
| `desk.undo_last.step.not_here` | مكانش موجود | not here |
| `desk.undo_last.step.left` | اتسجل إنه مشي | marked left |
| `desk.undo_last.step.called_later` | يتنادى بعدين | called again later |
| `desk.undo_last.step.doctor_changed` | اتنقل لدكتور تاني | moved to another doctor |
| `desk.undo_last.back.booked` | محجوز ولسه موصلش | booked, not arrived yet |
| `desk.undo_last.back.waiting` | مستني في نفس مكانه | waiting, in the same place |
| `desk.undo_last.back.called` | اتنادى | called |
| `desk.undo_last.back.in_room` | جوه عند الدكتور | in the room |
| `desk.undo_last.back.done` | خلص | done |
| `desk.undo_last.back.left` | مشي | left |
| `audit.queue_step_undone` | اترجعت خطوة في الدور لـ {} | Queue step undone for {} |
| `desk.past_closed` | اتقفل {} مريض كانوا مفتوحين من أيام فاتت (اللي كان جوه أو اتنادى: اتكشف، واللي كان منتظر: مجاش). | {} patients left open from past days were closed (in or called: seen; waiting: did not come). |
| `shell.search.settings_placeholder` | دوّري في الإعدادات | Search settings |
| `settings.search.no_results` | مفيش إعداد بالاسم ده. جرّبي كلمة تانية. | No setting matches that. Try another word. |
| `permissions.doctors.absence.title` | تسجيل غياب الدكتور | Record doctor absence |
| `permissions.doctors.absence.hint` | تسجيل غياب الدكتور يوم أو كذا يوم أو جزء من اليوم، وتعديله وإنهاؤه | Mark a doctor away for a day, several days or part of a day, change it and end it |
| `sync.reason.doctor_away` | الدكتور غايب في الوقت ده. | The doctor is away at that time. |
| `sync.reason.doctor_starts_late` | الدكتور بيبدأ بعد الوقت ده في اليوم ده. | The doctor starts later than that time on that day. |
| `sync.reason.absence_refused` | الغياب ماتسجلش: فرع مش بتشتغل فيه، أو بداية في الماضي، أو تواريخ مش مظبوطة. | The absence could not be saved: a branch you do not work in, a start in the past, or dates that do not fit. |
| `booking.errors.doctor_away` | {} غايب يوم {}. | {} is away on {}. |
| `booking.errors.doctor_away_next` | {} غايب يوم {}. أقرب يوم شغل: {}. | {} is away on {}. Next working day: {}. |
| `booking.errors.doctor_starts_late` | الدكتور بيبدأ بعد الوقت ده في اليوم ده. | The doctor starts later than that time on that day. |
| `booking.calendar.away_block` | غايب · {} | Away · {} |
| `doctors.day.reason_travel` | سفر | Travel |
| `doctors.day.reason_conference` | مؤتمر | Conference |
| `doctors.day.reason_personal` | ظرف شخصي | Personal |
| `doctors.absence.act.away` | غياب… | Away… |
| `doctors.absence.act.away_hint` | يوم أو كذا يوم أو جزء من اليوم، هنا أو في كل الفروع | A day, several days or part of a day, here or at all branches |
| `doctors.absence.act.list` | الغيابات | Absences |
| `doctors.absence.form.title` | غياب {} | {} away |
| `doctors.absence.form.when` | إمتى | When |
| `doctors.absence.form.one_day` | يوم واحد | One day |
| `doctors.absence.form.several_days` | كذا يوم | Several days |
| `doctors.absence.form.part_day` | جزء من اليوم | Part of a day |
| `doctors.absence.form.day` | اليوم | Day |
| `doctors.absence.form.first_day` | أول يوم | First day |
| `doctors.absence.form.last_day` | آخر يوم | Last day |
| `doctors.absence.form.from_time` | من | From |
| `doctors.absence.form.to_time` | لحد | To |
| `doctors.absence.form.periods` | فترات الدكتور في اليوم ده | The doctor's periods that day |
| `doctors.absence.form.branches` | الفروع | Branches |
| `doctors.absence.form.this_branch` | الفرع ده | This branch |
| `doctors.absence.form.all_branches` | كل فروع الدكتور | All the doctor's branches |
| `doctors.absence.form.pick_branches` | اختيار | Pick |
| `doctors.absence.form.branch_out` | الفروع اللي مش بتشتغلي فيها ماينفعش تتختار؛ اطلبيها من صاحب العيادة. | Branches you do not work in cannot be chosen; ask the owner for them. |
| `doctors.absence.form.reason` | السبب | Reason |
| `doctors.absence.form.note` | ملاحظة | Note |
| `doctors.absence.form.substitute` | البديل المقترح | Default substitute |
| `doctors.absence.form.substitute_hint` | اختياري. بيتقترح الأول وانتي بتقرري لكل مريض. | Optional. Suggested first when deciding for each patient. |
| `doctors.absence.form.substitute_none` | من غير بديل مقترح | No default substitute |
| `doctors.absence.form.save` | حفظ الغياب | Save absence |
| `doctors.absence.problem.in_past` | ماينفعش يبدأ في الماضي. | It cannot start in the past. |
| `doctors.absence.problem.to_before_from` | آخر يوم قبل أول يوم. | The last day is before the first. |
| `doctors.absence.problem.too_long` | 90 يوم بالكتير. الغياب الأطول مكانه في المواعيد. | At most 90 days. A longer absence belongs in the schedule. |
| `doctors.absence.problem.window_on_range` | جزء من اليوم ليوم واحد بس. | Part of a day is for one day only. |
| `doctors.absence.problem.window_order` | اختاري فترة، أو نهاية بعد البداية. | Pick a period, or an end after the start. |
| `doctors.absence.problem.reason_note` | اكتبي ملاحظة لـ «سبب تاني». | Write a note for “Other”. |
| `doctors.absence.problem.substitute_self` | البديل ماينفعش يكون نفس الدكتور. | The substitute cannot be the same doctor. |
| `doctors.absence.affected` | {} مريض متأثرين | {} patients are affected |
| `doctors.absence.none_affected` | مفيش مرضى متأثرين | No patients are affected |
| `doctors.absence.screen.title` | غياب {} | Absence of {} |
| `doctors.absence.screen.range` | من {} لـ {} | {} to {} |
| `doctors.absence.screen.window` | {}، من {} لـ {} | {}, {} to {} |
| `doctors.absence.state.needs` | محتاج قرارات | Decisions needed |
| `doctors.absence.state.all_decided` | كله اتقرر | All decided |
| `doctors.absence.state.ended` | انتهى | Ended |
| `doctors.absence.row.needs` | محتاج قرار | Needs a decision |
| `doctors.absence.row.here_now` | موجود دلوقتي | Here now |
| `doctors.absence.day_count` | {} · {} مريض | {} · {} patients |
| `doctors.absence.row.paid` | دافع {} | Paid {} |
| `doctors.absence.row.number` | رقم {} | No. {} |
| `doctors.absence.row.walk_in` | من غير حجز | Walk-in |
| `doctors.absence.list.none` | مفيش غيابات جاية | No absences ahead |
| `doctors.absence.chip.away` | غايب · {} | Away · {} |
| `doctors.absence.decided.substitute` | بديل: {} | Substitute: {} |
| `doctors.absence.decided.new_time` | ميعاد جديد: {} | New time: {} |
| `doctors.absence.decided.cancel` | اتلغى | Cancelled |
| `doctors.absence.decided.send_home` | روّح | Sent home |
| `doctors.absence.row.told` | المريض عرف | Patient told |
| `doctors.absence.row.old_time_taken` | الميعاد القديم اتحجز | Old time taken |
| `doctors.absence.row.price` | {} ← {} | {} → {} |
| `doctors.absence.row.choose` | اختاري | Choose |
| `doctors.absence.menu.title` | إيه اللي هيحصل مع {}؟ | What happens for {}? |
| `doctors.absence.menu.substitute` | دكتور تاني يكشف في نفس الميعاد | Another doctor sees the patient at the same time |
| `doctors.absence.menu.accept` | موافقة | Accept |
| `doctors.absence.menu.suggested` | مقترح | Suggested |
| `doctors.absence.menu.not_on_shift` | مش في ميعاده | Not on shift |
| `doctors.absence.menu.load` | {} محجوز | {} booked |
| `doctors.absence.menu.no_substitute` | مفيش دكتور بيعمل الخدمة دي في المكان والوقت ده | No doctor offers this service there and then |
| `doctors.absence.menu.new_time` | ميعاد جديد | New time |
| `doctors.absence.menu.another_doctor` | دكتور تاني… | Another doctor… |
| `doctors.absence.menu.no_places` | مفيش مكان فاضي في الأسبوعين الجايين | No free place in the next two weeks |
| `doctors.absence.menu.cancel` | إلغاء الحجز | Cancel the booking |
| `doctors.absence.menu.send_home` | يروّح | Send home |
| `doctors.absence.menu.change` | تغيير الاختيار | Change choice |
| `doctors.absence.menu.pick_doctor` | اختاري دكتور | Pick a doctor |
| `doctors.absence.select.day` | تحديد اليوم | Select day |
| `doctors.absence.select.count` | {} متحدد | {} selected |
| `doctors.absence.select.same_for_all` | نفس الاختيار للكل | Same for all |
| `doctors.absence.select.next_free` | أقرب ميعاد فاضي | Next free time |
| `doctors.absence.result.done` | {} اتعملوا | {} done |
| `doctors.absence.result.some` | {} اتعملوا، {} مينفعش: {} | {} done, {} not possible: {} |
| `doctors.absence.why.no_service` | {} مش بيعمل "{}" | {} does not do "{}" |
| `doctors.absence.why.away` | {} غايب برضه | {} is away too |
| `doctors.absence.why.no_place` | مفيش مكان فاضي | no free place left |
| `doctors.absence.why.walk_in` | مش لمريض موجود دلوقتي | not for a patient here now |
| `doctors.absence.why.not_here` | المريض مش موجود | the patient is not here |
| `doctors.absence.error.already_decided` | المريض ده اتعمله اختيار قبل كده | This patient already has a choice |
| `doctors.absence.error.patient_told` | المريض اتبلّغ خلاص، فالاختيار هيفضل زي ما هو | The patient was already told, so the choice stays |
| `doctors.absence.error.not_reversible` | المريض اللي روّح مينفعش يرجع من هنا | A patient sent home cannot be brought back from here |
| `doctors.covered_for` | {} (بدل {}) | {} (for {}) |
| `doctors.absence.select.substitute` | دكتور بديل… | Substitute… |
| `gallery.covered_for` | مين بيكشف على المريض | Who sees the patient |
| `gallery.own_doctor` | دكتوره | Own doctor |
| `gallery.substitute` | بديل | Substitute |
| `doctors.covering_for` | بدل {} | For {} |
| `tasks.calls.ch_cancelled` | اتلغى: {} مش موجود | Cancelled: {} is away |
| `tasks.calls.ch_substitute` | {} هيكشف بدل {} في نفس المعاد ونفس الرقم | {} sees you instead of {}, same time and number |
| `tasks.calls.ch_starts_later` | {} هيبدأ الساعة {} | {} starts at {} |
| `tasks.calls.ch_moved_doctor` | اتنقل لـ {} مع {} | Moved to {} with {} |
| `tasks.calls.new_price` | السعر الجديد: {} (كان {}). | New price: {} (was {}). |
| `tasks.calls.script` | أهلاً {}، إحنا من العيادة: {} مش موجود يوم {}. {} | Hello {}, this is the clinic: {} is away on {}. {} |
| `tasks.calls.no_answer_n` | مردّش ({}) | No answer ({}) |
| `tasks.calls.could_not_reach` | ماقدرناش نوصله | Could not reach |
| `tasks.calls.wrong_number` | الرقم غلط | Wrong number |
| `tasks.calls.wrong_number_ask` | رقم {} غلط؟ المكالمة هتتقفل وملف المريض هيظهر عليه «مراجعة رقم التليفون». | Is {}'s number wrong? The call ends and the patient's file shows "Check phone". |
| `tasks.calls.wrong_number_yes` | أيوه، الرقم غلط | Yes, wrong number |
| `tasks.calls.whatsapp` | واتساب | WhatsApp |
| `tasks.calls.state_to_call` | محتاج مكالمة | To call |
| `tasks.calls.state_not_needed` | مش محتاج | Not needed |
| `tasks.calls.list_title` | مكالمات غياب {} | Calls about {}'s absence |
| `tasks.calls.list_hint` | صف لكل مريض: الجملة اللي تتقال، وبعدها اللي حصل. أي علامة من أي جهاز بتظهر عند الكل. | One row per patient: read the line, then mark what happened. A mark on any PC counts everywhere. |
| `tasks.calls.list_empty` | مفيش مكالمات لسه: بتظهر أول ما يتحفظ اختيار. | No calls yet: they appear once a choice is saved. |
| `desk.do_now.absence_decide` | {} مريض محتاجين قرار في غياب {} | {} patients need a decision about {}'s absence |
| `desk.do_now.absence_decide_one` | مريض واحد محتاج قرار في غياب {} | 1 patient needs a decision about {}'s absence |
| `desk.do_now.absence_calls` | مكالمة {} مريض بخصوص غياب {} | Call {} patients about {}'s absence |
| `desk.do_now.absence_calls_one` | مكالمة مريض واحد بخصوص غياب {} | Call 1 patient about {}'s absence |
| `settings.patient_msg.title` | رسائل المرضى | Patient messages |
| `settings.patient_msg.intro` | مع رقم واتساب العيادة، كل مكالمة عن تغيير فيها رسالة واتساب جاهزة. بتتفتح في واتساب الجهاز ده، ومفيش حاجة بتتبعت لوحدها. | With the clinic's WhatsApp number, each call about a change offers a ready WhatsApp message. It opens in this PC's WhatsApp; nothing is sent by itself. |
| `settings.patient_msg.label` | رقم واتساب العيادة | Clinic WhatsApp number |
| `settings.patient_msg.hint` | بكود الدولة، مثلاً +201001234567. فاضي: من غير زرار واتساب. | With the country code, for example +201001234567. Empty: no WhatsApp button. |
| `settings.patient_msg.bad` | الرقم لازم يبقى بكود الدولة، مثلاً +201001234567. | Write the number with the country code, for example +201001234567. |
| `settings.patient_msg.save` | حفظ الرقم | Save number |
| `doctors.absence.screen.call_these` | مكالمة المرضى ({}) | Call these patients ({}) |
| `doctors.absence.change.action` | تغيير الأيام | Change dates |
| `doctors.absence.change.title` | تغيير أيام غياب {} | Change the days of Dr {}'s absence |
| `doctors.absence.change.hint` | الأيام اللي هتتشال ترجع عادي ومكالماتها تتقفل «مش محتاجة». والأيام اللي هتتزاد تتقفل زي الباقي. | Days taken off go back to normal and their calls close as "Not needed". Days added are blocked like the others. |
| `doctors.absence.change.save` | احفظي الأيام | Save the days |
| `doctors.absence.change.done` | الأيام اتغيرت: {} مريض متأثرين | Days changed: {} patients affected |
| `doctors.absence.end.action` | إنهاء الغياب | End absence |
| `doctors.absence.end.title` | ننهي غياب {}؟ | End Dr {}'s absence? |
| `doctors.absence.end.body` | كل الأيام من النهارده، في كل الفروع، ترجع عادي. المرضى اللي اتقرر لهم يفضلوا زي ما هم. والمكالمات اللي لسه متعملتش تتقفل «مش محتاجة». | Every day from today, at every branch, goes back to normal. Patients already decided stay as they are. Calls not made yet close as "Not needed". |
| `doctors.absence.end.back` | الدكتور رجع | The doctor is back |
| `doctors.absence.end.cancelled` | الغياب اتلغى | The absence was cancelled |
| `doctors.absence.end.other` | سبب تاني | Other reason |
| `doctors.absence.end.done` | الغياب انتهى | Absence ended |
| `doctors.day.act.back_only` | راجع النهارده بس | Back today only |
| `doctors.day.act.back_only_hint` | النهارده في الفرع ده بس، وباقي الغياب زي ما هو. | Today at this branch. The rest of the absence stays. |
| `doctors.day.act.end_hint` | كل أيام وفروع الغياب مرة واحدة. | Every day and branch of the absence, in one step. |
| `doctors.absence.join.title` | {} غايب أصلًا: {} | Dr {} is already away: {} |
| `doctors.absence.join.body` | نضيف الأيام دي للغياب ده عشان المرضى يبقوا في قايمة واحدة؟ | Add these days to that absence, so the patients are on one list? |
| `doctors.absence.join.yes` | ضيفيها للغياب ده | Add to that absence |
| `doctors.absence.join.no` | سجّليه لوحده | Record separately |
| `doctors.shift.action` | متأخر / هيمشي بدري… | Late / leaves early… |
| `doctors.shift.action_hint` | أي يوم: سجّلي التغيير، شوفي مين اتأثر، وبعدين قرري لهم | Any day: record it, see who is affected, then decide for them |
| `doctors.shift.title` | {}: متأخر أو هيمشي بدري | Dr {}: late or leaving early |
| `doctors.shift.day` | اليوم | Day |
| `doctors.shift.starts` | هيبدأ الساعة | Starts at |
| `doctors.shift.ends` | هيمشي الساعة | Leaves at |
| `doctors.shift.hours` | مواعيده اليوم ده: من {} لـ {} | Scheduled that day: {} to {} |
| `doctors.shift.no_hours` | مفيش مواعيد اليوم ده في الفرع ده | No hours that day at this branch |
| `doctors.shift.hint` | مفيش حاجة بتتحرك لوحدها: حجوزات الميعاد المحدد اللي برّه المواعيد الجديدة بتظهر في قائمة تقرري لها بعد الحفظ. ومرضى الفترة والدور يفضل رقمهم ونبلّغهم بميعاد البداية الجديد. | Nothing moves by itself: fixed-time bookings outside the new hours are listed for you to decide after saving. Period and number patients keep their number and are told the new start. |
| `doctors.shift.bad_time` | اختاري بداية بعد ميعاده أو نهاية قبل آخر ميعاده | Choose a start after the scheduled start, or an end before the scheduled end |
| `doctors.shift.saved` | اتحفظ: {} اتنقلوا، {} محتاجين قرار، {} هنبلّغهم بالبداية الجديدة | Saved: {} moved, {} need a decision, {} to be told the new start |
| `doctors.shift.away` | الدكتور غايب اليوم ده كله | The doctor is away all that day |
| `doctors.shift.screen_title` | {}: متأخر أو هيمشي بدري | Dr {}: late or leaving early |
| `doctors.day.chip.arrives` | جاي الساعة {} | Arrives {} |
| `setup.pages.identity.name` | العيادة | Clinic |
| `setup.pages.identity.question` | العيان بيعرف عيادتك باسم إيه، وبيكلمكم إزاي؟ | What do patients call your clinic, and how do they reach you? |
| `setup.pages.identity.why` | الاسم والتليفون واللوجو بيظهروا على كل إيصال ورسالة من أول يوم. | The name, phone and logo appear on every receipt and message from day one. |
| `setup.pages.identity.info` | اكتبي الاسم اللي العيانين عارفينه، مش الاسم الرسمي للشركة. التليفون هو الرقم اللي العيانين بيتصلوا عليه للحجز. تقدري تغيري كل ده بعدين من الإعدادات. | Use the name patients know, not the company's legal name. The phone is the number patients call to book. You can change all of this later in Settings. |
| `setup.identity.name` | اسم العيادة | Clinic name |
| `setup.identity.name_desc` | زي ما هيظهر على الإيصالات والرسايل. | As it appears on receipts and messages. |
| `setup.identity.name_en` | الاسم بالإنجليزي | Name in English |
| `setup.identity.phone` | تليفون الحجز | Phone patients call |
| `setup.identity.phone_desc` | بيتطبع على الإيصال عشان العيان يتصل يحجز. | Printed on receipts so patients can call to book. |
| `setup.identity.address` | العنوان | Address |
| `setup.identity.whatsapp_same` | واتساب رسايل العيانين هو نفس الرقم | WhatsApp for patient messages is the same number |
| `setup.identity.whatsapp` | واتساب رسايل العيانين | WhatsApp for patient messages |
| `setup.identity.whatsapp_desc` | بكود الدولة، مثلًا +20 10 0000 0000. | With the country code, for example +20 10 0000 0000. |
| `setup.identity.save` | احفظ | Save |
| `setup.identity.saved` | اتحفظ. الإيصالات والرسايل هتستخدمه من دلوقتي. | Saved. Receipts and messages use it now. |
| `setup.identity.logo_none` | لسه مفيش لوجو. الإيصال هيظهر عليه اسم العيادة بس. | No logo yet. Receipts show the clinic name only. |
| `setup.identity.logo_saved` | اللوجو اتحفظ وهيتطبع على كل إيصال. | Logo saved. It prints on every receipt. |
| `setup.identity.logo_choose` | اختار اللوجو | Choose logo |
| `setup.identity.logo_change` | غيّر اللوجو | Change logo |
| `setup.identity.err_name` | اكتب اسم العيادة (من 2 لـ 60 حرف). | Write the clinic name (2 to 60 letters). |
| `setup.identity.err_name_en` | الاسم الإنجليزي لحد 60 حرف. | The English name is up to 60 letters. |
| `setup.identity.err_phone` | اكتب رقم تليفون من 8 لـ 15 رقم. | Write a phone number of 8 to 15 digits. |
| `setup.identity.err_address` | العنوان لحد 200 حرف. | The address is up to 200 letters. |
| `setup.identity.err_whatsapp` | اكتب رقم الواتساب بكود الدولة، يبدأ بـ +. | Write the WhatsApp number with the country code, starting with +. |
| `setup.kind.question` | عيادتك نوعها إيه؟ | What kind of clinic is this? |
| `setup.kind.why` | بنستخدمه عشان نقترح عليكي أنسب إجابات في الصفحات الجاية، وتقدري تغيري أي حاجة. | We use it to suggest the best answers on the next pages. You can change any of them. |
| `setup.kind.info` | الإجابة بتختار الاقتراح بس في الصفحات الجاية: العيان بيدفع إمتى، مين بياخد الفلوس، الدكاترة بيستقبلوا إزاي، مين بيسجل الكشف، وتضيفي مين من الموظفين. عمرها ما بتغير حاجة انتي حفظتيها. | The answer only picks the suggested choice on later pages: when the patient pays, who takes the money, how doctors take patients, who records the visit, and which staff to add. It never changes anything you saved. |
| `setup.kind.solo` | عيادة دكتور واحد | One doctor |
| `setup.kind.solo_desc` | المساعدة بتحجز وتاخد الكشف وتنادي العيان. | An assistant books, takes the fee and calls patients in. |
| `setup.kind.polyclinic` | مجمع عيادات | Polyclinic |
| `setup.kind.polyclinic_desc` | كذا تخصص، استقبال واحد، فرع أو أكتر. | Several specialties, a central reception, one or more branches. |
| `setup.kind.dental` | مركز أسنان | Dental centre |
| `setup.kind.dental_desc` | مواعيد بالساعة، والعيان بيدفع بعد ما الشغل يخلص. | Fixed-time appointments; the patient pays after the work is done. |
| `setup.kind.sessions` | مركز جلسات | Sessions centre |
| `setup.kind.sessions_desc` | علاج طبيعي أو ليزر أو تجميل، جلسات بالأخصائي أو الأوضة. | Physiotherapy, laser or beauty sessions by therapist or room. |
| `setup.kind.with_cashier` | مركز كبير فيه خزنة | Big centre with a cashier |
| `setup.kind.with_cashier_desc` | الاستقبال بيسجل الوصول، والخزنة بتاخد الفلوس. | Reception checks patients in; a separate cashier takes the money. |
| `setup.kind.charity` | مستوصف خيري | Charity clinic |
| `setup.kind.charity_desc` | من غير حجز، بالدور وبرسم بسيط ثابت. | Walk-ins only, a ticket and a small fixed fee. |
| `setup.kind.other` | حاجة تانية | Something else |
| `setup.kind.other_desc` | اقتراحات عامة، وانتي تظبطي كل صفحة. | General suggestions; set each page yourself. |
| `setup.kind.set_for` | متظبط على: {} · تغيير | Set up for: {} · Change |
| `setup.recommended_for` | المقترح لعيادتك | Recommended for your clinic |
| `setup.front.assistant` | المساعدة | your assistant |
| `setup.front.reception` | موظفين الاستقبال | your receptionists |
| `setup.front.reception_cashier` | الاستقبال والخزنة | reception and the cashier |
| `setup.pages.branches.name` | الفروع | Branches |
| `setup.pages.branches.question` | عيادتك شغالة فين؟ | Where does your clinic work? |
| `setup.pages.branches.why` | كل فرع ليه أجهزته ودُرجه ومواعيد دكاترته وأرقام إيصالاته. | Each branch has its own PCs, drawers, doctors' hours and numbers on receipts. |
| `setup.pages.branches.info` | كود الفرع القصير جزء من رقم كل إيصال وتذكرة، فمش بيتغير بعد أول واحد يطلع. عشان تضيفي جهاز لفرع، ادخلي من الجهاز ده واختاري الفرع. | A branch's short code is part of every receipt and ticket number, so it cannot change once one was issued there. To add a PC to a branch, sign in on that PC and choose the branch. |
| `setup.pages.branches.count` | {} فرع شغال | {} branches working |
| `setup.pages.branches.open` | افتح إعدادات الجهاز | Open this PC's settings |
| `setup.missing.identity` | لسه ناقص اسم العيادة والتليفون. | The clinic name and phone are still missing. |
| `setup.missing.branches` | كل فرع شغال محتاج كود قصير. | Every working branch needs a short code. |
| `setup.missing.specialties` | اختار تخصص واحد على الأقل بخدماته. | Choose at least one specialty with its services. |
| `setup.missing.destinations` | {} طريقة دفع لسه محتاجين نعرف فلوسهم بتروح فين. | {} payment methods still need to know where their money goes. |
| `setup.pages.style.name` | طريقة الحجز | Booking style |
| `setup.pages.style.question` | كل دكتور بيستقبل العيانين إزاي؟ | How does each doctor take patients? |
| `setup.pages.style.why` | الحجز والدور وشاشة الانتظار بيمشوا على الاختيار ده. | Booking, the queue and the waiting screen follow this choice. |
| `setup.pages.style.info` | اختاري مرة للعيادة كلها، وبعدين لكل تخصص، وادي الدكتور طريقته لو مختلف. دي نفس إعدادات الإعدادات › قواعد الحجز. | Choose once for the whole clinic, then per specialty, then give a doctor their own style when they differ. These are the same settings as Settings › Booking policies. |
| `setup.style.whole_clinic` | العيادة كلها | The whole clinic |
| `setup.style.no_access` | ده بيظبطه بس اللي معاه صلاحية قواعد الحجز. | Only a member who can change booking rules can set this. |
| `setup.style.period_max` | كام حجز في الفترة الواحدة؟ | How many bookings in one period? |
| `setup.style.period_max_desc` | الحجز بيقف عند الرقم ده إلا لو سمحتي بزيادة. | Booking stops at this number unless you allow extra. |
| `setup.style.period_max_invalid` | اكتب رقم من 1 لـ 200. | Write a number from 1 to 200. |
| `setup.style.doctor_title` | {} بيستقبل العيانين إزاي؟ | How does {} take patients? |
| `setup.style.doctor_own` | {}: {} (طريقته الخاصة) | {}: {} (own style) |
| `setup.style.doctor_follows` | {}: {} | {}: {} |
| `setup.style.change` | تغيير | Change |
| `setup.style.follow_department` | زي التخصص | Same as the specialty |
| `setup.step_of_duration` | خطوة {} من {} · حوالي 20 دقيقة كلهم | Step {} of {} · about 20 minutes in all |
| `setup.step_done_label` | خطوة {}: {}، خلصت | Step {}: {}, done |
| `setup.review.title` | إعداد عيادتك | Your clinic setup |
| `setup.review.subtitle` | كل حاجة متظبطة. غيري أي حاجة من هنا، هي نفسها اللي في الإعدادات. | Everything is set up. Change anything here; it is the same as in Settings. |
| `setup.desk_warning` | لسه محدش غيرك يقدر يشتغل على المكتب. ضيفي {} من صفحة الموظفين. | Nobody but you can work the desk yet. Add {} on the Staff page. |
| `setup.owner_to_finish` | صاحب العيادة يكمّلها | Owner to finish |
| `setup.ready.start_title` | جاهزين لأول عيان | Ready for the first patient |
| `setup.ready.almost_title` | قربنا نخلص | Almost ready |
| `setup.ready.start_body` | جربي عيان وهمي من الحجز للدفع الأول، أو ابدأي بجد على طول. | Try one pretend patient from booking to payment first, or start for real now. |
| `setup.start_for_real` | ابدأ بجد | Start for real |
| `setup.practice.start` | جرّب بعيان وهمي | Practice with a pretend patient |
| `setup.practice.confirm_title` | نجرب على نسخة من الجهاز ده؟ | Practice on a copy of this PC? |
| `setup.practice.confirm_body` | البرنامج هيفتح على نسخة من بيانات الجهاز ده. أي حاجة تعمليها في التجربة مش هتتبعت للعيادة ولا هتتحسب. هتدخلي الرقم السري تاني. | The app restarts on a copy of this PC's data. Nothing you do in practice is sent to the clinic or counted. You will enter your PIN again. |
| `setup.practice.bar` | تجربة · مفيش حاجة هنا حقيقية | Practice · nothing here is real |
| `setup.practice.stop` | وقّف التجربة | Stop practice |
| `setup.migrated.title` | عيادتك شغالة فعلًا | Your clinic already works |
| `setup.migrated.body` | فيها خدمات ودكاترة وحجوزات. نعلّم الإعداد إنه خلص، ولا تفتحيه تراجعي كل صفحة؟ | It has services, doctors and bookings. Mark the setup as finished, or open it to check each page? |
| `setup.migrated.finish` | خلص الإعداد | Mark finished |
| `setup.migrated.open` | افتح الإعداد | Open the setup |
| `setup.needs_internet` | محتاج إنترنت. اللي كتبتيه محفوظ. | Needs the internet. What you typed is kept. |
| `setup.save` | احفظ | Save |
| `setup.cancel` | إلغاء | Cancel |
| `setup_branches.question` | عيادتك بتشتغل فين؟ | Where does your clinic work? |
| `setup_branches.why` | كل فرع ليه كود بيتطبع على الإيصالات والتذاكر، وكل جهاز تابع لفرع واحد. | Each branch has its own code on receipts and tickets, and each PC belongs to one branch. |
| `setup_branches.add_branch` | إضافة فرع | Add branch |
| `setup_branches.edit` | تعديل | Edit |
| `setup_branches.turn_off` | إيقاف | Turn off |
| `setup_branches.turn_on` | تشغيل تاني | Turn on again |
| `setup_branches.off_tag` | متوقف | Turned off |
| `setup_branches.code_line` | الكود {} | Code {} |
| `setup_branches.locked_hint` | الكود اتطبع على إيصالات خلاص، فمينفعش يتغير. | The code is on receipts already, so it cannot change. |
| `setup_branches.no_pc` | مفيش جهاز لسه. سجلي الدخول على جهاز الفرع واختاري الفرع ده. | No PC yet. Sign in on the branch PC and choose this branch. |
| `setup_branches.pc_chip` | {} · {} · {} | {} · {} · {} |
| `setup_branches.seen_now` | آخر ظهور دلوقتي | seen just now |
| `setup_branches.seen_minutes` | آخر ظهور من {} دقيقة | seen {} min ago |
| `setup_branches.seen_hours` | آخر ظهور من {} ساعة | seen {} h ago |
| `setup_branches.seen_days` | آخر ظهور من {} يوم | seen {} days ago |
| `setup_branches.never_seen` | لسه مظهرش | not seen yet |
| `setup_branches.doctors_here` | الدكاترة هنا: {} | Doctors here: {} |
| `setup_branches.single_done` | فرع واحد كفاية للبداية. ضيفي فرع تاني بس لو العيادة بتشتغل في أكتر من مكان. | One branch is enough to start. Add another only if the clinic works in more than one place. |
| `setup_branches.add_title` | فرع جديد | New branch |
| `setup_branches.edit_title` | تعديل الفرع | Edit branch |
| `setup_branches.field_name` | اسم الفرع | Branch name |
| `setup_branches.field_name_hint` | زي ما المرضى يعرفوه، مثلاً «فرع مدينة نصر». | As patients know it, like “Nasr City branch”. |
| `setup_branches.field_code` | الكود | Code |
| `setup_branches.field_code_hint` | من 2 لـ 4 حروف إنجليزي، بيتطبع على الإيصالات والتذاكر. اقترحناه من الاسم. | 2–4 English letters, printed on receipts and tickets. We suggested one from the name. |
| `setup_branches.field_address` | العنوان | Address |
| `setup_branches.field_phone` | تليفون الفرع | Branch phone |
| `setup_branches.optional` | اختياري | Optional |
| `setup_branches.save` | حفظ | Save |
| `setup_branches.close` | إغلاق | Close |
| `setup_branches.needs_internet` | محتاج إنترنت. اللي كتبتيه محفوظ، احفظي تاني لما الجهاز يتوصل. | Needs the internet. What you typed is kept; save again when the PC is online. |
| `setup_branches.offline_hint` | إضافة أو تعديل فرع محتاج إنترنت. | Adding or changing a branch needs the internet. |
| `setup_branches.err_name` | اكتبي اسم للفرع من 2 لـ 60 حرف. | Write a branch name of 2 to 60 letters. |
| `setup_branches.err_code` | الكود من 2 لـ 4 حروف إنجليزي كابيتال، زي MA. | The code is 2 to 4 English capital letters, like MA. |
| `setup_branches.err_phone` | اكتبي رقم من 8 لـ 15 رقم، أو سيبيه فاضي. | Write a phone of 8 to 15 digits, or leave it empty. |
| `setup_branches.err_address` | العنوان ميزيدش عن 200 حرف. | The address can be 200 letters at most. |
| `setup_branches.err_code_taken` | فيه فرع تاني واخد الكود ده. اختاري كود تاني. | Another branch already uses this code. Choose another one. |
| `setup_branches.err_limit` | الترخيص بتاعك بيسمح بـ {} فروع. كلمينا عشان تزودي فروع. | Your licence allows {} branches. Contact us to add more. |
| `setup_branches.err_limit_plain` | الترخيص بتاعك مش بيسمح بفروع أكتر. كلمينا عشان تزودي فروع. | Your licence does not allow more branches. Contact us to add more. |
| `setup_branches.err_last_active` | ده الفرع الوحيد الشغال. العيادة محتاجة فرع واحد على الأقل. | This is the only open branch. The clinic needs at least one. |
| `setup_branches.err_not_permitted` | تغيير الفروع لمسؤول إعدادات العيادة بس. | Only someone who manages the clinic settings can change branches. |
| `setup_branches.err_generic` | الفرع متحفظش. جربي تاني. | The branch could not be saved. Try again. |
| `setup_branches.turn_off_title` | إيقاف {}؟ | Turn off {}? |
| `setup_branches.turn_off_body` | مفيش حاجة هتتمسح. حجوزاته ودكاترته وأجهزته هتفضل زي ما هي، وينفع يشتغل تاني. | Nothing is deleted. Its bookings, doctors and PCs stay as they are, and it can be turned on again. |
| `setup_branches.doctors_still` | {} لسه بيشتغلوا هنا. حجوزاتهم هتفضل زي ما هي. | {} still work here. Their bookings stay as they are. |
| `setup_branches.back` | رجوع | Back |
| `setup_branches.saved` | الفرع اتحفظ. | Branch saved. |
| `setup_branches.turned_off` | الفرع اتوقف. | Branch turned off. |
| `setup_branches.turned_on` | الفرع اشتغل تاني. | Branch turned on again. |
| `setup_branches.load_error` | معرفناش نعرض الفروع. | The branches could not be shown. |
| `setup_branches.retry` | جربي تاني | Try again |
| `setup_branches.pcs_title` | الأجهزة | PCs |
| `setup_branches.name_separator` | ،  | ,  |
| `permissions.role_names.owner` | صاحب العيادة | Owner |
| `permissions.role_names.receptionist` | الاستقبال | Reception |
| `permissions.role_names.room_assistant` | مساعد/ة غرفة الكشف | Room assistant |
| `permissions.role_names.cashier` | خزنة | Cashier |
| `permissions.role_names.branch_manager` | مدير الفرع | Branch manager |
| `permissions.role_names.accountant` | محاسب | Accountant |
| `permissions.role_names.doctor` | دكتور | Doctor |
| `staff.role_lines.owner` | كل حاجة، ومعاها الإعدادات والموظفين. | Everything, including settings and staff. |
| `staff.role_lines.receptionist` | بيحجز، بيسجّل الوصول، وبيحصّل. | Books, checks in, collects. |
| `staff.role_lines.room_assistant` | بيسجّل الوصول، بينادي، وبيسجّل الكشف. من غير فلوس. | Checks in, calls, records the visit. No money. |
| `staff.role_lines.cashier` | بيحصّل وبيقفل الدرج. | Collects and closes the drawer. |
| `staff.role_lines.branch_manager` | كل حاجة في فروعه. | Everything in their branches. |
| `staff.role_lines.accountant` | تقارير الفلوس. | Money reports. |
| `staff.role_lines.recommended` | المقترح | Recommended |
| `staff.slip.title` | اديهم البيانات دي علشان يدخلوا | Give them these to sign in |
| `staff.slip.once` | بتظهر دلوقتي بس. انسخيها أو اطبعي الورقة قبل ما تقفلي. | Shown only now. Copy it or print the slip before you close. |
| `staff.slip.copy` | نسخ | Copy |
| `staff.slip.copied` | اتنسخ. | Copied. |
| `staff.slip.print` | طباعة الورقة | Print slip |
| `staff.slip.print_failed` | الورقة ما اتطبعتش. انسخي البيانات بدالها. | The slip could not be printed. Copy the details instead. |
| `staff.slip.done` | تمام | Done |
| `staff.slip.heading` | بيانات الدخول | Your sign-in |
| `staff.slip.first_sign_in` | عند أول دخول: اختيار باسورد ورقم PIN خاصين. | Choose your own password and PIN at first sign-in. |
| `staff.setup.question` | مين بيشتغل في {}؟ | Who works at {}? |
| `staff.setup.review_title` | فريق العيادة | Your team |
| `staff.setup.suggest` | لعيادة زي عيادتك بنقترح | For a clinic like yours we suggest |
| `staff.setup.suggest_count` | اتضاف {} من {} | {} of {} added |
| `staff.setup.add` | إضافة | Add |
| `staff.setup.add_other` | إضافة حد تاني | Add someone else |
| `staff.setup.no_members` | لسه مفيش حد اتضاف. | Nobody added yet. |
| `staff.ready.yes` | جاهز | Ready |
| `staff.ready.not_yet` | لسه ما دخلش | Not signed in yet |
| `staff.ready.unknown` | لسه ما اتراجعش | Not checked yet |
| `staff.ready.last_checked` | آخر مراجعة {} | Last checked {} |
| `staff.ready.needs_internet` | معرفة مين دخل محتاجة إنترنت. | Checking who has signed in needs the internet. |
| `staff.setup.desk_warning` | مفيش حد غيرك يقدر يشتغل على المكتب. | Nobody but you can work the desk. |
| `money_settings.dest.label` | الفلوس دي بتروح فين؟ | Where does this money go? |
| `money_settings.dest.help` | فلوس الكارت، إنستاباي، المحفظة والتحويل مش بتدخل الدرج. اختاري الحساب اللي بتنزل فيه، علشان تظهر في مجاميع الحسابات ويوم الخزنة يعدّ الكاش بس. | Card, InstaPay, wallet and transfer money never goes into the drawer. Choose the account it lands in, so the account totals show it and the cash day counts only cash. |
| `money_settings.dest.none` | لسه ما اتحددش | Not chosen yet |
| `money_settings.dest.add` | + ضيفي حساب | + Add account |
| `money_settings.dest.recommended` | المقترح: {} | Recommended: {} |
| `money_settings.dest.cash_line` | الكاش بيروح درج الجهاز اللي استلمه. كل جهاز ليه يومه. | Cash goes to the drawer of the PC that takes it. Each PC has its own day. |
| `money_settings.page.methods_question` | المرضى بيدفعوا لك إزاي؟ | How do patients pay you? |
| `money_settings.page.methods_desc` | علّمي على الطرق اللي العيادة بتاخد بيها فلوس. الكاش شغال دايمًا. تقدري تغيري ده في أي وقت من الإعدادات › الحسابات والإيصالات. | Tick the ways your clinic takes money. Cash is always on. You can change this any time in Settings › Money and receipts. |
| `money_settings.page.add_another` | ضيفي طريقة تانية | Add another |
| `money_settings.page.cash_always_on` | شغال دايمًا | Always on |
| `money_settings.page.fee_due_question` | المريض بيدفع إمتى؟ | When does the patient pay? |
| `money_settings.page.fee_due_desc` | أول ما يوصل: الاستقبال بياخد الكشف وقت تسجيل الوصول. بعد الزيارة: الكشف بيتاخد لما الزيارة تتسجل. | On arrival: reception takes the fee when the patient checks in. After the visit: the fee is taken when the visit is recorded. |
| `money_settings.page.fee_recommended` | {} (المقترح) | {} (recommended) |
| `money_settings.accounts.title` | فلوس الحسابات النهارده | Money in the accounts today |
| `money_settings.accounts.desc` | فلوس الكارت، إنستاباي، المحفظة والتحويل، حسب الحساب اللي راحت له. الكاش في يوم خزنة كل جهاز. | Card, InstaPay, wallet and transfer money, by the account it went to. Cash is in each PC's cash day. |
| `money_settings.accounts.empty` | مفيش فلوس راحت لأي حساب النهارده. | No money went to an account today. |
| `money_settings.accounts.refresh` | تحديث | Refresh |
| `money_settings.review.account_mismatch` | راحت لحساب غير حساب طريقة الدفع دي | Went to an account that is not this method's account |
| `catalog.validation.price_positive` | السعر لازم يكون أكبر من صفر. | The price must be more than zero. |
| `catalog.bulk.set_all` | سعر واحد للكل… | Set all to… |
| `catalog.bulk.by_percent` | زيادة / تخفيض بنسبة % | Raise / lower by % |
| `catalog.bulk.new_price` | السعر الجديد للكل | New price for all |
| `catalog.info.bulk_set_all` | كل خدمة في المجموعة دي هتاخد السعر ده، حتى اللي مالهاش سعر. هتشوفي السعر القديم والجديد قبل ما يتحفظ أي حاجة. | Every service in this group gets this price, including the ones without a price. You see the old and new prices before anything is saved. |
| `catalog.bulk.skip_same` | نفس السعر | same price |
| `catalog.bulk.preview` | السعر القديم ← السعر الجديد | Old price → new price |
| `catalog.exceptions.title` | أسعار {} | Prices of {} |
| `catalog.exceptions.order` | سعر الدكتور الخاص بيتطبق الأول، بعده سعر الفرع، وبعدين سعر العيادة. | The doctor's own price comes first, then the branch price, then the clinic price. |
| `catalog.exceptions.branch_wins` | بيتطبق في الفرع ده، إلا لو الدكتور ليه سعر خاص. | Used in this branch, unless the doctor has an own price. |
| `catalog.exceptions.add_branch` | سعر لفرع | Branch price |
| `catalog.info.exceptions_doctor` | سعر الدكتور الخاص بيتطبق في كل الفروع، وبيتقدم على سعر الفرع وسعر العيادة. | A doctor's own price is used in every branch and wins over the branch and clinic prices. |
| `catalog.exceptions.doctor_wins` | بيتطبق للدكتور ده في كل الفروع. | Used for this doctor in every branch. |
| `catalog.exceptions.add_doctor` | سعر لدكتور | Doctor price |
| `catalog.prices.unpriced` | {} من غير سعر | {} without a price |
| `catalog.prices.exceptions` | استثناءات ({}) | Exceptions ({}) |
| `catalog.prices.empty_title` | مفيش خدمات لسه | No services yet |
| `catalog.prices.empty_body` | علّمي على تخصصاتك الأول، وخدماتها هتظهر هنا عشان تحطي أسعارها. | Tick your specialties first; their services come here to be priced. |
| `catalog.prices.all_set` | كل الخدمات ({}) ليها سعر | All {} services have a price |
| `catalog.try_again` | جرّبي تاني | Try again |
| `catalog.specialties.counts` | {} خدمة · {} تشخيص | {} services · {} diagnoses |
| `catalog.specialties.review_title` | اللي اتضاف مع تخصصاتك | What came with your specialties |
| `catalog.specialties.review_hint` | شيلي العلامة من اللي مش بتقدميه، غيّري أي اسم، أو أضيفي بنفسك. مفيش حاجة بتتمسح. | Untick what you don't offer, rename anything, or add your own. Nothing is deleted. |
| `catalog.specialties.tab_services` | الخدمات | Services |
| `catalog.specialties.tab_diagnoses` | التشخيصات | Diagnoses |
| `catalog.specialties.group_services` | {} من {} خدمة شغّالة | {} of {} services in use |
| `catalog.specialties.group_diagnoses` | {} من {} تشخيص شغّال | {} of {} diagnoses in use |
| `catalog.specialties.rename` | تغيير الاسم | Rename |
| `catalog.specialties.group_empty` | مفيش حاجة هنا لسه. | Nothing here yet. |
| `catalog.specialties.add_service` | إضافة خدمة | Add a service |
| `catalog.specialties.add_diagnosis` | إضافة تشخيص | Add a diagnosis |
| `catalog.specialties.add_diagnosis_title` | تشخيص جديد في {} | New diagnosis in {} |
| `catalog.specialties.added` | اتضافت {} خدمة و{} تشخيص. | {} services and {} diagnoses added. |
| `catalog.specialties.turned_on` | رجع {} عنصر للشغل. | {} items are in use again. |
| `catalog.specialties.used_one` | «{}» اتستخدم في {} زيارة، فاتقفل ومتمسحش. | {} was used in {} visits. It is turned off, not deleted. |
| `catalog.specialties.used_many` | {} عنصر اتستخدموا قبل كده، فاتقفلوا ومتمسحوش. | {} items were used before. They are turned off, not deleted. |
| `catalog.specialties.turned_off` | اتقفل {} عنصر مش مستخدم. | {} unused items turned off. |
| `catalog.specialties.kept_for_doctors` | {} فاضل شغّال: فيه {} دكتور بيشتغلوا فيه. | {} stays on: {} doctors work in it. |
| `catalog.specialties.nothing_new` | مفيش جديد: كله موجود قبل كده. | Nothing new: it was all there already. |
| `catalog.specialties.other_title` | تخصص تاني | Another specialty |
| `catalog.specialties.other_help` | اكتبي اسم التخصص زي ما المرضى عارفينه، مثلًا تغذية علاجية. | Type the specialty's name as patients know it, for example Nutrition. |
| `catalog.specialties.summary` | {} تخصص · {} خدمة · {} تشخيص | {} specialties · {} services · {} diagnoses |
| `catalog.specialties.pick` | علّمي على كل تخصص في العيادة، وخدماته وتشخيصاته الشائعة هتتضاف معاه. | Tick each specialty the clinic has. Its common services and diagnoses come with it. |
| `audit.branch_added` | ضاف فرع {} | Added branch {} |
| `audit.branch_changed` | غيّر بيانات فرع {} | Changed branch {} |
| `audit.branch_turned_off` | قفل فرع {} | Turned off branch {} |
| `audit.payment_destination_changed` | غيّر الحساب اللي بتروح له مدفوعات {} | Changed where {} payments go |
| `setup.practice.receipt` | تجربة — مش إيصال | Practice — not a receipt |
| `setup.practice.not_syncing` | تجربة · مش بيتبعت | Practice · not syncing |
| `guide.panel.title` | الخطوات الجاية | Next steps |
| `guide.panel.empty` | مفيش حاجة دلوقتي | Nothing to do now |
| `guide.panel.progress` | {} من {} | {} of {} |
| `guide.panel.skip` | فوّت | Skip |
| `guide.panel.mark_done` | تم | Done |
| `guide.panel.more` | +{} كمان | +{} more |
| `guide.panel.show_all` | اعرض الكل | Show all |
| `guide.panel.ask_role` | ده محتاج حد معاه صلاحية «{}» | Only someone with "{}" can do this |
| `guide.panel.waiting_group` | {} عيان مستنيين كتير | {} patients waiting too long |
| `guide.panel.card_closed` | الكارت اتقفل: {} مبقاش مستني | Card closed: {} is no longer waiting |
| `guide.panel.sent_to_cashier` | اتبعت للخزنة | Sent to the cashier |
| `guide.panel.send_toast` | قولي لـ{} يدفع في الخزنة. | Ask {} to pay at the cashier. |
| `guide.help.title` | المساعدة: اشرح كل خطوة | Help: explain each step |
| `guide.help.off_note` | المساعدة اتقفلت. تقدري تفتحيها تاني في أي وقت من لوحتك. | Help is now off. You can turn it on any time from your panel. |
| `guide.help.keep_on` | خليها شغالة | Keep it on |
| `guide.help.ok` | تمام | OK |
| `guide.flows.practice.title` | تجربة بعيان وهمي | Practice with a pretend patient |
| `guide.flows.practice.desc` | ست خطوات من الحجز للدفع وقت التجربة. | Six steps from booking to payment while practising. |
| `guide.flows.day_start.title` | أول اليوم | Start of day |
| `guide.flows.day_start.desc` | افتحي يوم الخزنة واعدّي الدرج، وبعدين مكالمات امبارح. | Open the cash day, count the drawer, then yesterday's calls. |
| `guide.flows.shift_takeover.title` | استلام الشيفت | Taking over the shift |
| `guide.flows.shift_takeover.desc` | لما شيفت بالليل يستلم درج اتفتح الصبح. | When the evening shift takes over a drawer opened in the morning. |
| `guide.flows.patient_arrived.title` | {} وصل · {} · رقم {} | {} arrived · {} · No. {} |
| `guide.flows.patient_arrived.desc` | من وصول العيان لحد ما يدخل الطابور والكشف يتدفع. | From arrival until the patient is in the queue and the fee is taken. |
| `guide.flows.patient_left.title` | {} خرج من عند {} | {} left {} |
| `guide.flows.patient_left.desc` | بعد الدكتور: الكشف، وباقي الفلوس، والزيارة الجاية. | After the doctor: the visit, the rest of the money, and the next visit. |
| `guide.flows.doctor_absent.title` | {} مش موجود | {} is not available |
| `guide.flows.doctor_absent.desc` | قرار لكل عيان حاجز، وبعدين مكالمة لكل واحد. | A decision for each booked patient, then a call to each. |
| `guide.flows.day_end.title` | آخر اليوم | End of day |
| `guide.flows.day_end.desc` | بيظهر قبل ميعاد القفل: مين لسه مستني، والكشوفات اللي ما اتدفعتش، والعد والقفل. | Shown before closing time: who is still waiting, unpaid visits, count and close. |
| `guide.flows.doctor_late.title` | {} لسه ما وصلش | {} has not arrived |
| `guide.flows.doctor_late.desc` | دكتور فترته بدأت ومحدش اتنادى والدكتور مش جوه. | A doctor whose period started with nobody called and the doctor not in. |
| `guide.flows.sync_set_aside.title` | تغييرات اتركنت | Changes set aside |
| `guide.flows.sync_set_aside.desc` | تغييرات العيادة ما قبلتهاش ومستنية قرار. | Changes the clinic did not take, waiting for a decision. |
| `guide.flows.pc_offline.title` | الجهاز ده من غير نت | This PC is offline |
| `guide.flows.pc_offline.desc` | بينبّه لما الجهاز ما يوصلش للعيادة كام ساعة. | Warns when this PC has not reached the clinic for some hours. |
| `guide.flows.licence_ending.title` | الترخيص قرّب يخلص | Licence ending soon |
| `guide.flows.licence_ending.desc` | قبل الترخيص ما يخلص بأسبوع، للي بيتابعه. | A week before the licence ends, for whoever manages it. |
| `guide.steps.practice_register` | سجّل العيان الوهمي | Register the pretend patient |
| `guide.steps.practice_book` | احجزله مع أي دكتور | Book them with any doctor |
| `guide.steps.practice_check_in` | سجّل وصوله | Check them in |
| `guide.steps.practice_call` | نادي عليه | Call them in |
| `guide.steps.practice_visit` | سجّل الكشف | Record the visit |
| `guide.steps.practice_collect` | حصّل واطبع الإيصال | Collect and print the receipt |
| `guide.steps.practice_start_real` | ابدأ بجد | Start for real |
| `guide.steps.open_day` | افتح يوم الخزنة | Open the cash day |
| `guide.steps.count_open` | اعدّ الدرج | Count the drawer |
| `guide.steps.calls_waiting` | {} مكالمات فاضلة من قبل | {} calls left from before |
| `guide.steps.count_with` | اعدّوا الدرج مع {} قبل الاستلام | Count the drawer with {} before you take over |
| `guide.steps.confirm_phone` | اتأكد من رقم التليفون | Confirm the phone number |
| `guide.steps.complete_profile` | كمّل بيانات العيان | Complete the profile |
| `guide.steps.collect_fee` | حصّل الكشف {} | Collect the {} fee |
| `guide.steps.send_to_cashier` | ابعته للخزنة ({}) | Send to the cashier ({}) |
| `guide.steps.queue_position` | رقم {} عند {} | Number {} for {} |
| `guide.steps.record_visit` | اكتب اللي الدكتور كتبه | Enter what the doctor wrote |
| `guide.steps.collect_rest` | حصّل الباقي ({}) | Collect the rest ({}) |
| `guide.steps.book_next` | احجز الاستشارة | Book the follow-up visit |
| `guide.steps.decide_each` | قرار لكل عيان (فاضل {}) | Decide for each patient ({} left) |
| `guide.steps.call_each` | كلّم العيانين دول (فاضل {}) | Call these patients ({} left) |
| `guide.steps.patients_waiting` | {} عيان لسه مستنيين | {} patients still waiting |
| `guide.steps.visits_not_collected` | {} كشف ما اتحصّلش | {} visits not collected |
| `guide.steps.count_close` | اعدّ الدرج | Count the drawer |
| `guide.steps.close_day` | اقفل اليوم | Close the day |
| `guide.steps.call_doctor` | كلّم {}: متأخر {} دقيقة | Call {}: {} minutes late |
| `guide.steps.open_sync_issues` | {} تغيير محتاجين قرار | {} changes need a decision |
| `guide.steps.check_internet` | مفيش نت من {} ساعات: شوف الاتصال | No internet for {} hours: check the connection |
| `guide.steps.renew_licence` | الترخيص هيخلص بعد {} يوم | The licence ends in {} days |
| `guide.hints.practice_register` | دوسي عيان جديد واكتبي أي اسم، مثلًا «عيان تجربة». | Press New patient and write any name, for example "Practice patient". |
| `guide.hints.practice_book` | اختاري دكتور وميعاد واحفظي. | Choose a doctor and a time, then save. |
| `guide.hints.practice_check_in` | من المكتب، دوسي وصل على الحجز. | On the desk, press Arrived on their booking. |
| `guide.hints.practice_call` | دوسي اللي عليه الدور. الشاشة والصوت هينادوا عليه. | Press Next in. The waiting screen and the voice call them. |
| `guide.hints.practice_visit` | اكتبي الدكتور عمل إيه واحفظي. | Write what the doctor did and save. |
| `guide.hints.practice_collect` | الإيصال مكتوب عليه «تجربة». | The receipt says "Practice" on it. |
| `guide.hints.practice_start_real` | نسخة التجربة هتتمسح والعيادة تبدأ. | The practice copy is thrown away and the clinic starts. |
| `guide.hints.open_day` | مفيش فلوس تتاخد قبل ما يوم الخزنة يتفتح على الجهاز ده. | Nothing is taken until the cash day is open on this PC. |
| `guide.hints.count_open` | اعدّي الفلوس اللي في الدرج دلوقتي، قبل أول عيان يدفع. | Count the cash in the drawer now, before the first patient pays. |
| `guide.hints.calls_waiting` | عيانين العيادة لسه لازم تكلّمهم. | Patients the clinic still has to phone. |
| `guide.hints.count_with` | اعدّوا سوا عشان كل شيفت يبقى مسؤول عن فلوسه. | Count together so each shift answers for its own money. |
| `guide.hints.confirm_phone` | اسألي العيان يقول رقمه: الرقم الصح يعني التذكير يوصله. | Ask the patient to say their number: a right number means the reminder reaches them. |
| `guide.hints.complete_profile` | اتحجزله بالاسم والتليفون بس، كمّلي الباقي دلوقتي. | They were booked with a name and phone only; add what is missing now. |
| `guide.hints.collect_fee` | الكشف هو اللي العيان بيدفعه قبل الدكتور. عيادتك بتاخده عند الوصول. | The fee is what the patient pays before seeing the doctor. Your clinic takes it on arrival. |
| `guide.hints.send_to_cashier` | في عيادتك الخزنة هي اللي بتحصّل، وجهاز الخزنة بيظهر المبلغ. | In your clinic the cashier takes the money; the cashier's PC shows the amount. |
| `guide.hints.queue_position` | قولي للعيان رقمه. شاشة الانتظار هتنادي عليه. | Tell the patient their number. The waiting screen calls it. |
| `guide.hints.record_visit` | انقلي الخدمات من ورقة الدكتور عشان الحساب يطلع صح. | Copy the services from the doctor's slip so the bill is right. |
| `guide.hints.collect_rest` | تمن الكشف بعد اللي اتدفع قبل كده. | What the visit cost after the fee already paid. |
| `guide.hints.book_next` | الدكتور ده بيدي استشارة، احجزيها قبل العيان ما يمشي. | This doctor gives a follow-up visit; book it before the patient leaves. |
| `guide.hints.decide_each` | تأجيل، أو دكتور تاني، أو إلغاء: اختيار لكل عيان. | Move, give another doctor, or cancel: one choice per patient. |
| `guide.hints.call_each` | بلّغي كل عيان إيه اللي اتغير قبل ما ييجي. | Tell each patient what changed before they come. |
| `guide.hints.patients_waiting` | أجّليهم لبكرة أو علّمي إنهم ما اتكشفوش، قبل القفل. | Move them to tomorrow, or mark them not seen, before closing. |
| `guide.hints.visits_not_collected` | عيانين مشيوا وعليهم فلوس. هيظهروا تاني بكرة الصبح. | Patients who left owing money. They show again tomorrow morning. |
| `guide.hints.count_close` | اعدّي الفلوس اللي في الدرج، والبرنامج بيقولك المفروض يبقى فيه كام. | Count the cash in the drawer; the app shows what it should hold. |
| `guide.hints.close_day` | القفل بيكتب تقرير اليوم، وأي دفع متأخر بيروح لليوم اللي بعده. | Closing writes the day's report. Late payments go to the next day. |
| `guide.hints.call_doctor` | فيه عيانين مستنيين، كلّمي الدكتور وعلّمي إنه وصل لما ييجي. | Patients are waiting; call the doctor, then mark them in when they arrive. |
| `guide.hints.open_sync_issues` | العيادة ما قبلتش التغييرات دي، وكل واحد بيوريكي الاختيارات. | The clinic did not take these changes; each one shows the choices. |
| `guide.hints.check_internet` | الشغل ماشي من غير نت، وهيتبعت لما النت يرجع. | Work goes on offline; it is sent when the internet is back. |
| `guide.hints.renew_licence` | بعد ما يخلص العيادة تقدر تقرا وتطبع وتصدّر بس. | After it ends the clinic can only read, print and export. |
| `guide.hints.att_doctor_ready` | الدكتور داس جاهز: دخّلي اللي بعده. | The doctor pressed Ready: call the next patient in. |
| `guide.hints.att_room_empty` | مفيش حد جوه عند الدكتور وفيه عيانين مستنيين. | Nobody is with the doctor and patients are waiting. |
| `guide.hints.att_to_pay` | الكشف خلص ولسه فيه فلوس. | The visit is over and money is still owed. |
| `guide.hints.att_long_wait` | استنى أكتر من المسموح، بصّي على الطابور. | Waited longer than the clinic allows; check the queue. |
| `guide.hints.att_late_arrival` | ميعاده عدّى وما وصلش، كلّميه. | Their booked time passed and they have not arrived; call them. |
| `guide.hints.att_complete_on_arrival` | اتحجز بالاسم والتليفون بس، كمّلي بياناته. | Booked with a name and phone only; complete the profile now. |
| `guide.hints.att_conflict_open` | جهازين حجزوا نفس المكان من غير نت، اختاري مين ياخده. | Two PCs booked the same place while offline; choose who keeps it. |
| `guide.hints.att_approval_pending` | فيه حد مستني موافقة. | Someone is waiting for an approval. |
| `guide.hints.att_finish_refund` | المدير وافق على رد فلوس، رجّعيها دلوقتي. | A manager approved giving money back; give it now. |
| `guide.hints.att_collect_difference` | المدير وافق على أخد الفرق، خديه دلوقتي. | A manager approved taking the difference; take it now. |
| `guide.hints.att_absence_decide` | دكتور مش موجود، وكل عيان حاجز محتاج قرار. | A doctor is not available; each booked patient needs a choice. |
| `guide.hints.att_absence_calls` | بلّغي كل عيان إيه اللي اتغير. | Tell each patient what changed. |
| `guide.hints.att_change_call` | حجز اتغير، بلّغي العيان. | A booking changed; tell the patient. |
| `guide.hints.att_reminder_call` | مكالمة تذكير العيادة طلبتها. | A reminder call the clinic asked for. |
| `guide.hints.att_task` | مهمة متكلّفة بيها إنتي أو دورك. | A task given to you or your role. |
| `guide.hints.att_confirm_tomorrow` | حجز بكرة لسه ما اتأكدش، والمكالمة بتقلل الغياب. | Tomorrow's booking is not confirmed yet; a call cuts no-shows. |
| `guide.hints.att_cash_not_opened` | فيه كشف مستحق والدرج مقفول. | A fee is due but the drawer is closed. |
| `guide.close.waiting_title` | {} عيان لسه مستنيين | {} patients are still waiting |
| `guide.close.waiting_body` | أجّليهم ليوم تاني أو علّمي إنهم ما اتكشفوش من الطابور، أو اقفلي اليوم برضه. مفيش حاجة هتضيع. | Move them to another day or mark them not seen from the queue, or close the day anyway. Nothing is lost. |
| `guide.close.open_queue` | افتح الطابور | Open the queue |
| `guide.close.anyway` | اقفل برضه | Close anyway |
| `guide.close.cancel` | إلغاء | Cancel |
| `guide.settings.title` | الخطوات المرشدة | Guided steps |
| `guide.settings.home_desc` | الخطوات اللي بتظهر للاستقبال، وإمتى التنبيهات تظهر. | Which steps the desk is shown, and when warnings appear. |
| `guide.settings.intro` | اقفلي اللي عيادتك مش بتعمله. الخطوات الإجبارية بتفضل شغالة. | Turn off what your clinic does not do. Required steps stay on. |
| `guide.settings.flows` | الكروت على الاستقبال | Cards on the desk |
| `guide.settings.flows_help` | كل كارت بيمشّي الاستقبال في شغلانة واحدة. الكارت أو الخطوة المقفولة بتختفي من كل الأجهزة بعد المزامنة. | Each card guides the desk through one job. A card or step turned off is hidden on every PC after sync. |
| `guide.settings.flow_on` | إظهار الكارت ده | Show this card |
| `guide.settings.always_on` | شغالة دايمًا: {} | Always on: {} |
| `guide.settings.card_always_on` | الكارت ده بيظهر دايمًا. | This card is always shown. |
| `guide.settings.reason_money` | الفلوس لازم تتحصّل دايمًا | money must always be taken |
| `guide.settings.reason_open` | يوم الخزنة لازم يتفتح | the cash day must be opened |
| `guide.settings.reason_close` | اليوم لازم يتقفل | the day must be closed |
| `guide.settings.reason_absence` | كل عيان لازم يعرف | every patient must be told |
| `guide.settings.names.patient_arrived` | العيان وصل | Patient arrived |
| `guide.settings.names.patient_left` | العيان خرج | Patient left |
| `guide.settings.names.doctor_absent` | الدكتور مش موجود | Doctor not available |
| `guide.settings.names.doctor_late` | الدكتور متأخر | Doctor late |
| `guide.settings.numbers` | المواعيد والتنبيهات | Times and warnings |
| `guide.settings.numbers_help` | إمتى الاستقبال يتنبّه لانتظار طويل، أو آخر اليوم، أو جهاز من غير نت، أو دكتور متأخر. | When the desk is told about a long wait, the end of the day, a PC offline or a doctor late. |
| `guide.settings.range_min` | من {} لـ {} دقيقة. | From {} to {} minutes. |
| `guide.settings.range_h` | من {} لـ {} ساعة. | From {} to {} hours. |
| `guide.settings.long_wait` | انتظار طويل (بالدقايق) | Long wait (minutes) |
| `guide.settings.long_wait_desc` | العيان اللي يستنى أكتر من كده بيتعلّم عليه. فاضي: إعداد كل دكتور. | A patient waiting longer is flagged. Empty: each doctor's own setting. |
| `guide.settings.close_warn` | تنبيه آخر اليوم (دقايق قبل القفل) | End of day warning (minutes before closing) |
| `guide.settings.close_warn_desc` | إمتى كارت آخر اليوم يظهر. | When the End of day card appears. |
| `guide.settings.close_at` | ميعاد القفل | Closing time |
| `guide.settings.close_at_desc` | اختياري. فاضي: من مواعيد الدكاترة. | Optional. Empty: from the doctors' hours. |
| `guide.settings.offline_warn` | تنبيه قطع النت (بالساعات) | Offline warning (hours) |
| `guide.settings.offline_warn_desc` | عدد الساعات من غير اتصال بالعيادة قبل ما الجهاز ينبّه. | Hours without reaching the clinic before a PC warns. |
| `guide.settings.doctor_late` | تأخير الدكتور (بالدقايق) | Doctor late (minutes) |
| `guide.settings.doctor_late_desc` | الدقايق بعد بداية الفترة قبل ما الدكتور يتحسب متأخر. | Minutes after a period starts before a doctor counts as late. |
| `guide.settings.invalid` | اكتبي رقم في المدى المكتوب. | Enter a number in the range shown. |
| `guide.settings.preview` | شكل الكارت | Preview |
| `guide.settings.preview_desc` | كارت وصول العيان للعيادة دي، بعيان وهمي. | The Patient arrived card for this clinic, with a pretend patient. |
| `guide.settings.preview_none` | مفيش خطوات هتظهر. | No steps would show. |
| `guide.settings.sample_patient` | أحمد | Ahmed |
| `guide.settings.sample_doctor` | د. هاني | Dr Hany |
| `guide.settings.sample_colleague` | منى | Mona |
| `guide.settings.sample_amount` | 300 جنيه | 300 EGP |
| `guide.settings.offline` | محتاج نت. اللي غيرتيه محفوظ. | Needs the internet. What you changed is kept. |
| `guide.settings.read_only` | اللي يقدر يغيّر إعدادات العيادة بس هو اللي يعدّل الصفحة دي. | Only someone who can change clinic settings can edit this page. |
| `guide.settings.saved` | الخطوات المرشدة اتحفظت | Guided steps saved |
| `licence.read_only.save_reason` | العيادة للقراءة بس، فمفيش حفظ دلوقتي. | The clinic is read-only, so nothing can be saved. |
| `cash.help.days` | كل يومية خزنة: اللي دخل واللي خرج والعدّ وقت القفل. | Every cash day: what came in, what went out, and the count at closing. |
| `cash.help.count` | عدد الورق أو الفكة من الفئة دي في الدرج. مثال: 3 ورقات فئة 100. | How many notes or coins of this value are in the drawer. Example: 3 notes of 100. |
| `cash.help.reason` | ليه العدّ مختلف عن اللي اتساب في آخر قفل. مثال: 20 اتاخدوا فكة. | Why the count is not what was left at the last closing. Example: 20 taken for change. |
| `cash.help.open_reason_missing` | اكتبي سبب الفرق علشان تفتحي اليومية. | Write why the count differs to open the day. |
| `cash.help.transfer_note` | كلمتين عن سبب نقل الفلوس. مثال: دفع فاتورة الكهربا. | A few words on why the money moved. Example: Paid the electricity bill. |
| `cash.help.transfer_pick_to` | اختاري الفلوس رايحة فين. | Choose where the money goes. |
| `cash.help.transfer_amount` | اكتبي المبلغ اللي هيتنقل. | Enter the amount to move. |
| `cash.help.transfer_no_day` | افتحي يومية الخزنة الأول. | Open the cash day first. |
| `patients.help.name` | اسم المريض كامل زي البطاقة، علشان ملفه يتلاقى بسهولة. مثال: أحمد محمد علي. | The patient's full name as on their ID, so the file is easy to find. Example: Ahmed Mohamed Ali. |
| `desk.help.call_note` | اللي اتقال في المكالمة، علشان اللي يتصل بعد كده يعرف. مثال: هييجي يوم الحد. | What was said on the call, for whoever calls next. Example: Will come on Sunday. |
| `booking.help.calendar` | حجوزات كل دكتور باليوم. دوسي على ميعاد فاضي علشان تحجزيه. | Each doctor's bookings by day. Click a free time to book it. |
| `booking.help.pick_time` | اختاري ميعاد جديد علشان تحفظي. | Pick a new time to save. |
| `booking.help.notes` | أي حاجة الاستقبال لازم يعرفها يوم الميعاد. مثال: جاي مع والدته. | Anything the desk should know on the day. Example: Coming with his mother. |
| `booking.help.patient_search` | اكتبي اسم المريض أو تليفونه أو رقم ملفه علشان تلاقيه. | Type the patient's name, phone or file number to find them. |
| `booking.help.extra_other` | قولي في كلمتين ليه الحجز ده زيادة. مثال: ألم شديد. | Say in a few words why this booking is extra. Example: Severe pain. |
| `booking.help.extra_pick_reason` | اختاري سبب علشان تحفظي. | Choose a reason to save. |
| `booking.help.extra_write_reason` | اكتبي السبب علشان تحفظي. | Write the reason to save. |
| `booking.help.doctor_search` | اكتبي جزء من اسم الدكتور علشان القايمة تقصر. | Type part of the doctor's name to shorten the list. |
| `queue.help.title` | مين مستني كل دكتور بالدور. سجّلي الوصول ودخّلي اللي عليه الدور. | Who is waiting for each doctor, in turn order. Mark arrivals and send the next patient in. |
| `queue.help.arrivals_search` | اكتبي الاسم أو التليفون علشان تلاقي مريض حاجز النهارده. | Type a name or phone to find a patient booked for today. |
| `queue.help.busy` | بيتحفظ آخر تغيير… | Saving the last change… |
| `queue.help.nobody` | مفيش حد مستني الدكتور ده. | Nobody is waiting for this doctor. |
| `queue.help.no_walk_ins` | مفيش كشف من غير حجز هنا: احجزي للمريض. | Walk-ins are not taken here: book the patient instead. |
| `billing.help.services_search` | اكتبي جزء من اسم الخدمة علشان تلاقيها. مثال: أشعة. | Type part of a service name to find it. Example: x-ray. |
| `billing.help.reference` | الرقم اللي على إيصال الكارت أو التحويل، علشان يتطابق بعدين. مثال: 482913. | The number on the card slip or transfer, to match it later. Example: 482913. |
| `billing.help.save_need_service` | اختاري خدمة علشان تحفظي. | Pick a service to save. |
| `billing.help.save_need_price` | حطي سعر لكل خدمة علشان تحفظي. | Give every service a price to save. |
| `billing.help.save_need_approval` | الخصم أكبر من المسموح ليكي: اطلبي موافقة علشان تحفظي. | The discount is over your limit: ask for approval to save. |
| `billing.help.save_site_long` | قصّري المكان لـ 40 حرف علشان تحفظي. | Shorten the site to 40 letters to save. |
| `billing.help.save_discount_reason` | اختاري سبب الخصم علشان تحفظي. | Choose the discount reason to save. |
| `billing.help.entry_amount` | اكتبي المبلغ علشان تكملي. | Enter the amount to continue. |
| `billing.help.entry_method` | اختاري طريقة الدفع. | Choose how the patient pays. |
| `billing.help.entry_reference` | اكتبي الرقم المرجعي علشان تكملي. | Add the reference number to continue. |
| `billing.help.refund_too_much` | المبلغ المرتجع أكبر من المدفوع. | The refund is more than was paid. |
| `billing.help.refund_method` | اختاري الفلوس هترجع إزاي. | Choose how the money goes back. |
| `visits.help.dx_search` | اكتبي اسم التشخيص أو كوده علشان تضيفيه. مثال: التهاب لوز. | Type a diagnosis name or code to add it. Example: tonsillitis. |
| `visits.help.dx_notes` | كلام الدكتور عن الزيارة، لما مفيش تشخيص مناسب. | The doctor's own words about the visit, when no diagnosis fits. |
| `visits.help.fu_within` | عدد الأيام اللي الزيارة الجاية فيها تتحسب متابعة. مثال: 14. | Days in which the next visit counts as a follow-up. Example: 14. |
| `visits.help.site` | المكان في الجسم أو رقم السنة. مثال: الركبة الشمال. | Where on the body, or which tooth. Example: left knee. |
| `permissions.expenses.record.title` | تسجيل المصروفات | Record expenses |
| `permissions.expenses.record.hint` | دفع حاجات صغيرة من الدرج، في حدود الدور. | Pay small items from the drawer, within the role's limit. |
| `permissions.expenses.manage.title` | إدارة المصروفات | Manage expenses |
| `permissions.expenses.manage.hint` | الدفع من أي حساب، والموافقة على المصروفات وعكسها، وتحديد المصروفات الشهرية. | Pay from any account, approve and reverse expenses, and set monthly expenses. |
| `approvals.expense_over` | مصروف {} فوق الحد | An expense of {} above the limit |
| `approvals.kind.expense` | مصروف | Expense |
| `expenses.menu` | المصروفات | Expenses |
| `expenses.title` | المصروفات | Expenses |
| `expenses.month.title` | الشهر ده | This month |
| `expenses.settings.title` | المصروفات | Expenses |
| `expenses.err.category_name` | اكتب اسم لحد 40 حرف. | Write a name of up to 40 letters. |
| `expenses.err.incomplete` | اختاري البند والمبلغ والحساب. | Choose what it was for, the amount and the account. |
| `expenses.err.no_open_day` | افتحي يوم الخزنة الأول. | Open the cash day first. |
| `expenses.err.reason` | اكتبي السبب، لحد 200 حرف. | Write why, in up to 200 letters. |
| `expenses.err.already_reversed` | المصروف ده اتعكس قبل كده. | This expense was already reversed. |
| `expenses.err.template` | راجعي المبلغ واليوم (1–28 أو آخر يوم) وطول الكلام. | Check the amount, the day (1–28 or the last day) and the lengths. |
| `expenses.closing.title` | المصروفات | Expenses |
| `expenses.closing.reversal` | قيد عكسي | Reversal |
| `expenses.quick.title` | سجّلي مصروف · من درج الجهاز ده | Record an expense · from this PC's drawer |
| `expenses.quick.what_for` | اتصرف على إيه؟ | What was it for? |
| `expenses.quick.what_for_help` | اختاري الفلوس اتصرفت على إيه، زي النظافة أو الضيافة. اللي بتستخدميه أكتر بييجي الأول، و"غير ده…" بيعرض القايمة كلها. | Pick what the money was spent on, for example cleaning or tea. The ones you use most come first; "Other…" shows the whole list. |
| `expenses.quick.other` | غير ده… | Other… |
| `expenses.quick.other_title` | كل بنود المصروفات | All expense items |
| `expenses.quick.amount` | المبلغ | Amount |
| `expenses.quick.amount_help` | المبلغ اللي طلع من الدرج، مثلًا 150. دوسي Enter عشان تحفظي. | How much money left the drawer, for example 150. Press Enter to save. |
| `expenses.quick.paid_to` | اتدفع لمين | Paid to |
| `expenses.quick.paid_to_help` | مين اللي أخد الفلوس، زي "أم أحمد" أو المندوب. آخر أسامي اتكتبت بتظهر تحت. | Who took the money, for example "Om Ahmed" or the courier. The last names used are offered below. |
| `expenses.quick.optional` | اختياري | optional |
| `expenses.quick.add_note` | ضيفي ملاحظة | Add a note |
| `expenses.quick.note` | ملاحظة | Note |
| `expenses.quick.note_help` | أي حاجة تفيد بعدين، زي إيه اللي اتشرى. | Anything that helps later, for example what was bought. |
| `expenses.quick.save` | احفظي | Save |
| `expenses.quick.ask_approval` | اطلبي موافقة (الحد {}) | Ask for approval (limit {}) |
| `expenses.quick.over_limit` | المبلغ فوق حدك ({}). اطلبي من المدير يسجله. | Above your limit of {}. Ask a manager to record it. |
| `expenses.quick.saved` | المصروف اتحفظ · الدرج المفروض فيه دلوقتي {} | Expense saved · drawer now expects {} |
| `expenses.quick.saved_short` | المصروف اتحفظ | Expense saved |
| `expenses.quick.undo` | تراجع | Undo |
| `expenses.quick.undo_reason` | اتسجل بالغلط | Entered by mistake |
| `expenses.quick.undone` | المصروف اتلغى، والدرج رجع زي ما كان. | Expense taken back. The drawer is as it was. |
| `expenses.quick.undo_closed` | مينفعش يتلغى من هنا لأن اليوم اتقفل. المدير يقدر يعكسه من المصروفات. | It can't be taken back here because the day is closed. A manager can reverse it from Expenses. |
| `expenses.quick.no_day` | افتحي يومية الخزنة الأول | Open the cash day first |
| `expenses.quick.no_day_hint` | الفلوس اللي بتطلع من الدرج بتتحسب على يومية الخزنة المفتوحة على الجهاز ده، عشان العدّ في القفل يطابق. | Money paid from the drawer counts on this PC's open cash day, so the count at closing matches. |
| `expenses.quick.problem.category` | اختاري اتصرف على إيه | Choose what it was for |
| `expenses.quick.problem.amount` | اكتبي المبلغ | Write the amount |
| `expenses.quick.problem.account` | اختاري الفلوس طلعت منين | Choose where the money came from |
| `expenses.quick.problem.paid_to` | الاسم طويل قوي (بالكتير {} حرف) | The name is too long (at most {} letters) |
| `expenses.quick.problem.note` | الملاحظة طويلة قوي (بالكتير {} حرف) | The note is too long (at most {} letters) |
| `expenses.quick.problem.reference` | رقم المرجع طويل قوي (بالكتير {} حرف) | The reference is too long (at most {} letters) |
| `expenses.quick.problem.tax_no` | الرقم الضريبي طويل قوي (بالكتير {} حرف) | The tax number is too long (at most {} letters) |
| `expenses.quick.problem.date` | اختاري تاريخ في حدود الأيام المسموحة | Choose a date within the days allowed |
| `expenses.quick.problem.vat` | الضريبة مينفعش تبقى أكتر من المبلغ | The VAT can't be more than the amount |
| `expenses.quick.record` | سجّلي مصروف | Record expense |
| `expenses.quick.record_help` | فلوس طلعت من الدرج، زي الشاي أو النظافة أو المندوب. المتوقع في الدرج بيقل بنفس المبلغ. الاختصار: F8. | Money paid from the drawer, like tea, cleaning or a courier. The drawer's expected cash goes down by the amount. Shortcut: F8. |
| `expenses.photo.add` | ضيفي صورة الفاتورة | Add a photo of the bill |
| `expenses.photo.help` | صورة الفاتورة بتفيد في المراجعة بعدين. المصروف بيتحفظ دلوقتي، والصورة بتترفع لوحدها لما النت يبقى موجود. | A photo of the bill helps when checking later. The expense saves now; the photo goes up by itself when the internet is there. |
| `expenses.photo.take` | صوّري | Take a photo |
| `expenses.photo.gallery` | اختاري من المعرض | Choose from gallery |
| `expenses.photo.file` | اختاري ملف | Choose a file |
| `expenses.photo.remove` | شيلي | Remove |
| `expenses.photo.working` | بنجهّز الصورة… | Preparing the photo… |
| `expenses.photo.camera_failed` | الكاميرا مفتحتش. اسمحي لـ SYNAPSE بالكاميرا من إعدادات التابلت، أو اختاري صورة من المعرض. | The camera could not be opened. Allow the camera for SYNAPSE in the tablet's settings, or choose a photo from the gallery. |
| `expenses.photo.not_image` | الملف ده مش صورة. اختاري صورة JPG أو PNG. | This file is not a picture. Choose a JPG or PNG photo. |
| `expenses.photo.too_large` | الصورة لسه كبيرة حتى بعد التصغير. صوّريها تاني من بعيد شوية. | This picture is still too large after shrinking. Take it again from a little farther away. |
| `expenses.photo.waiting` | الصورة مستنية ترتفع | Photo waiting |
| `expenses.photo.not_uploaded` | على جهاز {}، لسه مترفعتش | On PC {}, not uploaded yet |
| `expenses.photo.not_uploaded_any_pc` | الصورة لسه مترفعتش | The photo is not uploaded yet |
| `expenses.list.help` | الفلوس اللي خرجت من العيادة: إيجار ومرتبات ومستلزمات. اختاري التواريخ والفلاتر عشان تلاقي مصروف، وافتحيه تشوفي كل تفاصيله أو تعكسيه. | Money paid out of the clinic: rent, salaries, supplies. Pick dates and filters to find an expense; open one to see every detail or reverse it. |
| `expenses.list.add` | إضافة مصروف | Add expense |
| `expenses.list.this_month` | الشهر ده | This month |
| `expenses.list.dates` | التواريخ | Dates |
| `expenses.list.dates_help` | أيام العيادة اللي تتعرض. فترة تانية: اختاري أول يوم وآخر يوم. | Which clinic days to show. Custom range: pick the first and the last day. |
| `expenses.list.today` | النهارده | Today |
| `expenses.list.week` | الأسبوع ده | This week |
| `expenses.list.month` | الشهر ده | This month |
| `expenses.list.custom` | فترة تانية | Custom range |
| `expenses.list.pick_range` | اختيار التواريخ | Pick dates |
| `expenses.list.branch` | الفرع | Branch |
| `expenses.list.branch_help` | مصروفات فرع واحد، أو كل الفروع. | Show one branch's expenses, or every branch. |
| `expenses.list.all_branches` | كل الفروع | All branches |
| `expenses.list.category` | البند | Category |
| `expenses.list.category_help` | الفلوس اتصرفت على إيه. اختاري بند تشوفي مصروفاته بس. | What the money was for. Pick one to see only its expenses. |
| `expenses.list.all_categories` | كل البنود | All categories |
| `expenses.list.account` | اتدفع من | Paid from |
| `expenses.list.account_help` | الحساب اللي الفلوس اتدفعت منه: درج جهاز أو الخزنة أو البنك أو صاحب العيادة. | The money account it was paid from: a PC's drawer, the safe, the bank or the owner. |
| `expenses.list.all_accounts` | كل الحسابات | All accounts |
| `expenses.list.recorded_by` | سجّله | Recorded by |
| `expenses.list.recorded_by_help` | مين سجّل المصروف على الجهاز. | Who recorded the expense on a PC. |
| `expenses.list.everyone` | الكل | Everyone |
| `expenses.list.total` | إجمالي اللي ظاهر | Total of what is listed |
| `expenses.list.empty` | مفيش مصروفات في التواريخ دي. | No expenses in these dates. |
| `expenses.list.empty_body` | غيّري التواريخ أو الفلاتر، أو ضيفي مصروف. | Change the dates or the filters, or add an expense. |
| `expenses.list.failed` | المصروفات مقدرتش تظهر. | The expenses could not be shown. |
| `expenses.list.retry` | حاولي تاني | Try again |
| `expenses.list.reversed` | اتعكس | Reversed |
| `expenses.list.reversal` | عكس | Reversal |
| `expenses.list.photo_waiting` | الصورة مستنية | Photo waiting |
| `expenses.list.to_review` | للمراجعة | To review |
| `expenses.list.details` | المصروف | Expense |
| `expenses.list.amount` | المبلغ | Amount |
| `expenses.list.day` | يوم العيادة | Clinic day |
| `expenses.list.time` | وقت التسجيل | Recorded at |
| `expenses.list.paid_to` | اتدفع لمين | Paid to |
| `expenses.list.reference` | رقم الفاتورة | Reference |
| `expenses.list.note` | ملاحظة | Note |
| `expenses.list.vat` | الضريبة المضافة جواه | VAT included |
| `expenses.list.tax_no` | الرقم الضريبي للمورد | Supplier's tax number |
| `expenses.list.reason` | سبب العكس | Why it was reversed |
| `expenses.list.photo` | صورة الفاتورة | Bill photo |
| `expenses.list.photo_none` | مفيش صورة. | No photo. |
| `expenses.list.photo_on_pc` | على الجهاز اللي سجّله، لسه متبعتتش. | On the PC that recorded it, not uploaded yet. |
| `expenses.list.photo_uploaded` | اترفعت على مساحة العيادة. | Uploaded to the clinic's storage. |
| `expenses.list.reverses` | الصف ده بيعكس مصروف قبله. | This row reverses an earlier expense. |
| `expenses.list.open_original` | فتح الأصلي | Open the original |
| `expenses.list.reversed_by` | المصروف ده اتعكس. | This expense was reversed. |
| `expenses.list.open_reversal` | فتح العكس | Open the reversal |
| `expenses.list.not_listed` | هو برّه التواريخ اللي ظاهرة. | It is outside the dates shown. |
| `expenses.reverse.button` | عكس… | Reverse… |
| `expenses.reverse.title` | عكس المصروف ده | Reverse this expense |
| `expenses.reverse.body` | هيتضاف النهارده صف تاني بالمبلغ بالسالب والأصلي هيفضل زي ما هو. اختاري أو اكتبي السبب. | A second row with the negative amount is added today and the original stays. Pick or write why. |
| `expenses.reverse.confirm` | اعكس | Reverse |
| `expenses.reverse.typed` | سبب تاني | Another reason |
| `expenses.reverse.done` | اتعكس. المبلغ اتشال من الإجمالي. | Reversed. The amount is taken off the totals. |
| `expenses.reverse.needs_day` | اتدفع من درج: افتحي يوم الخزنة على الجهاز ده الأول. | It was paid from a drawer: open the cash day on this PC first. |
| `expenses.reverse.reasons_title` | أسباب عكس مصروف | Reasons to reverse an expense |
| `expenses.reverse.reasons_help` | الأسباب الجاهزة اللي بتظهر وقت عكس مصروف. مثال: "اتسجل مرتين". | The ready reasons offered when an expense is reversed. Example: "Entered twice". |
| `expenses.reverse.reasons_desc` | بتظهر وقت عكس مصروف. | Offered when an expense is reversed. |
| `booking.reasons.expense_reverse.entered_twice` | اتسجل مرتين | Entered twice |
| `booking.reasons.expense_reverse.wrong_amount` | المبلغ غلط | Wrong amount |
| `booking.reasons.expense_reverse.not_paid` | متدفعش في الآخر | Not paid after all |
| `expenses.month.page_title` | الشهر | The month |
| `expenses.month.help` | الدخل والمصروفات والصافي لشهر واحد، محسوبين من المدفوعات والمصروفات اللي على الجهاز ده. الشهر اللي فات جنب كل رقم. | Income, expenses and the net for one month, worked out from the payments and expenses on this PC. Last month is beside each figure. |
| `expenses.month.back` | رجوع للمصروفات | Back to expenses |
| `expenses.month.prev` | الشهر اللي قبله | Previous month |
| `expenses.month.next` | الشهر اللي بعده | Next month |
| `expenses.month.branch_help` | حساب فرع واحد بس، أو العيادة كلها. | Count one branch only, or the whole clinic. |
| `expenses.month.income` | الدخل | Income |
| `expenses.month.income_hint` | المدفوعات ناقص المرتجعات | Payments minus refunds |
| `expenses.month.expenses` | المصروفات | Expenses |
| `expenses.month.net` | الصافي | Net |
| `expenses.month.net_hint` | الدخل ناقص المصروفات، قبل نصيب الدكاترة | Income minus expenses, before doctors' shares |
| `expenses.month.doctors` | نصيب الدكاترة | Doctors' shares |
| `expenses.month.doctors_soon` | جاي مع حسابات الدكاترة | Coming with doctor accounts |
| `expenses.month.last` | الشهر اللي فات | Last month |
| `expenses.month.by_category` | المصروفات حسب البند | Expenses by category |
| `expenses.month.by_category_help` | كل شريط نصيبه من مصروفات الشهر، وجنبه الشهر اللي فات. افتحيه تشوفي مصروفاته. | Each bar is a share of this month's expenses, with last month beside it. Open one to see its expenses. |
| `expenses.month.no_expenses` | مفيش مصروفات الشهر ده. | No expenses this month. |
| `expenses.month.unknown_category` | بند لسه متزامنش | Category not synced yet |
| `expenses.month.vat` | الضريبة المضافة على المصروفات | VAT on expenses |
| `expenses.month.sync_note` | الأرقام لحد آخر مزامنة، {} | Figures as of the last sync, {} |
| `expenses.month.never_synced` | الأرقام من الجهاز ده بس. لسه معملش مزامنة. | Figures from this PC only. It has not synced yet. |
| `expenses.month.failed` | أرقام الشهر مقدرتش تتحسب. | The month's figures could not be worked out. |
| `expenses.settings.intro` | بنود مصروفات العيادة، والفواتير الشهرية، والاختيارات. | The clinic's expense items, its monthly bills and the options. |
| `expenses.settings.home_desc` | بنود المصروفات، والفواتير الشهرية، والضريبة، وأسباب العكس | Expense items, monthly bills, VAT and reasons to reverse |
| `expenses.settings.read_only` | اللي بيديروا المصروفات بس يقدروا يغيّروا الحاجات دي. | Only members who manage expenses can change these. |
| `expenses.settings.saved` | اتحفظ | Saved |
| `expenses.settings.categories` | بنود المصروفات | Expense items |
| `expenses.settings.categories_desc` | كل مصروف اتصرف على إيه. اسحبي السطر عشان تغيّري الترتيب. | What each expense was for. Drag a row to change the order. |
| `expenses.settings.categories_help` | كل مصروف بيختار بند واحد، وصفحة الشهر بتجمع المصروفات حسب البند. البند مبيتمسحش: اقفليه والمصروفات القديمة تفضل عليه. | Every expense picks one item, and the month page totals expenses by item. An item is never deleted: turn it off and past expenses keep it. |
| `expenses.settings.desk` | الاستقبال تقدر تستخدمه | Reception may use |
| `expenses.settings.desk_help` | بيظهر كاختيار سريع لما الاستقبال تصرف نثرية من الدرج، زي الشاي أو النظافة. | Shown as a quick choice when reception pays petty cash from the drawer, like tea or cleaning. |
| `expenses.settings.on` | شغّال | In use |
| `expenses.settings.on_help` | لو اتقفل، البند مش هيظهر للمصروفات الجديدة. المصروفات القديمة وصفحة الشهر لسه بتعرضه. | Turned off, the item is no longer offered for new expenses. Past expenses and the month page still show it. |
| `expenses.settings.off` | مقفول | Off |
| `expenses.settings.rename` | تغيير الاسم | Rename |
| `expenses.settings.add_category` | إضافة بند | Add item |
| `expenses.settings.new_category` | بند مصروفات جديد | New expense item |
| `expenses.settings.name_ar` | الاسم بالعربي | Name in Arabic |
| `expenses.settings.name_en` | الاسم بالإنجليزي | Name in English |
| `expenses.settings.name_help` | لحد 40 حرف. اكتبي اسم واحد على الأقل من الاتنين. | Up to 40 letters. Write at least one of the two names. |
| `expenses.settings.save_name` | حفظ البند | Save item |
| `expenses.settings.empty` | لسه مفيش بنود مصروفات. | No expense items yet. |
| `expenses.settings.drag` | اسحبي عشان تغيّري الترتيب | Drag to change the order |
| `expenses.settings.options` | الاختيارات | Options |
| `expenses.settings.options_desc` | الفورم الكامل للمصروف بيسأل عن إيه، وأسباب عكس المصروف. | What the full expense form asks for, and the reasons to reverse an expense. |
| `expenses.settings.record_vat` | تسجيل ضريبة القيمة المضافة على المصروفات | Record VAT on expenses |
| `expenses.settings.record_vat_help` | بيضيف "الضريبة جوه المبلغ" والرقم الضريبي للمورد في الفورم الكامل، وإجمالي الضريبة في صفحة الشهر. مفيد في السعودية والإمارات والبحرين وعمان. | Adds "VAT included" and the supplier's tax number to the full form, and a VAT total on the month page. Useful in Saudi Arabia, the Emirates, Bahrain and Oman. |
| `expenses.settings.record_vat_desc` | بيظهر خانات الضريبة في الفورم الكامل للمصروف | Shows the VAT fields on the full expense form |
| `expenses.settings.save_options` | حفظ الاختيارات | Save options |
| `expenses.settings.needs_internet` | الاختيارات بتتحفظ على الإنترنت. اتصلي عشان تغيّريها؛ البنود والفواتير بتتحفظ من غيره. | The options are saved over the internet. Connect to change them; items and bills save without it. |
| `expenses.settings.options_clinic_only` | اللي يقدروا يغيّروا إعدادات العيادة بس يقدروا يغيّروا دول. | Only members who can change the clinic settings can change these. |
| `expenses.settings.vat_on` | ضريبة المصروفات بتتسجل. | VAT on expenses is recorded. |
| `expenses.settings.vat_off` | ضريبة المصروفات مش بتتسجل. | VAT on expenses is not recorded. |
| `expenses.settings.reasons` | أسباب عكس المصروف | Reasons to reverse an expense |
| `expenses.settings.reasons_help` | بتظهر لما حد يعكس مصروف اتسجل غلط. ممكن كمان يكتب السبب بنفسه. | Offered when someone reverses an expense recorded by mistake. A reason can also be typed. |
| `expenses.settings.reasons_desc` | بتظهر لما المصروف يتعكس | Shown when an expense is reversed |
| `booking.reasons.expense_reverse.wrong_amount` | المبلغ غلط | Wrong amount |
| `booking.reasons.expense_reverse.wrong_item` | البند غلط | Wrong item |
| `booking.reasons.expense_reverse.money_returned` | الفلوس رجعت | The money came back |
| `expenses.templates.title` | الفواتير الشهرية | Monthly bills |
| `expenses.templates.desc` | الإيجار والمرتبات والفواتير اللي بتتكرر. لما ييجي ميعادها بتظهر في شاشة المصروفات وفي الخطوات الجاية. | Rent, salaries and bills that repeat. When due they show on the expenses screen and in Next steps. |
| `expenses.templates.help` | الفاتورة بتظهر مستحقة من يومها لحد ما تتسجل الشهر ده. مفيش حاجة بتتدفع لوحدها: ضغطة واحدة بتسجلها وكل الخانات متملية، وتقدري تغيّريها. | A bill shows as due from its day until it is recorded that month. Nothing is paid by itself: one tap records it with every field filled, still changeable. |
| `expenses.templates.add` | إضافة فاتورة شهرية | Add monthly bill |
| `expenses.templates.edit` | تعديل | Edit |
| `expenses.templates.pause` | إيقاف مؤقت | Pause |
| `expenses.templates.resume` | تشغيل تاني | Resume |
| `expenses.templates.paused` | متوقفة | Paused |
| `expenses.templates.empty` | لسه مفيش فواتير شهرية. | No monthly bills yet. |
| `expenses.templates.day_n` | يوم {} | Day {} |
| `expenses.templates.last_day` | آخر يوم | Last day |
| `expenses.templates.next_due` | الميعاد الجاي {} | Next due {} |
| `expenses.templates.new_title` | فاتورة شهرية جديدة | New monthly bill |
| `expenses.templates.edit_title` | تعديل الفاتورة الشهرية | Edit the monthly bill |
| `expenses.templates.category` | البند | Item |
| `expenses.templates.category_help` | الفاتورة دي على إيه، زي الإيجار أو النت. | What the bill is for, like rent or internet. |
| `expenses.templates.amount` | المبلغ المعتاد | Usual amount |
| `expenses.templates.amount_help` | بيتكتب لوحده وقت التسجيل، وممكن يتغيّر كل مرة. | Filled in when it is recorded. It can be changed each time. |
| `expenses.templates.account` | بتتدفع من | Paid from |
| `expenses.templates.account_help` | الحساب اللي الفاتورة دي بتتدفع منه عادة، زي البنك. | The account this bill is usually paid from, like the bank. |
| `expenses.templates.paid_to` | بتتدفع لمين | Paid to |
| `expenses.templates.paid_to_help` | مين بياخد الفلوس، زي صاحب الشقة أو شركة النت. لحد 80 حرف. | Who gets the money, like the landlord or the internet company. Up to 80 letters. |
| `expenses.templates.note` | ملاحظة | Note |
| `expenses.templates.note_help` | أي حاجة مهمة وقت الدفع. لحد 300 حرف. | Anything worth knowing when it is paid. Up to 300 letters. |
| `expenses.templates.day` | ميعادها يوم | Due on |
| `expenses.templates.day_help` | يوم الشهر اللي بتستحق فيه، من 1 لـ 28. اختاري "آخر يوم" لآخر كل شهر. | The day of the month it is due, 1 to 28. Pick "Last day" for the end of every month. |
| `expenses.templates.active` | شغّالة | In use |
| `expenses.templates.active_help` | الفاتورة المتوقفة عمرها ما بتظهر مستحقة. | A paused bill never shows as due. |
| `expenses.templates.save` | حفظ الفاتورة | Save bill |
| `expenses.templates.choose` | اختاري | Choose |
| `expenses.templates.why_category` | اختاري البند | Choose the item |
| `expenses.templates.why_amount` | اكتبي المبلغ المعتاد | Write the usual amount |
| `expenses.templates.why_account` | اختاري الحساب | Choose the account |
| `expenses.templates.due_title` | مستحق | Due |
| `expenses.templates.due_help` | فواتير شهرية جه ميعادها ولسه متسجلتش الشهر ده. | Monthly bills whose day has come and that were not recorded this month. |
| `expenses.templates.due_since` | مستحقة من {} يوم | Due since {} days |
| `expenses.templates.due_today` | مستحقة النهارده | Due today |
| `expenses.templates.record` | تسجيل | Record |
| `expenses.form.title` | إضافة مصروف | Add an expense |
| `expenses.form.title_template` | تسجيل {} | Record {} |
| `expenses.form.close` | قفل | Close |
| `expenses.form.category` | اتصرف على إيه | What it was for |
| `expenses.form.category_help` | بند المصروف. صفحة الشهر بتجمع المصروفات حسب البند. | The expense item. The month page totals expenses by item. |
| `expenses.form.amount` | المبلغ | Amount |
| `expenses.form.amount_help` | اللي اتدفع، بعملة العيادة. لو فوق الحد بتاعك محتاج موافقة مدير. | What was paid, in the clinic's currency. Above your limit it needs a manager's approval. |
| `expenses.form.account` | اتدفع من | Paid from |
| `expenses.form.account_help` | درج الجهاز ده، أو الخزنة أو البنك أو صاحب العيادة أو محفظة لو دورك يسمح. مصروف الدرج بيقلل الفلوس المتوقعة في الدرج. | This PC's drawer, or the safe, the bank, the owner or a wallet when your role may use them. A drawer expense lowers the drawer's expected cash. |
| `expenses.form.this_drawer` | درج الجهاز ده | This PC's drawer |
| `expenses.form.no_day` | يوم الخزنة على الجهاز ده مقفول. افتحيه عشان تدفعي من الدرج. | This PC's cash day is closed. Open it to pay from the drawer. |
| `expenses.form.open_day` | افتحي اليوم | Open the day |
| `expenses.form.date` | التاريخ | Date |
| `expenses.form.date_help` | يوم الدفع: النهارده، أو كام يوم فاتوا لو دورك يسمح (7 أيام بالكتير). | The day it was paid: today, or a few days back when your role allows it (7 days at most). |
| `expenses.form.date_today` | النهارده | Today |
| `expenses.form.paid_to` | اتدفع لمين | Paid to |
| `expenses.form.paid_to_help` | مين خد الفلوس، زي مورد أو موظف. لحد 80 حرف. | Who got the money, like a supplier or an employee. Up to 80 letters. |
| `expenses.form.note` | ملاحظة | Note |
| `expenses.form.note_help` | أي حاجة بتوضح المصروف. لحد 300 حرف. | Anything that explains the expense. Up to 300 letters. |
| `expenses.form.reference` | الرقم المرجعي | Reference number |
| `expenses.form.reference_help` | رقم التحويل أو الفاتورة، عشان يتلاقي بعدين. لحد 40 حرف. | The transfer or bill number, so it can be found later. Up to 40 letters. |
| `expenses.form.doctor` | لدكتور | For a doctor |
| `expenses.form.doctor_help` | لفاتورة معمل أو خامات تخص دكتور واحد. هتظهر في حساب الدكتور. | For a lab or material bill of one doctor. It will show on the doctor's account. |
| `expenses.form.no_doctor` | من غير دكتور | No doctor |
| `expenses.form.vat` | الضريبة جوه المبلغ | VAT included |
| `expenses.form.vat_help` | الضريبة اللي جوه المبلغ، من 0 لحد المبلغ. سيبيها فاضية لو الفاتورة مفيهاش ضريبة. | The VAT inside the amount, from 0 to the amount. Leave it empty when the bill shows none. |
| `expenses.form.tax_no` | الرقم الضريبي للمورد | Supplier tax number |
| `expenses.form.tax_no_help` | زي ما هو مكتوب على فاتورة المورد. لحد 30 حرف. | As printed on the supplier's bill. Up to 30 letters. |
| `expenses.form.use_amount` | استخدمي المبلغ ده من هنا ورايح | Use this amount from now on |
| `expenses.form.use_amount_help` | بيغيّر المبلغ المعتاد للفاتورة الشهرية للمبلغ ده. لو مش متعلّم، المصروف ده بس هو اللي بياخده. | Changes the monthly bill's usual amount to this one. Left off, only this expense uses it. |
| `expenses.form.optional` | اختياري | optional |
| `expenses.form.save` | حفظ المصروف | Save expense |
| `expenses.form.ask` | اطلبي موافقة (الحد {}) | Ask for approval (limit {}) |
| `expenses.form.saved` | المصروف اتحفظ | Expense saved |
| `expenses.form.not_allowed` | دورك مش بيسمح بتسجيل مصروفات. اسألي صاحب العيادة. | Your role can't record expenses. Ask the owner. |
| `expenses.form.why_category` | اختاري اتصرف على إيه | Choose what it was for |
| `expenses.form.why_amount` | اكتبي المبلغ | Write the amount |
| `expenses.form.why_account` | اختاري اتدفع منين | Choose where it was paid from |
| `expenses.form.why_too_long` | فيه كلام أطول من المسموح | One of the texts is too long |
| `expenses.form.why_date` | اختاري تاريخ دورك يسمح بيه | Pick a date your role allows |
| `expenses.form.why_vat` | الضريبة لازم تكون من 0 لحد المبلغ | VAT must be from 0 to the amount |
| `expenses.form.why_loading` | بنحمّل الحسابات | Loading the accounts |
| `expenses.form.accounts_today` | مصروفات النهارده | Expenses today |
| `expenses.form.accounts_today_desc` | اللي اتدفع النهارده من الخزنة أو البنك أو صاحب العيادة أو محفظة، من بيانات الجهاز ده | Paid today from the safe, the bank, the owner or a wallet, from this PC's data |
| `guide.flows.expense_due.title` | {} مستحق: {} | {} is due: {} |
| `guide.flows.expense_due.desc` | فاتورة شهرية جه ميعادها. مفيش حاجة بتتدفع لوحدها. | A monthly bill whose day has come. Nothing is paid by itself. |
| `guide.steps.record_expense` | سجّلي {}: {} | Record {}: {} |
| `guide.hints.record_expense` | بيفتح فورم المصروف متملي من الفاتورة الشهرية. غيّري المبلغ لو الفاتورة مختلفة. | Opens the expense form filled in from the monthly bill. Change the amount if the bill differs. |
| `guide.settings.names.expense_due` | فاتورة شهرية مستحقة | A monthly bill is due |
| `roles.limit_expense` | أقصى مبلغ للمصروف من غير موافقة | Most per expense without approval |
| `roles.info_expense` | المصروف اللي فوق المبلغ ده محتاج موافقة مدير: رقم سري على نفس الجهاز أو طلب. سيبيه فاضي أو 0 من غير حد. | An expense above this amount needs a manager's approval: a PIN on the same PC or a request. Leave it empty or 0 for no limit. |
| `roles.desc_expense` | بعملة العيادة؛ فاضي أو 0 يعني من غير حد | In the clinic's currency; empty or 0 means no limit |
| `roles.expense_no_limit` | من غير حد | no limit |
| `desk.zone.doctors` | الدكاترة والعيادات | Doctors and rooms |
| `desk.zone.work` | شغل الاستقبال | Reception work |
| `desk.zone.money` | الفلوس واليوم | Money and the day |
| `desk.day_strip_hint` | كل نقطة ميعاد النهارده؛ الرمادي خلص، واللي عليه دايرة زيادة. | Each dot is an appointment today; grey ones are done, ringed ones are extras. |
| `doctor_pay.title` | حسابات الدكاترة | Doctors' accounts |
| `doctor_pay.tab.doctors` | الدكاترة | Doctors |
| `doctor_pay.tab.statement` | كشف الحساب | Statement |
| `doctor_pay.tab.plan` | طريقة الحساب | Pay arrangement |
| `doctor_pay.preset.per_shift` | بالشيفت | Per shift |
| `doctor_pay.preset.percent` | نسبة من اللي اتحصّل | Percent of what is collected |
| `doctor_pay.preset.percent_after_lab` | نسبة بعد خصم المعمل | Percent after lab |
| `doctor_pay.preset.per_visit` | بالكشف | Per check-up |
| `doctor_pay.preset.salary_percent` | مرتب + نسبة | Salary + percent |
| `doctor_pay.preset.guarantee_percent` | الأعلى: مبلغ مضمون أو النسبة | The higher of a guarantee or a percent |
| `doctor_pay.preset.none` | من غير مستحقات | No pay |
| `doctor_pay.preset.custom` | مخصّص | Custom |
| `doctor_pay.preset_example.per_shift` | مبلغ ثابت عن كل شيفت حضره، ولو حضر شيفتين في اليوم ياخد مرتين. | A fixed amount for each shift attended; two shifts in a day are paid twice. |
| `doctor_pay.preset_example.percent` | نسبة من اللي المرضى بيدفعوه عن شغل الدكتور. | A percent of what patients pay for this doctor's work. |
| `doctor_pay.preset_example.percent_after_lab` | نسبة من المدفوع بعد ما تكلفة المعمل أو الخامات تتخصم. | A percent of what is paid after the lab or material cost is taken off. |
| `doctor_pay.preset_example.per_visit` | مبلغ ثابت عن كل كشف، والإعادة ممكن تاخد أقل أو ولا حاجة. | A fixed amount for each check-up; follow-ups can earn less or nothing. |
| `doctor_pay.preset_example.salary_percent` | مرتب شهري ومعاه نسبة من اللي اتحصّل. | A monthly salary plus a percent of what is collected. |
| `doctor_pay.preset_example.guarantee_percent` | الدكتور ياخد الأعلى: المبلغ المضمون في اليوم أو النسبة، مش الاتنين. | The doctor gets the higher of a daily guaranteed amount and the percent, never both. |
| `doctor_pay.preset_example.none` | مفيش مستحقات، بس الدكتور ليه كشف بالشغل اللي عمله. | Nothing is earned; the doctor still has a statement of the work done. |
| `doctor_pay.preset_example.custom` | حدّدي كل جزء بنفسك من الإعدادات المتقدمة. | Set each part yourself in the advanced settings. |
| `reports.title` | التقارير | Reports |
| `reports.today` | النهارده | Today |
| `reports.summary.title` | ملخص اليوم | The day's summary |
| `permissions.doctors.pay.title` | صرف مستحقات الدكاترة | Pay doctors |
| `permissions.doctors.pay.hint` | صرف المستحق للدكتور من الدرج، في حدود رصيده. | Pay a doctor what is due from the drawer, within the doctor's balance. |
| `permissions.reports.view.title` | عرض التقارير | See reports |
| `permissions.reports.view.hint` | فتح التقارير وملخص اليوم، بأرقام كل الدكاترة. | Open the Reports tab and the day's summary, with every doctor's figures. |
| `permission_groups.reports` | التقارير | Reports |
| `approvals.kind.doctor_advance` | سلفة دكتور | Doctor advance |
| `approvals.doctor_advance_over` | سلفة {} لدكتور فوق رصيده | An advance of {} to a doctor, above the balance |
| `doctor_pay.err.plan` | راجعي الأرقام: النسبة لحد 100%، والمبلغ الثابت أو المضمون محتاج مبلغ. | Check the numbers: a percent is up to 100%, and a fixed amount or guarantee needs an amount. |
| `doctor_pay.err.plan_period_paid` | الحساب متسوّي لحد آخر صرف. اختاري تاريخ بعده. | Pay is already settled up to the last payout. Choose a later date. |
| `doctor_pay.err.undo_shift` | ينفع تلغي بس العلامة اللي اتعملت باليد النهارده. | Only a mark made by hand today can be undone. |
| `doctor_pay.err.money` | راجعي المبلغ والخصم والأقساط (من 1 لـ 24). | Check the amount, the withholding and the instalments (1 to 24). |
| `doctor_pay.err.reason` | اكتبي السبب (لحد 200 حرف). | Write the reason (up to 200 characters). |
| `doctor_pay.money.help` | رصيد كل دكتور من طريقة حسابه: اللي كسبه ناقص اللي اتصرف له. الصرف بيبقى من الدرج آخر الشيفت. | Each doctor's balance from their pay arrangement: what they earned, less what was paid. Pay them from the drawer at the end of the shift. |
| `doctor_pay.money.filter_branch` | الفرع | Branch |
| `doctor_pay.money.filter_branch_help` | بيعرض الدكاترة اللي بيشتغلوا في الفرع ده. | Shows the doctors who work in this branch. |
| `doctor_pay.money.all_branches` | كل الفروع | All branches |
| `doctor_pay.money.filter_due` | الدكاترة اللي ليهم فلوس بس | Only doctors with money due |
| `doctor_pay.money.due` | المستحق النهارده | Due today |
| `doctor_pay.money.balance` | الرصيد | Balance |
| `doctor_pay.money.advance_left` | باقي السلفة | Advance left |
| `doctor_pay.money.pay` | اصرفي | Pay |
| `doctor_pay.money.statement` | كشف الحساب | Statement |
| `doctor_pay.money.give_advance` | سلفة | Give advance |
| `doctor_pay.money.no_plan_strip` | لسه ملهمش طريقة حساب: | No pay arrangement yet: |
| `doctor_pay.money.set_pay` | حدّدي الحساب | Set pay |
| `doctor_pay.money.no_plan` | مفيش طريقة حساب | No pay arrangement |
| `doctor_pay.money.empty` | مفيش دكاترة تتعرض | No doctors to show |
| `doctor_pay.words.percent` | {}% | {}% |
| `doctor_pay.words.per_line` | {} للخدمة | {} a service |
| `doctor_pay.words.per_shift` | {} للشيفت | {} a shift |
| `doctor_pay.words.per_day` | {} في اليوم | {} a day |
| `doctor_pay.words.per_month` | {} في الشهر | {} a month |
| `doctor_pay.words.guarantee` | مضمون {} | at least {} |
| `doctor_pay.pay.title` | صرف لـ {} | Pay {} |
| `doctor_pay.pay.advance_title` | سلفة لـ {} | Advance to {} |
| `doctor_pay.pay.amount` | المبلغ | Amount |
| `doctor_pay.pay.amount_help` | متكتب فيه المستحق. لو زاد عن الرصيد، الزيادة بتبقى سلفة بتتخصم من اللي جاي. | Filled with what is due. Above the balance, the rest is an advance taken back from later earnings. |
| `doctor_pay.pay.advance_amount_help` | اللي الدكتور هياخده دلوقتي، وبيتخصم من اللي هيكسبه بعدين. | What the doctor takes now; it is taken back from later earnings. |
| `doctor_pay.pay.up_to` | الصرف لحد | Pay up to |
| `doctor_pay.pay.up_to_help` | الصرف بيغطي الشغل لحد التاريخ ده، والمستحق بيتحسب لحده. | The payout covers the work up to this date; what is due is worked out up to it. |
| `doctor_pay.pay.due_line` | المستحق لحد {}: {} | Due up to {}: {} |
| `doctor_pay.pay.account` | الصرف من | Paid from |
| `doctor_pay.pay.account_help` | درج الجهاز ده. أي حساب تاني محتاج صلاحية متابعة الفلوس. | This PC's drawer. Another account needs the permission to oversee money. |
| `doctor_pay.pay.drawer` | درج الجهاز ده | This PC's drawer |
| `doctor_pay.pay.cash_after` | الدرج هيبقى فيه {} بعد الصرف | The drawer will hold {} after this |
| `doctor_pay.pay.withholding` | خصم ضريبة {}%: {} · المصروف {} | Withholding {}%: {} · Paid {} |
| `doctor_pay.pay.advance_part` | منهم {} سلفة | {} of this is an advance |
| `doctor_pay.pay.instalments` | تتخصم على كام شهر | Take it back over (months) |
| `doctor_pay.pay.instalments_help` | من 1 لـ 24 شهر. الشهر اللي دخله أقل الباقي بيترحل للي بعده. | From 1 to 24 months. A month that earns less carries the rest forward. |
| `doctor_pay.pay.needs_approval` | السلفة محتاجة موافقة المدير. | The advance needs a manager's approval. |
| `doctor_pay.pay.save` | اصرفي {} | Pay {} |
| `doctor_pay.pay.save_ask` | اطلبي موافقة واصرفي | Ask for approval and pay |
| `doctor_pay.pay.advance_save` | اصرفي سلفة {} | Give advance {} |
| `doctor_pay.pay.no_day` | درج الجهاز ده مش مفتوح. | This PC's drawer is not open. |
| `doctor_pay.pay.no_day_hint` | الصرف من الدرج بيدخل في يومية النهارده. لازم اليوم يتفتح، أو الصرف يبقى من حساب تاني. | A payout from the drawer joins today's cash day. Open the day, or pay from another account. |
| `doctor_pay.pay.nothing` | المبلغ لسه متكتبش. | Type the amount. |
| `doctor_pay.pay.over_limit` | أكتر من حد الصرف {}: المالك هيشوفه للمراجعة. | Above the payout limit of {}: the owner will see it to review. |
| `doctor_pay.pay.saved` | اتصرف {} لـ {} | Paid {} to {} |
| `doctor_pay.pay.advance_saved` | اتصرفت سلفة {} لـ {} | Advance of {} given to {} |
| `doctor_pay.pay.print_slip` | اطبعي الإيصال | Print slip |
| `doctor_pay.slip.title` | إيصال صرف | Payout slip |
| `doctor_pay.slip.paper` | الورق | Paper |
| `doctor_pay.slip.paper_help` | A4 أو ورق الإيصال الضيق. | A4, or the narrow receipt roll. |
| `doctor_pay.slip.a4` | A4 | A4 |
| `doctor_pay.slip.receipt` | عرض الإيصال | Receipt width |
| `doctor_pay.slip.language` | اللغة | Language |
| `doctor_pay.slip.language_help` | الإيصال ممكن يبقى عربي أو إنجليزي، أيًا كانت لغة الشاشة. | The slip can be in Arabic or English, whatever the screen shows. |
| `doctor_pay.slip.arabic` | عربي | Arabic |
| `doctor_pay.slip.english` | إنجليزي | English |
| `doctor_pay.slip.print` | اطبعي | Print |
| `doctor_pay.slip.pdf` | احفظي PDF | Save PDF |
| `doctor_pay.slip.doc_title` | صرف مستحقات دكتور | Doctor payout |
| `doctor_pay.slip.advance_title` | سلفة دكتور | Advance to a doctor |
| `doctor_pay.slip.doctor` | الدكتور | Doctor |
| `doctor_pay.slip.date` | التاريخ | Date |
| `doctor_pay.slip.up_to` | عن الشغل لحد | For the work up to |
| `doctor_pay.slip.gross` | المبلغ | Amount |
| `doctor_pay.slip.withheld` | خصم ضريبة | Withheld |
| `doctor_pay.slip.net` | المصروف | Paid |
| `doctor_pay.slip.advance` | سلفة | Advance |
| `doctor_pay.slip.instalments` | بتتخصم على {} شهر | Taken back over {} months |
| `doctor_pay.slip.from` | الصرف من | Paid from |
| `doctor_pay.slip.sign_doctor` | توقيع الدكتور | Doctor's signature |
| `doctor_pay.slip.sign_staff` | الصرف بواسطة | Paid by |
| `doctor_pay.stmt.title` | كشف حساب · {} | Statement · {} |
| `doctor_pay.stmt.help` | كل سطر في الفترة، والرصيد قبل وبعد. آخر سطر لازم يساوي الرصيد. | Every line of the period, with the balance before and after. The last line must equal the balance. |
| `doctor_pay.stmt.today` | النهارده | Today |
| `doctor_pay.stmt.week` | الأسبوع ده | This week |
| `doctor_pay.stmt.month` | الشهر ده | This month |
| `doctor_pay.stmt.last_month` | الشهر اللي فات | Last month |
| `doctor_pay.stmt.custom` | فترة تانية | Custom |
| `doctor_pay.stmt.from` | من | From |
| `doctor_pay.stmt.from_help` | أول يوم في الكشف. | The first day of the statement. |
| `doctor_pay.stmt.to` | لحد | To |
| `doctor_pay.stmt.to_help` | آخر يوم في الكشف. | The last day of the statement. |
| `doctor_pay.stmt.plans` | طريقة الحساب المستخدمة: {} | Pay arrangement used: {} |
| `doctor_pay.stmt.plan_from` | {} من {} | {} from {} |
| `doctor_pay.stmt.opening` | الرصيد في الأول | Opening balance |
| `doctor_pay.stmt.closing` | الرصيد في الآخر | Closing balance |
| `doctor_pay.stmt.still_to_come` | لسه جاي | Still to come |
| `doctor_pay.stmt.still_to_come_help` | نصيب الدكتور من اللي لسه على المرضى، وبيتحسب لما يدفعوا. | The doctor's share of what patients still owe; it is earned when they pay. |
| `doctor_pay.stmt.col_date` | التاريخ | Date |
| `doctor_pay.stmt.col_what` | البيان | What |
| `doctor_pay.stmt.col_collected` | المحصّل | Collected |
| `doctor_pay.stmt.col_deductions` | الخصومات | Deductions |
| `doctor_pay.stmt.col_rate` | النسبة | Rate |
| `doctor_pay.stmt.col_amount` | المبلغ | Amount |
| `doctor_pay.stmt.col_balance` | الرصيد | Balance |
| `doctor_pay.kind.share` | نصيب | Share |
| `doctor_pay.kind.take_back` | اتخصم (مرتجع) | Taken back (refund) |
| `doctor_pay.kind.cost_adjust` | فاتورة معمل | Lab bill |
| `doctor_pay.kind.shift` | شيفتات حضرها: {} | Shifts attended: {} |
| `doctor_pay.kind.day` | يوم حضور | Day attended |
| `doctor_pay.kind.month` | المبلغ الشهري ({} من {} يوم) | Monthly amount ({} of {} days) |
| `doctor_pay.kind.top_up` | تكملة المضمون | Guarantee top-up |
| `doctor_pay.kind.adjustment` | تعديل | Adjustment |
| `doctor_pay.kind.payout` | صرف | Payout |
| `doctor_pay.kind.advance` | سلفة | Advance |
| `doctor_pay.kind.recovery` | اتخصم من السلفة: {} | Advance taken back: {} |
| `doctor_pay.kind.reversal` | إلغاء | Reversed |
| `doctor_pay.stmt.tot_earned` | المكسب | Earned |
| `doctor_pay.stmt.tot_fixed` | المبالغ الثابتة | Fixed amounts |
| `doctor_pay.stmt.tot_top_up` | تكملة المضمون | Guarantee top-ups |
| `doctor_pay.stmt.tot_adjustments` | التعديلات | Adjustments |
| `doctor_pay.stmt.tot_paid` | المصروف | Paid |
| `doctor_pay.stmt.tot_withheld` | خصم الضريبة | Withheld |
| `doctor_pay.stmt.tot_advances` | السلف | Advances |
| `doctor_pay.stmt.tot_recovered` | المخصوم من السلفة | Advance taken back |
| `doctor_pay.stmt.tot_advance_left` | باقي السلفة | Advance left |
| `doctor_pay.stmt.print` | اطبعي | Print |
| `doctor_pay.stmt.pdf` | PDF | PDF |
| `doctor_pay.stmt.adjust` | تعديل | Adjust |
| `doctor_pay.stmt.reverse` | إلغاء | Reverse |
| `doctor_pay.stmt.empty` | مفيش حاجة في الفترة دي. | Nothing in this period. |
| `doctor_pay.stmt.reversed` | اتلغى | Reversed |
| `doctor_pay.stmt.mine` | كشف حسابي | My statement |
| `doctor_pay.adj.title` | تعديل رصيد {} | Adjust {}'s balance |
| `doctor_pay.adj.direction` | الاتجاه | Direction |
| `doctor_pay.adj.direction_help` | الزيادة للدكتور (مكافأة)، والنقص بيتخصم منه (جزاء). | Plus is owed to the doctor (a bonus); minus is taken from the doctor (a penalty). |
| `doctor_pay.adj.plus` | زيادة (+) | Add (+) |
| `doctor_pay.adj.minus` | خصم (−) | Take off (−) |
| `doctor_pay.adj.amount` | المبلغ | Amount |
| `doctor_pay.adj.amount_help` | مفيش فلوس بتتحرك، الرصيد بس اللي بيتغير. | No money moves; only the balance changes. |
| `doctor_pay.adj.reason` | السبب | Reason |
| `doctor_pay.adj.reason_help` | من القايمة أو سبب مكتوب. بيفضل مع السطر. | Pick one from the list, or write your own. It stays with the row. |
| `doctor_pay.adj.own_reason` | سبب مكتوب | Written reason |
| `doctor_pay.adj.own_reason_help` | لو مفيش سبب في القايمة مناسب، لحد 200 حرف. | When none of the list fits; up to 200 characters. |
| `doctor_pay.adj.save` | حفظ التعديل | Save adjustment |
| `doctor_pay.adj.saved` | التعديل اتحفظ | Adjustment saved |
| `doctor_pay.adj.no_reason` | السبب لسه متحددش. | Choose or write the reason. |
| `doctor_pay.rev.title` | إلغاء {} | Reverse {} |
| `doctor_pay.rev.done` | اتلغى | Reversed |
| `doctor_pay.rev.needs_day` | لازم درج الجهاز يتفتح عشان صرف من الدرج يتلغي. | Open this PC's drawer to reverse a drawer payout. |
| `doctor_pay.reasons.title` | أسباب تعديل رصيد دكتور | Reasons to adjust a doctor's balance |
| `doctor_pay.reasons.help` | بتظهر لما رصيد دكتور يتعدل باليد (مكافأة، جزاء، تصحيح). | Offered when a doctor's balance is adjusted by hand (a bonus, a penalty, a correction). |
| `doctor_pay.reasons.desc` | القايمة اللي بتظهر في تعديل كشف حساب الدكتور. | The list offered in Adjust on a doctor's statement. |
| `doctor_pay.desk.due` | مستحق {} · اصرفي | Due {} · Pay |
| `doctor_pay.desk.arrived` | الدكتور وصل | Doctor arrived |
| `doctor_pay.desk.undo_arrived` | إلغاء "الدكتور وصل" | Undo "Doctor arrived" |
| `doctor_pay.desk.arrived_done` | اتسجل إن الدكتور وصل للشيفت ده | Marked: the doctor arrived for this shift |
| `doctor_pay.desk.menu` | حاجات تانية للدكتور | More for this doctor |
| `doctor_pay.closing.paid_to_doctors` | المصروف للدكاترة | Paid to doctors |
| `booking.reasons.doctor_adjust.bonus` | مكافأة | Bonus |
| `booking.reasons.doctor_adjust.penalty` | جزاء | Penalty |
| `booking.reasons.doctor_adjust.correction` | تصحيح | Correction |
| `booking.reasons.doctor_adjust.other` | سبب تاني | Other |
| `guide.steps.pay_doctors` | اصرفي للدكاترة اللي ليهم مستحقات | Pay the doctors who are due |
| `guide.hints.pay_doctors` | فيه دكاترة ليهم مستحقات. الصرف لكل واحد من الحسابات، والمتوقع في الدرج بيقل باللي اتصرف. | Some doctors have money due. Pay each one from the Money tab; the drawer's expected cash goes down by what is paid. |
| `doctor_pay.stmt.excel` | Excel | Excel |
| `doctor_pay.plan.title` | طريقة حساب الدكتور | Pay arrangement |
| `doctor_pay.plan.help` | الدكتور ده بياخد فلوسه إزاي. اختاري طريقة جاهزة واكتبي أرقامها وبصّي على اليوم التجريبي. أي تغيير بيبدأ من تاريخ، فالشهور اللي فاتت بتفضل بحسابها القديم. | How this doctor is paid. Pick a ready way, type its numbers and check the sample day. A change starts from a date, so earlier months keep the rules they were earned under. |
| `doctor_pay.plan.back` | رجوع لصفحة الدكتور | Back to the doctor |
| `doctor_pay.plan.save` | حفظ طريقة الحساب | Save pay |
| `doctor_pay.plan.saved` | طريقة الحساب اتحفظت | Pay arrangement saved |
| `doctor_pay.plan.choose` | اختاري طريقة الحساب | Choose a way of paying |
| `doctor_pay.plan.choose_help` | كل كارت طريقة من الطرق المعروفة في العيادات. بيسأل عن أرقامه بس، والباقي في الإعدادات المتقدمة. | Each card is a common way clinics pay doctors. It asks only for its own numbers; anything else is in Advanced. |
| `doctor_pay.field.percent` | النسبة | Percent |
| `doctor_pay.field.percent_help` | اكتبي نسبة الدكتور، مثلًا 50 أو 12.5. | Type the doctor's percent, for example 50 or 12.5. |
| `doctor_pay.field.shift` | المبلغ عن الشيفت | Amount per shift |
| `doctor_pay.field.shift_help` | بيتصرف عن كل شيفت الدكتور حضره حتى لو مفيش مرضى. شيفتين في اليوم يتحسبوا مرتين. | Paid for each shift the doctor attends, even with no patients. Two shifts in a day are paid twice. |
| `doctor_pay.field.visit` | المبلغ عن الخدمة | Amount per service |
| `doctor_pay.field.visit_help` | مبلغ ثابت عن كل خدمة اتدفعت، مهما كان سعرها. | A fixed amount for each service line paid, whatever its price. |
| `doctor_pay.field.salary` | المرتب الشهري | Monthly salary |
| `doctor_pay.field.salary_help` | بيتحسب يوم بيوم على مدار الشهر ويظهر في كشف الحساب. | Earned day by day through the month and shown on the statement. |
| `doctor_pay.field.guarantee` | المبلغ المضمون في اليوم | Guaranteed amount per day |
| `doctor_pay.field.guarantee_help` | في اليوم اللي الدكتور يحضره، ياخد الأعلى: المبلغ ده أو اللي النسبة جابته، مش الاتنين. | On a day the doctor attends, they get the higher of this amount and what the percent earned, never both. |
| `doctor_pay.err.percent` | اكتبي نسبة من 0 لحد الأقصى المسموح، مثلًا 50 أو 12.5. | Type a percent from 0 to the most allowed, for example 50 or 12.5. |
| `doctor_pay.custom.fixed` | الجزء الثابت | Fixed part |
| `doctor_pay.custom.fixed_help` | مبلغ عن كل شيفت أو يوم حضور، أو مرتب شهري. | An amount for each shift or day attended, or a monthly salary. |
| `doctor_pay.custom.fixed_amount` | المبلغ الثابت | Fixed amount |
| `doctor_pay.custom.share` | نصيبه من كل خدمة | Share of each service |
| `doctor_pay.custom.share_help` | اللي الدكتور بياخده من كل خدمة اتدفعت: نسبة أو مبلغ ثابت. | What the doctor earns on each service paid: a percent, or a fixed amount. |
| `doctor_pay.custom.deduct_lab` | اخصم تكلفة المعمل أو الخامات قبل النسبة | Take the lab or material cost off before the percent |
| `doctor_pay.custom.deduct_lab_help` | بيستخدم التكلفة المكتوبة على كل خدمة، أو فاتورة معمل مربوطة بالمريض. | Uses the cost set on each service, or a lab bill linked to the patient. |
| `doctor_pay.custom.guarantee` | المبلغ المضمون | Guarantee |
| `doctor_pay.custom.guarantee_help` | عن كل شيفت أو يوم أو شهر، الدكتور ياخد الأعلى: المضمون أو اللي اتكسب. | For each shift, day or month, the doctor gets the higher of the guarantee and what was earned. |
| `doctor_pay.period.none` | مفيش | None |
| `doctor_pay.period.shift` | بالشيفت | Per shift |
| `doctor_pay.period.day` | باليوم | Per day |
| `doctor_pay.period.month` | بالشهر | Per month |
| `doctor_pay.share.none` | مفيش | None |
| `doctor_pay.share.percent` | نسبة | Percent |
| `doctor_pay.share.amount` | مبلغ ثابت | Fixed amount |
| `doctor_pay.share.nothing` | ولا حاجة | Nothing |
| `doctor_pay.preview.title` | يوم تجريبي | A sample day |
| `doctor_pay.preview.help` | غيّري الأرقام علشان تشوفي الدكتور هياخد كام. الحساب هنا زي الحساب الحقيقي بالظبط. | Change the sample to see what the doctor would earn. It is worked out exactly like the real shares. |
| `doctor_pay.sample.checkups` | عدد الكشوفات | Check-ups |
| `doctor_pay.sample.checkups_help` | عدد الكشوفات في اليوم التجريبي. | How many check-ups in the sample day. |
| `doctor_pay.sample.checkup_price` | سعر الكشف | Check-up price |
| `doctor_pay.sample.help` | سعر للتجربة بس، مفيش حاجة بتتحفظ. | A made-up price for the sample; nothing is saved. |
| `doctor_pay.sample.procedure` | سعر الإجراء | Procedure price |
| `doctor_pay.sample.lab` | تكلفة المعمل بتاعته | Its lab cost |
| `doctor_pay.sample.lab_help` | بتتخصم قبل النسبة لو طريقة الحساب بتخصم المعمل. | Taken off before the percent when the plan deducts the lab. |
| `doctor_pay.sample.shifts` | الشيفتات اللي حضرها | Shifts attended |
| `doctor_pay.sample.shifts_help` | للمبالغ اللي بالشيفت أو باليوم، وللمبلغ المضمون. | For amounts per shift or day, and for the guarantee. |
| `doctor_pay.preview.checkups` | {} كشف بـ {} | {} check-ups at {} |
| `doctor_pay.preview.procedure` | إجراء بـ {}، والمعمل {} | A procedure at {}, lab {} |
| `doctor_pay.preview.fixed` | الثابت عن الشيفتات أو اليوم | Fixed for the shifts or day |
| `doctor_pay.preview.top_up` | زيادة علشان يوصل للمضمون | Added to reach the guarantee |
| `doctor_pay.preview.total` | الدكتور ياخد | The doctor earns |
| `doctor_pay.preview.monthly` | وفوقهم المرتب الشهري {}، بيتحسب على مدار الشهر. | Plus the monthly salary of {}, earned through the month. |
| `doctor_pay.advanced.title` | إعدادات متقدمة | Advanced |
| `doctor_pay.advanced.help` | نسب مختلفة لكل خدمة أو تخصص أو فرع، ومين يشيل الخصم، ورسوم الكارت، والاستقطاع، ونصيب المساعد، والدكتور يشوف كشفه ولا لأ. | Different shares per service, category or branch, who carries a discount, card fees, withholding, the assistant's share, and whether the doctor sees their statement. |
| `doctor_pay.advanced.show` | إظهار | Show |
| `doctor_pay.advanced.hide` | إخفاء | Hide |
| `doctor_pay.rules.title` | نسب مختلفة | Different shares |
| `doctor_pay.rules.empty` | كل الخدمات بنفس النسبة. ضيفي قاعدة لخدمة أو تخصص أو فرع بيتحسب بشكل مختلف. | Every service earns the same share. Add a rule for a service, a category or a branch that earns differently. |
| `doctor_pay.rules.add` | إضافة قاعدة | Add a rule |
| `doctor_pay.rules.dialog_title` | نسبة مختلفة | A different share |
| `doctor_pay.rules.scope` | على | For |
| `doctor_pay.rules.scope_help` | القاعدة الأدق هي اللي بتتطبق: الخدمة، بعدين التخصص، بعدين الفرع، بعدين نسبة الدكتور. | The most specific rule wins: a service, then its category, then the branch, then the doctor's share. |
| `doctor_pay.rules.scope_service` | خدمة | A service |
| `doctor_pay.rules.scope_category` | تخصص | A category |
| `doctor_pay.rules.scope_branch` | فرع | A branch |
| `doctor_pay.rules.target` | أنهي واحد | Which one |
| `doctor_pay.rules.target_help` | الخدمة أو التخصص أو الفرع اللي النسبة دي ليه. | The service, category or branch this share is for. |
| `doctor_pay.rules.share_help` | نسبة أو مبلغ ثابت أو ولا حاجة (زي الإعادة المجانية). | A percent, a fixed amount, or nothing (for example free follow-ups). |
| `doctor_pay.rules.why_target` | اختاري الخدمة أو التخصص أو الفرع. | Choose which service, category or branch. |
| `doctor_pay.rules.keep` | تمام | Keep |
| `doctor_pay.rules.remove` | شيل القاعدة | Remove |
| `doctor_pay.discount.rule` | مين يشيل الخصم | Who carries a discount |
| `doctor_pay.discount.rule_help` | بالمشاركة: النسبة على السعر بعد الخصم. العيادة: على السعر قبل الخصم. الدكتور: الخصم كله يتخصم من نصيبه. | Shared: the percent is on the price after the discount. Clinic: on the price before it. Doctor: the whole discount comes off the doctor's share. |
| `doctor_pay.discount.shared` | بالمشاركة | Shared |
| `doctor_pay.discount.clinic` | العيادة | The clinic |
| `doctor_pay.discount.doctor` | الدكتور | The doctor |
| `doctor_pay.basis.title` | النصيب بيتحسب إمتى | When the share is earned |
| `doctor_pay.basis.help` | لما المريض يدفع (المعتاد)، أو أول ما الفاتورة تتعمل سواء اتدفعت أو لأ. | When the patient pays (the usual way), or as soon as the invoice is made, whether paid or not. |
| `doctor_pay.basis.collection` | لما المريض يدفع | When the patient pays |
| `doctor_pay.basis.production` | لما الفاتورة تتعمل | When the invoice is made |
| `doctor_pay.card_fee` | رسوم الكارت | Card fee |
| `doctor_pay.card_fee_help` | نسبة البنك على الدفع بالكارت، بتتخصم قبل نسبة الدكتور. لحد 10. | The bank's percent on card payments, taken off before the doctor's percent. Up to 10. |
| `doctor_pay.withholding` | الاستقطاع | Withholding |
| `doctor_pay.withholding_help` | نسبة بتتخصم من كل صرف (زي الضرايب). البرنامج بيطبق اللي بتكتبيه ومش بيدي نصيحة ضريبية. لحد 50. | A percent kept back from each payout (for example tax). The app applies what you type and gives no tax advice. Up to 50. |
| `doctor_pay.assist` | لما الدكتور ده يساعد | When this doctor assists |
| `doctor_pay.assist_help` | اللي الدكتور ده ياخده من خدمة متسجل فيها كمساعد. | What this doctor earns on a service where they are marked as the assistant. |
| `doctor_pay.show_statement` | الدكتور يقدر يشوف كشف حسابه | The doctor may see their own statement |
| `doctor_pay.show_statement_help` | بيظهر "كشف حسابي" في شاشة الأوضة بتاعة الدكتور، لحسابه هو بس. | Shows "My statement" on the doctor's room screen, for their own account only. |
| `doctor_pay.from.title` | من إمتى، والنسخ القديمة | From when, and earlier versions |
| `doctor_pay.from.help` | اليوم اللي طريقة الحساب دي بتبدأ منه. الشغل اللي قبله بيفضل بالحساب القديم. | The day this arrangement starts. Work before it keeps the arrangement it was earned under. |
| `doctor_pay.from.date` | بتبدأ من | Starts on |
| `doctor_pay.from.settled` | الحساب اتسوّى لحد {}، وأي تغيير يبدأ بعده. | Pay was settled up to {}; a change starts after it. |
| `doctor_pay.backfill.since` | طبّق على الشغل من | Apply to work since |
| `doctor_pay.backfill.help` | بيدي الدكتور نصيبه من المدفوعات من اليوم ده اللي لسه ملهاش نصيب (زي قبل ما طريقة الحساب تتحدد). عمره ما يرجع قبل آخر صرف. | Gives this doctor their shares for payments since this day that have none yet (for example before the plan was set). Never before the last payout. |
| `doctor_pay.backfill.count` | عدّها الأول | Count them first |
| `doctor_pay.backfill.apply` | طبّق على {} مدفوعات | Apply to {} payments |
| `doctor_pay.backfill.found` | {} مدفوعات من {} لسه ملهاش نصيب، مجموعهم {}. | {} payments since {} have no share yet; together {}. |
| `doctor_pay.backfill.none` | كل المدفوعات من {} ليها نصيبها خلاص. | Every payment since {} already has its share. |
| `doctor_pay.backfill.done` | اتضاف {} نصيب. | {} shares added. |
| `doctor_pay.history.title` | النسخ | Versions |
| `doctor_pay.history.from` | من {}: {} | From {}: {} |
| `doctor_pay.history.range` | من {} لـ {}: {} | {} to {}: {} |
| `doctor_pay.why.loading` | بنقرا حساب الدكتور… | Reading the doctor's pay… |
| `doctor_pay.why.no_right` | المالك بس أو اللي بيدير الدكاترة يقدر يغيّر الحساب. | Only the owner or a member who manages doctors can change pay. |
| `doctor_pay.why.no_preset` | اختاري طريقة الحساب الأول. | Choose a way of paying first. |
| `doctor_pay.why.field` | راجعي الأرقام اللي باللون الأحمر. | Check the numbers in red. |
| `doctor_pay.words.not_set` | لسه متحددش حساب | No pay set |
| `doctor_pay.words.per_shift` | {} في الشيفت | {} a shift |
| `doctor_pay.words.percent` | {}% من اللي اتحصّل | {}% of what is collected |
| `doctor_pay.words.percent_after_lab` | {}% بعد المعمل | {}% after lab |
| `doctor_pay.words.per_visit` | {} في الكشف | {} a check-up |
| `doctor_pay.words.salary_percent` | مرتب {} + {}% | Salary {} + {}% |
| `doctor_pay.words.guarantee_percent` | الأعلى: {} في اليوم أو {}% | The higher of {} a day or {}% |
| `doctor_pay.words.none` | من غير مستحقات | No pay |
| `doctor_pay.words.custom` | طريقة مخصّصة | Custom arrangement |
| `doctor_pay.cost.label` | تكلفة المعمل أو الخامات | Lab or material cost |
| `doctor_pay.cost.help` | الخدمة دي عادةً بتكلّف كام معمل أو خامات. الدكتور اللي واخد نسبة بعد المعمل بتتخصم منه قبل النسبة. | What this service usually costs in lab or materials. A doctor paid a percent after lab has it taken off before the percent. |
| `doctor_pay.cost.none` | مفيش | None |
| `doctor_pay.cost.fixed` | مبلغ ثابت | Fixed amount |
| `doctor_pay.cost.percent` | نسبة من السعر | Percent of the price |
| `doctor_pay.cost.amount` | التكلفة للواحدة | Cost for one |
| `doctor_pay.cost.amount_help` | زي سعر المعمل المعتاد للطربوش. بيتحسب مرة عن كل وحدة في الفاتورة. | For example a crown's usual lab price. Taken once for each unit on the invoice. |
| `doctor_pay.cost.percent_field` | النسبة من السعر | Percent of the price |
| `doctor_pay.cost.percent_help` | من السعر قبل أي خصم، مثلًا 30. | Of the price before any discount, for example 30. |
| `doctor_pay.link.label` | لمريض / خدمة | For patient / service |
| `doctor_pay.link.help` | خدمة المريض اللي فاتورة المعمل دي عشانها. تكلفتها بتتخصم من نصيب الدكتور بتاعها في يوم الفاتورة، والفاتورة جنبها. | The patient's service this lab bill is for. Its cost is taken off that doctor's share on the bill's day, with the bill beside it. |
| `doctor_pay.link.none` | مش لمريض معيّن | Not for one patient |
| `doctor_pay.assisted_by` | بمساعدة | Assisted by |
| `doctor_pay.assisted_by_help` | دكتور تاني في الخدمة دي (مساعد أو تخدير). بياخد نصيبه حسب طريقة حسابه. | A second doctor on this service (an assistant or an anaesthetist). They earn by their own arrangement. |
| `doctor_pay.assisted_none` | محدش | No one |
| `doctor_pay.set_pay` | الحساب | Pay |
| `doctor_pay.month.doctors_hint` | الأنصبة اللي اتكسبت والمبالغ الثابتة في الشهر. | Shares earned and fixed amounts of the month. |
| `doctor_pay.month.net_after` | الصافي بعد الدكاترة | Net after doctors |
| `doctor_pay.month.net_after_hint` | الدخل − المصاريف − أنصبة الدكاترة. | Income − expenses − doctors' shares. |
| `guide.flows.doctor_pay_setup.title` | حدّدي كل دكتور بياخد إزاي | Set how each doctor is paid |
| `guide.flows.doctor_pay_setup.desc` | الدكاترة اللي ملهمش طريقة حساب مش بياخدوا حاجة لحد ما تتحدد. | Doctors without a pay arrangement earn nothing until one is set. |
| `guide.steps.set_doctor_pay` | حدّدي حساب {} دكاترة | Set the pay of {} doctors |
| `guide.hints.set_doctor_pay` | بيفتح أول دكتور ملوش حساب. بيخلص لما كل الدكاترة اللي شغالين يبقى ليهم حساب. | Opens the first doctor with no pay set. Done when every working doctor has one. |
| `reports.title_help` | كل رقم هنا محسوب على الجهاز ده من البيانات اللي اتزامنت، فبيشتغل من غير نت. الطباعة والـ PDF والإكسل بيطلعوا نفس أرقام الشاشة. | Every figure here is worked out on this PC from the synced data, so it works offline. Print, PDF and Excel show the same numbers as the screen. |
| `reports.today_help` | دخل النهارده بطريقة الدفع، والمصروفات، ونصيب الدكاترة، والصافي، وجنب كل رقم نفس اليوم الأسبوع اللي فات. | Today's income by method, expenses, doctors' shares and net, with the same day last week beside each figure. |
| `reports.open_summary` | افتح الملخص | Open the summary |
| `reports.open_summary_help` | ملخص اليوم في صفحة تتطبع أو تتحفظ PDF أو إكسل. | The day's summary as a page you can print or save as PDF or Excel. |
| `reports.section.money` | الفلوس | Money |
| `reports.section.patients` | المرضى | Patients |
| `reports.section.control` | المتابعة | Control |
| `reports.back` | رجوع للتقارير | Back to reports |
| `reports.failed` | التقرير ده ماتحسبش. | This report could not be worked out. |
| `reports.retry` | جرّب تاني | Try again |
| `reports.empty` | مفيش حاجة في التواريخ دي | Nothing in these dates |
| `reports.empty_hint` | جرّب تواريخ تانية أو فرع أو دكتور تاني. | Pick other dates or another branch or doctor. |
| `reports.truncated` | ظاهر أحدث 2,000 سطر بس. تواريخ أقصر بتوري الباقي. | Only the newest 2,000 rows are shown. Pick shorter dates to see the rest. |
| `reports.view.table` | جدول | Table |
| `reports.view.chart` | رسم | Chart |
| `reports.view.help` | الصفوف في جدول بالإجمالي، أو أعمدة. | See the rows as a table with totals, or as bars. |
| `reports.chart_of` | {} لكل صف | {} by row |
| `reports.export.print` | طباعة | Print |
| `reports.export.print_help` | بيطبع التقرير زي ما هو على الشاشة، باسم العيادة والتواريخ والاختيارات. | Prints the report as it is on screen, with the clinic's name, the dates and the filters. |
| `reports.export.pdf` | PDF | PDF |
| `reports.export.pdf_help` | بيحفظ التقرير ملف PDF. | Saves the report as a PDF file. |
| `reports.export.excel` | إكسل | Excel |
| `reports.export.excel_help` | بيحفظ الصفوف ملف إكسل للمحاسب: نفس أرقام الشاشة، والمبالغ أرقام. | Saves the rows as an Excel file for the accountant: the same numbers as the screen, amounts as numbers. |
| `reports.export.wait` | التقرير لسه بيتحسب. | The report is still being worked out. |
| `reports.export.failed` | الطباعة مابدأتش. | Printing could not start. |
| `reports.export.saved` | اتحفظ. | Saved. |
| `reports.printed_at` | اتطبع {} | Printed {} |
| `reports.heading.branch` | الفرع: {} | Branch: {} |
| `reports.heading.doctor` | الدكتور: {} | Doctor: {} |
| `reports.heading.group` | حسب {} | By {} |
| `reports.heading.member` | عمله: {} | Done by: {} |
| `reports.heading.action` | العملية: {} | Action: {} |
| `reports.filter.dates` | التواريخ | Dates |
| `reports.filter.dates_help` | الأيام اللي التقرير بيغطيها. "الأسبوع ده" و"الشهر ده" لحد النهارده، و"تواريخ…" لاختيار مدة. | Which days the report covers. "This week" and "This month" end today; "Dates…" picks a range. |
| `reports.filter.range_help` | اختيار أول يوم وبعده آخر يوم. | Pick the first day, then the last day. |
| `reports.period.today` | النهارده | Today |
| `reports.period.week` | الأسبوع ده | This week |
| `reports.period.month` | الشهر ده | This month |
| `reports.period.last_month` | الشهر اللي فات | Last month |
| `reports.period.custom` | تواريخ… | Dates… |
| `reports.period.range` | {} – {} | {} – {} |
| `reports.filter.branch` | الفرع | Branch |
| `reports.filter.branch_help` | فرع واحد، أو العيادة كلها. | One branch, or the whole clinic. |
| `reports.filter.all_branches` | كل الفروع | All branches |
| `reports.filter.doctor` | الدكتور | Doctor |
| `reports.filter.doctor_help` | شغل الدكتور ده بس، أو كل الدكاترة. | Only this doctor's work, or every doctor. |
| `reports.filter.all_doctors` | كل الدكاترة | All doctors |
| `reports.filter.group` | التقسيم حسب | Group by |
| `reports.filter.group_help` | الصفوف بتتقسم إزاي. كل تقسيم مجموعه نفس الإجمالي. | How the rows are split. Every split adds up to the same total. |
| `reports.filter.member` | مين | Who |
| `reports.filter.member_help` | اللي عمله الشخص ده بس. | Only what this person did. |
| `reports.filter.everyone` | الكل | Everyone |
| `reports.filter.action` | العملية | Action |
| `reports.filter.action_help` | نوع واحد من العمليات (إضافة، تعديل، إلغاء…). | Only one kind of action (create, update, void…). |
| `reports.filter.all_actions` | كل العمليات | All actions |
| `reports.group.day` | اليوم | Day |
| `reports.group.month` | الشهر | Month |
| `reports.group.method` | طريقة الدفع | Payment method |
| `reports.group.doctor` | الدكتور | Doctor |
| `reports.group.service` | الخدمة | Service |
| `reports.group.category` | التخصص | Specialty |
| `reports.group.branch` | الفرع | Branch |
| `reports.group.source` | عرفنا منين | Heard of us from |
| `reports.group.hour` | الساعة | Hour |
| `reports.group.weekday` | يوم الأسبوع | Day of the week |
| `reports.summary.hint` | الدخل بطريقة الدفع، والمصروفات، ونصيب الدكاترة، والصافي، والمرضى، واللي ماجوش، وفرق كل درج. | Income by method, expenses, doctors' shares, net, patients, no-shows and each drawer's difference. |
| `reports.income.title` | الدخل | Income |
| `reports.income.hint` | اللي دخل ناقص المرتجع، حسب اليوم أو طريقة الدفع أو الدكتور أو الخدمة أو التخصص أو الفرع. | What came in, less refunds, by day, method, doctor, service, specialty or branch. |
| `reports.net.title` | المصروفات والصافي | Expenses and net |
| `reports.net.hint` | الدخل − المصروفات − نصيب الدكاترة = الصافي، يوم بيوم أو شهر بشهر. | Income − expenses − doctors' shares = net, day by day or month by month. |
| `reports.doctors.title` | الدكاترة | Doctors |
| `reports.doctors.hint` | كل دكتور كسب كام، واتدفعله كام، والرصيد، من كشف حسابه. | What each doctor earned, what was paid and the balance, from their statements. |
| `reports.services.title` | الخدمات | Services |
| `reports.services.hint` | كل خدمة اتعملت كام مرة، بكام، ومتوسط السعر. | How many of each service, for how much, and the average price. |
| `reports.cash_days.title` | أيام الخزنة | Cash days |
| `reports.cash_days.hint` | يوم كل درج: البداية، والمتوقع، واللي اتعد، والفرق، والفلوس اللي جت بعد التقفيل. | Each drawer's day: opening, expected, counted, difference and money that came after the closing. |
| `reports.debts.title` | مين عليه فلوس | Who owes |
| `reports.debts.hint` | المرضى اللي عليهم فواتير مش مدفوعة، حسب قدم الدين: 0–30، 31–60، 61–90، وأكتر من 90 يوم. | Patients with unpaid invoices, by how old the debt is: 0–30, 31–60, 61–90 and over 90 days. |
| `reports.patients.title` | المرضى الجداد والقدام | New and returning patients |
| `reports.patients.hint` | المرضى اللي اتكشف عليهم، الجداد (أول زيارة) والقدام، حسب اليوم أو عرفونا منين. | Patients seen, new (first visit) and returning, by day or by how they heard of the clinic. |
| `reports.appointments.title` | المواعيد | Appointments |
| `reports.appointments.hint` | المحجوز، واللي جه، واللي ماجاش، والملغي، وأزحم الساعات والأيام. | Booked, attended, no-show and cancelled, and the busiest hours and days. |
| `reports.activity.title` | سجل العمليات | Activity log |
| `reports.activity.hint` | مين عمل إيه وإمتى، والسبب. | Who did what and when, with the reason. |
| `reports.col.day` | اليوم | Day |
| `reports.col.month` | الشهر | Month |
| `reports.col.method` | طريقة الدفع | Payment method |
| `reports.col.doctor` | الدكتور | Doctor |
| `reports.col.service` | الخدمة | Service |
| `reports.col.category` | التخصص | Specialty |
| `reports.col.branch` | الفرع | Branch |
| `reports.col.source` | عرفنا منين | Heard of us from |
| `reports.col.hour` | الساعة | Hour |
| `reports.col.weekday` | يوم الأسبوع | Day of the week |
| `reports.col.item` | البند | Item |
| `reports.col.payments` | الدفعات | Payments |
| `reports.col.received` | المستلم | Received |
| `reports.col.refunded` | المرتجع | Refunded |
| `reports.col.income` | الدخل | Income |
| `reports.col.share` | النسبة | Share |
| `reports.col.expenses` | المصروفات | Expenses |
| `reports.col.doctor_shares` | نصيب الدكاترة | Doctors' shares |
| `reports.col.net` | الصافي | Net |
| `reports.col.opening` | رصيد البداية | Start balance |
| `reports.col.earned` | المستحق | Earned |
| `reports.col.adjustments` | التسويات | Adjustments |
| `reports.col.paid` | المدفوع | Paid |
| `reports.col.advances` | السلف | Advances |
| `reports.col.balance` | الرصيد | Balance |
| `reports.col.advance_left` | باقي السلفة | Advance left |
| `reports.col.count` | العدد | Count |
| `reports.col.invoiced` | المفوتر | Invoiced |
| `reports.col.average` | متوسط السعر | Average price |
| `reports.col.drawer` | الدرج | Drawer |
| `reports.col.state` | الحالة | State |
| `reports.col.opening_cash` | البداية | Opening |
| `reports.col.expected` | المتوقع | Expected |
| `reports.col.counted` | اللي اتعد | Counted |
| `reports.col.difference` | الفرق | Difference |
| `reports.col.late` | بعد التقفيل | After closing |
| `reports.col.patient` | المريض | Patient |
| `reports.col.phone` | التليفون | Phone |
| `reports.col.age0` | 0–30 يوم | 0–30 days |
| `reports.col.age31` | 31–60 يوم | 31–60 days |
| `reports.col.age61` | 61–90 يوم | 61–90 days |
| `reports.col.age90` | أكتر من 90 يوم | Over 90 days |
| `reports.col.owed` | المتبقي عليه | Owed |
| `reports.col.seen` | اتكشف عليهم | Seen |
| `reports.col.new` | جداد | New |
| `reports.col.returning` | قدام | Returning |
| `reports.col.new_share` | نسبة الجداد | New share |
| `reports.col.booked` | المحجوز | Booked |
| `reports.col.attended` | جه | Attended |
| `reports.col.no_show` | ماجاش | No-show |
| `reports.col.cancelled` | اتلغى | Cancelled |
| `reports.col.show_rate` | نسبة الحضور | Came |
| `reports.col.when` | إمتى | When |
| `reports.col.who` | مين | Who |
| `reports.col.what` | إيه | What |
| `reports.col.action` | العملية | Action |
| `reports.col.reason` | السبب | Reason |
| `reports.col.this_period` | التواريخ دي | These dates |
| `reports.col.last_week` | قبلها بأسبوع | A week earlier |
| `reports.total` | الإجمالي | Total |
| `reports.none.time` | من غير ميعاد | No time |
| `reports.none.visit` | عربون وفلوس مش على فاتورة | Deposits and money not on an invoice |
| `reports.none.method` | طريقة تانية | Other method |
| `reports.none.doctor` | من غير دكتور | No doctor |
| `reports.none.service` | خدمة تانية | Other service |
| `reports.none.category` | من غير تخصص | No specialty |
| `reports.none.branch` | فرع تاني | Other branch |
| `reports.none.source` | ماتسألش | Not asked |
| `reports.none.member` | مش معروف | Not known |
| `reports.none.drawer` | درج | A drawer |
| `reports.day_closed` | مقفول | Closed |
| `reports.day_open` | لسه مفتوح | Still open |
| `reports.rows_count` | {} سطر | {} rows |
| `reports.summary.by_method` | الدخل بطريقة الدفع | Income by method |
| `reports.summary.income` | الدخل | Income |
| `reports.summary.expenses` | المصروفات | Expenses |
| `reports.summary.doctors` | نصيب الدكاترة | Doctors' shares |
| `reports.summary.net` | الصافي | Net |
| `reports.summary.seen` | المرضى اللي اتكشف عليهم | Patients seen |
| `reports.summary.new` | مرضى جداد | New patients |
| `reports.summary.no_shows` | ماجوش | No-shows |
| `reports.summary.drawers` | فروق الأدراج | Drawers' differences |
| `reports.summary.patients` | المرضى | Patients |
| `reports.summary.last_week` | الأسبوع اللي فات: | Last week: |
| `reports.summary.no_income` | لسه مفيش فلوس دخلت. | No money in yet. |
| `reports.summary.no_drawers` | مفيش درج اتفتح. | No drawer was opened. |
| `reports.alert.day_closed` | اليوم اتقفل في {}: الصافي {} | The day closed at {}: net {} |
| `reports.alert.day_closed_hint` | كل أدراج الفرع اتقفلت. الضغط هنا بيفتح ملخص اليوم. | Every drawer of the branch is closed. Press to open the day's summary. |
| `permissions.inbox.view.title` | عرض الرسايل | See messages |
| `permissions.inbox.view.hint` | فتح صندوق الرسايل: محادثات واتساب، والعملاء الجداد، ومين مستني رد. | Open the inbox: WhatsApp conversations, new leads and who is waiting for a reply. |
| `permissions.inbox.reply.title` | الرد على الرسايل | Reply to messages |
| `permissions.inbox.reply.hint` | الكتابة للناس من واتساب العيادة، أو الإرسال يدوي من واتساب الجهاز. | Write to people from the clinic's WhatsApp, or send by hand from your own. |
| `permissions.tags.manage.title` | إدارة التاجات | Manage tags |
| `permissions.tags.manage.hint` | عمل التاجات وتغيير أساميها وأرشفتها، وتغيير طريقة قياس الاهتمام. | Create, rename and archive tags, and change how interest is measured. |
| `permission_groups.messages` | الرسايل | Messages |
| `app_config.paused_title` | الجزء ده متوقف مؤقتًا للصيانة | This part is paused for maintenance |
| `app_config.paused_body` | باقي البرنامج شغال عادي، والجزء ده هيرجع لوحده. | Everything else works as usual. It comes back by itself. |
| `app_config.update_title` | من فضلك حدّث Synapse | Please update Synapse |
| `app_config.update_body` | النسخة دي قديمة ومش هتكمل شغل مع العيادة. حدّثها من Microsoft Store، وبياناتك هتفضل على الجهاز. | This version is too old to keep working with the clinic. Update it from the Microsoft Store; your data stays on this PC. |
| `app_config.update_offline` | لازم نسخة أحدث. حدّث من Microsoft Store أول ما النت يرجع. | A newer version is required. Update from the Microsoft Store when you are online. |
| `inbox.terms.lead` | ليد | Lead |
| `inbox.terms.conversation` | محادثة | Conversation |
| `inbox.terms.temperature` | الاهتمام | Interest |
| `inbox.terms.tag` | تاج | Tag |
| `inbox.terms.journey` | رحلة | Journey |
| `inbox.terms.reply_window` | شباك الرد | Reply window |
| `inbox.terms.free_window` | شباك الرسايل المجانية | Free window |
| `inbox.terms.engagement` | التفاعل | Engagement |
| `inbox.terms.send_by_hand` | الإرسال بالإيد | Send by hand |
| `inbox.title` | الرسائل | Inbox |
| `inbox.rail_badge` | {} مستنيين رد | {} waiting for a reply |
| `inbox.list.search` | اسم، رقم أو كلمة | Name, number or word |
| `inbox.list.filter` | فلتر | Filter |
| `inbox.list.tab_waiting` | مستنيين رد | Waiting |
| `inbox.list.tab_waiting_count` | مستنيين رد ({}) | Waiting ({}) |
| `inbox.list.tab_all` | الكل | All |
| `inbox.list.tab_mine` | بتوعي | Mine |
| `inbox.list.tab_mine_hint` | المحادثات اللي انتي آخر واحدة رديتي فيها | Conversations you answered last |
| `inbox.list.waiting_for` | مستني من {} | Waiting {} |
| `inbox.list.ours` | احنا: {} | You: {} |
| `inbox.list.ours_semantics` | رسالتنا: {} | Our message: {} |
| `inbox.list.unread` | {} مش مقروءة | {} unread |
| `inbox.list.loading_more` | بنحمّل كمان… | Loading more… |
| `inbox.list.media_photo` | صورة | Photo |
| `inbox.list.media_voice` | رسالة صوتية | Voice note |
| `inbox.list.media_video` | فيديو | Video |
| `inbox.list.media_document` | ملف | File |
| `inbox.list.media_sticker` | استيكر | Sticker |
| `inbox.list.media_location` | لوكيشن | Location |
| `inbox.list.media_contact` | جهة اتصال | Contact card |
| `inbox.list.media_other` | رسالة | Message |
| `inbox.filters.title` | فلترة المحادثات | Filter conversations |
| `inbox.filters.source` | المصدر | Came from |
| `inbox.filters.source_ad` | إعلان | An ad |
| `inbox.filters.whatsapp` | الواتساب على الرقم | WhatsApp on the number |
| `inbox.filters.no_person` | لسه مش متسجّل | Has no person yet |
| `inbox.filters.show` | اعرضي النتايج | Show results |
| `inbox.filters.clear` | امسحي الفلاتر | Clear filters |
| `inbox.filters.active` | {} فلتر شغالين | {} filters on |
| `inbox.state.empty` | الرسايل اللي بتيجي على واتساب العيادة هتظهر هنا | Messages to the clinic's WhatsApp appear here |
| `inbox.state.how_to_connect` | إزاي نربط الرقم | How to connect the number |
| `inbox.state.empty_others` | واتساب العيادة لسه مش متوصّل. اسألي صاحب العيادة. | The clinic's WhatsApp is not connected yet. Ask the clinic owner. |
| `inbox.state.empty_filter` | مفيش محادثات بالشروط دي | No conversations match |
| `inbox.state.empty_waiting` | مفيش حد مستني رد | No one is waiting for a reply |
| `inbox.state.empty_mine` | لسه مرديتيش على حد | You have not answered anyone yet |
| `inbox.state.error` | مش قادرين نجيب الرسايل دلوقتي | We cannot load the messages right now |
| `inbox.state.retry` | جرّبي تاني | Try again |
| `inbox.state.offline` | من غير نت: تقدري تقري الرسايل، والإرسال محتاج نت | Offline: you can read; sending needs the internet |
| `inbox.state.broken` | ربط الواتساب واقف. فريق Synapse اتبلّغ | The WhatsApp connection has stopped. The Synapse team was told |
| `inbox.state.no_selection` | اختاري محادثة علشان تقريها | Pick a conversation to read it |
| `inbox.state.loading` | بنحمّل المحادثات | Loading conversations |
| `inbox.thread.details` | التفاصيل | Details |
| `inbox.thread.back` | ارجعي للقايمة | Back to the list |
| `inbox.thread.from_ad` | من إعلان: «{}» | From ad: "{}" |
| `inbox.thread.from_ad_tip` | ميتا بعتت ده مع أول رسالة | Meta sent this with the first message |
| `inbox.thread.today` | النهارده | Today |
| `inbox.thread.yesterday` | امبارح | Yesterday |
| `inbox.thread.new_messages` | رسايل جديدة ↓ | New messages ↓ |
| `inbox.thread.load_earlier` | هاتي الرسايل الأقدم | Load earlier messages |
| `inbox.thread.load_earlier_offline` | الرسايل الأقدم محتاجة نت | Earlier messages need the internet |
| `inbox.thread.start` | ده أول المحادثة | This is the start of the conversation |
| `inbox.window.open` | تقدري تردي عادي لمدة {} | You can reply freely for {} |
| `inbox.window.closing` | فاضل أقل من ساعة على الرد العادي: {} | Less than an hour left to reply freely: {} |
| `inbox.window.closed` | شباك الرد قفل. ابعتي بإيدك، أو استني لما الشخص يكتب | The free reply window has closed. Send by hand, or wait for the person to write |
| `inbox.window.free` | الرسايل ببلاش لمدة {} | Messages are free for {} |
| `inbox.window.chip_left` | فاضل {} | {} left |
| `inbox.window.chip_closed` | الشباك قفل | Window closed |
| `inbox.window.chip_free` | ببلاش {} | Free {} |
| `inbox.window.hours_minutes` | {} س {} د | {} h {} m |
| `inbox.window.hours` | {} س | {} h |
| `inbox.window.minutes` | {} د | {} m |
| `inbox.window.days_hours` | {} يوم {} س | {} d {} h |
| `inbox.window.tip` | واتساب بيسمح للعيادة تكتب عادي لمدة 24 ساعة من آخر رسالة من الشخص. بعد كده ابعتي بإيدك. | WhatsApp lets the clinic write freely for 24 hours after the person's last message. After that, send by hand. |
| `inbox.window.free_tip` | الشخص اللي جه من إعلان نقدر نبعتله ببلاش كام يوم. | A person who came from an ad can be messaged at no cost for a few days. |
| `inbox.message.queued` | بتتبعت | Sending |
| `inbox.message.sent` | اتبعتت | Sent |
| `inbox.message.delivered` | وصلت | Delivered |
| `inbox.message.read` | اتقرت | Read |
| `inbox.message.failed` | ما اتبعتتش | Not sent |
| `inbox.message.failed_reason` | ما اتبعتتش: {} | Not sent: {} |
| `inbox.message.reason_offline` | النت فصل | no internet |
| `inbox.message.reason_no_whatsapp` | الرقم ده مفيهوش واتساب | this number has no WhatsApp |
| `inbox.message.reason_window` | شباك الرد كان قفل | the reply window had closed |
| `inbox.message.reason_do_not_message` | الشخص ده طلب وقف الرسايل | this person asked not to be messaged |
| `inbox.message.reason_other` | واتساب رفضها؛ جرّبي تاني بعدين | WhatsApp refused it; try again later |
| `inbox.message.send_again` | ابعتي تاني | Send again |
| `inbox.message.by_hand` | اتبعتت بالإيد | Sent by hand |
| `inbox.message.by_member` | بعتها {} | Sent by {} |
| `inbox.message.open` | افتحي | Open |
| `inbox.message.media_gone` | مبقاش متاح | No longer available |
| `inbox.message.media_loading` | بيحمّل… | Loading… |
| `inbox.message.media_failed` | مقدرناش نفتح الملف. جرّبي تاني | Could not open the file. Try again |
| `inbox.message.media_offline` | فتح الملفات محتاج نت | Opening files needs the internet |
| `inbox.message.unsupported` | النوع ده من الرسايل مش بيظهر هنا. افتحي واتساب علشان تشوفيه | This kind of message cannot be shown here. Open WhatsApp to see it |
| `inbox.message.deleted` | الرسالة دي اتمسحت | This message was deleted |
| `inbox.message.semantics_ours` | رسالتنا، {}، {} | Our message, {}, {} |
| `inbox.message.semantics_theirs` | رسالة من {}، {} | Message from {}, {} |
| `inbox.question.number` | هل {} رقم الشخص ده؟ اتكتب في الشات | Is {} this person's number? It was typed in the chat |
| `inbox.question.yes_add` | أيوه، ضيفيه | Yes, add it |
| `inbox.question.who` | الرقم ده لأكتر من شخص. مين اللي بيكتب؟ | This number belongs to several people. Who is writing? |
| `inbox.question.who_hint` | اختاري الشخص علشان الرسايل تروح للملف الصح | Pick the person so the messages go to the right file |
| `inbox.question.someone_new` | حد جديد | Someone new |
| `inbox.composer.hint` | اكتبي ردك… | Type a reply… |
| `inbox.composer.keys` | Enter يبعت، Shift+Enter سطر جديد | Enter sends, Shift+Enter adds a line |
| `inbox.composer.send` | ابعتي | Send |
| `inbox.composer.counter` | {} / {} | {} / {} |
| `inbox.composer.too_long` | الرسالة طويلة. قصّريها علشان تتبعت | The message is too long. Shorten it to send |
| `inbox.composer.offline` | الإرسال محتاج نت | Sending needs the internet |
| `inbox.composer.draft_kept` | كلامك محفوظ كمسودة | Your text is kept as a draft |
| `inbox.composer.no_permission` | تقدري تقري بس، والرد محتاج صلاحية الرد | You can read, but replying needs the reply permission |
| `inbox.composer.do_not_message` | الشخص ده طلب وقف الرسايل | This person asked not to be messaged |
| `inbox.composer.no_whatsapp` | الرقم ده مفيهوش واتساب. حدّثي الرقم أو اتصلي | This number has no WhatsApp. Update the number or call |
| `inbox.composer.not_connected` | واتساب العيادة مش متوصّل | The clinic's WhatsApp is not connected |
| `inbox.manual.button` | ابعتي بإيدك | Send by hand |
| `inbox.manual.title` | الإرسال بالإيد | Send by hand |
| `inbox.manual.body` | واتساب هيفتح على الجهاز ده والكلام جاهز. ابعتيه من هناك، وارجعي قولي إنه اتبعت. | WhatsApp opens on this PC with the text ready. Send it there, then come back and say it was sent. |
| `inbox.manual.text` | الرسالة | Message |
| `inbox.manual.open_whatsapp` | افتحي في واتساب | Open in WhatsApp |
| `inbox.manual.did_send` | الرسالة اتبعتت؟ | Did the message go? |
| `inbox.manual.recorded` | اتسجّلت إنها اتبعتت بالإيد | Recorded as sent by hand |
| `inbox.manual.left_today` | فاضل {} رسايل بالإيد النهارده | {} manual messages left today |
| `inbox.manual.limit_reached` | رسايل الإيد بتاعة النهارده خلصت | Today's manual messages are used up |
| `inbox.person.title` | الشخص | Person |
| `inbox.person.new_lead` | ليد جديد | New lead |
| `inbox.person.register` | سجّليه كمريض | Register as patient |
| `inbox.person.link` | اربطي بمريض موجود | Link to an existing patient |
| `inbox.person.link_search` | دوّري بالاسم أو التليفون | Search by name or phone |
| `inbox.person.link_confirm` | نربط المحادثة دي بـ {}؟ | Link this conversation to {}? |
| `inbox.person.link_confirm_body` | الرسايل والتاجات والمصدر هيتنقلوا لملف المريض. | The messages, tags and where the person came from move to the patient's file. |
| `inbox.person.link_action` | اربطي | Link |
| `inbox.person.linked` | اتربط بـ {} | Linked to {} |
| `inbox.person.link_offline` | الربط محتاج نت | Linking needs the internet |
| `inbox.person.last_visit` | آخر زيارة | Last visit |
| `inbox.person.next_appointment` | الميعاد الجاي | Next appointment |
| `inbox.person.no_visits` | لسه مفيش زيارات | No visits yet |
| `inbox.person.no_appointment` | مفيش ميعاد محجوز | No appointment booked |
| `inbox.person.book` | احجزي | Book |
| `inbox.person.open_profile` | افتحي الملف | Open profile |
| `inbox.person.came_from` | المصدر | Came from |
| `inbox.person.came_ad` | إعلان: {} · {} | Ad: {} · {} |
| `inbox.person.came_direct` | رسالة مباشرة | Direct message |
| `inbox.person.came_walk_in` | جه العيادة مباشرة | Walk-in |
| `inbox.person.first_message` | أول رسالة | First message |
| `inbox.person.messages` | الرسايل | Messages |
| `inbox.person.open_conversation` | افتحي المحادثة | Open conversation |
| `inbox.person.no_messages` | لسه مفيش رسايل | No messages yet |
| `inbox.person.do_not_message` | ممنوع الرسايل | Do not message |
| `inbox.person.do_not_message_desc` | مفيش رسالة من السيستم هتروح للشخص ده ولا لأي حد على نفس الرقم. | No system message is sent to this person or to anyone sharing their number. |
| `inbox.person.do_not_message_title` | ليه هنوقف الرسايل؟ | Why stop messages? |
| `inbox.person.do_not_message_reason` | السبب | Reason |
| `inbox.person.do_not_message_reason_hint` | مثلاً: طلب ده في التليفون | For example: asked on the phone |
| `inbox.person.do_not_message_reason_missing` | اكتبي السبب | Write the reason |
| `inbox.person.do_not_message_save` | وقّفي الرسايل | Stop messages |
| `inbox.person.do_not_message_off` | الرسايل رجعت مسموحة | Messages are allowed again |
| `inbox.whatsapp.title` | الواتساب على الرقم ده | WhatsApp on this number |
| `inbox.whatsapp.confirmed` | واتساب مؤكد | WhatsApp confirmed |
| `inbox.whatsapp.none` | مفيهوش واتساب | Has no WhatsApp |
| `inbox.whatsapp.unknown` | مش متأكدين | Not sure |
| `inbox.temperature.hot` | جاهز | Ready |
| `inbox.temperature.warm` | مهتم | Interested |
| `inbox.temperature.cold` | هادي | Quiet |
| `inbox.temperature.not_interested` | مش مهتم | Not interested |
| `inbox.temperature.unreachable` | مش بنوصله | Can't reach |
| `inbox.temperature.not_yet` | جديد | New |
| `inbox.temperature.semantics` | الاهتمام: {} | Interest: {} |
| `inbox.temperature.automatic` | تلقائي | Automatic |
| `inbox.temperature.reason_fast_reply` | الرد جه في أقل من {} دقيقة | Replied within {} minutes |
| `inbox.temperature.reason_asked_time` | طلب ميعاد | Asked for an appointment time |
| `inbox.temperature.reason_recent_reply` | فيه رد في آخر {} يوم | Replied in the last {} days |
| `inbox.temperature.reason_reads_no_reply` | بيقرا رسايلنا ومبيردش | Reads our messages but does not answer |
| `inbox.temperature.reason_does_not_read` | رسايلنا بتوصل ومبتتقريش | Our messages arrive but are not read |
| `inbox.temperature.reason_no_reply` | مفيش رد من {} يوم | No reply for {} days |
| `inbox.temperature.reason_said_no` | طلب وقف الرسايل | Asked not to be messaged |
| `inbox.temperature.reason_no_whatsapp` | الرقم مفيهوش واتساب | The number has no WhatsApp |
| `inbox.temperature.reason_single` | لسه رسالة واحدة بس | Only one message so far |
| `inbox.temperature.ready_hot_today` | جاهزين النهارده | Ready today |
| `inbox.temperature.ready_reads_no_reply` | بيقروا ومبيردوش | Reads but does not answer |
| `inbox.temperature.ready_unreachable` | مش بنوصلهم | Can't reach |
| `inbox.temperature.sort_hottest` | الجاهزين الأول | Most ready first |
| `inbox.temperature.settings_desc` | إزاي بنحسب الاهتمام من اللي الناس بتعمله مع رسايل العيادة. | How interest is worked out from what people do with the clinic's messages. |
| `inbox.temperature.hot_minutes` | جاهز: الرد جه خلال (دقيقة) | Ready: replied within (minutes) |
| `inbox.temperature.hot_minutes_desc` | رد بالسرعة دي في آخر يومين بيخلّي الشخص جاهز. | A reply this fast in the last 2 days makes a person ready. |
| `inbox.temperature.reads_after` | بيقرا ومبيردش: بعد (رسالة) | Reads but does not answer: after (messages) |
| `inbox.temperature.reads_after_desc` | قرا العدد ده من رسايلنا ورا بعض ومردّش على ولا واحدة. | Read this many of our messages in a row and answered none. |
| `inbox.temperature.not_read_after` | مبيقراش: بعد (رسالة) | Does not read: after (messages) |
| `inbox.temperature.not_read_after_desc` | العدد ده من رسايلنا وصل ورا بعض ومتقراش ولا واحدة. | This many of our messages arrived in a row and none was read. |
| `inbox.temperature.cold_days` | هادي: مفيش رد من (يوم) | Quiet: no reply for (days) |
| `inbox.temperature.cold_days_desc` | لو مفيش رد العدد ده من الأيام، الشخص بيبقى هادي. | With no reply for this many days, a person turns quiet. |
| `inbox.temperature.single_not_yet` | رسالة واحدة بس تتحسب «جديد» | One message only counts as "New" |
| `inbox.temperature.single_not_yet_desc` | المحادثة اللي فيها رسالة واحدة بتاخد أقل درجة، ومكتوب عليها «تلقائي». | A conversation with a single message gets the lowest rating, marked automatic. |
| `inbox.temperature.default_tip` | الرقم الأصلي: {} | Shipped default: {} |
| `inbox.temperature.live_count` | بالأرقام دي: {} جاهز، {} مهتم، {} هادي | With these numbers: {} ready, {} interested, {} quiet |
| `inbox.temperature.reset` | رجّعي الأرقام الأصلية | Back to defaults |
| `inbox.temperature.reset_confirm` | نرجّع الأرقام الأصلية؟ | Put back the shipped numbers? |
| `inbox.temperature.invalid` | اكتبي رقم صحيح من {} لـ {} | Enter a whole number from {} to {} |
| `inbox.temperature.saved` | اتحفظ. الاهتمام هيمشي على الأرقام الجديدة | Saved. Interest follows the new numbers |
| `inbox.engagement.engaged` | متفاعل | Engaged |
| `inbox.engagement.reads_no_reply` | بيقرا ومبيردش | Reads, no reply |
| `inbox.engagement.does_not_read` | مبيقراش | Does not read |
| `inbox.engagement.unreachable` | مش بنوصله | Can't reach |
| `inbox.engagement.said_no` | قال لأ | Said no |
| `inbox.engagement.unknown` | مش معروف | Unknown |
| `inbox.engagement.reading_unknown` | مش عارفين بيقرا ولا لأ: علامة القراءة مقفولة | Reading unknown: read receipts are off |
| `inbox.engagement.engaged_hint` | ردّ في آخر {} يوم | Replied in the last {} days |
| `inbox.engagement.reads_no_reply_hint` | قرا آخر {} رسايل ومردّش على ولا واحدة | Read the last {} messages and answered none |
| `inbox.engagement.does_not_read_hint` | آخر {} رسايل وصلت ومتقراش ولا واحدة | The last {} messages arrived and none was read |
| `inbox.engagement.unreachable_hint` | الرسايل مبتوصلش للرقم ده | Messages do not reach this number |
| `inbox.engagement.said_no_hint` | كتب «stop» أو داس «مش مهتم» | Wrote "stop" or pressed "Not interested" |
| `inbox.engagement.unknown_hint` | لسه مفيش رسايل كفاية | Not enough messages yet |
| `inbox.journey.title` | الرحلات | Journeys |
| `inbox.journey.new` | + رحلة جديدة | + New journey |
| `inbox.journey.new_title` | رحلة جديدة | New journey |
| `inbox.journey.subject` | الموضوع | Subject |
| `inbox.journey.subject_hint` | تخصص أو خدمة أو كلمتين | A specialty, a service or a few words |
| `inbox.journey.stage` | المرحلة | Stage |
| `inbox.journey.stage_lead` | ليد | Lead |
| `inbox.journey.stage_booked` | حجز | Booked |
| `inbox.journey.stage_attended` | حضر | Attended |
| `inbox.journey.stage_plan` | عنده خطة علاج | Has a plan |
| `inbox.journey.stage_completed` | خلّص | Completed |
| `inbox.journey.stage_returned` | رجع تاني | Came back |
| `inbox.journey.stage_lost` | مكمّلش | Lost |
| `inbox.journey.lost_reason` | ليه مكمّلش؟ | Why did it stop? |
| `inbox.journey.empty` | لسه مفيش رحلات | No journeys yet |
| `inbox.board.reply` | رسالة {} مستنية رد من {} | {} has waited {} for a reply |
| `inbox.board.hot` | ليد جاهز: كلّمي {} خلال ساعة | Ready lead: call {} within the hour |
| `inbox.board.call_done` | المكالمة خلصت… | Call done… |
| `inbox.board.confirm_number` | هل {} رقم {}؟ | Is {} {}'s number? |
| `inbox.board.window_closing` | الرسايل المجانية لـ {} بتخلص بعد {} | Free messages to {} end in {} |
| `inbox.board.update_number` | رسايلنا ما بتوصلش لـ {}. حدّثي الرقم | Messages do not reach {}. Update the number |
| `inbox.board.send_by_hand` | ابعتي الرسالة دي لـ {} بإيدك | Send this message to {} by hand |
| `inbox.board.yes` | أيوه | Yes |
| `inbox.board.no` | لا | No |
| `inbox.board.outcomes_title` | المكالمة كانت عاملة إيه؟ | How did the call go? |
| `inbox.board.outcome_booked` | حجز | Booked |
| `inbox.board.outcome_reached` | ردّ | Reached |
| `inbox.board.outcome_no_answer` | مردّش | No answer |
| `inbox.board.outcome_not_interested` | مش مهتم | Not interested |
| `inbox.board.outcome_wrong_number` | رقم غلط | Wrong number |
| `inbox.board.outcome_note` | ملاحظة (اختياري) | Note (optional) |
| `inbox.board.outcome_saved` | المكالمة اتسجّلت | Call recorded |
| `inbox.register.lead_match` | الشخص ده كتب للعيادة على واتساب يوم {}. هيتربطوا ببعض. | This person wrote to the clinic on WhatsApp on {}. They will be linked. |
| `inbox.register.same_person` | ده نفس الشخص؟ | Is this the same person? |
| `inbox.register.wrote_on` | كتب يوم {} | Wrote on {} |
| `inbox.register.yes_link` | أيوه، اربطي | Yes, link |
| `inbox.notice.new_message` | رسالة جديدة من {} | New message from {} |
| `inbox.notice.many` | {} رسايل جديدة | {} new messages |
| `inbox.notice.switch` | بلّغيني بالرسايل الجديدة | Tell me about new messages |
| `inbox.notice.switch_desc` | جرس وإشعار ويندوز لما رسالة توصل. ليكي انتي بس. | A bell and a Windows notice when a message arrives. Only for you. |
| `inbox.settings.title` | الرسايل | Messages |
| `inbox.settings.connection` | الربط | Connection |
| `inbox.settings.connection_desc` | فريق Synapse بس اللي يقدر يغيّر الربط. | Only the Synapse team can change the connection. |
| `inbox.settings.state` | الحالة | State |
| `inbox.settings.state_connected` | متوصّل | Connected |
| `inbox.settings.state_stopped` | واقف | Stopped |
| `inbox.settings.state_not_connected` | مش متوصّل | Not connected |
| `inbox.settings.number` | الرقم | Number |
| `inbox.settings.quality` | الجودة | Quality |
| `inbox.settings.quality_high` | عالية | High |
| `inbox.settings.quality_medium` | متوسطة | Medium |
| `inbox.settings.quality_low` | واطية | Low |
| `inbox.settings.daily_limit` | الحد اليومي | Daily limit |
| `inbox.settings.free_used` | رسايل الخدمة المجانية الشهر ده | Free service messages this month |
| `inbox.settings.key_expires` | مفتاح الربط بينتهي | Connection key expires |
| `inbox.settings.send_test` | ابعتي تجربة | Send a test |
| `inbox.settings.test_sent` | التجربة اتبعتت | Test sent |
| `inbox.settings.refresh` | حدّثي | Refresh |
| `inbox.settings.not_connected_title` | الواتساب لسه مش متوصّل | WhatsApp is not connected yet |
| `inbox.settings.not_connected_body` | فريق Synapse هو اللي بيربط رقم العيادة. كلّميهم علشان نبدأ. | The Synapse team connects the clinic's number. Contact them to start. |
| `inbox.settings.reply_limit` | مدة الرد (دقيقة) | Reply limit (minutes) |
| `inbox.settings.reply_limit_desc` | الرسالة اللي تستنى أكتر من كده بتبقى مهمة في «المطلوب دلوقتي». | A message that waits longer than this becomes a task in Do now. |
| `inbox.settings.reply_limit_tip` | الأصلي 30 دقيقة. كل ما يقل الرد بيبقى أسرع، والمهام بتزيد. | Default 30 minutes. Shorter means faster replies, and more tasks. |
| `inbox.settings.manual_limit` | رسايل الإيد في اليوم | Manual messages a day |
| `inbox.settings.manual_limit_desc` | عدد الرسايل اللي الفريق يقدر يبعتها بالإيد من واتساب كل يوم. | How many messages the team may send by hand from WhatsApp each day. |
| `inbox.settings.manual_limit_tip` | الأصلي 50. رسايل كتير من تليفون واحد ممكن تخلّيه يتقفل. | Default 50. Too many messages from one phone can get it blocked. |
| `inbox.settings.notices` | الإشعارات | Notices |
| `inbox.keys.open_inbox` | افتحي الرسائل | Open the Inbox |
| `inbox.keys.move` | اتحركي في القايمة، وافتحي | Move in the list, open |
| `inbox.keys.prev_next` | المحادثة اللي قبل أو اللي بعد | Previous or next conversation |
| `inbox.keys.send_line` | ابعتي / سطر جديد | Send / new line |
| `inbox.keys.book` | احجزي للشخص ده | Book for this person |
| `inbox.keys.close` | اقفلي اللوحة، أو ارجعي للقايمة | Close a sheet, or back to the list |
| `tags.title` | التاجات | Tags |
| `tags.people_count` | {} شخص | {} people |
| `tags.catalogue.desc` | علامات على الناس: اهتماماتهم والعروض وجم منين. تاجات العيادة بتظهر الأول في الاختيار. | Labels for people: interests, offers and where they came from. Clinic tags come first in the picker. |
| `tags.catalogue.col_color` | اللون | Colour |
| `tags.catalogue.col_name` | الاسم | Name |
| `tags.catalogue.col_specialty` | التخصص | Specialty |
| `tags.catalogue.col_kind` | النوع | Kind |
| `tags.catalogue.col_people` | الناس | People |
| `tags.catalogue.col_archived` | مؤرشف | Archived |
| `tags.catalogue.edit` | تعديل التاج | Edit tag |
| `tags.catalogue.search` | دوّري في التاجات | Search tags |
| `tags.catalogue.show_archived` | اعرضي المؤرشف | Show archived |
| `tags.catalogue.archive` | أرشفي | Archive |
| `tags.catalogue.archive_title` | نأرشف «{}»؟ | Archive "{}"? |
| `tags.catalogue.archive_body` | مش هيظهر في الاختيار تاني. اللي عليهم التاج هيفضل عليهم، وتاريخه محفوظ. | It leaves the picker. People who have it keep it, and its history stays. |
| `tags.catalogue.archived` | «{}» اتأرشف | "{}" archived |
| `tags.catalogue.restore` | رجّعيه | Bring back |
| `tags.catalogue.restored` | «{}» رجع | "{}" is back |
| `tags.catalogue.read_only` | السيستم بيحطه، ومينفعش يتعدّل | Added by the system; it cannot be edited |
| `tags.catalogue.what_adds_it` | إيه اللي بيحطه | What adds it |
| `tags.catalogue.empty` | لسه مفيش تاجات. ضيفي أول واحد. | No tags yet. Add the first one. |
| `tags.catalogue.empty_filter` | مفيش تاجات بالشروط دي | No tags match |
| `tags.catalogue.error` | مش قادرين نجيب التاجات دلوقتي | We cannot load the tags right now |
| `tags.catalogue.limit` | الشخص ممكن يبقى عليه لحد 100 تاج | A person can carry up to 100 tags |
| `tags.form.name_en` | الاسم بالإنجليزي | English name |
| `tags.form.name_ar` | الاسم بالعربي (اختياري) | Arabic name (optional) |
| `tags.form.name_desc` | قصير علشان يكفي في الشريحة. بيظهر بلغة كل شاشة. | Short, so it fits on a chip. Shown in the language of each screen. |
| `tags.form.desc_en` | الوصف بالإنجليزي (اختياري) | English description (optional) |
| `tags.form.desc_ar` | الوصف بالعربي (اختياري) | Arabic description (optional) |
| `tags.form.color_desc` | لون من التمن ألوان بتوع الأقسام. | One of the eight department colours. |
| `tags.form.color_n` | لون {} | Colour {} |
| `tags.form.specialty_any` | كل التخصصات | All specialties |
| `tags.form.sub_specialty` | التخصص الفرعي (اختياري) | Sub-specialty (optional) |
| `tags.form.kind_desc` | العادي بيفضل لحد ما يتشال. المؤقت بيخلص بعد كام يوم. «طول ما هو ليد» بيتشال لما الشخص يحجز. | Normal stays until removed. Temporary ends after some days. While a lead ends when the person books. |
| `tags.form.days` | عدد الأيام | Days |
| `tags.form.days_desc` | التاج بيتشال لوحده بعد العدد ده من الأيام. | The tag ends by itself after this many days. |
| `tags.form.days_invalid` | اكتبي عدد أيام من 1 لـ {} | Enter days from 1 to {} |
| `tags.form.name_missing` | اكتبي الاسم بالإنجليزي | Write the English name |
| `tags.form.name_taken` | فيه تاج بنفس الاسم | A tag with this name already exists |
| `tags.form.saved` | التاج اتحفظ | Tag saved |
| `tags.kind.normal` | عادي | Normal |
| `tags.kind.temporary` | مؤقت | Temporary |
| `tags.kind.temporary_days` | مؤقت {} يوم | Temporary, {} days |
| `tags.kind.stage` | طول ما هو ليد | While a lead |
| `tags.kind.system` | سيستم | System |
| `tags.kind.computed` | تلقائي | Automatic |
| `tags.picker.title` | ضيفي تاج | Add a tag |
| `tags.picker.search` | اكتبي علشان تدوّري | Type to search |
| `tags.picker.enter_adds` | Enter يضيف | Enter adds |
| `tags.picker.group_recent` | اتستخدمت قريب | Recently used |
| `tags.picker.group_clinic` | تاجات العيادة | Clinic tags |
| `tags.picker.group_synapse` | تاجات Synapse | Synapse tags |
| `tags.picker.group_system` | تاجات السيستم (بتتحط لوحدها) | System tags (added by themselves) |
| `tags.picker.empty` | مفيش تاج اسمه «{}» | No tag matches "{}" |
| `tags.picker.create` | اعملي «{}» | Create "{}" |
| `tags.picker.days_title` | لمدة كام يوم؟ | For how many days? |
| `tags.picker.add` | ضيفي | Add |
| `tags.picker.added` | «{}» اتضاف | "{}" added |
| `tags.picker.removed` | «{}» اتشال | "{}" removed |
| `tags.picker.undo` | تراجعي | Undo |
| `tags.picker.remove` | شيلي التاج | Remove tag |
| `tags.picker.ends` | بيخلص {} | Ends {} |
| `tags.picker.automatic_tip` | السيستم بيحطه، ومينفعش يتشال بالإيد | Added by the system; it cannot be removed by hand |
| `tags.picker.limit_reached` | الشخص ده عليه 100 تاج. شيلي واحد علشان تضيفي غيره. | This person already has 100 tags. Remove one to add another. |
| `tags.picker.more` | +{} | +{} |
| `tags.filter.has_all` | عليه كلهم | Has all |
| `tags.filter.has_any` | عليه أي واحد | Has any |
| `tags.filter.has_none` | مش عليه ولا واحد | Has none |
| `tags.history.added` | ضافه {} يوم {} | Added by {} on {} |
| `tags.history.removed` | شاله {} يوم {} | Removed by {} on {} |
| `tags.history.ended` | خلص لوحده يوم {} | Ended by itself on {} |
| `tags.system.is_lead` | ليد | Lead |
| `tags.system.is_patient` | مريض | Patient |
| `tags.system.wrote_on_whatsapp` | كتب على واتساب | Wrote on WhatsApp |
| `tags.system.came_from_ad` | جه من إعلان | Came from an ad |
| `tags.system.direct_message` | رسالة مباشرة | Direct message |
| `tags.system.has_whatsapp` | عليه واتساب | Has WhatsApp |
| `tags.system.no_whatsapp` | مفيهوش واتساب | No WhatsApp |
| `tags.system.no_visit_6m` | مفيش زيارة من 6 شهور | No visit for 6 months |
| `tags.system.no_visit_12m` | مفيش زيارة من 12 شهر | No visit for 12 months |
| `tags.system.waiting_for_reply` | مستني رد | Waiting for a reply |
| `tags.system.is_lead_why` | كتب للعيادة ولسه مجاش زيارة | Wrote to the clinic and has no visit yet |
| `tags.system.is_patient_why` | عنده حجز أو زيارة | Has a booking or a visit |
| `tags.system.wrote_on_whatsapp_why` | بعت رسالة على واتساب العيادة | Sent a message to the clinic's WhatsApp |
| `tags.system.came_from_ad_why` | أول رسالة جت من إعلان | The first message came from an ad |
| `tags.system.direct_message_why` | كتب من غير إعلان | Wrote without an ad |
| `tags.system.has_whatsapp_why` | رسالة وصلت للرقم أو جت منه | A message reached the number or came from it |
| `tags.system.no_whatsapp_why` | رسالتين ماقدروش يوصلوا للرقم | Two messages could not reach the number |
| `tags.system.no_visit_why` | محسوبة من تاريخ آخر زيارة | Counted from the last visit date |
| `tags.system.waiting_for_reply_why` | آخر رسالة منه لسه ملهاش رد | Their last message has no answer yet |
| `tags.system.temperature_why` | بيمشي مع الاهتمام | Follows interest |
| `tags.system.engagement_why` | بيمشي مع اللي الشخص بيعمله مع رسايلنا | Follows what the person does with our messages |
| `auth.team.name` | فريق Synapse | Synapse team |
| `auth.team.intro` | لفريق Synapse بس. اكتبي الإيميل والرمز، وبعدين اختاري العيادة. | For the Synapse team only. Enter your e-mail and passcode, then choose the clinic. |
| `auth.team.email` | الإيميل | E-mail |
| `auth.team.passcode` | الرمز | Passcode |
| `auth.team.fill` | اكتبي الإيميل والرمز | Enter the e-mail and the passcode |
| `auth.team.continue` | اعرض العيادات | Show clinics |
| `auth.team.choose_clinic` | اختاري العيادة اللي هتدخليها | Choose the clinic to enter |
| `auth.team.search` | دوّري على عيادة | Search clinics |
| `auth.team.no_clinics` | مفيش عيادة بالاسم ده | No clinic matches |
| `auth.team.enter` | ادخل {} | Enter {} |
| `auth.team.wrong` | الإيميل أو الرمز مش صح. | The e-mail or the passcode is not right. |
| `auth.team.wrong_left` | الإيميل أو الرمز مش صح. المحاولات الباقية: {}. | The e-mail or the passcode is not right. Tries left: {}. |
| `auth.team.locked` | محاولات غلط كتير. جرّبي تاني الساعة {}. | Too many wrong tries. Try again at {}. |
| `auth.team.locked_soon` | محاولات غلط كتير. جرّبي تاني بعد ربع ساعة. | Too many wrong tries. Try again in 15 minutes. |
| `auth.team.other_clinic` | الجهاز ده تبع {}. اختاري العيادة دي، أو استخدمي جهاز من العيادة التانية. | This PC belongs to {}. Choose that clinic, or use a PC of the other clinic. |
| `auth.team.offline` | ده محتاج نت. وصّلي النت وجرّبي تاني. | This needs the internet. Connect and try again. |
| `inbox.settings.home_desc` | ربط واتساب، وحد الرد، وتنبيهاتك. | WhatsApp connection, reply limit and your own notices. |
| `inbox.settings.reply_limit_range` | اكتبي دقايق من 5 لـ 1440. | Enter minutes from 5 to 1440. |
| `inbox.settings.manual_limit_range` | اكتبي رقم من 0 لـ 500. | Enter a number from 0 to 500. |
| `inbox.settings.saved` | إعدادات الرسايل اتحفظت | Message settings saved |
| `inbox.settings.read_only` | اللي يقدر يغيّر إعدادات العيادة بس هو اللي يغيّر دول. | Only members who may change the clinic's settings can change these. |
| `inbox.settings.not_available` | لسه مش متاح. هييجي في تحديث جاي. | Not available yet. This comes in a coming update. |
| `inbox.settings.refreshed` | بيانات الربط اتحدّثت | Connection details refreshed |
| `inbox.settings.test_to` | ابعتي الاختبار لـ | Send the test to |
| `inbox.settings.test_to_hint` | رقم واتساب، بكود الدولة | A WhatsApp number, with the country code |
| `inbox.settings.team_only` | بيظهر لفريق Synapse بس. | Shown to the Synapse team only. |
| `inbox.list.search_help` | بيدوّر على اسم أو رقم أو كلمة من آخر رسالة | Finds a name, a number or a word from the last message |
| `inbox.manual.needs_person` | حدّدي الأول مين اللي بيكتب | Say who is writing first |
| `inbox.manual.text_help` | تقدري تعدّلي الكلام قبل ما واتساب يفتح | You can change the text before WhatsApp opens |
| `inbox.manual.text_missing` | اكتبي الرسالة الأول | Write the message first |
| `inbox.person.do_not_message_on` | الرسايل للشخص ده اتوقفت | Messages to this person are stopped |
| `inbox.notice.body` | «{}» | "{}" |
| `inbox.notice.many_body` | افتحي الرسايل علشان تقريها | Open the Inbox to read them |
| `inbox.message.reason_token_expired` | ما اتبعتتش: مفتاح واتساب العيادة خلص. فريق Synapse هيجدده. | Not sent: the clinic's WhatsApp key has expired. The Synapse team renews it. |
| `inbox.person.link_waiting` | هيتربط لما النت يرجع | Will link when online |
| `inbox.register.same_person_body` | حد باسم قريب كتب على واتساب في آخر 30 يوم. الربط بيحفظ رسايله والإعلان على الملف ده. | Someone with a similar name wrote on WhatsApp in the last 30 days. Linking keeps their messages and the ad on this file. |
| `inbox.register.not_same` | لأ، شخص تاني | No, someone else |
| `inbox.journey.kind_department` | تخصص | Specialty |
| `inbox.journey.kind_item` | خدمة | Service |
| `inbox.journey.kind_free` | كتابة حرة | Free text |
| `inbox.journey.change_stage` | تغيير المرحلة | Change stage |
| `inbox.journey.lost_reason_hint` | مثلاً: راح عيادة تانية | For example: chose another clinic |
| `inbox.journey.lost_reason_missing` | اكتبي السبب | Write why it stopped |
| `inbox.journey.subject_missing` | اختاري أو اكتبي الموضوع | Choose or write the subject |
| `inbox.journey.lost_with` | مكمّلش: {} | Lost: {} |
| `inbox.journey.first_enquiry` | أول استفسار | First enquiry |
| `inbox.journey.saved` | الرحلة اتحفظت | Journey saved |
| `inbox.journey.choose` | اختيار… | Choose… |
| `patients.views.leads` | الليدز | Leads |
| `inbox.person.came_ad_hidden` | من إعلان | From an ad |
| `inbox.question.offline` | الإجابة محتاجة نت. خانة الرد هتفتح بعد الإجابة. | Answering needs the internet. The reply box opens once this is answered. |
| `tags.filter.help` | عليه كلهم: كل التاجات اللي اخترتيها. عليه أي واحد: واحد على الأقل. مش عليه ولا واحد: ولا واحد منهم. التاجات التلقائية بتتحسب من بيانات العيادة. | Has all: every chosen tag. Has any: at least one. Has none: none of them. Automatic tags are worked out from the clinic's data. |
| `inbox.temperature.hot_days` | جاهز: رد خلال آخر (أيام) | Ready: replied in the last (days) |
| `inbox.temperature.hot_days_desc` | الرد السريع بيخلي الشخص جاهز العدد ده من الأيام. | A fast reply keeps a person ready for this many days. |
| `inbox.board.alert_reply` | {} في انتظار رد | {} is waiting for a reply |
| `inbox.board.outcome_needs_internet` | اتسجلت المكالمة. تغيير الرسائل محتاج إنترنت: اعمليه من الملف لما النت يرجع | Call recorded. The change to messages needs the internet: make it from the profile when online |
| `inbox.manual.clinic_number_note` | الردود بتوصل للرسائل بس لو واتساب على الجهاز ده شغال برقم العيادة. | Answers reach the Inbox only when WhatsApp on this PC uses the clinic's number. |
| `inbox.whatsapp.change` | تغيير حالة واتساب | Change WhatsApp state |
| `inbox.whatsapp.saved` | اتحفظت حالة واتساب | WhatsApp state saved |
| `patients.view_count` | {} ({}) | {} ({}) |
| `inbox.board.answer_saved` | اتحفظت الإجابة | Answer saved |
| `patients.timeline.t_message_outcome` | مكالمة بعد الرسايل: {} | Call after messages: {} |
| `guide.hints.att_reply` | فيه حد مستني أكتر من حد الرد. افتحي المحادثة وردي. | Someone has waited past the reply limit. Open the conversation and answer. |
| `guide.hints.att_hot_lead` | العميل ده بيرد بسرعة. كلميه دلوقتي، وبعدها اختاري نتيجة المكالمة. | This lead answers fast. Call now, then pick what came of the call. |
| `guide.hints.att_confirm_number` | اتكتب رقم في المحادثة. قولي هل هو رقم الشخص ده. | A number was typed in the chat. Say whether it is this person's. |
| `guide.hints.att_window_closing` | رسالتنا مالهاش رد والرسايل المجانية قربت تخلص. تابعي دلوقتي. | Our message has no answer and free messages end soon. Follow up now. |
| `guide.hints.att_update_number` | الرسايل مش بتوصل للرقم ده. اطلبي رقم جديد وغيريه في الملف. | Messages do not reach this number. Ask for a new number and change it on the profile. |
| `guide.hints.att_send_by_hand` | افتحي واتساب على الجهاز ده، ابعتي الرسالة، وبعدها قولي إنها اتبعتت. | Open WhatsApp on this PC, send the message, then say it was sent. |
| `tags.help.title` | التاجات بتعلّم على الناس. ضيفي تاج، عدّليه، أو أرشفيه لما مايبقاش مستخدم. | Tags label people. Add a tag, change it, or archive it when it is no longer used. |
| `tags.help.search` | بيدوّر على التاج باسمه الإنجليزي أو العربي. | Finds a tag by its English or Arabic name. |
| `tags.help.saving` | بيحفظ آخر تعديل… | Saving the last change… |
| `tags.help.name_en` | لازم. بيظهر في الشاشات الإنجليزي، وفي الشاشات العربي كمان لو مفيش اسم عربي. | Needed. English screens show it, and Arabic screens too when there is no Arabic name. |
| `tags.help.name_ar` | لو فاضي، الشاشات العربي بتعرض الاسم الإنجليزي. | Left empty, Arabic screens show the English name. |
| `tags.help.desc_en` | بيقول التاج معناه إيه. بيظهر لما حد يسأل الشخص ده عليه التاج ليه. | Says what the tag means. It shows when someone asks why a person has this tag. |
| `tags.help.desc_ar` | لو فاضي، الشاشات العربي بتعرض الوصف الإنجليزي. | Left empty, Arabic screens show the English description. |
| `tags.help.sub_specialty` | مجال أضيق جوه التخصص، بيظهر جنبه في القايمة. | A narrower field inside the specialty, shown next to it in the list. |
| `tags.help.days` | بيتحسب من يوم ما التاج يتحط على الشخص. | Counted from the day the tag is put on the person. |
| `inbox.settings.title_help` | واتساب العيادة: متوصل ولا لأ، رسالة تجربة، التنبيهات وحدود الرد. | The clinic's WhatsApp: whether it is connected, a test message, notices and the limits for replies. |
| `inbox.settings.test_to_help` | استخدمي موبايل معاكي، علشان تشوفي الرسالة بتوصل. | Use a phone you have with you, to see that the message arrives. |
| `inbox.settings.saving_reason` | بيحفظ آخر تعديل… | Saving the last change… |
| `inbox.temperature.settings_help` | حدّدي الدقايق والأيام اللي بتقرر الشخص جاهز ولا مهتم ولا هادي. «رجّعي الأرقام الأصلية» بيرجّع الأرقام الأولانية. | Set the minutes and days that decide when a person is ready, interested or quiet. Back to defaults puts the first numbers back. |
| `inbox.journey.subject_help` | الشخص جاي علشان إيه، علشان العيادة تتابعه لحد الحجز. | What the person came for, so the clinic can follow it until a booking. |
| `inbox.journey.lost_reason_help` | بيتحفظ على الرحلة، علشان العيادة تعرف الناس بتوقف ليه. | Kept on the journey, so the clinic can see why people stop. |
| `inbox.person.link_search_help` | بيدوّر على مريض بالاسم أو الموبايل. اختاري المريض اللي هو الشخص ده. | Finds a patient by name or phone. Pick the patient who is this person. |
| `devices.this_pc.display_size` | حجم العرض | Display size |
| `devices.this_pc.display_size_description` | قد إيه كل حاجة باينة كبيرة على الجهاز ده. كل جهاز تاني بيفضل على الحجم بتاعه. | How big everything looks on this PC. Other PCs keep their own size. |
| `devices.this_pc.display_size_help` | صغّري الشاشات عشان تشوفي حاجات أكتر مرة واحدة، أو كبّريها عشان القراية تبقى أسهل. من أي مكان في البرنامج: Ctrl و + بيكبّر، Ctrl و - بيصغّر، و Ctrl و 0 بيرجّع الحجم المعتاد للجهاز ده. | Make the screens smaller to see more at once, or bigger to read more easily. From anywhere in the app: Ctrl and + makes it bigger, Ctrl and - smaller, and Ctrl and 0 goes back to this PC's usual size. |
| `permissions.automation.view.title` | عرض الأتمتة | See automation |
| `permissions.automation.view.hint` | فتح الأتمتة: الـ flows والقواعد والرسايل وأرقامهم. من غير ما يتغيّر حاجة. | Open Automation: flows, rules, messages and their numbers. Nothing can be changed. |
| `permissions.automation.manage.title` | إدارة الأتمتة | Manage automation |
| `permissions.automation.manage.hint` | تعديل وتشغيل الـ flows والقواعد، وبعت القوالب لميتا للمراجعة، وتغيير قواعد الرسايل. | Edit and switch on flows and rules, send templates to Meta for review, and change the messaging rules. |
| `permission_groups.automation` | الأتمتة | Automation |
| `automation.help.event.message_received.name` | وصلت رسالة | Message received |
| `automation.help.event.message_received.description` | الشخص بعت رسالة على واتساب. | The person sent a message on WhatsApp. |
| `automation.help.event.message_received.example` | ليد كتب «الزراعة بكام؟» | A lead writes "How much are implants?" |
| `automation.help.event.message_received.when` | عشان الرد على الرسايل الجديدة على طول، زي سباق الـ ٧٢ ساعة. | To answer new messages at once, like the 72-hour race. |
| `automation.help.event.replied.name` | الشخص ردّ | Person replied |
| `automation.help.event.replied.description` | الشخص ردّ على رسالة مننا، بكلام أو بزرار. | The person answered one of our messages, with text or a button. |
| `automation.help.event.replied.example` | داس «احجز ميعاد» تحت التذكير | Pressed "Book a time" under a reminder |
| `automation.help.event.replied.when` | للمتابعة لما حد يرد، أو للتوجيه حسب الزرار اللي اختاره. | To move on when someone answers, or to route by the button they chose. |
| `automation.help.event.message_sent.name` | الرسالة اتبعتت | Message sent |
| `automation.help.event.message_sent.description` | رسالة مننا خرجت للشخص. | One of our messages left for the person. |
| `automation.help.event.message_sent.example` | التذكير بالميعاد اتبعت | The appointment reminder was sent |
| `automation.help.event.message_sent.when` | لعدّ أو متابعة اللي اتبعت. | To count or follow what was sent. |
| `automation.help.event.message_delivered.name` | الرسالة وصلت | Message delivered |
| `automation.help.event.message_delivered.description` | واتساب وصّل رسالتنا لتليفون الشخص. | WhatsApp delivered our message to the person's phone. |
| `automation.help.event.message_delivered.example` | علامتين صح على التذكير | Two ticks on the reminder |
| `automation.help.event.message_delivered.when` | للتأكد إن الرقم شغّال قبل الخطوة الجاية. | To know the number works before the next step. |
| `automation.help.event.message_read.name` | الرسالة اتقرت | Message read |
| `automation.help.event.message_read.description` | الشخص فتح رسالتنا. | The person opened our message. |
| `automation.help.event.message_read.example` | علامات زرقا على العرض | Blue ticks on the offer |
| `automation.help.event.message_read.when` | لمتابعة اللي قرا ومردّش. | To follow up with people who read but did not answer. |
| `automation.help.event.message_failed.name` | الرسالة موصلتش | Message failed |
| `automation.help.event.message_failed.description` | واتساب ماقدرش يوصّل رسالتنا. | WhatsApp could not deliver our message. |
| `automation.help.event.message_failed.example` | الرقم مفيهوش واتساب | The number has no WhatsApp |
| `automation.help.event.message_failed.when` | عشان الاستقبال يتصل بداله. | To ask reception to call instead. |
| `automation.help.event.stop.name` | قال وقف | Said stop |
| `automation.help.event.stop.description` | الشخص طلب مايوصلوش رسايل. | The person asked not to receive messages. |
| `automation.help.event.stop.example` | كتب «وقف» | Wrote "stop" |
| `automation.help.event.stop.when` | للتسجيل بس: اللي قال وقف مابيوصلوش أي رسالة من النظام. | Only to record it: nobody who said stop gets a system message. |
| `automation.help.event.not_interested.name` | مش مهتم | Not interested |
| `automation.help.event.not_interested.description` | الشخص اتعلّم عليه مش مهتم. | The person was marked not interested. |
| `automation.help.event.not_interested.example` | الاستقبال اختار «مش مهتم» بعد مكالمة | Reception chose "Not interested" after a call |
| `automation.help.event.not_interested.when` | لإيقاف flows المبيعات. | To stop sales flows and keep the record clean. |
| `automation.help.event.lead_created.name` | ليد جديد | New lead |
| `automation.help.event.lead_created.description` | حد جديد كلّم العيادة وبقى ليد. | Someone new wrote to the clinic and became a lead. |
| `automation.help.event.lead_created.example` | شخص كتب من إعلان لأول مرة | A person writes from an ad for the first time |
| `automation.help.event.lead_created.when` | لبدء سباق الـ ٧٢ ساعة للناس الجداد. | To start the 72-hour race for new people. |
| `automation.help.event.became_patient.name` | بقى مريض | Became a patient |
| `automation.help.event.became_patient.description` | ليد حجز أو جه، وبقى مريض. | A lead booked or came, and is now a patient. |
| `automation.help.event.became_patient.example` | ليد من إعلان حجز كشف | A lead from an ad booked a check-up |
| `automation.help.event.became_patient.when` | لقفل flows المبيعات وبدء رسايل الترحيب. | To end sales flows and start welcome messages. |
| `automation.help.event.temperature_changed.name` | الاهتمام اتغير | Interest changed |
| `automation.help.event.temperature_changed.description` | اهتمام الشخص اتغير، مثلًا بقى جاهز. | The person's interest moved, for example to Ready. |
| `automation.help.event.temperature_changed.example` | من مهتم لجاهز | Went from Interested to Ready |
| `automation.help.event.temperature_changed.when` | للتحرك بسرعة مع اللي لسه بقى جاهز. | To act fast on people who just became Ready. |
| `automation.help.event.score_changed.name` | التقييم اتغير | Score changed |
| `automation.help.event.score_changed.description` | الذكاء الاصطناعي أو الاستقبال غيّر تقييم محادثة الشخص. | The AI or reception changed the rating of the person's conversation. |
| `automation.help.event.score_changed.example` | الذكاء الاصطناعي إداله 82 | The AI gave 82 |
| `automation.help.event.score_changed.when` | للاتصال باللي تقييمه طلع. | To call people whose rating went up. |
| `automation.help.event.tag_added.name` | اتحط تاج | Tag added |
| `automation.help.event.tag_added.description` | اتحط تاج على الشخص. | A tag was put on the person. |
| `automation.help.event.tag_added.example` | اتحط «مهتم بالتقسيط» | "Interested in instalments" was added |
| `automation.help.event.tag_added.when` | لبدء flow لما الاستقبال يعلّم على حد. | To start a flow when reception marks someone. |
| `automation.help.event.tag_removed.name` | اتشال تاج | Tag removed |
| `automation.help.event.tag_removed.description` | تاج اتشال من على الشخص أو مدته خلصت. | A tag was taken off the person, or it ran out. |
| `automation.help.event.tag_removed.example` | «عرض الشهر» خلص | "Offer this month" ended |
| `automation.help.event.tag_removed.when` | للمتابعة لما تاج مؤقت يخلص. | To follow up when a temporary tag ends. |
| `automation.help.event.appointment_booked.name` | اتحجز ميعاد | Appointment booked |
| `automation.help.event.appointment_booked.description` | اتحجز ميعاد للشخص من أي مكان. | A visit was booked for the person, from any channel. |
| `automation.help.event.appointment_booked.example` | اتحجز كشف يوم السبت | Booked a check-up for Saturday |
| `automation.help.event.appointment_booked.when` | للتذكيرات، وكهدف لـ flows المبيعات. | For reminders, and as the goal of sales flows. |
| `automation.help.event.appointment_confirmed.name` | الميعاد اتأكد | Appointment confirmed |
| `automation.help.event.appointment_confirmed.description` | الشخص أكّد إنه جاي. | The person confirmed they will come. |
| `automation.help.event.appointment_confirmed.example` | أكّد في مكالمة التذكير | Confirmed on the reminder call |
| `automation.help.event.appointment_confirmed.when` | لإيقاف باقي التذكيرات. | To stop further reminders. |
| `automation.help.event.appointment_moved.name` | الميعاد اتنقل | Appointment moved |
| `automation.help.event.appointment_moved.description` | الميعاد اتنقل ليوم أو ساعة تانية. | The visit was moved to another day or time. |
| `automation.help.event.appointment_moved.example` | اتنقل من الاتنين للأربع | Moved from Monday to Wednesday |
| `automation.help.event.appointment_moved.when` | لبعت الميعاد الجديد. | To send the new time. |
| `automation.help.event.appointment_cancelled.name` | الميعاد اتلغى | Appointment cancelled |
| `automation.help.event.appointment_cancelled.description` | الميعاد اتلغى. | The visit was cancelled. |
| `automation.help.event.appointment_cancelled.example` | اتلغى في التليفون | Cancelled by phone |
| `automation.help.event.appointment_cancelled.when` | لعرض ميعاد تاني. | To offer another time. |
| `automation.help.event.no_show.name` | مجاش | Did not come |
| `automation.help.event.no_show.description` | الشخص مجاش الميعاد. | The person did not come to the appointment. |
| `automation.help.event.no_show.example` | اتعلّم «مجاش» آخر اليوم | Marked "Did not come" at the end of the day |
| `automation.help.event.no_show.when` | لمتابعة اللي مجوش. | For a no-show follow-up. |
| `automation.help.event.patient_arrived.name` | وصل | Arrived |
| `automation.help.event.patient_arrived.description` | الشخص وصل العيادة. | The person arrived at the clinic. |
| `automation.help.event.patient_arrived.example` | اتسجل وصوله في الاستقبال | Checked in at reception |
| `automation.help.event.patient_arrived.when` | كهدف للتذكيرات، أو للترحيب. | As the goal of reminders, or to say welcome. |
| `automation.help.event.visit_recorded.name` | الزيارة اتسجلت | Visit recorded |
| `automation.help.event.visit_recorded.description` | زيارة الدكتور اتحفظت. | The doctor's visit was saved. |
| `automation.help.event.visit_recorded.example` | الكشف اتحفظ | The check-up was saved |
| `automation.help.event.visit_recorded.when` | للشكر أو لطلب تقييم. | For a thank-you or a review request. |
| `automation.help.event.service_recorded.name` | اتسجلت خدمة | Service recorded |
| `automation.help.event.service_recorded.description` | خدمة اتسجلت في زيارة، مرة واحدة لكل زيارة وخدمة. | A service was recorded in a visit, once per visit and service. |
| `automation.help.event.service_recorded.example` | اتسجل حشو عصب | Root canal recorded |
| `automation.help.event.service_recorded.when` | للخطوة الجاية بعد العلاج، زي الطربوش بعد حشو العصب. | For the next step after a treatment, like a crown after a root canal. |
| `automation.help.event.diagnosis_recorded.name` | اتسجل تشخيص | Diagnosis recorded |
| `automation.help.event.diagnosis_recorded.description` | الدكتور كتب تشخيص في زيارة. | The doctor wrote a diagnosis in a visit. |
| `automation.help.event.diagnosis_recorded.example` | اتشخّص التهاب لثة | Gum disease diagnosed |
| `automation.help.event.diagnosis_recorded.when` | لمتابعة اللي الدكتور لقاه. | To follow up on what the doctor found. |
| `automation.help.event.payment_received.name` | اتدفع فلوس | Payment received |
| `automation.help.event.payment_received.description` | الشخص دفع في العيادة. | The person paid at the clinic. |
| `automation.help.event.payment_received.example` | دفع أول قسط | Paid the first instalment |
| `automation.help.event.payment_received.when` | للشكر، أو لعدّ الفلوس بعد الـ flow. | For a thank-you, or to count money after the flow. |
| `automation.help.event.instalment_late.name` | قسط متأخر | Instalment late |
| `automation.help.event.instalment_late.description` | قسط عدّى ميعاده من غير ما يتدفع. | An instalment passed its date without payment. |
| `automation.help.event.instalment_late.example` | القسط التاني متأخر أسبوع | The second instalment is a week late |
| `automation.help.event.instalment_late.when` | لتذكير بلطف. | For a polite reminder. |
| `automation.help.event.task_outcome.name` | المكالمة خلصت | Call done |
| `automation.help.event.task_outcome.description` | الاستقبال كتب نتيجة مكالمة الـ flow. | Reception wrote the result of a flow's call. |
| `automation.help.event.task_outcome.example` | «حجز» بعد المكالمة | "Booked" after the call |
| `automation.help.event.task_outcome.when` | عشان الـ flow يكمّل بعد المكالمة. | To continue a flow after a call. |
| `automation.help.event.flow_entered.name` | دخل flow | Entered a flow |
| `automation.help.event.flow_entered.description` | الشخص دخل flow. | The person entered a flow. |
| `automation.help.event.flow_entered.example` | دخل «طربوش بعد حشو العصب» | Entered "Crown after root canal" |
| `automation.help.event.flow_entered.when` | لإضافة تاج أو تنبيه لما حد يبدأ flow. | To tag or notify when someone starts a flow. |
| `automation.help.event.flow_ended.name` | الـ flow خلص | Flow ended |
| `automation.help.event.flow_ended.description` | الشخص خرج من flow لأي سبب. | The person left a flow, for any reason. |
| `automation.help.event.flow_ended.example` | flow المتابعة خلص | The recall flow ended |
| `automation.help.event.flow_ended.when` | لبدء الـ flow اللي بعده. | To start the next flow. |
| `automation.help.event.goal_reached.name` | وصل للهدف | Goal reached |
| `automation.help.event.goal_reached.description` | الشخص وصل لهدف الـ flow، مثلًا حجز. | The person reached a flow's goal, for example booked. |
| `automation.help.event.goal_reached.example` | حجز أثناء السباق | Booked during the race |
| `automation.help.event.goal_reached.when` | للشكر أو لعدّ النجاحات. | To thank or count successes. |
| `automation.help.event.every_night.name` | كل ليلة | Every night |
| `automation.help.event.every_night.description` | بيتشيك مرة كل ليلة على كل شخص. | Checked once a night for each person. |
| `automation.help.event.every_night.example` | كل ليلة، اللي مجاش من ٦ شهور | Every night, people with no visit in 6 months |
| `automation.help.event.every_night.when` | للمتابعات اللي بتعتمد على مرور الوقت. | For recalls that depend on time passing. |
| `automation.help.event.birthday.name` | عيد الميلاد | Birthday |
| `automation.help.event.birthday.description` | النهارده عيد ميلاد الشخص. | Today is the person's birthday. |
| `automation.help.event.birthday.example` | عيد ميلاد سارة | Sara's birthday |
| `automation.help.event.birthday.when` | لتهنئة أو هدية صغيرة. | For a greeting or a small gift. |
| `automation.help.event.fixed_date.name` | تاريخ محدد | A fixed date |
| `automation.help.event.fixed_date.description` | تاريخ متحدد قبلها. | A date chosen in advance. |
| `automation.help.event.fixed_date.example` | أول يوم رمضان | The first day of Ramadan |
| `automation.help.event.fixed_date.when` | لرسايل المواسم. | For seasonal messages. |
| `automation.help.event.by_hand.name` | يدوي | By hand |
| `automation.help.event.by_hand.description` | حد من الفريق دخّل الشخص بإيده. | A member put the person in by hand. |
| `automation.help.event.by_hand.example` | اتدخّل من الملف | Entered from the profile |
| `automation.help.event.by_hand.when` | للحالات اللي الاستقبال بيقرّرها. | For one-off cases reception decides. |
| `automation.help.condition.tags.name` | التاجات | Tags |
| `automation.help.condition.tags.description` | الشخص عنده بعض أو كل أو ولا تاج من اللي اتختاروا (والمحسوبة كمان). | Whether the person has some, all or none of the chosen tags (computed ones too). |
| `automation.help.condition.tags.example` | عنده «مهتم بالتقسيط» | Has "Interested in instalments" |
| `automation.help.condition.tags.when` | لاختيار الناس باللي الاستقبال أو القواعد علّموا عليه. | To pick people by what reception or rules marked. |
| `automation.help.condition.lifecycle.name` | ليد ولا مريض | Lead or patient |
| `automation.help.condition.lifecycle.description` | الشخص ليد ولا مريض شغّال ولا مش نشط. | Whether the person is a lead, an active patient or inactive. |
| `automation.help.condition.lifecycle.example` | ليد | Is a lead |
| `automation.help.condition.lifecycle.when` | عشان رسايل المبيعات ماتروحش للمرضى، أو العكس. | To keep sales messages away from patients, or the other way round. |
| `automation.help.condition.department.name` | القسم | Department |
| `automation.help.condition.department.description` | قسم الحدث، أو قسم آخر زيارة للشخص. | The department of the event, or of the person's last visit. |
| `automation.help.condition.department.example` | الأسنان | Dentistry |
| `automation.help.condition.department.when` | للعيادات اللي فيها أكتر من تخصص. | For clinics with several specialties. |
| `automation.help.condition.source.name` | المصدر | Source |
| `automation.help.condition.source.description` | الشخص جه منين. | Where the person came from. |
| `automation.help.condition.source.example` | جه من فيسبوك | Came from Facebook |
| `automation.help.condition.source.when` | للتعامل مع ليدز الإعلانات بشكل مختلف. | To treat ad leads differently. |
| `automation.help.condition.first_ad.name` | جه من إعلان | Came from an ad |
| `automation.help.condition.first_ad.description` | أول تواصل للشخص كان من إعلان ولا لأ. | Whether the person's first contact was an ad. |
| `automation.help.condition.first_ad.example` | أول رسالة من إعلان واتساب | First message from a click-to-WhatsApp ad |
| `automation.help.condition.first_ad.when` | لسباق الـ ٧٢ ساعة. | For the 72-hour race. |
| `automation.help.condition.event_item.name` | خدمة أو تشخيص الحدث | The event's service or diagnosis |
| `automation.help.condition.event_item.description` | الخدمة أو التشخيص اللي في الحدث. | The service or diagnosis the event carries. |
| `automation.help.condition.event_item.example` | حشو عصب | Root canal |
| `automation.help.condition.event_item.when` | للقواعد على أحداث العلاج. | For rules on treatment events. |
| `automation.help.condition.event_tag.name` | تاج الحدث | The event's tag |
| `automation.help.condition.event_tag.description` | التاج اللي اتحط أو اتشال. | The tag that was added or removed. |
| `automation.help.condition.event_tag.example` | اتحط «VIP» | "VIP" was added |
| `automation.help.condition.event_tag.when` | للقواعد على أحداث التاجات. | For rules on tag events. |
| `automation.help.condition.visits.name` | عدد الزيارات | Number of visits |
| `automation.help.condition.visits.description` | الشخص زار كام مرة. | How many visits the person has had. |
| `automation.help.condition.visits.example` | زيارتين على الأقل | At least 2 visits |
| `automation.help.condition.visits.when` | للتفرقة بين أول مرة والمتعودين. | To tell first-timers from regulars. |
| `automation.help.condition.days_since_visit.name` | أيام من آخر زيارة | Days since the last visit |
| `automation.help.condition.days_since_visit.description` | بقاله قد إيه من آخر زيارة. | How long since the person's last visit. |
| `automation.help.condition.days_since_visit.example` | أكتر من ١٨٠ يوم | More than 180 days |
| `automation.help.condition.days_since_visit.when` | للمتابعات. | For recalls. |
| `automation.help.condition.temperature.name` | الاهتمام | Interest |
| `automation.help.condition.temperature.description` | جاهز، مهتم، هادي، مش مهتم، مش بنوصله أو جديد. | Ready, Interested, Quiet, Not interested, Can't reach or New. |
| `automation.help.condition.temperature.example` | جاهز | Is Ready |
| `automation.help.condition.temperature.when` | للاتصال بالأقرب للحجز الأول. | To call those closest to booking first. |
| `automation.help.condition.ai_grade.name` | تقييم المحادثة | Conversation grade |
| `automation.help.condition.ai_grade.description` | تقييم آخر محادثة للشخص، من الذكاء الاصطناعي أو الاستقبال. | The grade of the person's last conversation, from the AI or reception. |
| `automation.help.condition.ai_grade.example` | متقيّم جاهز | Graded Ready |
| `automation.help.condition.ai_grade.when` | للتحرك باللي الشخص قاله. | To act on what the person said. |
| `automation.help.condition.ai_score.name` | درجة المحادثة | Conversation score |
| `automation.help.condition.ai_score.description` | الدرجة من ٠ لـ ١٠٠ لآخر محادثة. | The score 0 to 100 of the last conversation. |
| `automation.help.condition.ai_score.example` | ٧٠ أو أكتر | 70 or more |
| `automation.help.condition.ai_score.when` | لاختيارات أدق من التقييم. | For finer choices than the grade. |
| `automation.help.condition.wa_state.name` | واتساب | WhatsApp |
| `automation.help.condition.wa_state.description` | واتساب الرقم مؤكد ولا مش معروف ولا مش موجود. | Whether the number's WhatsApp is confirmed, unknown or missing. |
| `automation.help.condition.wa_state.example` | واتساب مؤكد | WhatsApp confirmed |
| `automation.help.condition.wa_state.when` | للبعت بالإيد أو الاتصال لو مفيش. | To send by hand or call when there is none. |
| `automation.help.condition.permission.name` | الموافقة | Permission |
| `automation.help.condition.permission.description` | الشخص وافق على الرسايل ولا لأ. | Whether the person gave permission for messages. |
| `automation.help.condition.permission.example` | موافق | Permission given |
| `automation.help.condition.permission.when` | للحذر مع اللي عمره ما كتب الأول. | To be careful with people who never wrote first. |
| `automation.help.condition.in_flow.name` | جوّه flow | In a flow |
| `automation.help.condition.in_flow.description` | الشخص جوّه flow دلوقتي (أي واحد، رعاية، مبيعات أو واحد معيّن). | Whether the person is inside a flow now (any, care, sales or a chosen one). |
| `automation.help.condition.in_flow.example` | مش جوّه أي flow مبيعات | Not in any sales flow |
| `automation.help.condition.in_flow.when` | لتجنّب flowين مع بعض. | To avoid sending two flows at once. |
| `automation.help.condition.replied.name` | ردّ | Replied |
| `automation.help.condition.replied.description` | الشخص ردّ من بعد آخر رسالة في الـ flow ولا لأ. | Whether the person answered since the flow's last message. |
| `automation.help.condition.replied.example` | ردّ | Replied |
| `automation.help.condition.replied.when` | للتفريع على الرد. | To branch on an answer. |
| `automation.help.condition.button.name` | الزرار اللي اختاره | Button chosen |
| `automation.help.condition.button.description` | الشخص داس على أنهي زرار تحت رسالة الـ flow. | Which button the person pressed under the flow's message. |
| `automation.help.condition.button.example` | داس «احجز ميعاد» | Pressed "Book a time" |
| `automation.help.condition.button.when` | لتوجيه الناس حسب اختيارهم. | To route people by their choice. |
| `automation.help.condition.read.name` | قرا | Read |
| `automation.help.condition.read.description` | الشخص قرا رسالة الـ flow ولا لأ. | Whether the person read the flow's message. |
| `automation.help.condition.read.example` | قرا | Read |
| `automation.help.condition.read.when` | لمتابعة اللي قرا ومردّش. | To follow up with people who read and did not answer. |
| `automation.help.condition.booked.name` | حجز | Booked |
| `automation.help.condition.booked.description` | الشخص حجز من بعد آخر رسالة في الـ flow ولا لأ. | Whether the person booked since the flow's last message. |
| `automation.help.condition.booked.example` | حجز | Booked |
| `automation.help.condition.booked.when` | للإيقاف أو الشكر. | To stop or thank. |
| `automation.help.step.message.name` | رسالة | Message |
| `automation.help.step.message.description` | بتبعت قالب أو رسالة محادثة بالطريقة المختارة؛ ولو فشلت بتجرّب البديل. | Sends a template or a conversation message, by the chosen method; if it fails, the next method is tried. |
| `automation.help.step.message.example` | «ميعاد الطربوش بتاعك جه» | "Your crown appointment is due" |
| `automation.help.step.message.when` | للكلام مع الشخص. بره شباك الـ ٢٤ ساعة لازم قالب مقبول من ميتا. | To talk to the person. Outside the 24-hour window an approved template is needed. |
| `automation.help.step.wait.name` | استنى | Wait |
| `automation.help.step.wait.description` | بيستنى مدة، أو لحد ساعة معيّنة، أو لحد ما حاجة تحصل، أو قبل الميعاد بوقت. | Waits for a time, until a time of day, until something happens, or relative to the appointment. |
| `automation.help.step.wait.example` | ٣ أيام وبعدين لحد الساعة ١٠ | 3 days, then until 10:00 |
| `automation.help.step.wait.when` | بين الرسايل، أو قبل التذكير. | Between messages, or before a reminder. |
| `automation.help.step.branch.name` | لو | If / else |
| `automation.help.step.branch.description` | بيشيك على شرط وياخد ناحية أيوه أو لأ. | Checks a condition and takes the yes or the no side. |
| `automation.help.step.branch.example` | لو ردّ أو حجز | If replied or booked |
| `automation.help.step.branch.when` | للرد على الناس بشكل مختلف. | To answer people differently. |
| `automation.help.step.tag.name` | تاج | Tag |
| `automation.help.step.tag.description` | بيحط أو بيشيل تاج، لعدد أيام لو عايز. | Adds or removes a tag, for a number of days if wanted. |
| `automation.help.step.tag.example` | إضافة «عرض الشهر» لمدة ٣٠ يوم | Add "Offer this month" for 30 days |
| `automation.help.step.tag.when` | للتعليم على الناس للقواعد والقوايم بعدين. | To mark people for later rules and lists. |
| `automation.help.step.stage.name` | مرحلة الرحلة | Journey stage |
| `automation.help.step.stage.description` | بيفتح أو بينقل رحلة الشخص لخدمة. | Opens or moves the person's journey for a service. |
| `automation.help.step.stage.example` | «طربوش» في مرحلة الخطة | "Crown" at Plan |
| `automation.help.step.stage.when` | لمتابعة العلاجات اللي لسه ماتعملتش. | To follow treatments not yet done. |
| `automation.help.step.task.name` | مهمة للاستقبال | Task for reception |
| `automation.help.step.task.description` | بتحط مكالمة في «اعمل دلوقتي» عند الاستقبال؛ والـ flow بيستنى النتيجة. | Puts a call in reception's Do now; the flow waits for the outcome. |
| `automation.help.step.task.example` | «مكالمة المريض عن الطربوش» | "Call about the crown" |
| `automation.help.step.task.when` | لما الشخص محتاج يكلّم حد. | When a person should talk to someone. |
| `automation.help.step.notify.name` | تنبيه | Notify |
| `automation.help.step.notify.description` | بيبعت ملاحظة لدور أو حد في الفريق. | Sends a note to a role or a member of the team. |
| `automation.help.step.notify.example` | للمالك: «VIP حجز» | Tell the owner "VIP booked" |
| `automation.help.step.notify.when` | عشان حد يبقى عارف. | To keep someone informed. |
| `automation.help.step.split.name` | تقسيم A/B | A/B split |
| `automation.help.step.split.description` | بيبعت جزء من الناس طريق والباقي طريق تاني للمقارنة. | Sends part of the people one way and the rest the other, to compare. |
| `automation.help.step.split.example` | ٥٠٪ A و٥٠٪ B | 50% A, 50% B |
| `automation.help.step.split.when` | لتجربة رسالتين. | To test two messages. |
| `automation.help.step.goto_flow.name` | الانتقال لـ flow تاني | Go to another flow |
| `automation.help.step.goto_flow.description` | بيقفل الـ flow ده ويدخّل الشخص في flow تاني. | Ends this flow and puts the person into another. |
| `automation.help.step.goto_flow.example` | «متابعة ٦ شهور» | Go to "6-month recall" |
| `automation.help.step.goto_flow.when` | لربط flows ببعض. | To chain flows. |
| `automation.help.step.end.name` | النهاية | End |
| `automation.help.step.end.description` | الـ flow بيخلص هنا للشخص ده. | The flow ends here for this person. |
| `automation.help.step.end.example` | النهاية | End |
| `automation.help.step.end.when` | في آخر كل ناحية. | At the end of each side. |
| `automation.help.action.tag.name` | إضافة تاج | Add a tag |
| `automation.help.action.tag.description` | بيحط تاج على الشخص، لعدد أيام لو عايز. | Puts a tag on the person, for a number of days if wanted. |
| `automation.help.action.tag.example` | «جه من إعلان» | Add "Came from an ad" |
| `automation.help.action.tag.when` | للتعليم على الناس. | To mark people. |
| `automation.help.action.untag.name` | إزالة تاج | Remove a tag |
| `automation.help.action.untag.description` | بيشيل تاج من على الشخص. | Takes a tag off the person. |
| `automation.help.action.untag.example` | «مستني مكالمة» | Remove "Waiting for a call" |
| `automation.help.action.untag.when` | لتنضيف العلامات اللي مابقتش مناسبة. | To clean up marks that no longer apply. |
| `automation.help.action.enter_flow.name` | دخول flow | Enter a flow |
| `automation.help.action.enter_flow.description` | بيدخّل الشخص flow (الرعاية قبل المبيعات، والأولوية الأعلى بتكسب). | Puts the person into a flow (care before sales; the higher priority wins). |
| `automation.help.action.enter_flow.example` | «سباق الـ ٧٢ ساعة» | Enter "72-hour race" |
| `automation.help.action.enter_flow.when` | الإجراء المعتاد للقاعدة. | The usual action of a rule. |
| `automation.help.action.leave_flow.name` | خروج من flow | Leave a flow |
| `automation.help.action.leave_flow.description` | بيطلّع الشخص من flow. | Takes the person out of a flow. |
| `automation.help.action.leave_flow.example` | «متابعة العرض» | Leave "Offer follow-up" |
| `automation.help.action.leave_flow.when` | لما حاجة تخلّي الـ flow ملوش لازمة. | When something makes a flow pointless. |
| `automation.help.action.set_score.name` | تحديد التقييم | Set the rating |
| `automation.help.action.set_score.description` | بيحط تقييم محادثة الشخص باسم القاعدة. | Sets the person's conversation rating, named after the rule. |
| `automation.help.action.set_score.example` | جاهز | Set Ready |
| `automation.help.action.set_score.when` | لما حدث يقول أكتر من الكلام. | When an event says more than words. |
| `automation.help.action.journey.name` | فتح أو تحريك رحلة | Open or move a journey |
| `automation.help.action.journey.description` | بيفتح رحلة للخدمة الجاية أو بينقلها لمرحلة. | Opens a journey for the next service, or moves it to a stage. |
| `automation.help.action.journey.example` | «طربوش» في مرحلة الخطة | "Crown" at Plan |
| `automation.help.action.journey.when` | بعد خدمة، للخدمة اللي بعدها. | After a service, for the next one. |
| `automation.help.action.task.name` | مهمة للاستقبال | Task for reception |
| `automation.help.action.task.description` | بتحط مكالمة في «اعمل دلوقتي» عند الاستقبال. | Puts a call in reception's Do now. |
| `automation.help.action.task.example` | «مكالمة بخصوص السعر» | "Call about the price" |
| `automation.help.action.task.when` | لما الشخص محتاج يكلّم حد. | When a person should talk to someone. |
| `automation.help.action.notify.name` | تنبيه | Notify |
| `automation.help.action.notify.description` | بيبعت ملاحظة لدور أو حد في الفريق. | Sends a note to a role or a member. |
| `automation.help.action.notify.example` | للمالك | Tell the owner |
| `automation.help.action.notify.when` | عشان حد يبقى عارف. | To keep someone informed. |
| `automation.help.variable.patient_name.name` | اسم المريض | Patient name |
| `automation.help.variable.patient_name.description` | اسم الشخص بالكامل. | The person's full name. |
| `automation.help.variable.patient_name.example` | سارة إبراهيم | Sara Ibrahim |
| `automation.help.variable.first_name.name` | الاسم الأول | First name |
| `automation.help.variable.first_name.description` | أول كلمة في اسم الشخص. | The first word of the person's name. |
| `automation.help.variable.first_name.example` | سارة | Sara |
| `automation.help.variable.clinic_name.name` | اسم العيادة | Clinic name |
| `automation.help.variable.clinic_name.description` | اسم العيادة. | The clinic's name. |
| `automation.help.variable.clinic_name.example` | عيادة سمايل | Smile Clinic |
| `automation.help.variable.clinic_phone.name` | تليفون العيادة | Clinic phone |
| `automation.help.variable.clinic_phone.description` | رقم تليفون الفرع. | The branch's phone number. |
| `automation.help.variable.clinic_phone.example` | 0225550100 | 0225550100 |
| `automation.help.variable.branch_name.name` | الفرع | Branch |
| `automation.help.variable.branch_name.description` | فرع الميعاد أو الزيارة. | The branch of the appointment or visit. |
| `automation.help.variable.branch_name.example` | مدينة نصر | Nasr City |
| `automation.help.variable.branch_map_link.name` | لينك الخريطة | Map link |
| `automation.help.variable.branch_map_link.description` | مكان الفرع على الخريطة. | The branch's location on the map. |
| `automation.help.variable.branch_map_link.example` | maps.app.goo.gl/… | maps.app.goo.gl/… |
| `automation.help.variable.doctor_name.name` | الدكتور | Doctor |
| `automation.help.variable.doctor_name.description` | دكتور الميعاد أو الزيارة. | The doctor of the appointment or visit. |
| `automation.help.variable.doctor_name.example` | د. هاني | Dr. Hany |
| `automation.help.variable.appointment_date.name` | تاريخ الميعاد | Appointment date |
| `automation.help.variable.appointment_date.description` | يوم الميعاد. | The day of the appointment. |
| `automation.help.variable.appointment_date.example` | 25/11/2026 | 25/11/2026 |
| `automation.help.variable.appointment_time.name` | وقت الميعاد | Appointment time |
| `automation.help.variable.appointment_time.description` | ساعة الميعاد. | The time of the appointment. |
| `automation.help.variable.appointment_time.example` | 18:30 | 18:30 |
| `automation.help.variable.service_name.name` | الخدمة | Service |
| `automation.help.variable.service_name.description` | خدمة الميعاد أو العلاج اللي بدأ الـ flow. | The service of the appointment or of the treatment that started the flow. |
| `automation.help.variable.service_name.example` | حشو عصب | Root canal |
| `automation.help.variable.booking_code.name` | كود الحجز | Booking code |
| `automation.help.variable.booking_code.description` | رقم الحجز. | The number of the booking. |
| `automation.help.variable.booking_code.example` | 12 | 12 |
| `automation.group.messages` | الرسايل | Messages |
| `automation.group.leads_patients` | الليدز والمرضى | Leads and patients |
| `automation.group.appointments` | المواعيد | Appointments |
| `automation.group.treatment` | العلاج | Treatment |
| `automation.group.money` | الفلوس | Money |
| `automation.group.time` | الوقت | Time |
| `automation.group.tasks` | المهام | Tasks |
| `automation.group.flows` | الـ flows | Flows |
| `automation.group.by_hand` | يدوي | By hand |
| `automation.op.in` | واحد من | is one of |
| `automation.op.not_in` | مش من | is none of |
| `automation.op.is` | هو | is |
| `automation.op.is_not` | مش | is not |
| `automation.op.gte` | على الأقل | at least |
| `automation.op.lte` | بالكتير | at most |
| `automation.op.eq` | بالظبط | exactly |
| `automation.op.has_any` | عنده أي واحد من | has any of |
| `automation.op.has_all` | عنده كلهم | has all of |
| `automation.op.has_none` | ماعندوش ولا واحد من | has none of |
| `automation.problem.malformed` | خطوة {}: فيه حاجة ناقصة أو بتودّي لمكان مش موجود. | Step {}: something is missing or links nowhere. |
| `automation.problem.method_not_ready` | خطوة {}: مفيش طريقة جاهزة، فالرسالة مش هتوصل لحد. | Step {}: no method is ready, so the message would reach nobody. |
| `automation.problem.loop` | الـ flow بيلف في دايرة من غير انتظار أو رسالة. | The flow goes round in a circle with no wait or message. |
| `automation.problem.marketing_in_care` | خطوة {}: قالب تسويقي في flow رعاية. | Step {}: a marketing template in a care flow. |
| `automation.problem.no_goal` | الـ flow ملوش هدف، فالناس هتفضل جوّه بعد ما يحجزوا. | The flow has no goal, so people stay in it after they book. |
| `automation.problem.no_reply_stop` | الرد مش بيوقف الـ flow ده. | A reply does not stop this flow. |
| `automation.problem.after_free_window` | خطوة {}: الرسالة دي بعد ما الشباك المجاني يقفل. | Step {}: this message comes after the free window closes. |
| `automation.problem.variable_no_fallback` | خطوة {}: فيه متغير ملوش نص بديل لو مش موجود. | Step {}: a variable has no text for when it is missing. |
| `automation.problem.manual_replies_elsewhere` | خطوة {}: الردود على الرسالة اللي بتتبعت بالإيد بتروح للتليفون ده، مش للرسايل. | Step {}: replies to a message sent by hand go to that phone, not to the Inbox. |
| `automation.problem.care_not_from_treatment` | flow الرعاية لازم يبدأ من خدمة أو تشخيص متسجل. | A care flow should start from a recorded service or diagnosis. |
| `automation.problem.over_weekly_cap` | الـ flow فيه رسايل أكتر من حد الأسبوع؛ شوية منها هيستنوا. | The flow has more messages than the weekly limit; some will wait. |
| `automation.term.flow` | flow | Flow |
| `automation.term.rule` | قاعدة | Rule |
| `automation.term.step` | خطوة | Step |
| `automation.term.template` | قالب | Template |
| `automation.term.conversation_message` | رسالة محادثة | Conversation message |
| `automation.term.fallback` | بديل | Fallback |
| `automation.term.quiet_hours` | ساعات الهدوء | Quiet hours |
| `automation.term.goal` | الهدف | Goal |
| `automation.term.run` | دخول شخص في flow | Run (a person inside a flow) |
| `automation.term.coach` | المدرب | Coach |
| `automation.term.preset` | preset جاهز | Preset |
| `automation.term.rating` | التقييم | Rating |
| `automation.kind.care` | رعاية | Care |
| `automation.kind.sales` | مبيعات | Sales |
| `automation.category.marketing` | تسويقي | Marketing |
| `automation.category.utility` | خدمي | Utility |
| `automation.category.authentication` | تأكيد هوية | Authentication |
| `automation.category.service` | رسالة محادثة | Conversation message |
| `automation.method.wa_auto` | واتساب تلقائي | WhatsApp automatic |
| `automation.method.wa_manual` | واتساب بالإيد | WhatsApp by hand |
| `automation.method.call_task` | مكالمة | Call task |
| `automation.method.sms` | SMS | SMS |
| `automation.method.email` | إيميل | E-mail |
| `automation.method.not_ready` | لسه مش جاهز | Not ready yet |
| `automation.template_status.draft` | مسودة | Draft |
| `automation.template_status.submitted` | في المراجعة | Submitted |
| `automation.template_status.approved` | مقبول | Approved |
| `automation.template_status.rejected` | مرفوض | Rejected |
| `automation.template_status.paused` | موقوف مؤقتًا | Paused |
| `automation.template_status.disabled` | متعطّل | Disabled |
| `automation.template_status.archived` | متأرشف | Archived |
| `automation.template_status.semantics` | حالة القالب: {} | Template status: {} |
| `automation.step.number` | خطوة {} | Step {} |
| `automation.step.must_fix` | لازم يتصلح | Must be fixed |
| `automation.step.to_consider` | محتاج انتباه | To consider |
| `automation.step.move_up` | طلّعيها لفوق | Move up |
| `automation.step.move_down` | نزّليها لتحت | Move down |
| `automation.step.drag` | اسحبي عشان ترتّبي | Drag to reorder |
| `automation.lane.yes` | أيوه | Yes |
| `automation.lane.no` | لأ | No |
| `automation.lane.a` | A | A |
| `automation.lane.b` | B | B |
| `automation.step.add` | ضيفي خطوة | Add step |
| `automation.condition.all_of` | كل دول | All of |
| `automation.condition.any_of` | أي واحد من دول | Any of |
| `automation.condition.join_help` | «كل دول»: كل سطر لازم يتحقق. «أي واحد»: سطر واحد كفاية. | "All of": every row must be true. "Any of": one row is enough. |
| `automation.condition.add` | ضيفي شرط | Add condition |
| `automation.condition.remove` | شيلي الشرط ده | Remove this condition |
| `automation.condition.field` | هنشيك على إيه | What to check |
| `automation.condition.operator` | إزاي | How |
| `automation.condition.value` | القيمة | Value |
| `automation.condition.empty` | مفيش شرط: الكل بيعدّي. | No condition: everyone passes. |
| `automation.coach.title` | المدرب | Coach |
| `automation.coach.must_fix` | {} لازم يتصلح | {} must fix |
| `automation.coach.to_consider` | {} محتاجين انتباه | {} to consider |
| `automation.coach.no_problems` | مفيش حاجة تتصلح. الـ flow ده ينفع يشتغل. | Nothing to fix. This flow can be switched on. |
| `automation.coach.show` | ورّيني | Show |
| `automation.coach.cost_title` | التكلفة (تقدير) | Cost (estimate) |
| `automation.coach.per_person` | تقدير للشخص | Estimate per person |
| `automation.coach.per_month` | في الشهر | Per month |
| `automation.coach.free` | ببلاش | Free |
| `automation.coach.price_tip` | تقدير من جدول أسعار ميتا لـ {}، حدّثه فريق Synapse في {}. ده مش فلوس اتصرفت. | Estimate from Meta's price table for {}, updated {} by the Synapse team. Not money spent. |
| `automation.coach.who_title` | مين هيدخل | Who would enter |
| `automation.coach.last_30` | في آخر 30 يوم | In the last 30 days |
| `automation.coach.now` | دلوقتي | Now |
| `automation.coach.wa_confirmed` | واتساب مؤكد | WhatsApp confirmed |
| `automation.coach.wa_unknown` | مش معروف | Unknown |
| `automation.coach.wa_none` | مفيش واتساب | No WhatsApp |
| `automation.coach.no_permission` | {} ملهمش موافقة متسجلة. ده تنبيه بس، مش منع. | {} with no recorded permission. This is a warning, not a block. |
| `automation.coach.needs_internet` | محتاج إنترنت | Needs the internet |
| `automation.coach.explain_title` | الخطوة دي إيه؟ | What is this step? |
| `automation.coach.example` | مثال: | Example: |
| `automation.coach.when` | إمتى: | When: |
| `automation.coach.suggestions_title` | اقتراحات | Suggestions |
| `automation.funnel.title` | المراحل خطوة بخطوة | Funnel by step |
| `automation.funnel.entered` | دخلوا | Entered |
| `automation.funnel.sent` | اتبعتت | Sent |
| `automation.funnel.delivered` | وصلت | Delivered |
| `automation.funnel.read` | اتقرت | Read |
| `automation.funnel.replied` | ردّوا | Replied |
| `automation.funnel.step` | الخطوة | Step |
| `automation.funnel.skipped` | اتخطّت: {} | Skipped: {} |
| `automation.funnel.expired` | انتهت: {} | Expired: {} |
| `automation.funnel.table_title` | نفس الأرقام في جدول | The same numbers as a table |
| `automation.rating.title` | تقييم المحادثة | Conversation rating |
| `automation.rating.score` | الدرجة {} | Score {} |
| `automation.rating.not_yet` | لسه متقيّمتش | Not rated yet |
| `automation.rating.confidence_high` | الثقة: عالية | Confidence: high |
| `automation.rating.confidence_medium` | الثقة: متوسطة | Confidence: medium |
| `automation.rating.confidence_low` | الثقة: قليلة، راجعها | Confidence: low, check it |
| `automation.rating.source_ai` | ذكاء اصطناعي · {} | AI · {} |
| `automation.rating.source_automatic` | تلقائي | Automatic |
| `automation.rating.source_manual` | غيّره {} | Changed by {} |
| `automation.rating.change` | غيّري… | Change… |
| `automation.rating.rate_now` | قيّمي دلوقتي | Rate now |
| `automation.rating.offline` | محتاج إنترنت | Needs the internet |
| `automation.rating.running` | التقييم شغّال | Rating is running |
| `automation.rating.limit` | حد النهارده خلص | Today's limit is reached |
| `automation.rating.nothing` | مفيش جديد يتقيّم | Nothing new to rate |
| `automation.rating.general_checkup` | كشف عام | General check-up |
| `automation.rating.unclear` | الخدمة مش واضحة | Service not clear |
| `automation.concern.price` | السعر والتقسيط | Price and instalments |
| `automation.concern.clean` | النضافة | Cleanliness |
| `automation.concern.fear` | الوجع والخوف | Pain and fear |
| `automation.concern.place` | المكان والمواعيد | Place and times |
| `automation.concern.doctor` | خبرة الدكتور | Doctor's experience |
| `automation.concern.length` | مدة العلاج | Length of treatment |
| `automation.step.starts_when` | بيبدأ لما | Starts when |
| `gallery.engine` | مكونات الأتمتة | Automation components |
| `gallery.step_card` | كروت الخطوات وفروعها | Step cards with branch lanes |
| `gallery.condition_builder` | بناء الشروط | Condition builder |
| `gallery.coach_panel` | لوحة المدرب | Coach panel |
| `gallery.step_funnel` | المراحل خطوة بخطوة | Funnel by step |
| `gallery.rating_card` | كارت التقييم | Rating card |
| `gallery.template_status` | حالات القوالب | Template status chips |
| `automation.messages.title` | الرسائل | Messages |
| `automation.messages.title_help` | رسايل واتساب العيادة: قوالب بتراجعها Meta، ورسايل محادثة بتتبعت بس والشباك مفتوح. الـ flows والوارد بيبعتوها. | The clinic's WhatsApp messages: templates reviewed by Meta, and conversation messages sent only while the person's reply window is open. Flows and the Inbox send them. |
| `automation.messages.desc` | القالب لازم Meta توافق عليه قبل ما يتبعت. لو عدّلتي قالب مقبول بيتعمل إصدار جديد، والقديم بيفضل يتبعت لحد ما Meta توافق على الجديد. | A template needs Meta's approval before it can be sent. Editing an approved one makes a new version; the old one keeps being sent until Meta approves the new one. |
| `automation.messages.new` | رسالة جديدة | New message |
| `automation.messages.refresh` | شوف قرارات Meta | Check Meta's decisions |
| `automation.messages.refresh_help` | بيقرا حالة كل القوالب من Meta دلوقتي. القرارات عادة بتوصل لوحدها؛ استخدميه لو قرار اتأخر. | Reads the status of every template from Meta now. Decisions usually arrive by themselves; use this when one seems late. |
| `automation.messages.refreshing` | بنقرا قرارات Meta… | Reading Meta's decisions… |
| `automation.messages.refresh_none` | مفيش قالب اتبعت لـ Meta لسه | No template has been sent to Meta yet |
| `automation.messages.refreshed` | قرارات Meta اتحدّثت | Meta's decisions are up to date |
| `automation.messages.needs_internet` | محتاج نت | Needs the internet |
| `automation.messages.error` | مقدرناش نقرا الرسايل على الجهاز ده | The messages could not be read on this PC |
| `automation.messages.empty` | مفيش رسايل لسه | No messages yet |
| `automation.messages.empty_body` | اكتبي أول رسالة، أو ابدئي من preset جاهز؛ الـ flows محتاجة قالب مقبول عشان تبعت. | Write the first one, or start from a preset; flows need an approved template to send. |
| `automation.messages.col_name` | الاسم | Name |
| `automation.messages.col_kind` | النوع | Kind |
| `automation.messages.col_category` | الفئة | Category |
| `automation.messages.col_language` | اللغة | Language |
| `automation.messages.col_status` | الحالة | Status |
| `automation.messages.col_used_by` | مستخدمة في | Used by |
| `automation.messages.used_by` | {} flow | {} flows |
| `automation.messages.note_newer_review` | الإصدار {} في المراجعة؛ الإصدار {} لسه بيتبعت | Version {} under review; version {} is still being sent |
| `automation.messages.note_newer_draft` | الإصدار {} مسودة؛ الإصدار {} لسه بيتبعت | Version {} is a draft; version {} is still being sent |
| `automation.messages.note_newer_rejected` | Meta رفضت الإصدار {}: {}. عدّلي وابعتي تاني | Version {} rejected by Meta: {}. Edit and submit again |
| `automation.messages.note_rejected` | Meta: {} · عدّلي وابعتي تاني | Meta: {} · Edit and submit again |
| `automation.messages.note_no_review` | من غير مراجعة: بتتبعت بس والشباك مفتوح | No review: sent only while the reply window is open |
| `automation.messages.no_reason` | من غير سبب | no reason given |
| `automation.messages.kind` | النوع | Kind |
| `automation.messages.kind_help` | القالب ينفع يتبعت في أي وقت بس Meta بتراجعه الأول وبيتحاسب برّه الشبابيك المجانية. رسالة المحادثة مش محتاجة مراجعة وبتتبعت بس خلال 24 ساعة من آخر رسالة من الشخص. | A template can be sent at any time but Meta reviews it first and it costs money outside the free windows. A conversation message needs no review and is sent only inside the 24 hours after the person's last message. |
| `automation.messages.kind_template_desc` | Meta بتراجعه؛ ينفع يبدأ محادثة في أي وقت. | Reviewed by Meta; can open a conversation at any time. |
| `automation.messages.kind_session_desc` | من غير مراجعة؛ لحد 3 زراير رد؛ بس والشباك مفتوح. | No review; up to three reply buttons; only while the window is open. |
| `automation.messages.name_en` | الاسم بالإنجليزي | Name in English |
| `automation.messages.name_ar` | الاسم بالعربي | Name in Arabic |
| `automation.messages.name_desc` | للفريق بس؛ الشخص مش بيشوفه. | For the team only; the person never sees it. |
| `automation.messages.name_en_help` | منه بيتعمل اسم القالب عند Meta (حروف صغيرة ومعاه رقم الإصدار). لازم اسم واحد على الأقل من الاتنين. | Also makes Meta's name of the template (lowercase, with its version). One of the two names is needed. |
| `automation.messages.name_ar_help` | الاسم اللي الفريق بيشوفه بالعربي. | The name the team sees in Arabic. |
| `automation.messages.description_en` | الوصف بالإنجليزي | Description in English |
| `automation.messages.description_ar` | الوصف بالعربي | Description in Arabic |
| `automation.messages.description_help` | امتى تستخدموا الرسالة دي، للي هيعمل flows بعدين. | When to use this message, for whoever builds flows later. |
| `automation.messages.category` | الفئة | Category |
| `automation.messages.category_help` | Meta بتسعّر كل فئة بشكل مختلف وممكن تنقل القالب لفئة تانية بعد المراجعة؛ ساعتها المدرب بينبّه الـ flows اللي بتستخدمه. | Meta prices each category differently and may move a template to another category after review; the coach then warns the flows that use it. |
| `automation.messages.category_utility_desc` | خدمي: عن حاجة الشخص عنده مع العيادة فعلًا (ميعاد، علاج، دفع). | Utility: about something the person already has with the clinic (an appointment, a treatment, a payment). |
| `automation.messages.category_marketing_desc` | تسويقي: عروض، رسايل رجوع، وأي حاجة بتبيع. | Marketing: offers, come-back messages and anything that sells. |
| `automation.messages.category_authentication_desc` | تأكيد هوية: أكواد لمرة واحدة بس. | Authentication: one-time codes only. |
| `automation.messages.price_line` | حوالي {} دولار للرسالة في {} (تقدير). | About USD {} a message in {} (estimate). |
| `automation.messages.price_unknown` | فريق Synapse لسه محطّش سعر لـ {}. | The Synapse team has not set a price for {} yet. |
| `automation.messages.language` | اللغة | Language |
| `automation.messages.language_help` | كل لغة قالب لوحده عند Meta. بتتحدد وإنتي بتعملي الرسالة ومش بتتغير. | Every language is its own template at Meta. It is chosen when the message is made and does not change. |
| `automation.messages.language_ar` | عربي | Arabic |
| `automation.messages.language_en` | إنجليزي | English |
| `automation.messages.header` | العنوان | Header |
| `automation.messages.header_help` | سطر أول عريض، لحد 60 حرف، وفيه متغير واحد بالكتير. | A bold first line, up to 60 characters, with at most one variable. |
| `automation.messages.optional` | اختياري | Optional |
| `automation.messages.body` | النص | Text |
| `automation.messages.body_desc` | اللي الشخص هيقراه. حطي المتغيرات من القايمة اللي تحت مكان قيمها. | What the person reads. Put variables from the list below where their values go. |
| `automation.messages.body_help` | لحد 1024 حرف. القالب مينفعش يبدأ أو يخلص بمتغير (Meta بترفضه). | Up to 1,024 characters. A template cannot start or end with a variable (Meta refuses it). |
| `automation.messages.footer` | التذييل | Footer |
| `automation.messages.footer_help` | سطر أخير صغير رمادي، لحد 60 حرف، من غير متغيرات. | A small grey last line, up to 60 characters, without variables. |
| `automation.messages.variables` | المتغيرات | Variables |
| `automation.messages.variables_desc` | دوسي على واحد عشان يتحط في النص مكان المؤشر. | Click one to put it in the text where the cursor is. |
| `automation.messages.variables_help` | كل واحد بيتملي بقيمة الشخص نفسه وقت ما الرسالة تطلع؛ اكتبي بديل تحت لو القيمة مش موجودة. | Each is filled with the person's own value when the message leaves; give a fallback below for when it is missing. |
| `automation.messages.fallbacks` | لو القيمة مش موجودة | When a value is missing |
| `automation.messages.fallbacks_desc` | النص اللي بيتحط بدالها، عشان الرسالة متطلعش فيها فراغ. | The text used instead, so the message never shows an empty gap. |
| `automation.messages.fallback_for` | بدل {} | Instead of {} |
| `automation.messages.fallback_help` | لحد 60 حرف، زي "عزيزنا المريض". من غيره المدرب بينبّه. | Up to 60 characters, e.g. "dear patient". Without one, the coach warns. |
| `automation.messages.fallback_none` | مفيش بديل | No fallback |
| `automation.messages.buttons` | الزراير | Buttons |
| `automation.messages.buttons_desc` | لحد عشرة: ردود سريعة، ولحد لينكين ومكالمة واحدة. | Up to ten: quick replies, up to two links and one call. |
| `automation.messages.buttons_session_desc` | لحد 3 زراير رد، كل واحد 20 حرف. | Up to three reply buttons of 20 characters. |
| `automation.messages.buttons_help` | دوسة الزرار بتمشّي الـ flow في فرعه ومش بتوقفه. الكلام الحر بس، أو زرار "عايز أكلم حد"، هو اللي بيسلّم الشخص للاستقبال. | A button press moves the flow along its branch and never stops it. Only free text, or the "talk to someone" button, hands the person to reception. |
| `automation.messages.add_button` | زوّدي زرار | Add a button |
| `automation.messages.buttons_full` | {} زراير بالكتير | At most {} buttons |
| `automation.messages.button_type` | نوع الزرار | Button kind |
| `automation.messages.button_type_help` | الرد السريع بيرد بدوسة واحدة؛ اللينك بيفتح صفحة؛ المكالمة بتتصل برقم. | A quick reply answers in one tap; a link opens a page; a call dials a number. |
| `automation.messages.button_quick_reply` | رد سريع | Quick reply |
| `automation.messages.button_url` | لينك | Link |
| `automation.messages.button_phone` | مكالمة | Call |
| `automation.messages.button_text` | كلام الزرار | Button text |
| `automation.messages.button_text_help` | لحد {} حرف؛ وكل زرار كلامه مختلف. | Up to {} characters; each button's text is different. |
| `automation.messages.button_url_field` | عنوان الصفحة | Page address |
| `automation.messages.button_url_help` | بيبدأ بـ https:// ولازم يفتح؛ Meta بترفض اللينكات اللي مبتفتحش. | Starts with https:// and must open; Meta rejects links that do not. |
| `automation.messages.button_phone_field` | رقم التليفون | Phone number |
| `automation.messages.button_phone_help` | بكود الدولة، زي +20 أو +966. | With the country code, e.g. +20 or +966. |
| `automation.messages.button_talk` | الزرار ده بيسلّم الشخص للاستقبال | This button hands the person to reception |
| `automation.messages.button_talk_help` | استخدميه لـ "عايز أكلم حد": الـ flow بيقف والاستقبال بيرد. | Use it for "Talk to someone": the flow stops and reception answers. |
| `automation.messages.remove_button` | شيلي الزرار ده | Remove this button |
| `automation.messages.preview` | معاينة | Preview |
| `automation.messages.preview_desc` | بقيم مثال، زي ما هتظهر على الموبايل. | With example values, as on a phone. |
| `automation.messages.preview_empty` | النص هيظهر هنا. | The text appears here. |
| `automation.messages.preview_missing` | [ناقص] | [missing] |
| `automation.messages.save` | احفظي | Save |
| `automation.messages.save_new_version` | احفظي كإصدار جديد | Save as a new version |
| `automation.messages.submit` | ابعتي لـ Meta | Submit to Meta |
| `automation.messages.submit_again` | عدّلي وابعتي تاني | Edit and submit again |
| `automation.messages.saved` | اتحفظت | Saved |
| `automation.messages.submitted` | اتبعتت لـ Meta للمراجعة. القرار عادة بييجي في خلال يوم. | Sent to Meta for review. The decision usually comes within a day. |
| `automation.messages.approved_at_once` | Meta وافقت عليها على طول | Meta approved it at once |
| `automation.messages.saved_not_submitted` | اتحفظت، بس متبعتتش لـ Meta: {} | Saved, but not sent to Meta: {} |
| `automation.messages.saving` | بنحفظ… | Saving… |
| `automation.messages.nothing_changed` | لسه متغيّرش حاجة | Nothing changed yet |
| `automation.messages.no_permission` | تغيير الرسايل محتاج صلاحية "إدارة الأتمتة" | Changing messages needs the "Manage automation" permission |
| `automation.messages.locked_reason` | في مراجعة Meta: ينفع يتغيّر بعد ما Meta ترد | Under Meta's review: it can change once Meta answers |
| `automation.messages.new_version_note` | الحفظ بيعمل الإصدار {}؛ والإصدار {} بيفضل يتبعت لحد ما Meta توافق. | Saving makes version {}; version {} keeps being sent until Meta approves it. |
| `automation.messages.delete` | امسحي | Delete |
| `automation.messages.delete_title` | تمسحي "{}"؟ | Delete "{}"? |
| `automation.messages.delete_body_local` | هتتشال من العيادة. الـ flows اللي بتستخدمها هتحتاج رسالة تانية. | It is removed from this clinic. Flows that use it will need another message. |
| `automation.messages.delete_body_meta` | هتتمسح كمان عند Meta (محتاج نت). Meta مبتسمحش بنفس الاسم تاني لمدة 30 يوم. | It is also deleted at Meta (needs the internet). Meta does not let the same name be used again for 30 days. |
| `automation.messages.deleted` | "{}" اتمسحت | "{}" deleted |
| `automation.messages.err_name` | اكتبي اسم للرسالة بالإنجليزي أو العربي | Give the message a name in English or Arabic |
| `automation.messages.err_category` | اختاري فئة | Choose a category |
| `automation.messages.err_body` | اكتبي النص (لحد 1024 حرف) | Write the text (up to 1,024 characters) |
| `automation.messages.err_unknown_variable` | فيه متغير مش في القايمة؛ استخدمي قايمة المتغيرات | A variable is not in the list; use the variables menu |
| `automation.messages.err_variable_edge` | القالب مينفعش يبدأ أو يخلص بمتغير؛ زوّدي كلمة قبله أو بعده | A template cannot start or end with a variable; add a word before or after it |
| `automation.messages.err_header` | العنوان لحد 60 حرف ومتغير واحد | The header has up to 60 characters and one variable |
| `automation.messages.err_footer` | التذييل لحد 60 حرف ومن غير متغيرات | The footer has up to 60 characters and no variables |
| `automation.messages.err_buttons` | راجعي الزراير: كل زرار كلامه مختلف، اللينك يبدأ بـ https:// والمكالمة رقم بكود الدولة | Check the buttons: each needs its own text, a link https:// and a call a number with its country code |
| `automation.messages.err_meta` | Meta رفضتها. راجعي النص والزراير وجربي تاني | Meta refused it. Check the text and buttons, then try again |
| `automation.messages.err_not_connected` | واتساب العيادة مش متوصّل | The clinic's WhatsApp is not connected |
| `automation.messages.err_token_expired` | مفتاح واتساب العيادة خلص؛ فريق Synapse بيجدّده | The clinic's WhatsApp key has expired; the Synapse team renews it |
| `automation.messages.err_in_use` | فيه flow شغّال بيبعت الرسالة دي؛ غيّري الـ flow الأول | An active flow sends this message; change the flow first |
| `automation.messages.err_no_test_number` | زوّدي رقم تجربة في الإعدادات › الرسايل الأول | Add a test number in Settings › Messages first |
| `automation.messages.err_invalid` | الرسالة مش مطابقة لقواعد Meta؛ راجعيها | Meta's rules are not met; check the message |
| `automation.messages.err_not_uploaded` | آخر تعديلات الجهاز ده لسه موصلتش للسيرفر؛ جربي كمان شوية | This PC's last changes have not reached the server yet; try again in a moment |
| `automation.messages.err_server` | حصلت مشكلة في السيرفر؛ جربي تاني | Something went wrong at the server; try again |
| `inbox.template.send_button` | ابعتي قالب | Send a template |
| `inbox.template.send_title` | الشباك مقفول: ابعتي قالب | The window is closed: send a template |
| `inbox.template.send_desc` | القالب اللي Meta وافقت عليه بس هو اللي يقدر يفتح المحادثة تاني. القيم جاية من ملف الشخص؛ تقدري تغيّريها قبل ما تبعتي. | Only a template Meta approved can open the conversation again. The values come from the person's file; you can change them before sending. |
| `inbox.template.session_title` | ابعتي رسالة بزراير | Send a message with buttons |
| `inbox.template.session_desc` | رسالة محادثة جاهزة بزراير رد؛ بتتبعت بس والشباك مفتوح. | A ready conversation message with reply buttons; it can be sent only while the reply window is open. |
| `inbox.template.pick` | الرسالة | Message |
| `inbox.template.pick_help` | رسايل العيادة المقبولة، اللي اتعملت في الأتمتة › الرسايل. | The clinic's approved messages, made in Automation › Messages. |
| `inbox.template.pick_first` | اختاري رسالة | Choose a message |
| `inbox.template.none` | مفيش قالب مقبول لسه. اطلبي من اللي بيدير الأتمتة يبعت قالب لـ Meta. | No approved template yet. Ask whoever manages automation to submit one to Meta. |
| `inbox.template.no_session` | مفيش رسالة محادثة بزراير لسه. | No conversation message with buttons yet. |
| `inbox.template.value_help` | القيمة اللي هتتحط في الرسالة. | The value put in the message. |
| `inbox.template.value_needed` | مطلوبة | Needed |
| `inbox.template.value_fallback` | لو فاضية: "{}" | Empty: "{}" |
| `inbox.template.missing_value` | املي كل قيمة ملهاش بديل | Fill every value that has no fallback |
| `inbox.template.text` | النص | Text |
| `inbox.template.text_help` | تقدري تغيّري النص؛ الزراير بتفضل زي ما هي. | You can change the text; the buttons stay as they are. |
| `inbox.template.text_needed` | اكتبي النص (لحد 1024 حرف) | Write the text (up to 1,024 characters) |
| `inbox.template.send` | ابعتي | Send |
| `inbox.template.sending` | بنبعت… | Sending… |
| `inbox.template.preview_time` | معاينة | Preview |
| `inbox.template.not_ready` | القالب ده مش مقبول من Meta دلوقتي | This template is not approved by Meta now |
| `inbox.template.marketing_limit` | Meta موقّفة الرسايل التسويقية للشخص ده ليوم | Meta is holding marketing messages to this person for a day |
| `inbox.template.send_again` | ابعتي القالب تاني من "ابعتي قالب" | Send a template again from "Send a template" |
| `inbox.template.bubble_template` | قالب | Template |
| `inbox.template.bubble_template_named` | قالب · {} | Template · {} |
| `inbox.template.bubble_buttons` | رسالة بزراير | Message with buttons |
| `inbox.template.bubble_buttons_named` | رسالة بزراير · {} | Message with buttons · {} |
| `automation.rail.title` | الأتمتة | Automation |
| `automation.flows.title` | الـ flows | Flows |
| `automation.flows.title_help` | الـ flow هو خطوات بيمشي فيها الشخص: رسايل، انتظار، تفرّعات، تاجات، مهام. القواعد أو حد من الفريق بيدخّلوا الناس، والسيرفر بيشغّلها لكل عيادة حتى لو مفيش جهاز شغال. | A flow is a list of steps a person goes through: messages, waits, branches, tags, tasks. Rules or a member put people in; the server runs them for every clinic, also when no PC is on. |
| `automation.flows.desc` | الرعاية دايمًا قبل المبيعات. وبين اتنين flow من نفس النوع، الأولوية الأعلى هي اللي تكسب. | Care always goes before sales. Between two flows of the same kind the higher priority wins. |
| `automation.flows.empty` | مفيش flows لسه | No flows yet |
| `automation.flows.empty_body` | ابدئي بـ flow جديد: ضيفي رسالة وانتظار ورسالة تانية، وبعدين جرّبيه على رقمك. | Start with a new flow: add a message, a wait and a second message, then test it on your number. |
| `automation.flows.error` | مقدرناش نقرا الـ flows على الجهاز ده | Could not read the flows on this PC |
| `automation.flows.new` | flow جديد | New flow |
| `automation.flows.col_kind` | النوع | Kind |
| `automation.flows.col_priority` | الأولوية | Priority |
| `automation.flows.col_name` | الاسم | Name |
| `automation.flows.col_state` | الحالة | State |
| `automation.flows.col_inside` | جوه دلوقتي | Inside now |
| `automation.flows.col_entered` | دخلوا (30 يوم) | Entered (30 days) |
| `automation.flows.col_booked` | حجزوا (30 يوم) | Booked (30 days) |
| `automation.flows.col_cost` | التكلفة (30 يوم) | Cost (30 days) |
| `automation.flows.col_actions` | إجراءات | Actions |
| `automation.flows.col_person` | الشخص | Person |
| `automation.flows.col_step` | الخطوة | Step |
| `automation.flows.col_next` | الجاي | Next |
| `automation.flows.col_entered_at` | دخل | Entered |
| `automation.flows.priority_tip` | الرعاية دايمًا قبل المبيعات. وبين اتنين flow من نفس النوع الرقم الأعلى يكسب؛ ولو متساويين الشخص بيفضل في الـ flow اللي دخله الأول. | Care always goes before sales. Between two flows of the same kind the higher number wins; on a tie the person stays in the flow they entered first. |
| `automation.flows.problem_refused` | التفعيل اترفض: افتحيه عشان تعرفي السبب | Activation refused: open it to see why |
| `automation.flows.problem_template` | رسالة فيه Meta رفضتها أو وقّفتها | A message of it was refused or paused by Meta |
| `automation.flows.cost_estimate` | {} دولار (تقدير) | USD {} (estimate) |
| `automation.flows.pause` | إيقاف مؤقت | Pause |
| `automation.flows.resume` | كمّلي | Resume |
| `automation.flows.activate` | فعّليه | Activate |
| `automation.flows.paused` | الـ flow وقف مؤقتًا: الناس اللي جوه مستنيين مكانهم | Flow paused: people inside wait where they are |
| `automation.flows.activated` | اتفعّل؛ السيرفر هيراجعه أول ما يوصله | Set active; the server checks it when it arrives |
| `automation.flows.duplicate` | نسخة | Duplicate |
| `automation.flows.copy_word` | نسخة | copy |
| `automation.flows.archive` | أرشفة | Archive |
| `automation.flows.archive_people` | فيه ناس جوه: وقّفيهم أو استني قبل الأرشفة | People are inside: stop them or wait before archiving |
| `automation.flows.archived` | الـ flow اتأرشف | Flow archived |
| `automation.flows.state_draft` | مسودة | Draft |
| `automation.flows.state_active` | شغال | Active |
| `automation.flows.state_paused` | واقف مؤقتًا | Paused |
| `automation.flows.state_archived` | متأرشف | Archived |
| `automation.flows.settings` | الإعدادات | Settings |
| `automation.flows.save_settings` | احفظي الإعدادات | Save settings |
| `automation.flows.name_en` | الاسم بالإنجليزي | Name in English |
| `automation.flows.name_ar` | الاسم بالعربي | Name in Arabic |
| `automation.flows.name_help` | اللي الفريق بيشوفه في القوايم والملف والأرقام. اسم واحد من الاتنين كفاية. | What the team sees in lists, the profile and the numbers. One of the two names is enough. |
| `automation.flows.description_en` | الوصف بالإنجليزي | Description in English |
| `automation.flows.description_ar` | الوصف بالعربي | Description in Arabic |
| `automation.flows.description_help` | الـ flow ده معمول ليه، في جملة أو اتنين، للي هيفتحه بعدين. | What the flow is for, in one or two sentences, for whoever opens it later. |
| `automation.flows.kind` | النوع | Kind |
| `automation.flows.kind_desc` | رعاية: بعد علاج أو زيارة. مبيعات: عملاء جداد وعروض. الشخص اللي في flow رعاية مش بيدخل flow مبيعات لحد ما يخلص. | Care: after a treatment or a visit. Sales: leads and offers. A person in a care flow does not enter a sales flow until it ends. |
| `automation.flows.kind_help` | قرار صاحب العيادة: الرعاية دايمًا تكسب المبيعات، عشان محدش ياخد عرض وهو في متابعة. | Decided by the owner: care always beats sales, so nobody gets an offer while being looked after. |
| `automation.flows.priority` | الأولوية | Priority |
| `automation.flows.priority_desc` | من 1 لـ 10، والعادي 5. الأعلى بيحل محل flow من نفس النوع الشخص فيه. | 1 to 10, 5 by default. The higher one replaces a flow of the same kind the person is in. |
| `automation.flows.priority_help` | بين اتنين flow من نفس النوع الرقم الأعلى يكسب؛ ولو متساويين الشخص بيفضل في الأول والدخول الجديد بيتسجل "اتخطّى". | Between two flows of the same kind the higher number wins; on a tie the person stays in the flow they entered first and the new entry is recorded as skipped. |
| `automation.flows.goal` | الهدف | Goal |
| `automation.flows.goal_desc` | لما ده يحصل الشخص بيخرج من الـ flow فورًا، من أي خطوة، "وصل للهدف". | When this happens the person leaves the flow at once, from any step, as "goal reached". |
| `automation.flows.goal_help` | غالبًا "اتحجز ميعاد". الـ flow اللي مالوش هدف بيفضل يبعت لحد آخر خطوة. | Usually "Appointment booked". A flow with no goal keeps sending until its last step. |
| `automation.flows.no_goal` | من غير هدف | No goal |
| `automation.flows.reply_stops` | الرد بيحوّل الشخص للاستقبال | A reply hands the person to reception |
| `automation.flows.reply_stops_desc` | الضغط على الزراير عمره ما بيوقّف الـ flow؛ الكلام الحر أو زرار "عايز أكلم حد" بيحوّل الشخص للاستقبال. | Button presses never stop the flow; free text or the "Talk to someone" button hands the person to reception. |
| `automation.flows.reply_stops_help` | سيبيه شغال إلا لو الـ flow بيبعت تذكيرات بس محدش بيرد عليها. | Leave it on unless the flow only sends reminders nobody answers. |
| `automation.flows.reentry` | الدخول تاني | Entering again |
| `automation.flows.reentry_help` | هل الشخص اللي عدّى على الـ flow قبل كده ينفع يدخله تاني. | Whether a person who already went through the flow may enter it again. |
| `automation.flows.reentry_never` | أبدًا | Never |
| `automation.flows.reentry_after_days` | بعد كام يوم | After some days |
| `automation.flows.reentry_always` | دايمًا | Always |
| `automation.flows.reentry_days` | أيام قبل الدخول تاني | Days before entering again |
| `automation.flows.reentry_days_help` | بتتحسب من آخر مرة الشخص دخل (من 1 لـ 3650). | Counted from the last time the person entered (1 to 3650). |
| `automation.flows.daily_cap` | أقصى دخول في اليوم | Entries a day at most |
| `automation.flows.daily_cap_help` | فوق الرقم ده الباقيين بيدخلوا تاني يوم بالترتيب (من 1 لـ 5000؛ والعادي 200). | Above this, the others enter on the next day in the order they came (1 to 5000; 200 by default). |
| `automation.flows.err_name` | اكتبي اسم (لحد 120 حرف) | Write a name (up to 120 letters) |
| `automation.flows.err_priority` | الأولوية من 1 لـ 10 | The priority is 1 to 10 |
| `automation.flows.err_cap` | اكتبي رقم من 1 لـ 5000 | Write a number from 1 to 5000 |
| `automation.flows.err_reentry_days` | اكتبي عدد الأيام (من 1 لـ 3650) | Write the days (1 to 3650) |
| `automation.flows.editor_help` | الخطوات بتمشي واحدة تحت التانية. التعديلات بتفضل في الشاشة دي لحد ما تحفظي؛ والـ flow اللي فيه ناس بيتعمله إصدار جديد، واللي جوه بيكمّلوا الإصدار اللي بدأوه. | Steps run one under another. Changes stay on this screen until you save; a flow with people inside gets a new version and the people inside finish the one they started. |
| `automation.flows.save` | احفظي | Save |
| `automation.flows.save_publish` | احفظي كإصدار جديد | Save as a new version |
| `automation.flows.save_blocked` | صلّحي المشاكل اللي عليها "لازم يتصلح" الأول: الـ flow الشغال مش بيتغير وفيه مشاكل كده | Fix the problems marked "must fix" first: a live flow is not changed with them |
| `automation.flows.saved` | اتحفظ على الجهاز؛ وهيوصل للسيرفر أول ما الجهاز يبقى أونلاين | Saved on this PC; it reaches the server when the PC is online |
| `automation.flows.unsaved` | فيه تعديلات لسه متحفظتش | Changes not saved yet |
| `automation.flows.leave_title` | تخرجي من غير ما تحفظي؟ | Leave without saving? |
| `automation.flows.leave_body` | الخطوات اللي غيّرتيها في الشاشة دي هتضيع. | The steps you changed on this screen will be lost. |
| `automation.flows.leave` | اخرجي | Leave |
| `automation.flows.numbers` | الأرقام | Numbers |
| `automation.flows.test` | جرّبيه على رقمي | Test on my number |
| `automation.flows.test_no_steps` | ضيفي خطوات الأول | Add steps first |
| `automation.flows.stop` | إيقاف طوارئ | Emergency stop |
| `automation.flows.stopped` | الـ flow وقف: مفيش حاجة تانية هتتبعت منه | Flow stopped: nothing more is sent from it |
| `automation.flows.stop_title` | إيقاف طوارئ: {} | Emergency stop: {} |
| `automation.flows.stop_body` | {} شخص جوه. مفيش حاجة هتتبعت من الـ flow ده خلال دقيقة؛ وهيستنوا مكانهم لحد ما تكمّلي. | {} people are inside. Nothing more is sent from this flow within a minute; they wait where they are until you resume it. |
| `automation.flows.stop_reason_wrong` | فيه رسالة غلط | A message is wrong |
| `automation.flows.stop_reason_complaint` | مريض اشتكى | A patient complained |
| `automation.flows.stop_reason_check` | عشان نراجعه | To check it |
| `automation.flows.stop_typed` | أو اكتبي السبب | Or write the reason |
| `automation.flows.activate_title` | تفعيل الـ flow ده | Activate this flow |
| `automation.flows.refused_title` | الـ flow مينفعش يتفعّل لسه | The flow cannot be activated yet |
| `automation.flows.refused_banner` | السيرفر رفض التفعيل: {} | The server refused the activation: {} |
| `automation.flows.problem_at_step` | خطوة {}: {} | Step {}: {} |
| `automation.flows.older_banner` | {} شخص لسه على الإصدار {} | {} people are still on version {} |
| `automation.flows.move` | انقلي الناس لـ v{} | Move people to v{} |
| `automation.flows.move_title` | نقل الناس للإصدار {} | Move people to version {} |
| `automation.flows.move_desc` | الناس المستنيين على خطوة بيروحوا للخطوة اللي تختاريها؛ والخطوة اللي عليها "يفضلوا" ناسها بيفضلوا على الإصدار القديم. | People waiting on a step go to the step you choose; a step set to "Stay" keeps its people on the old version. |
| `automation.flows.move_step_help` | الناس المستنيين على الخطوة دي يروحوا فين في الإصدار الجديد. | Where the people waiting on this step go in the new version. |
| `automation.flows.move_stay` | يفضلوا على الإصدار القديم | Stay on the old version |
| `automation.flows.move_none` | اختاري خطوة واحدة على الأقل | Choose at least one step |
| `automation.flows.moved` | اتنقل {} شخص | {} people moved |
| `automation.flows.version_draft` | مسودة v{} | Draft v{} |
| `automation.flows.version_live` | شغال v{} ({} شخص جوه) | Live v{} ({} people inside) |
| `automation.flows.add_step_title` | ضيفي خطوة | Add a step |
| `automation.flows.continues_at` | بيكمّل من خطوة {} | Continues at step {} |
| `automation.flows.step_title` | خطوة {} · {} | Step {} · {} |
| `automation.flows.step_done` | تمام | Done |
| `automation.flows.delete_step` | امسحي الخطوة | Delete step |
| `automation.flows.delete_step_title` | تمسحي خطوة {} "{}"؟ | Delete step {} "{}"? |
| `automation.flows.delete_step_body` | الخطوات اللي بعدها هتطلع مكانها. | The steps after it move up. |
| `automation.flows.delete_step_lanes` | الفرعين بتوعها هيتمسحوا معاها ({} خطوة كمان). | Its two lanes go with it ({} more steps). |
| `automation.flows.choose` | اختاري | Choose |
| `automation.flows.none` | مش متحدد | Not set |
| `automation.flows.yes` | أيوه | Yes |
| `automation.flows.no` | لأ | No |
| `automation.flows.in_any_flow` | أي flow | Any flow |
| `automation.flows.conditions_full` | أقصى حاجة 20 شرط | Twenty conditions at most |
| `automation.flows.unit_minutes` | دقايق | Minutes |
| `automation.flows.unit_hours` | ساعات | Hours |
| `automation.flows.unit_days` | أيام | Days |
| `automation.flows.days` | {} يوم | {} days |
| `automation.flows.hours` | {} ساعة | {} hours |
| `automation.flows.minutes` | {} دقيقة | {} minutes |
| `automation.flows.method` | بيتبعت بـ | Sent by |
| `automation.flows.method_help` | واتساب تلقائي بيبعت على طول بقالب مقبول؛ بالإيد بيحط سطر "ابعت بالإيد" في "اعمل دلوقتي"؛ والمكالمة بتحط مهمة اتصال. الـ SMS والإيميل لسه مش جاهزين. | WhatsApp automatic sends at once with an approved template; by hand puts a "Send by hand" line in Do now; a call puts a call task. SMS and e-mail are not ready yet. |
| `automation.flows.fallback_1` | لو ده فشل | If that fails |
| `automation.flows.fallback_2` | ولو ده كمان فشل | If that fails too |
| `automation.flows.fallback_help` | بيتستخدم لما الطريقة اللي قبله متقدرش تبعت (مفيش واتساب، القالب مش مقبول، Meta رفضت). آخر بديل غالبًا مهمة اتصال. | Used when the method before cannot send (no WhatsApp, template not approved, Meta refused). The last fallback is usually a call task. |
| `automation.flows.no_fallback` | من غير بديل | No fallback |
| `automation.flows.template` | القالب | Template |
| `automation.flows.template_desc` | بيتبعت برا شباك الـ 24 ساعة؛ لازم Meta تكون وافقت عليه. | Sent outside the 24-hour window; Meta must have approved it. |
| `automation.flows.template_help` | القالب المتعدّل بيفضل يبعت الإصدار المقبول لحد ما Meta توافق على الجديد. | An edited template keeps sending its approved version until Meta approves the new one. |
| `automation.flows.session` | رسالة محادثة والشباك مفتوح | Conversation message while the window is open |
| `automation.flows.session_desc` | بتتبعت بدل القالب لو الشخص كتب في آخر 24 ساعة: ببلاش، وبزراير. | Used instead of the template when the person wrote in the last 24 hours: free, with buttons. |
| `automation.flows.session_help` | بتوفّر تمن القالب جوه الشباك المجاني. | Saves the template price inside the free window. |
| `automation.flows.not_after` | مش بعد | Not after |
| `automation.flows.not_after_desc` | متتبعتش متأخر عن كده بعد ميعادها (أو قبل الميعاد)؛ الرسالة المتأخرة بتتخطّى. | Never send later than this after its time (or before the appointment); a late message is skipped. |
| `automation.flows.not_after_help` | فاضي: 24 ساعة، الحد لكل رسالة. | Empty: 24 hours, the limit for every message. |
| `automation.flows.not_after_anchor` | بيتحسب من | Counted from |
| `automation.flows.not_after_anchor_help` | "ميعادها": بعد الوقت اللي كانت المفروض تتبعت فيه. "الميعاد": المدة دي قبل الميعاد أو الزيارة اللي الـ flow عنها. | "Its time": after the moment the message was due. "The appointment": that long before the appointment or visit the flow is about. |
| `automation.flows.anchor_due` | ميعادها | Its time |
| `automation.flows.anchor_subject` | الميعاد | The appointment |
| `automation.flows.pick_template` | اختاري قالب أو رسالة محادثة عشان تشوفي الشكل. | Choose a template or a conversation message to see the preview. |
| `automation.flows.wait_kind` | الانتظار | Wait |
| `automation.flows.wait_kind_help` | مدة؛ لحد ساعة معينة؛ لحد ما حاجة تحصل (بحد أقصى)؛ أو بالنسبة للميعاد. في التجربة كل انتظار دقيقة واحدة. | A duration; until a time of day; until something happens (with a maximum); or relative to the appointment. In a test every wait lasts one minute. |
| `automation.flows.wait_duration` | مدة | A duration |
| `automation.flows.wait_until_time` | لحد ساعة | Until a time |
| `automation.flows.wait_until_event` | لحد ما حاجة تحصل | Until something happens |
| `automation.flows.wait_relative` | حوالين الميعاد | Around the appointment |
| `automation.flows.wait_for` | قد إيه | How long |
| `automation.flows.wait_for_help` | رقم ووحدته: دقايق أو ساعات أو أيام. | A number and its unit: minutes, hours or days. |
| `automation.flows.wait_side` | قبل ولا بعد | Before or after |
| `automation.flows.wait_side_help` | "قبل": مثلًا 24 ساعة قبل الميعاد. "بعد": مثلًا 3 أيام بعد الزيارة. | "Before": e.g. 24 hours before the appointment. "After": e.g. 3 days after the visit. |
| `automation.flows.wait_before` | قبل | Before |
| `automation.flows.wait_after` | بعد | After |
| `automation.flows.wait_then_time` | وبعدين استني لحد ساعة معينة | Then wait until a time of day |
| `automation.flows.wait_then_time_help` | عشان الرسالة الجاية تتبعت في ساعة كويسة، مثلًا 10:00، مش بالليل. | So the next message goes at a good hour, e.g. 10:00, not at night. |
| `automation.flows.wait_at` | الساعة | Time of day |
| `automation.flows.wait_at_help` | بتوقيت العيادة. ساعات الهدوء (22:00–09:00) محترمة في كل الأحوال. | Clinic time. Quiet hours (22:00–09:00) are kept anyway. |
| `automation.flows.wait_event` | إيه اللي يحصل | What happens |
| `automation.flows.wait_event_help` | الشخص بيكمّل أول ما ده يحصله. | The person goes on as soon as this happens to them. |
| `automation.flows.wait_max` | بحد أقصى | At most |
| `automation.flows.wait_max_help` | لو محصلش حاجة لحد كده، الشخص بيكمّل برضه. | If nothing happens by then, the person goes on anyway. |
| `automation.flows.tag` | التاج | Tag |
| `automation.flows.tag_help` | تاج من تاجات العيادة (الإعدادات › التاجات). | A tag of the clinic (Settings › Tags). |
| `automation.flows.tag_action` | إضافة ولا شيل | Add or remove |
| `automation.flows.tag_action_help` | في التجربة ده بيظهر "كان هيعمل" ومش بيتطبق أبدًا. | In a test this is shown as "would do" and never applied. |
| `automation.flows.tag_add` | إضافة | Add |
| `automation.flows.tag_remove` | شيل | Remove |
| `automation.flows.tag_days` | لمدة كام يوم | For how many days |
| `automation.flows.tag_days_help` | فاضي: بيفضل لحد ما حد يشيله. | Empty: it stays until someone removes it. |
| `automation.flows.stage` | مرحلة الرحلة | Journey stage |
| `automation.flows.stage_help` | بينقل الرحلة المفتوحة للشخص للمرحلة دي. | Moves the person's open journey to this stage. |
| `automation.flows.task_title_en` | المهمة بالإنجليزي | Task in English |
| `automation.flows.task_title_ar` | المهمة بالعربي | Task in Arabic |
| `automation.flows.task_title_help` | اللي الاستقبال بيشوفه في "اعمل دلوقتي"، مثلًا "اعرض العلاج الجاي". واحدة من الاتنين كفاية. | What reception sees in Do now, e.g. "Offer the next treatment". One of the two is enough. |
| `automation.flows.task_role` | لمين | For |
| `automation.flows.task_role_help` | الدور اللي هيعمل المكالمة؛ فاضي: أي حد في الاستقبال. | The role that does the call; empty: anyone at reception. |
| `automation.flows.any_role` | أي حد | Anyone |
| `automation.flows.notify_role` | بلّغي | Notify |
| `automation.flows.notify_role_help` | الدور اللي هيوصله التنبيه. | The role that gets the note. |
| `automation.flows.notify_text_en` | التنبيه بالإنجليزي | Note in English |
| `automation.flows.notify_text_ar` | التنبيه بالعربي | Note in Arabic |
| `automation.flows.notify_text_help` | جملة قصيرة، مثلًا "اتبعت عرض للمريض ده". | A short sentence, e.g. "An offer was sent to this patient". |
| `automation.flows.split_percent` | نسبة A (%) | Share of A (%) |
| `automation.flows.split_percent_help` | من 1 لـ 99؛ والباقي لـ B. شاشة الأرقام بتقارن بينهم. | 1 to 99; B gets the rest. The flow screen compares the two. |
| `automation.flows.goto_target` | روحي لـ flow | Go to flow |
| `automation.flows.goto_target_help` | الشخص بيخرج من الـ flow ده ويدخل التاني (وقواعد النوع والأولوية بتاعته بتتطبق). | The person leaves this flow and enters that one (its own rules of kind and priority apply). |
| `automation.flows.sum_message_none` | لسه متختارتش رسالة | No message chosen yet |
| `automation.flows.sum_wait` | انتظار {} | Wait {} |
| `automation.flows.sum_then_until` | {} · وبعدين لحد {} | {} · then until {} |
| `automation.flows.sum_wait_until_time` | انتظار لحد {} | Wait until {} |
| `automation.flows.sum_wait_until_event` | انتظار لحد: {} (بحد أقصى {}) | Wait until: {} (at most {}) |
| `automation.flows.sum_wait_before` | {} قبل الميعاد | {} before the appointment |
| `automation.flows.sum_wait_after` | {} بعد الميعاد | {} after the appointment |
| `automation.flows.sum_branch_empty` | لو: لسه مفيش شرط | If: no condition yet |
| `automation.flows.sum_branch_all` | لو كل الـ {} شروط اتحققوا | If all of {} conditions hold |
| `automation.flows.sum_branch_any` | لو أي شرط من الـ {} اتحقق | If any of {} conditions holds |
| `automation.flows.sum_tag_add` | إضافة تاج "{}" | Add tag "{}" |
| `automation.flows.sum_tag_remove` | إزالة تاج "{}" | Remove tag "{}" |
| `automation.flows.sum_for_days` | {} لمدة {} يوم | {} for {} days |
| `automation.flows.sum_stage` | نقل الرحلة لـ "{}" | Move the journey to "{}" |
| `automation.flows.sum_task` | مهمة اتصال: {} | Call task: {} |
| `automation.flows.sum_notify` | تبليغ {} | Notify {} |
| `automation.flows.sum_split` | A/B: {}% A · {}% B | A/B: {}% A · {}% B |
| `automation.flows.sum_goto` | الانتقال لـ "{}" | Go to "{}" |
| `automation.flows.sum_end` | الـ flow بيخلص هنا | The flow ends here |
| `automation.flows.sum_not_after` | مش بعد {} | not after {} |
| `automation.flows.end_goal` | وصل للهدف | reached the goal |
| `automation.flows.end_ended` | خلّص الـ flow | finished the flow |
| `automation.flows.end_stopped` | اتوقف بالإيد | stopped by hand |
| `automation.flows.end_handed_over` | اتحوّل للاستقبال بعد ما رد | handed to reception after a reply |
| `automation.flows.end_merged` | اندمج مع ملف مكرر | merged with a duplicate |
| `automation.flows.end_goto` | راح لـ flow تاني | went to another flow |
| `automation.flows.end_replaced` | اتبدّل بـ flow أولويته أعلى | replaced by a flow with a higher priority |
| `automation.flows.end_test_stopped` | التجربة وقفت | test stopped |
| `automation.flows.skip_care_first` | اتخطّى: في flow رعاية | skipped: in a care flow |
| `automation.flows.skip_lower_priority` | اتخطّى: في flow من نفس النوع أولويته زيها أو أعلى | skipped: already in a flow of the same kind with an equal or higher priority |
| `automation.flows.skip_do_not_message` | متتبعتلوش رسايل | do not message |
| `automation.flows.skip_quiet_hours` | ساعات الهدوء | quiet hours |
| `automation.flows.skip_weekly_cap` | حد الأسبوع | weekly limit |
| `automation.flows.skip_spend_cap` | حد الصرف اليومي | daily spending cap |
| `automation.flows.skip_late` | متأخرة أكتر من 24 ساعة | more than 24 hours late |
| `automation.flows.skip_not_after` | عدّت وقت "مش بعد" | past its "not after" |
| `automation.flows.skip_no_phone` | مفيش رقم | no phone number |
| `automation.flows.skip_no_whatsapp` | الرقم مالوش واتساب | no WhatsApp on the number |
| `automation.flows.skip_not_ready` | الطريقة مش جاهزة (القالب مش مقبول أو الرقم مش متوصل) | method not ready (template not approved or number not connected) |
| `automation.flows.skip_window_closed` | شباك الـ 24 ساعة كان مقفول | the 24-hour window was closed |
| `automation.flows.skip_opt_out` | الشخص رفض رسايل التسويق عند Meta | the person refused marketing messages at Meta |
| `automation.flows.skip_marketing_limit` | حد Meta لرسايل التسويق للشخص ده | Meta's marketing limit for this person |
| `automation.flows.skip_test_only` | مفيش رقم تجربة | no test number |
| `automation.flows.skip_run_ended` | الشخص خرج من الـ flow | the person left the flow |
| `automation.flows.skip_paused` | الـ flow أو الإرسال واقف | flow or sending paused |
| `automation.flows.skip_meta` | Meta رفضتها | refused by Meta |
| `automation.flows.skip_other` | سبب تاني | other reason |
| `automation.flows.would_tag_add` | كان هيضيف تاج | would add a tag |
| `automation.flows.would_tag_remove` | كان هيشيل تاج | would remove a tag |
| `automation.flows.would_stage` | كان هينقل الرحلة | would move the journey |
| `automation.flows.would_task` | كان هيعمل مهمة اتصال | would make a call task |
| `automation.flows.would_notify` | كان هيبلّغ الفريق | would notify the team |
| `automation.flows.would_manual` | كان هيحط سطر "ابعت بالإيد" | would put a "Send by hand" line |
| `automation.flows.would_goto` | كان هيروح لـ flow تاني | would go to another flow |
| `automation.flows.would_other` | كان هيعمل خطوة | would do a step |
| `automation.flows.test_pick_title` | التجربة تستخدم بيانات مين؟ | Whose details does the test use? |
| `automation.flows.test_pick_desc` | الرسايل بتروح لرقم التجربة بتاع العيادة بس؛ واسم الشخص وبياناته بيملوا المتغيرات. ومفيش حاجة بتتغير على الشخص الحقيقي. | Messages go only to the clinic's test number; the person's name and details fill the variables. Nothing is changed on the real person. |
| `automation.flows.test_pick_field` | الاسم أو الرقم | Name or phone |
| `automation.flows.test_pick_help` | حرفين أو أكتر. | Two letters or more. |
| `automation.flows.test_title` | تجربة ببيانات {} | Test with {}'s details |
| `automation.flows.test_desc` | كل انتظار دقيقة واحدة. التاجات والمراحل والمهام والدرجات بتظهر "كان هيعمل" ومش بتتطبق؛ ومفيش حاجة بتتحسب في أرقام الـ flow. | Every wait lasts one minute. Tags, stages, tasks and scores are shown as "would do" and never applied; nothing counts in the flow's numbers. |
| `automation.flows.test_running` | التجربة شغالة | Test running |
| `automation.flows.test_ended_at` | التجربة خلصت: {} | Test ended: {} |
| `automation.flows.test_ended` | التجربة خلصت | The test has ended |
| `automation.flows.test_started` | بدأت؛ والرسايل بتروح لـ {} | Started; messages go to {} |
| `automation.flows.test_sent` | اتبعت: {} | Sent: {} |
| `automation.flows.test_would` | خطوة {}: {} | Step {}: {} |
| `automation.flows.test_stop` | وقّفي التجربة | Stop test |
| `automation.flows.numbers_title` | الأرقام: {} | Numbers: {} |
| `automation.flows.numbers_help` | بتتحسب على السيرفر أول بأول. التجارب مش بتتحسب. الفلوس "بعد الـ flow" هي اللي الناس دول دفعوها خلال 120 يوم من دخولهم: ومش دليل إن الـ flow هو السبب. | Counted on the server as things happen. Tests never count. Money "after the flow" is what these people paid within 120 days of entering: it is not proof that the flow caused it. |
| `automation.flows.last_days` | آخر {} يوم | Last {} days |
| `automation.flows.fig_entered` | دخلوا | Entered |
| `automation.flows.fig_goal` | وصلوا للهدف | Reached the goal |
| `automation.flows.fig_booked` | حجزوا | Booked |
| `automation.flows.fig_money` | فلوس بعد الـ flow | Money after the flow |
| `automation.flows.fig_money_tip` | مدفوعات الناس دول خلال 120 يوم من دخولهم؛ ومش دليل إن الـ flow هو السبب. | Payments by these people within 120 days of entering; not proof the flow caused them. |
| `automation.flows.fig_cost` | التكلفة | Cost |
| `automation.flows.fig_cost_tip` | تقدير من أسعار Meta، وبيتبدّل بسعر Meta نفسه أول ما يوصل. | Estimated from Meta's prices, replaced by Meta's own price when it arrives. |
| `automation.flows.fig_saved` | اتوفّر بالشباك المجاني | Saved by the free window |
| `automation.flows.fig_saved_tip` | {} رسالة اتبعتت ببلاش جوه الشباك؛ ودي تكلفتهم لو كانوا رسايل خدمية. | {} messages went free inside the window; what they would have cost as utility messages. |
| `automation.flows.no_numbers` | مفيش رسالة اتبعتت في الفترة دي لسه. | No message sent in this period yet. |
| `automation.flows.skipped_title` | اللي اتخطّى واللي انتهى، بالسبب | Skipped and expired, by reason |
| `automation.flows.skipped_line` | خطوة {}: {} | Step {}: {} |
| `automation.flows.ab_title` | تجربة A/B | A/B test |
| `automation.flows.ab_line` | {}: دخل {} · رد {} · حجز {} | {}: {} entered · {} replied · {} booked |
| `automation.flows.inside_title` | الناس اللي جوه دلوقتي ({}) | People inside now ({}) |
| `automation.flows.inside_empty` | مفيش حد جوه دلوقتي. | Nobody is inside now. |
| `automation.flows.page_prev` | الصفحة اللي قبل | Previous page |
| `automation.flows.page_next` | الصفحة اللي بعد | Next page |
| `automation.flows.page_of` | صفحة {} من {} | Page {} of {} |
| `automation.flows.stop_person` | وقّفيه للشخص ده | Stop for this person |
| `automation.flows.stop_short` | وقّفي | Stop |
| `automation.flows.stop_person_title` | توقّفي {} في "{}"؟ | Stop {} in "{}"? |
| `automation.flows.stop_person_body` | الشخص هيخرج من الـ flow دلوقتي ومش هيوصله منه حاجة تاني. | The person leaves the flow now and gets nothing more from it. |
| `automation.flows.stop_person_asked` | الشخص طلب نوقّف | The person asked us to stop |
| `automation.flows.stop_person_booked` | حجز بالتليفون خلاص | Already booked by phone |
| `automation.flows.person_stopped` | اتوقف للشخص ده | Stopped for this person |
| `automation.flows.profile_help` | الـ flows اللي الشخص ده فيها دلوقتي واللي خلصت في آخر 90 يوم، وليه خلصت. | The flows this person is in now and those ended in the last 90 days, with why they ended. |
| `automation.flows.profile_none` | مش في أي flow | Not in any flow |
| `automation.flows.in_count` | في {} flow | In {} flows |
| `automation.flows.at_step` | خطوة {} · {} | Step {} · {} |
| `automation.flows.next_at` | الجاي {} | next {} |
| `automation.flows.ended_line` | {}: {} · {} | {}: {} · {} |
| `automation.flows.enter_menu` | دخّليه في flow… | Enter into a flow… |
| `automation.flows.enter_title` | دخّلي {} في flow | Enter {} into a flow |
| `automation.flows.enter_field` | الـ flow | Flow |
| `automation.flows.enter_help` | الـ flows الشغالة بس. الرعاية قبل المبيعات والأولوية بيتطبقوا برضه: ممكن الدخول يتخطّى. | Only active flows. Care before sales and the priority still apply: the entry may be skipped. |
| `automation.flows.enter_none` | مفيش flow شغال | No active flow |
| `automation.flows.enter_pick` | اختاري flow | Choose a flow |
| `automation.flows.enter` | دخّليه | Enter |
| `automation.flows.entered` | دخل: أول خطوة هتشتغل خلال دقيقة | Entered: the first step runs within a minute |
| `automation.flows.enter_tomorrow` | الحد اليومي للـ flow خلص: الشخص هيدخل بكرة | The flow's daily limit is reached: the person enters tomorrow |
| `automation.flows.enter_skipped` | مدخلش: {} | Not entered: {} |
| `automation.flows.tl_message` | رسالة تلقائية ({}) | Automatic message ({}) |
| `automation.flows.tl_skipped` | رسالة "{}" اتخطّت: {} | Message of "{}" skipped: {} |
| `automation.flows.tl_expired` | رسالة "{}" انتهى وقتها: {} | Message of "{}" expired: {} |
| `automation.flows.tl_failed` | رسالة "{}" فشلت: {} | Message of "{}" failed: {} |
| `automation.flows.tl_entered` | دخل الـ flow "{}" | Entered the flow "{}" |
| `automation.flows.tl_ended` | خرج من الـ flow "{}": {} | Left the flow "{}": {} |
| `automation.flows.condition_number_help` | رقم صحيح، مثلًا 2 زيارة أو 30 يوم. | A whole number, e.g. 2 visits or 30 days. |
| `automation.desk.flow_call` | اتصلي بـ {} بخصوص {} ({}) | Call {} about {} ({}) |
| `automation.desk.flow_call_plain` | اتصلي بـ {} ({}) | Call {} ({}) |
| `automation.desk.from_flow` | من الفلو: {} | From the flow: {} |
| `automation.desk.check_rating` | راجعي تقييم محادثة {} (الثقة قليلة) | Check the rating of {}'s conversation (low confidence) |
| `automation.inbox.flow_chip` | في: {} · خطوة {} | In: {} · step {} |
| `automation.inbox.flow_chip_tip` | الشخص ده جوه فلو تلقائي. «إيقاف» بيطلّعه منه، والرسايل اللي اتبعتت بتفضل. | This person is inside an automatic flow. Stop takes them out of it; messages already sent stay. |
| `automation.settings.title` | قواعد الرسايل | Messaging rules |
| `automation.settings.desc` | إمتى الرسايل التلقائية تتبعت، وكام رسالة، وأرقام التجربة | When automatic messages may go, how many, and the test numbers |
| `automation.settings.help` | القواعد دي بتنطبق على كل رسالة تلقائية للعيادة. الرسايل اللي حد بيكتبها من صندوق الرسايل مش بتتقيد بيها. | These rules apply to every automatic message of the clinic. Messages written in the Inbox by a person are not limited by them. |
| `automation.settings.quiet_from` | بداية ساعات الهدوء | Quiet hours start |
| `automation.settings.quiet_from_help` | مفيش رسالة تلقائية بتطلع بعد الوقت ده. الرسالة اللي ميعادها جه بتستنى لحد ما ساعات الهدوء تخلص. | No automatic message leaves after this time. A message due then waits until quiet hours end. |
| `automation.settings.quiet_to` | نهاية ساعات الهدوء | Quiet hours end |
| `automation.settings.quiet_to_help` | الرسايل اللي استنت بتتبعت من الوقت ده، وبرضه جوه الـ 24 ساعة بتوعها. | Messages that waited go from this time, still within their 24 hours. |
| `automation.settings.quiet_missing` | اكتبي الوقتين أو سيبيهم فاضيين | Give both times, or neither |
| `automation.settings.weekly` | الحد الأسبوعي لكل رقم | Weekly limit per number |
| `automation.settings.weekly_help` | أقصى عدد رسايل تلقائية توصل لرقم واحد في أي 7 أيام. الرسالة اللي فوق الحد بتستنى. | At most this many automatic messages reach one number in any 7 days. A message over the limit waits. |
| `automation.settings.marketing` | منهم تسويق بحد أقصى | Of them, marketing at most |
| `automation.settings.marketing_help` | رسايل التسويق (العروض ودعوات الرجوع) بتتحسب في الحد الأسبوعي برضه. الرقم ده ماينفعش يكون أكبر من الحد الأسبوعي. | Marketing messages (offers, invitations to come back) count in the weekly limit too. This cannot be more than the weekly limit. |
| `automation.settings.limit_invalid` | رقم صحيح من 0 لـ 50، والتسويق مش أكتر من الحد الأسبوعي | A whole number from 0 to 50; marketing no more than the weekly limit |
| `automation.settings.cap` | الحد اليومي للصرف | Daily spending cap |
| `automation.settings.cap_value` | {} دولار في اليوم، بيحدده فريق Synapse | USD {} a day, set by the Synapse team |
| `automation.settings.cap_help` | رسايل واتساب المدفوعة بتستنى لليوم اللي بعده لما العيادة توصل للمبلغ ده، والمجانية بتفضل تتبعت. فريق Synapse بس اللي بيغيره. | Paid WhatsApp messages wait for the next day when the clinic reaches this amount; free ones still go. Only the Synapse team changes it. |
| `automation.settings.spent` | اتصرف النهارده {} دولار · الشهر ده {} دولار (تقديري) | Spent today USD {} · this month USD {} (estimate) |
| `automation.settings.test_numbers` | أرقام التجربة | Test numbers |
| `automation.settings.test_numbers_help` | لحد 5 أرقام واتساب بالصيغة الدولية، بينهم فاصلة، زي +201001234567. «جرّب على رقمي» بيبعت ليهم بس. | Up to five WhatsApp numbers in international form, separated by commas, like +201001234567. "Test on my number" sends only to these. |
| `automation.settings.test_numbers_invalid` | اكتبي لحد 5 أرقام زي +201001234567، بينهم فاصلة | Write up to five numbers like +201001234567, separated by commas |
| `automation.settings.stop_all` | وقف كل الرسايل التلقائية | Stop all automatic messages |
| `automation.settings.stop_all_desc` | مفيش رسالة تلقائية هتطلع من العيادة لحد ما ده يترجع. الناس بتفضل في الفلوهات بتاعتها وتكمل بعدها. | No automatic message leaves the clinic until this is turned back. People stay in their flows and continue then. |
| `automation.settings.stop_all_help` | للطوارئ، زي رسالة غلط بتطلع. السبب بيتحفظ في سجل العيادة. | For an emergency, like a wrong message going out. The reason is kept in the clinic's history. |
| `automation.settings.stop_reason_title` | ليه هتوقفي كل الرسايل التلقائية؟ | Why stop all automatic messages? |
| `automation.settings.stop_reason` | السبب | Reason |
| `automation.settings.stopped` | الرسايل التلقائية واقفة | Automatic messages are stopped |
| `automation.settings.resumed` | الرسايل التلقائية رجعت تشتغل | Automatic messages are back on |
| `automation.settings.resume_confirm` | الرسايل التلقائية هترجع تتبعت، في حدود ساعات الهدوء والحدود. | Automatic messages start going again, within the quiet hours and limits. |
| `automation.settings.stopped_because` | واقفة: {} | Stopped: {} |
| `automation.settings.rate_now` | حد «قيّم دلوقتي» | Rate now limit |
| `automation.settings.rate_now_value` | {} مرة في اليوم للعيادة، بيحدده فريق Synapse | {} a day for the clinic, set by the Synapse team |
| `automation.settings.rate_now_help` | كام مرة في اليوم العيادة تقدر تطلب من الذكاء الاصطناعي يقيّم المحادثات المستنية على طول. | How many times a day the clinic may ask the AI to rate the waiting conversations at once. |
| `automation.settings.saved` | قواعد الرسايل اتحفظت | Messaging rules saved |
| `automation.settings.fix_first` | صلّحي الخانات اللي باللون الأحمر الأول | Fix the fields marked in red first |
| `automation.settings.no_changes` | مفيش تغيير لسه | Nothing changed yet |
| `automation.settings.not_ready` | قواعد الرسايل بتاعة العيادة لسه موصلتش للجهاز ده. وصّليه بالإنترنت مرة. | The clinic's messaging rules have not reached this PC yet. Connect it to the internet once. |
| `automation.settings.read_only` | صاحب العيادة وفريق Synapse بس اللي بيغيروا القواعد دي. | Only the clinic owner and the Synapse team change these rules. |
| `automation.desk.flow_call_guide` | اتصلي بـ {}: الفلو طالب كده | Call {}: a flow asked for it |
| `guide.hints.att_flow_call` | كلّمي الشخص، وبعدين دوسي «المكالمة خلصت…» واختاري النتيجة. الفلو بيكمل على حسب إجابتك. | Phone the person, then press "Call done…" and choose what came of it. The flow continues from your answer. |
| `guide.hints.att_check_rating` | افتحي المحادثة واقريها: الذكاء الاصطناعي مكانش متأكد الشخص ده جاهز قد إيه. | Open the conversation and read it: the AI was not sure how ready this person is. |
| `automation.rules.title` | القواعد | Rules |
| `automation.rules.title_help` | القاعدة بتدخّل الناس في الـ flows لما حاجة تحصل: حدث، بيتراجع على شروط، وبعدين لحد خمس أفعال. | A rule puts people into flows when something happens: an event, checked against conditions, then up to five actions. |
| `automation.rules.desc` | قواعد العيادة بتشتغل الأول بالأولوية، وبعدها قواعد السيستم. القاعدة عمرها ما بتشتغل على الحدث اللي هي عملته، والسلسلة بتقف بعد تلات خطوات. | The clinic's rules run first, by priority, then the system's rules. A rule never fires on its own event, and a chain stops after three steps. |
| `automation.rules.new` | قاعدة جديدة | New rule |
| `automation.rules.edit` | تعديل القاعدة | Edit rule |
| `automation.rules.col_name` | الاسم | Name |
| `automation.rules.col_when` | لما | When |
| `automation.rules.col_if` | لو | If |
| `automation.rules.col_do` | اعمل | Do |
| `automation.rules.col_priority` | الأولوية | Priority |
| `automation.rules.col_state` | الحالة | State |
| `automation.rules.col_fired` | اشتغلت (30 يوم) | Fired (30 days) |
| `automation.rules.empty` | لسه مفيش قواعد | No rules yet |
| `automation.rules.empty_body` | القاعدة بتبدأ flow لما حاجة تحصل، زي ليد جديد جاي من إعلان. | A rule starts a flow when something happens, like a new lead from an ad. |
| `automation.rules.error` | مقدرناش نقرا القواعد | The rules could not be read |
| `automation.rules.everyone` | الكل | Everyone |
| `automation.rules.more` | +{} كمان | +{} more |
| `automation.rules.problem_event` | متشغلتش: الحدث مش معروف | Not switched on: the event is unknown |
| `automation.rules.problem_conditions` | متشغلتش: فيه شرط ناقص | Not switched on: a condition is not complete |
| `automation.rules.problem_actions` | متشغلتش: فيه فعل ناقص | Not switched on: an action is not complete |
| `automation.rules.name_en` | الاسم (إنجليزي) | Name (English) |
| `automation.rules.name_ar` | الاسم (عربي) | Name (Arabic) |
| `automation.rules.name_help` | إزاي القاعدة هتظهر في القايمة. اكتبي واحد من الاتنين على الأقل. | How the rule shows in the list. Give at least one of the two. |
| `automation.rules.description_en` | الوصف (إنجليزي) | Description (English) |
| `automation.rules.description_ar` | الوصف (عربي) | Description (Arabic) |
| `automation.rules.description_help` | القاعدة دي معمولة ليه، علشان اللي يقراها بعدين. اختياري. | What the rule is for, for whoever reads it later. Optional. |
| `automation.rules.event_group` | نوع الحدث | Kind of event |
| `automation.rules.event_group_help` | بيضيّق قايمة الأحداث: رسايل، ليدز ومرضى، مواعيد، علاج، فلوس، وقت، مهام، flows، باليد. | Narrows the list of events: messages, leads and patients, appointments, treatment, money, time, tasks, flows, by hand. |
| `automation.rules.event` | لما ده يحصل | When this happens |
| `automation.rules.event_help` | الحدث اللي بيشغّل القاعدة. معناه ومثال عليه بيظهروا تحته. | The event that starts the rule. Its meaning and an example show below it. |
| `automation.rules.err_event` | اختاري الحدث | Choose the event |
| `automation.rules.item` | الخدمة أو التشخيص | Service or diagnosis |
| `automation.rules.item_help` | بس لما الحدث يكون فيه الخدمة أو التشخيص ده. "أي حاجة" بتشتغل على الكل. | Only when the event carries this service or diagnosis. Any reacts to all of them. |
| `automation.rules.item_any` | أي حاجة | Any |
| `automation.rules.conditions` | بس لو | Only if |
| `automation.rules.conditions_help` | بيتراجع على الشخص وقت ما الحدث يحصل. من غير شروط القاعدة بتشتغل على الكل. | Checked on the person when the event happens. With no condition the rule fires for everyone. |
| `automation.rules.actions` | اعملي ده | Do this |
| `automation.rules.actions_help` | من فعل لخمسة، بيتعملوا بالترتيب. | One to five actions, done in order. |
| `automation.rules.action_add` | زوّدي فعل | Add an action |
| `automation.rules.actions_full` | لحد خمس أفعال بس | Up to five actions |
| `automation.rules.action_remove` | شيلي الفعل ده | Remove this action |
| `automation.rules.action_type` | الفعل {} | Action {} |
| `automation.rules.action_type_help` | إيه اللي هيحصل للشخص. كل واحد مكتوب تحته بيعمل إيه. | What happens to the person. Each one says what it does below it. |
| `automation.rules.action_incomplete` | كمّلي الفعل ده | Fill in this action |
| `automation.rules.err_actions` | زوّدي فعل واحد على الأقل وكمّلي كل واحد | Add at least one action and fill each one in |
| `automation.rules.err_conditions` | كمّلي الشرط الفاضي أو شيليه | Finish or remove the empty condition |
| `automation.rules.err_name` | اكتبي اسم للقاعدة | Give the rule a name |
| `automation.rules.flow` | الـ flow | Flow |
| `automation.rules.flow_help` | الـ flow اللي الشخص هيدخله أو يخرج منه. الـ flow اللي مش شغال بتظهر حالته جنبه. | The flow the person enters or leaves. A flow that is not active shows its state. |
| `automation.rules.grade` | التقييم | Rating |
| `automation.rules.grade_help` | التقييم اللي آخر محادثة للشخص هتاخده، ومتعلّم إن القاعدة دي هي اللي حطّته. التقييم اليدوي الذكاء الاصطناعي مش بيغيّره. | The rating the person's latest conversation gets, marked as set by this rule. A rating set by hand is never changed by the AI. |
| `automation.rules.journey_item` | خدمة الرحلة | Service of the journey |
| `automation.rules.journey_item_help` | الخدمة اللي الرحلة عنها. في حدث علاج ممكن تبقى خدمة الحدث نفسه. | The service the journey is about. On a treatment event it can be the event's own service. |
| `automation.rules.journey_from_event` | خدمة الحدث | The event's service |
| `automation.rules.nobody` | مفيش | Nobody |
| `automation.rules.notify_member` | أو الشخص ده من الفريق | Or this member |
| `automation.rules.notify_member_help` | شخص واحد من الفريق التنبيه هيوصله في الجرس. اختاري دور أو شخص أو الاتنين. | One member who gets the note in their bell. Choose a role, a member, or both. |
| `automation.rules.priority` | الأولوية | Priority |
| `automation.rules.priority_help` | قواعد نفس الحدث بتشتغل من الرقم الأعلى للأقل؛ وقواعد العيادة قبل قواعد السيستم. | Rules of the same event run from the highest number down; the clinic's rules before the system's. |
| `automation.rules.preview` | هتأثر على كام واحد؟ | How many would this affect? |
| `automation.rules.preview_help` | بيعد مين بيطابق الشروط دلوقتي، والقاعدة اشتغلت كام مرة في 30 يوم، وحالة الواتساب بتاعتهم. محتاج نت. | Counts who matches the conditions now, how often the rule fired in 30 days, and their WhatsApp. Needs the internet. |
| `automation.rules.preview_count` | احسبي | Count |
| `automation.rules.preview_counting` | بنعد… | Counting… |
| `automation.rules.preview_none` | لسه متحسبش | Not counted yet |
| `automation.rules.save` | احفظي | Save |
| `automation.rules.saved` | القاعدة اتحفظت | Rule saved |
| `automation.rules.activate` | احفظي وشغّلي | Save and switch on |
| `automation.rules.activated` | القاعدة اتشغلت. السيرفر هيراجعها أول ما توصله | Rule switched on. The server checks it when it arrives |
| `automation.rules.pause` | وقّفي | Pause |
| `automation.rules.paused` | القاعدة اتوقفت | Rule paused |
| `automation.rules.resume` | شغّليها تاني | Switch on again |
| `automation.rules.fix_first` | كمّلي الاسم والحدث وكل الأفعال الأول | Fill in the name, the event and every action first |
| `automation.rules.delete` | امسحي القاعدة | Delete rule |
| `automation.rules.delete_confirm` | تمسحي القاعدة "{}"؟ هتقف على طول. | Delete the rule "{}"? It stops at once. |
| `automation.rules.deleted` | القاعدة اتمسحت | Rule deleted |
| `automation.rules.lifecycle_lead` | ليد | Lead |
| `automation.rules.lifecycle_active` | مريض | Patient |
| `automation.rules.lifecycle_inactive` | مريض مش نشط | Inactive patient |
| `automation.rules.permission_given` | وافق على الرسايل | Permission given |
| `automation.rules.permission_withdrawn` | رجع في الموافقة | Permission withdrawn |
| `automation.rules.enter_many_button` | دخّلي دول في flow… | Enter these into a flow… |
| `automation.rules.enter_many_button_help` | بيدخّل الناس اللي في القايمة دي في flow باليد. تقدري تشيلي العلامة من أي حد الأول. محتاج نت. | Enters the people listed here into a flow by hand. You can untick anyone first. Needs the internet. |
| `automation.rules.enter_many_title` | دخّلي {} شخص في flow | Enter {} people into a flow |
| `automation.rules.enter_many_people_help` | كل اللي في القايمة متعلّم عليهم. شيلي العلامة من أي حد مش المفروض يدخل. الرعاية قبل المبيعات والأولوية والحد اليومي للـ flow بيتطبقوا برضه. | Everyone listed is ticked. Untick anyone who should not enter. Care before sales, the priority and the flow's daily limit still apply. |
| `automation.rules.enter_many_reason` | السبب | Reason |
| `automation.rules.enter_many_reason_help` | مطلوب لو أكتر من 20 شخص؛ بيتسجل في سجل المراجعة مع اسم اللي عمله. | Needed for more than 20 people; it is kept in the audit log with who did it. |
| `automation.rules.enter_many_reason_needed` | اكتبي سبب لو أكتر من 20 شخص | Give a reason for more than 20 people |
| `automation.rules.enter_many_count` | علّمي من 1 لـ 500 شخص | Tick from 1 to 500 people |
| `automation.rules.enter_many_done` | {} دخلوا، {} هيدخلوا بكرة (الحد اليومي)، {} اتخطّوا | {} entered, {} enter tomorrow (daily limit), {} skipped |
| `automation.rules.note_title` | تنبيه من {} | Note from {} |
| `automation.rules.note_body` | {} | {} |
| `automation.next.title` | الخطوة الجاية | Next steps |
| `automation.next.header` | خدمات وتشخيصات من غير خطوة جاية | Services and diagnoses with no next step |
| `automation.next.header_help` | لكل خدمة وتشخيص اتسجلوا في المدة: كام مرة، وهل فيه قاعدة شغالة بعدها، وكام مريض منهم مالوش حجز بعدها ومش جوه أي flow. بيتحسب على الجهاز ده من الزيارات اللي اتزامنت، فبيشتغل من غير نت. | For each service and diagnosis recorded in the period: how many times, whether a switched-on rule follows it, and how many of those patients have no later booking and are in no flow. Worked out on this PC from the synced visits, so it works offline. |
| `automation.next.desc` | مرتبة من الأكتر للأقل. «من غير خطوة جاية» يعني مفيش حجز بعد الزيارة ومش جوه أي flow. | Highest first. "No next step" means no booking after the visit and not inside any flow. |
| `automation.next.period` | المدة | Period |
| `automation.next.period_help` | الزيارات اللي اتسجلت في آخر 30 أو 90 أو 180 يوم. | Visits recorded in the last 30, 90 or 180 days. |
| `automation.next.col_item` | الخدمة أو التشخيص | Service or diagnosis |
| `automation.next.col_dept` | القسم | Department |
| `automation.next.col_recorded` | اتسجلت | Recorded |
| `automation.next.col_rule` | ليها قاعدة | Has a rule |
| `automation.next.col_no_next` | مرضى من غير خطوة جاية | Patients with no next step |
| `automation.next.kind_service` | خدمة | Service |
| `automation.next.kind_diagnosis` | تشخيص | Diagnosis |
| `automation.next.rule_yes` | أيوه | Yes |
| `automation.next.rule_no` | لأ | No |
| `automation.next.link` | اربطها بـ flow | Link to a flow |
| `automation.next.no_manage` | صاحب العيادة وفريق Synapse بس هما اللي بيربطوا القواعد | Only the owner and the Synapse team link rules |
| `automation.next.empty` | مفيش خدمة أو تشخيص اتسجل في المدة دي | No service or diagnosis was recorded in this period |
| `automation.next.all_covered` | كل خدمة اتسجلت في المدة دي ليها خطوة جاية | Every service recorded in this period has a next step |
| `automation.next.error` | التقرير ماتحسبش | The report could not be worked out |
| `automation.next.removed_item` | اتشالت من الكتالوج | Removed from the catalogue |
| `automation.backfill.title` | نضيف المرضى اللي عملوها قبل كده؟ | Add patients who had it before? |
| `automation.backfill.question` | {} مريض عملوا «{}» في آخر {} يوم. نضيفهم؟ | {} patients had "{}" in the last {} days. Add them? |
| `automation.backfill.counting` | بنعدّ… | Counting… |
| `automation.backfill.count_failed` | ماقدرناش نعدّهم. قولي لأ وضيفيهم بعدين بالإيد لو محتاجة. | They could not be counted. Answer No and add them later by hand if needed. |
| `automation.backfill.period` | في آخر | In the last |
| `automation.backfill.period_help` | مين عملها في آخر 30 أو 60 أو 90 يوم. العدد بيتغير مع المدة قبل ما تردّي. | Who had it in the last 30, 60 or 90 days. The count changes with the period before you answer. |
| `automation.backfill.days` | {} يوم | {} days |
| `automation.backfill.desc` | العدد بيظهر الأول. لو قلتي لأ، القاعدة هتشتغل على اللي جايين بس. لو قلتي أيوه، هيعدّوا على شروط القاعدة وحدود العيادة زي الحالات الجديدة. | The count comes first. If you say No, the rule acts only on new cases. If you say Yes, they go through the rule's conditions and the clinic's limits, like new cases. |
| `automation.backfill.no` | لأ | No |
| `automation.backfill.yes` | أيوه، ضيفهم | Yes, add them |
| `automation.backfill.yes_why` | استني العدد، أو قولي لأ | Wait for the count, or answer No |
| `automation.rules.activated_backfill` | القاعدة اتشغلت. المرضى اللي قبل كده هيتضافوا أول ما توصل السيرفر | Rule switched on. The earlier patients are added once it reaches the server |
| `automation.backfill.none` | محدش عملها في المدة دي | Nobody had it in this period |
| `automation.coach.cost_step` | خطوة {} · {} | Step {} · {} |
| `automation.coach.in_window` | {} · جوه الشباك المجاني | {} · inside the free window |
| `automation.coach.price_unknown` | جدول الأسعار لسه مفيهوش أسعار لـ {}، فمفيش تقدير. | The price table has no prices for {} yet, so there is no estimate. |
| `automation.coach.fix_manual` | البديل يبقى «واتساب بالإيد» | Use "WhatsApp by hand" as the fallback |
| `automation.coach.fix_call` | البديل يبقى مكالمة | Use a call task as the fallback |
| `automation.coach.suggest_ab` | A/B: الجانب {} كان أحسن (رد {}%، حجز {}%، قصاد {}% و{}% في الجانب {}). يستاهل تفكير إن الكل يمشي في الطريق ده. | A/B: side {} did better ({}% replied, {}% booked, against {}% and {}% on side {}). Sending everyone that way is worth considering. |
| `automation.coach.suggest_drop` | خطوة {}: {}% من اللي وصلوا لها وقفوا عندها (اتخطت أو فشلت أو انتهت). وقتها وطريقتها وكلامها يستاهلوا مراجعة. | Step {}: {}% of the people who reached it stopped there (skipped, failed or expired). Its timing, method and wording are worth a look. |
| `automation.coach.suggest_read` | خطوة {}: {}% قروها بس تقريبًا محدش رد. سؤال واضح أو أزرار رد ممكن تساعد. | Step {}: read by {}% but answered by almost no one. A clear question or reply buttons may help. |
| `automation.presets.tab` | الجاهز | Presets |
| `automation.presets.header` | الـ Presets الجاهزة | Presets |
| `automation.presets.header_help` | flows جاهزة من مكتبة Synapse. فريق Synapse بس اللي بيشوف التاب ده وبيطبّقها على العيادة. | Ready-made flows from the Synapse library. Only the Synapse team sees this tab and applies them to a clinic. |
| `automation.presets.desc` | كل preset بيجيب الـ flow بتاعه والرسايل والقواعد والتاجات. التطبيق بيعمل نسخ واقفة في العيادة دي: ابعت الرسايل لميتا واقراها، وبعدين شغّل الـ flow. | Each preset brings its flow, messages, rules and tags. Applying one makes paused copies in this clinic: submit its messages to Meta, read them, then switch the flow on. |
| `automation.presets.team_only` | فريق Synapse | Synapse team |
| `automation.presets.empty` | لسه مفيش presets في المكتبة. | No presets in the library yet. |
| `automation.presets.error` | معرفناش نجيب الـ presets. اتأكد من النت وجرّب تاني. | The presets could not be loaded. Check the internet and try again. |
| `automation.presets.retry` | جرّب تاني | Try again |
| `automation.presets.holds` | {} flow · {} قاعدة · {} رسالة · {} تاج | {} flows · {} rules · {} messages · {} tags |
| `automation.presets.draft_wording` | صياغة مسودة | Draft wording |
| `automation.presets.draft_wording_tip` | رسايل الـ preset ده لسه محدش راجعها. اقراها قبل ما تبعتها لميتا. | The messages of this preset have not been checked yet. Read them before you submit them to Meta. |
| `automation.presets.any_specialty` | أي تخصص | Any specialty |
| `automation.presets.apply` | طبّقه على العيادة دي | Apply to this clinic |
| `automation.presets.apply_title` | تطبّق «{}» على العيادة دي؟ | Apply "{}" to this clinic? |
| `automation.presets.will_create` | اللي هيتعمل | What will be created |
| `automation.presets.create_flows` | Flows واقفة: {} | Flows, paused: {} |
| `automation.presets.create_rules` | قواعد مسودة: {} | Rules, as drafts: {} |
| `automation.presets.create_templates` | رسايل مسودة تتبعت لميتا: {} | Messages, as drafts to submit to Meta: {} |
| `automation.presets.create_tags` | تاجات جديدة: {} | New tags: {} |
| `automation.presets.reuse_tags` | تاجات موجودة في العيادة وهتتستخدم: {} | Tags this clinic already has, reused: {} |
| `automation.presets.keys_taken` | موجودين في العيادة وهيتعملوا تاني برقم: {} | Already in this clinic, made again with a number: {} |
| `automation.presets.items_missing` | مش من خدمات العيادة دي (القاعدة هتفضل مسودة ومكتوب فيها كده): {} | Not among this clinic's services (the rule stays a draft that says so): {} |
| `automation.presets.none` | مفيش | none |
| `automation.presets.reading` | بنقرا اللي هيتعمل… | Reading what will be created… |
| `automation.presets.apply_confirm` | طبّق | Apply |
| `automation.presets.apply_wait` | استنى لحد ما تظهر قايمة اللي هيتعمل. | Wait until the list of what will be created is shown. |
| `automation.presets.applied` | اتطبّق: {} flow واقفة، و{} قاعدة و{} رسالة مسودة. | Applied: {} flows paused, {} rules and {} messages as drafts. |
| `automation.presets.applied_unmatched` | {} حاجة محتاجة تتراجع في القواعد. | {} parts need a look in the rules. |
| `automation.presets.save_as` | احفظه كـ preset | Save as preset |
| `automation.presets.save_title` | احفظ «{}» كـ preset | Save "{}" as a preset |
| `automation.presets.save_desc` | بينسخ خطوات الـ flow المحفوظة برسايلها وتاجاتها والقواعد اللي بتدخّل فيه لمكتبة Synapse، بالمفاتيح، عشان عيادة تانية تستخدمه. نفس المفتاح تاني بيعمل نسخة جديدة. | Copies this flow's saved steps with their messages, tags and the rules that enter it into the Synapse library, by keys, so another clinic can use it. The same key again makes a new version. |
| `automation.presets.key` | مفتاح الـ preset | Preset key |
| `automation.presets.key_help` | حروف إنجليزي صغيرة وأرقام و_، ويبدأ بحرف. الحفظ بمفتاح موجود في المكتبة بيعمل النسخة اللي بعدها. | Lowercase English letters, digits and _, starting with a letter. Saving with a key the library has makes its next version. |
| `automation.presets.key_bad` | استخدم من ٢ لـ ٦١ حرف إنجليزي صغير أو رقم أو _، ويبدأ بحرف. | Use 2 to 61 lowercase English letters, digits or _, starting with a letter. |
| `automation.presets.name_en` | الاسم بالإنجليزي | Name in English |
| `automation.presets.name_en_help` | إزاي الـ preset هيظهر لفريق Synapse. لو فاضي: اسم الـ flow بالإنجليزي. | How the preset is listed for the Synapse team. Empty: the flow's English name. |
| `automation.presets.name_ar` | الاسم بالعربي | Name in Arabic |
| `automation.presets.name_ar_help` | اسم الـ preset بالعربي. لو فاضي: اسم الـ flow بالعربي. | The Arabic name of the preset. Empty: the flow's Arabic name. |
| `automation.presets.save` | احفظ الـ preset | Save preset |
| `automation.presets.save_why` | اكتب مفتاح صح الأول. | Write a valid key first. |
| `automation.presets.saved` | اتحفظ كـ preset نسخة {}. | Saved as preset version {}. |
| `automation.presets.saving` | بنحفظ… | Saving… |
| `automation.presets.err_invalid` | فيه جزء في الـ preset أو الـ flow مش صح. راجع الخطوات وجرّب تاني. | A part of this preset or flow is not valid. Check its steps and try again. |
| `automation.presets.err_not_found` | الـ preset أو الـ flow ده مبقاش موجود. | That preset or flow is no longer there. |
| `automation.presets.err_key_taken` | فيه preset تاني بنفس المفتاح. | Another preset already uses this key. |
| `automation.rating.ai_off` | تقييم الذكاء الاصطناعي مقفول دلوقتي | The AI rating is off for now |
| `automation.rating.looks_right` | مظبوط | Looks right |
| `automation.rating.check_hint` | ثقة قليلة: مش هيدخل في الاهتمام غير لما حد يراجعه. | Low confidence: it counts in the interest score once someone checks it. |
| `automation.rating.source_hand` | متغير باليد | Changed by hand |
| `automation.rating.change_title` | غيّر التقييم | Change the rating |
| `automation.rating.change_intro` | تقييمك هيفضل لحد ما توصل أكتر من 5 رسايل جديدة؛ بعدها الذكاء الاصطناعي يقيّم المحادثة تاني. | Your rating holds until more than five new messages arrive; then the AI rates the conversation again. |
| `automation.rating.grade` | الدرجة | Grade |
| `automation.rating.grade_help` | جاهز: عايز يحجز قريب. مهتم: بيسأل وبيفكر. هادي: بيسأل بس أو مش بيرد. | Ready: wants to book soon. Interested: asks and thinks. Quiet: just asking or not answering. |
| `automation.rating.service` | الخدمة اللي بيسأل عنها | Service asked about |
| `automation.rating.service_help` | خدمة من خدمات العيادة، أو كشف عام، أو مش واضحة. | One of the clinic's services, a general check-up, or not clear. |
| `automation.rating.concerns` | المخاوف | Concerns |
| `automation.rating.concerns_help` | اللي مخلّي الشخص متردد؛ علّم على ولا حاجة أو واحدة أو أكتر. | What holds the person back; tick none, one or several. |
| `automation.rating.note` | ملاحظة | Note |
| `automation.rating.note_help` | ليه غيّرته، في جملة قصيرة (لحد 200 حرف). بتتحفظ في سجل التقييمات. | Why you changed it, in one short sentence (up to 200 letters). Kept in the rating history. |
| `automation.rating.choose_grade` | اختار الدرجة الأول | Choose a grade first |
| `automation.rating.saved` | التقييم اتغيّر. هيفضل لحد ما توصل أكتر من 5 رسايل جديدة. | Rating changed. It holds until more than five new messages arrive. |
| `automation.rating.checked_saved` | اتعلّم إنه اتراجع. التقييم دلوقتي بيدخل في الاهتمام. | Marked as checked. The rating now counts in the interest score. |
| `automation.rating.done` | اتقيّم | Rated |
| `automation.rating.still_running` | التقييم شغال؛ الكارت هيتملا لما يخلص. | Rating goes on; the card fills in when it is done. |
| `automation.rating.no_permission` | محتاج صلاحية فتح صندوق الرسايل | Needs permission to see the Inbox |
| `inbox.temperature.reason_ai` | الذكاء الاصطناعي {}: {} | AI {}: {} |
| `inbox.temperature.reason_hand` | متقيّم باليد | Rated by hand |
| `inbox.temperature.intent_title` | تقييم الذكاء الاصطناعي في الاهتمام | The AI rating in the interest score |
| `inbox.temperature.intent_desc` | الاهتمام بيجمع اللي الشخص بيعمله مع تقييم المحادثة. التقييم اللي ثقته قليلة بيدخل بس بعد ما الاستقبال يراجعه؛ وأي حجز أو زيارة في آخر 7 أيام بتخلي الشخص جاهز. | Interest joins what the person does with the conversation's rating. A low-confidence rating counts only after reception checks it; a booking or a visit in the last 7 days always makes a person Ready. |
| `inbox.temperature.intent_weight` | وزن تقييم الذكاء الاصطناعي (%) | Weight of the AI rating (%) |
| `inbox.temperature.intent_weight_desc` | التقييم بيتحسب قد إيه قصاد اللي الشخص بيعمله. 0 يعني الاهتمام من اللي بيعمله بس؛ 50 يعني الاتنين بنفس القدر. | How much the rating counts against what the person does. 0 leaves interest to what they do; 50 counts both the same. |
| `inbox.temperature.hot_min` | جاهز من (درجة) | Ready from (score) |
| `inbox.temperature.hot_min_desc` | مع حساب تقييم الذكاء الاصطناعي، الشخص اللي درجته كده أو أكتر يبقى جاهز. | With the AI rating counted, a person with this score or more is Ready. |
| `inbox.temperature.warm_min` | مهتم من (درجة) | Interested from (score) |
| `inbox.temperature.warm_min_desc` | تحت جاهز ومن الدرجة دي أو أكتر يبقى مهتم؛ أقل منها يبقى هادي. | Below Ready and at this score or more, a person is Interested; under it, Quiet. |
| `inbox.temperature.min_order` | مهتم لازم يبدأ أقل من جاهز | Interested must start below Ready |
| `tags.system.ai_hot` | متقيّم جاهز | Rated Ready |
| `tags.system.ai_warm` | متقيّم مهتم | Rated Interested |
| `tags.system.ai_cold` | متقيّم هادي | Rated Quiet |
| `tags.system.ai_unrated` | مستني تقييم | Waiting for a rating |
| `tags.system.ai_concern_price` | قلقان من: السعر | Concern: price |
| `tags.system.ai_concern_clean` | قلقان من: النضافة | Concern: cleanliness |
| `tags.system.ai_concern_fear` | قلقان من: الألم والخوف | Concern: pain and fear |
| `tags.system.ai_concern_place` | قلقان من: المكان والمواعيد | Concern: place and times |
| `tags.system.ai_concern_doctor` | قلقان من: خبرة الدكتور | Concern: the doctor's experience |
| `tags.system.ai_concern_length` | قلقان من: مدة العلاج | Concern: length of treatment |
| `tags.system.ai_low_confidence` | تقييم محتاج مراجعة | Rating to check |
| `tags.system.in_any_flow` | جوه مسار | In a flow |
| `tags.system.in_care_flow` | جوه مسار رعاية | In a care flow |
| `tags.system.in_sales_flow` | جوه مسار مبيعات | In a sales flow |
| `tags.system.service_no_next_step` | خدمة من غير خطوة جاية | Service with no next step |
| `tags.system.ai_rating_why` | بيمشي مع آخر تقييم لمحادثة الشخص (ذكاء اصطناعي أو باليد) | Follows the latest rating of the person's conversation (AI or by hand) |
| `tags.system.ai_unrated_why` | فيه محادثة مستنية تقييم آخر اليوم | A conversation waits for the end-of-day rating |
| `tags.system.ai_low_confidence_why` | الذكاء الاصطناعي ماكانش متأكد ولسه محدش راجعه | The AI was not sure and nobody checked it yet |
| `tags.system.in_flow_why` | الشخص جوه مسار شغال | The person is inside a running flow |
| `tags.system.service_no_next_step_why` | عمل خدمة في آخر 90 يوم ومن غير حجز بعدها ولا مسار | Had a service in the last 90 days, with no booking after it and no flow |
| `permissions.reports.money_ads.title` | صرف الإعلانات وفلوسها | See ad spend and its money |
| `permissions.reports.money_ads.hint` | فتح «من الإعلان للخزنة»: كل إعلان كلّف كام وناسه دفعوا كام. والإعدادات › الإعلانات: إرسال النتايج لميتا. | Open "From ad to cash": what each ad cost and what its people paid. Settings › Ads: send outcomes to Meta. |
| `permissions.owner_only_lock` | لصاحب العيادة وفريق سينابس بس | Only the clinic owner and the Synapse team |
| `adcash.title` | من الإعلان للخزنة | From ad to cash |
| `adcash.subtitle` | كل إعلان كلّف كام، والناس اللي جم منه دفعوا كام | What each ad cost and what the people it brought paid |
| `adcash.period.label` | الفترة | Period |
| `adcash.period.help` | الناس بتتحسب بيوم أول مرة جم فيها من إعلان، وفلوسهم في أول 90 يوم وفي الإجمالي. | People are counted by the day of their first ad touch; their money in their first 90 days and in total. |
| `adcash.period.from` | من | From |
| `adcash.period.to` | لحد | To |
| `adcash.period.from_help` | أول يوم في الفترة، بأيام العيادة. | The first day of the period, in the clinic's days. |
| `adcash.period.to_help` | آخر يوم في الفترة، وبيتحسب. | The last day of the period, included. |
| `adcash.period.last_month` | الشهر اللي فات | Last month |
| `adcash.period.this_month` | الشهر ده | This month |
| `adcash.period.last_3_months` | آخر 3 شهور | Last 3 months |
| `adcash.who.label` | مين بيتحسب | Who is counted |
| `adcash.who.new` | الناس الجديدة | New people |
| `adcash.who.with_returning` | الجديدة واللي رجعوا من إعلان | New and returning via ad |
| `adcash.who.help` | اللي رجعوا من إعلان: ناس كان ليهم زيارة أو دفع قبل الإعلان. بتتحسب فلوسهم من بعد الإعلان بس. | Returning via ad: people who had a visit or a payment before the ad. Only their money from the ad on counts. |
| `adcash.spend_updated` | الصرف اتحدّث {} | Spend updated {} |
| `adcash.spend_updated_help` | الصرف بييجي من ميتا كل ليلة. من غير نت، الجهاز ده بيعرض آخر أرقام وصلته. | Spend comes from Meta every night. Without internet, this PC shows the figures it last received. |
| `adcash.mark.sample` | بيانات تجربة | Sample data |
| `adcash.mark.sample_help` | الأرقام دي من حساب تجربة متسجّل، مش من إعلانات حقيقية. | These numbers come from a recorded sample account, not from real ads. |
| `adcash.mark.may_change` | ممكن يتغيّر | May still change |
| `adcash.mark.may_change_help` | ميتا ممكن تصحّح صرف آخر 7 أيام، وبنقراه تاني كل ليلة. | Meta can still correct spend of the last 7 days; it is read again every night. |
| `adcash.mark.still_counting` | لسه بيتحسب | Still counting |
| `adcash.mark.still_counting_help` | فيه ناس في الفترة دي لسه مكمّلوش 90 يوم من أول إعلان، فالرقم ممكن يزيد. | Some people of this period are not 90 days past their first ad yet, so this number can still grow. |
| `adcash.mark.last_month_rate` | سعر الشهر اللي فات | Last month's rate |
| `adcash.mark.last_month_rate_help` | مفيش سعر صرف للشهر ده، فاستخدمنا سعر آخر شهر قبله. | No rate was entered for this month, so the latest earlier month's rate is used. |
| `adcash.mark.no_rate` | سعر الصرف مش متسجّل | Rate not entered |
| `adcash.mark.no_rate_help` | حساب الإعلانات بيدفع بعملة تانية وفريق سينابس لسه مدخّلش سعر الصرف، فمينفعش نعرض التكلفة والعائد. | The ad account pays in another currency and the Synapse team has not entered a rate yet, so costs and ROAS cannot be shown. |
| `adcash.mark.removed` | اتشال من ميتا | Removed at Meta |
| `adcash.mark.removed_help` | الإعلان ده اتمسح أو اتأرشف في مدير الإعلانات. صرفه القديم وناسه محفوظين. | This ad was deleted or archived in Ads Manager. Its past spend and people are kept. |
| `adcash.kpi.spend` | الصرف | Spend |
| `adcash.kpi.spend_help` | اللي ميتا حاسبت عليه في الإعلانات في الفترة دي، بعملة حساب الإعلانات. | What Meta charged for the ads in this period, in the ad account's currency. |
| `adcash.kpi.leads` | ليدز جديدة | New leads |
| `adcash.kpi.leads_help` | الناس اللي أول مرة جم فيها من إعلان كانت في الفترة دي. | People whose first ad touch was in this period. |
| `adcash.kpi.booked` | حجزوا | Booked |
| `adcash.kpi.booked_help` | الليدز الجديدة اللي حجزت مرة على الأقل بعد أول إعلان. | New leads who booked at least once after their first ad touch. |
| `adcash.kpi.came` | جم | Came |
| `adcash.kpi.came_help` | الليدز الجديدة اللي جت العيادة مرة على الأقل بعد أول إعلان. | New leads who arrived at the clinic at least once after their first ad touch. |
| `adcash.kpi.paying` | مرضى دفعوا | Paying patients |
| `adcash.kpi.paying_help` | الليدز الجديدة اللي دفعت أكتر من اللي رجعلها في أول 90 يوم. | New leads who paid more than they got back in refunds in their first 90 days. |
| `adcash.kpi.paid_90` | الدفع في 90 يوم | Paid in 90 days |
| `adcash.kpi.paid_90_help` | المدفوعات والعرابين ناقص المرتجع، من أول إعلان لحد 90 يوم بعده. الرصيد والرصيد الافتتاحي مبيتحسبوش. | Payments and deposits less refunds, from the first ad touch to 90 days after it. Credit use and opening balances never count. |
| `adcash.kpi.paid_total` | الدفع كله | Paid in total |
| `adcash.kpi.paid_total_help` | نفس الفلوس من أول إعلان لحد النهارده. | The same money from the first ad touch until today. |
| `adcash.kpi.roas` | العائد على الإعلان | ROAS |
| `adcash.kpi.roas_help` | الدفع في 90 يوم مقسوم على الصرف: ×2 يعني كل 1 اتصرف رجّع 2. | Paid in 90 days divided by spend: ×2 means every 1 spent brought back 2. |
| `adcash.kpi.tracking` | التتبع | Tracking |
| `adcash.kpi.tracking_help` | من الناس الجديدة في الفترة دي: كام جم من إعلان معروف، وكام رسالة مباشرة، وكام مش عارفين جم منين. | Of the new people in this period: how many came with a known ad, a direct message, or from somewhere we do not know. |
| `adcash.tracking.known_ad` | إعلان معروف | Known ad |
| `adcash.tracking.direct` | رسالة مباشرة | Direct message |
| `adcash.tracking.unknown` | مش معروف | Unknown |
| `adcash.col.name` | حملة / مجموعة / إعلان | Campaign / ad set / ad |
| `adcash.col.name_help` | كل حملة مجموع مجموعاتها، وكل مجموعة مجموع إعلاناتها. الأسامي زي مدير الإعلانات. | Each campaign is the sum of its ad sets, each ad set the sum of its ads. Names as in Ads Manager. |
| `adcash.col.conversations` | محادثات (ميتا) | Conversations (Meta) |
| `adcash.col.conversations_help` | كل محادثة بدأت من الإعلان في الفترة دي، حتى من ناس معروفين. رقم ميتا بين القوسين. | Every chat started from the ad in this period, people already known included. Meta's own count is in brackets. |
| `adcash.col.cost_lead` | تكلفة الليد | Cost per lead |
| `adcash.col.cost_lead_help` | الصرف مقسوم على الليدز الجديدة، بعملة العيادة. | Spend divided by new leads, in the clinic's currency. |
| `adcash.col.cost_booking` | تكلفة الحجز | Cost per booking |
| `adcash.col.cost_booking_help` | الصرف مقسوم على الليدز اللي حجزت. | Spend divided by the new leads who booked. |
| `adcash.col.cost_paying` | تكلفة المريض اللي دفع | Cost per paying patient |
| `adcash.col.cost_paying_help` | الصرف مقسوم على المرضى اللي دفعوا. | Spend divided by paying patients. |
| `adcash.level.campaign` | حملة | Campaign |
| `adcash.level.adset` | مجموعة إعلانات | Ad set |
| `adcash.level.ad` | إعلان | Ad |
| `adcash.bucket.not_connected` | إعلان مش في حساب متوصّل | Ad not in a connected account |
| `adcash.bucket.not_connected_help` | ناس أول إعلان ليهم تبع حساب إعلانات مش متوصّل. نتايجهم بتتحسب ومفيش تكلفة. | People whose first ad belongs to an ad account that is not connected. Their outcomes count; there is no cost. |
| `adcash.bucket.post` | من بوست ممول | From a boosted post |
| `adcash.bucket.post_help` | ناس جم من بوست ممول مش إعلان. ميتا مبتديش رقم إعلان ليهم. | People who came from a boosted post, not an ad. Meta gives no ad id for them. |
| `adcash.bucket.direct` | رسالة مباشرة | Direct message |
| `adcash.bucket.direct_help` | ناس كتبوا من غير ما يدوسوا على إعلان. | People who wrote without clicking an ad. |
| `adcash.bucket.unknown` | مش معروف | Unknown |
| `adcash.bucket.unknown_help` | ناس من غير رسالة ولا إعلان: جم على طول، أو اتصلوا، أو اتضافوا بالإيد. | People with no message and no ad: walk-ins, calls, or added by hand. |
| `adcash.also_touched` | كمان وصل لـ {} من الناس (أول إعلان ليهم كان غيره) | Also touched {} people (their first ad was another) |
| `adcash.also_touched_help` | الناس دول بيتحسبوا لأول إعلان ليهم، مش هنا ولا في الإجمالي. | These people count for their first ad, never here and never in the totals. |
| `adcash.dash.no_spend` | مفيش صرف في الفترة دي | No spend in this period |
| `adcash.dash.no_leads` | لسه مفيش ليدز جديدة | No new leads yet |
| `adcash.dash.no_bookings` | لسه مفيش حجوزات | No bookings yet |
| `adcash.dash.no_paying` | لسه محدش دفع | No paying patients yet |
| `adcash.dash.no_rate` | مفيش سعر صرف للشهر ده | No rate for this month |
| `adcash.rate_line` | 1 {} = {} {} (سعر {}) | 1 {} = {} {} ({} rate) |
| `adcash.rate_line_help` | الصرف بيفضل بعملة حساب الإعلانات، والتكلفة والعائد بيستخدموا سعر الشهر ده اللي فريق سينابس بيدخّله. | Spend stays in the ad account's currency; costs and ROAS use this monthly rate, entered by the Synapse team. |
| `adcash.zone_line` | أيام الإعلانات ماشية بتوقيت حساب الإعلانات ({})، مش توقيت العيادة. | Ad days follow the ad account's time zone ({}), not the clinic's. |
| `adcash.people.open` | الناس | People |
| `adcash.people.title` | ناس {} | People of {} |
| `adcash.people.stage` | المرحلة | Stage |
| `adcash.people.first_touch` | أول إعلان | First ad |
| `adcash.people.empty` | مفيش ناس جديدة من الإعلان ده في الفترة دي. | No new people from this ad in this period. |
| `adcash.stage.lead` | ليد | Lead |
| `adcash.stage.booked` | حجز | Booked |
| `adcash.stage.came` | جه | Came |
| `adcash.stage.paid` | دفع | Paid |
| `adcash.empty.not_connected` | الإعلانات لسه مش متوصّلة | Ads are not connected yet |
| `adcash.empty.not_connected_body` | فريق سينابس بيوصّل حساب إعلانات العيادة. بعدها كل إعلان هيبان كلّف كام وجاب كام. | The Synapse team connects the clinic's ad account. Then each ad shows what it cost and what it brought. |
| `adcash.banner.old` | الصرف متحدّثش من {}. فريق سينابس عرف. | Spend not updated since {}. The Synapse team has been told. |
| `adcash.banner.never` | الصرف لسه موصلش من ميتا. بييجي الليلة اللي بعد توصيل حساب الإعلانات. | Spend has not arrived from Meta yet. It comes the night after the ad account is connected. |
| `adcash.detail.open` | التفاصيل | Details |
| `adcash.settings.title` | الإعلانات | Ads |
| `adcash.settings.subtitle` | حساب إعلانات ميتا بتاع العيادة واللي بيتبعت لميتا | The clinic's Meta ad account and what is shared with Meta |
| `adcash.settings.connection` | التوصيل | Connection |
| `adcash.settings.connection_help` | فريق سينابس هو اللي بيوصّل حساب الإعلانات ويفصله. مفيش مفاتيح ولا فلوس بتظهر هنا. | The Synapse team connects, reconnects and disconnects the ad account. No key or money is shown here. |
| `adcash.state.not_connected` | مش متوصّل | Not connected |
| `adcash.state.connected` | متوصّل | Connected |
| `adcash.state.sample` | متوصّل (تجربة) | Connected (sample) |
| `adcash.state.broken` | محتاج فريق سينابس | Needs the Synapse team |
| `adcash.reason.token_expired` | الصلاحية على ميتا خلصت. | The access to Meta has expired. |
| `adcash.reason.token_revoked` | الصلاحية على ميتا اتشالت. | The access to Meta was removed. |
| `adcash.reason.no_ads_read` | الصلاحية مبتقدرش تقرا الإعلانات. | The access cannot read ads. |
| `adcash.reason.no_events_permission` | الصلاحية مبتقدرش تبعت النتايج لميتا. | The access cannot send outcomes to Meta. |
| `adcash.reason.account_not_assigned` | حساب الإعلانات مش متشارك مع سينابس. | The ad account is not shared with Synapse. |
| `adcash.reason.dataset_not_found` | ميتا مش لاقية مجموعة الأحداث. | Meta cannot find the events dataset. |
| `adcash.settings.accounts` | حسابات الإعلانات | Ad accounts |
| `adcash.settings.account_line` | {} · {} · {} | {} · {} · {} |
| `adcash.settings.dataset` | مجموعة الأحداث | Events dataset |
| `adcash.settings.dataset_help` | المكان اللي ميتا بتستلم فيه نتايج العيادة، مربوط بحساب الواتساب. | Where Meta receives the clinic's outcomes, linked to its WhatsApp account. |
| `adcash.settings.last_pull` | آخر تحديث للصرف | Last spend update |
| `adcash.settings.not_yet` | لسه | Not yet |
| `adcash.send_outcomes.label` | إرسال النتايج لميتا | Send outcomes to Meta |
| `adcash.send_outcomes.desc` | لما الناس اللي جم من إعلان ميتا يحجزوا أو ييجوا أو يدفعوا، العيادة بتعرّف ميتا (الأرقام بتتشفّر الأول ومفيش أي حاجة طبية بتتبعت)، علشان ميتا تلاقي ناس شبههم. | When people who came from a Meta ad book, come or pay, the clinic tells Meta (numbers are scrambled first; nothing medical is sent), so Meta finds more people like them. |
| `adcash.send_outcomes.gulf` | مقفول لحد ما تشغّليه | Off until you turn it on |
| `adcash.send_outcomes.owner_only` | صاحب العيادة وفريق سينابس بس اللي يغيّروا ده | Only the clinic owner and the Synapse team change this |
| `adcash.send_outcomes.confirm_title` | نبعت النتايج لميتا؟ | Send outcomes to Meta? |
| `adcash.send_outcomes.confirm_body` | للناس اللي جم من إعلان ميتا، ميتا هتستلم: إنهم كتبوا أو حجزوا أو جم أو دفعوا، وإمتى، والمبلغ المدفوع، وضغطة الإعلان ورقم التليفون متشفّر. عمره ما بيتبعت اسم ولا خدمة ولا دكتور ولا ملاحظة. | For people who came from a Meta ad, Meta receives: that they wrote, booked, came or paid; when; the amount paid; the ad click and the phone number scrambled. Never a name, a service, a doctor or a note. |
| `adcash.send_outcomes.confirm_yes` | تشغيل | Turn on |
| `adcash.send_outcomes.saved` | اتحفظ على الجهاز ده. هيوصل للسيرفر لما النت يرجع. | Saved on this PC. It reaches the server when the internet is back. |
| `adcash.test_mode` | وضع التجربة (فريق سينابس): النتايج بتروح لصفحة التجربة في ميتا بس | Test mode (Synapse team): outcomes go to Meta's test page only |
| `adcash.settings.list_desc` | حالة حساب الإعلانات وإرسال النتايج لميتا | The ad account's state and sending outcomes to Meta |
| `common.tree_level` | المستوى {} | Level {} |
| `gallery.ad_cash` | صرف الإعلانات وتقرير من الإعلان للخزنة | Ad spend and the ad-to-cash report |
| `gallery.tree_table` | جدول بمستويات | Tree table |
| `gallery.kpi_tile` | رقم أساسي | Key figure |
| `gallery.value_mark` | علامات الأرقام | Value marks |
| `adcash.settings.accounts_help` | حسابات إعلانات ميتا اللي صرفها بيتقري كل ليلة، بعملتها وتوقيتها. | The Meta ad accounts whose spend is read every night, with their currency and time zone. |
| `adcash.settings.last_pull_help` | آخر مرة الصرف جه من ميتا. بيتقري كل ليلة، وميتا بتصحح آخر ٢٨ يوم فبيتقروا تاني. | When the spend last came from Meta. It is read every night; Meta keeps correcting the last 28 days, so they are read again too. |
| `adcash.settings.not_connected_body` | فريق سينابس هو اللي بيوصّل حساب إعلانات العيادة ومكان استلام النتايج. مفيش حاجة تتعمل هنا لحد كده. | The Synapse team connects the clinic's ad account and its events dataset. Nothing to do here until then. |
| `adcash.send_outcomes.help` | بيتحسب بس الناس اللي أول رسالة ليهم جت من إعلان ميتا. مفيش حاجة بتتبعت عن اللي عليهم «ما تبعتلوش» أو اللي طلبوا يوقفوا. لما يتقفل، النتايج الجديدة بتقف على طول. | Only people whose first message came from a Meta ad are counted. Nothing is sent for people marked “do not message” or who asked to stop. Turning it off stops new outcomes at once. |
| `adcash.send_outcomes.turned_off` | إرسال النتايج لميتا اتقفل. اتحفظ على الجهاز ده وهيوصل للسيرفر لما النت يرجع. | Sending outcomes to Meta is off. Saved on this PC; it reaches the server when the internet is back. |
| `adcash.settings.state` | الحالة | State |
| `adcash.period.custom` | تواريخ تانية | Other dates |
| `adcash.period.invalid` | أول يوم لازم يكون قبل آخر يوم أو هو نفسه، والمدة 400 يوم بالكتير. | The first day must be on or before the last, and the period at most 400 days. |
| `adcash.totals` | كل الإعلانات | All ads |
| `adcash.buckets.title` | ناس جديدة من بره الإعلانات المربوطة | New people outside the connected ads |
| `adcash.buckets.help` | بنعد حجوزاتهم وزياراتهم وفلوسهم من غير تكلفة: دول مجوش من إعلان مربوط، وعمرهم ما بيدخلوا في الإجمالي اللي فوق. | Counted with their bookings, visits and money, but with no cost: these did not come from a connected ad. They are never in the totals above. |
| `adcash.failed` | مقدرناش نطلع التقرير على الجهاز ده. | The report could not be worked out on this PC. |
| `adcash.retry` | جرّب تاني | Try again |
| `adcash.people.returning` | راجع من إعلان | Returning via ad |
| `adcash.people.more` | اعرض 50 كمان | Show 50 more |
| `adcash.people.count` | {} شخص | {} people |
| `adcash.people.open_profile` | افتح الملف | Open the profile |
| `adcash.empty.period` | مفيش إعلانات ولا ناس جديدة في المدة دي. | No ads and no new people in this period. |
| `adcash.reports_entry_hint` | لكل إعلان: كلّف كام والناس اللي جابهم دفعوا كام. صاحب العيادة بس اللي بيشوفه. | Per ad: what it cost and what the people it brought paid. Only the owner sees it. |
| `permissions.reports.growth.title` | تقارير النمو | Growth reports |
| `permissions.reports.growth.hint` | داشبورد النمو والقمع والـ flows من غير فلوس (لا صرف إعلانات ولا «Synapse كسّبك»). صلاحية الرسايل والأتمتة بتتفعّل معاها لأن الشاشات دي بتقرا بياناتهم. | The Growth dashboard, funnel and flows, without money (no ad spend, no "Synapse earned you"). The Inbox and Automation permissions are turned on with it: these screens read their rows. |
| `growth.section` | النمو | Growth |
| `growth.section_help` | Synapse بيساعد العيادة تكبر إزاي: مرضى جداد ومتابعة وناس رجعت وتعملي إيه بعد كده. | How Synapse helps the clinic grow: new patients, follow-ups, people brought back and what to do next. |
| `growth.entry.dashboard` | داشبورد النمو | Growth dashboard |
| `growth.entry.dashboard_help` | الليدز والحجوزات والحضور والفلوس والتنبيهات والمقترحات لأي فترة. | Leads, bookings, arrivals, money, alerts and suggestions for any period. |
| `growth.entry.funnel` | القمع | Funnel |
| `growth.entry.funnel_help` | الليدز بتقف فين قبل ما تدفع، وضاعت ليه. | Where leads stop on the way to paying, and why they were lost. |
| `growth.entry.flows` | الـ flows والرسايل | Flows and messages |
| `growth.entry.flows_help` | أنهي متابعة ورسالة شغالة، حسب مجموعة التقرير. | Which follow-ups and messages work, by report group. |
| `growth.entry.weekly` | التقارير الأسبوعية | Weekly reports |
| `growth.entry.weekly_help` | بيتجهز كل أسبوع أول يوم الصبح، ومبيتغيّرش بعد ما يتجهز. | Prepared every week on its first morning; frozen once prepared. |
| `growth.entry.ad_cash_moved` | «من الإعلان للخزنة» بقى في النمو | From ad to cash is now in Growth |
| `growth.period.label` | الفترة | Period |
| `growth.period.help` | أيام بتوقيت العيادة. كل رقم بيتقارن بنفس المدة اللي قبلها على طول. | Days of the clinic's time zone. Every figure is compared with the period of the same length just before. |
| `growth.period.today` | النهارده | Today |
| `growth.period.this_week` | الأسبوع ده | This week |
| `growth.period.last_week` | الأسبوع اللي فات | Last week |
| `growth.period.this_month` | الشهر ده | This month |
| `growth.period.last_month` | الشهر اللي فات | Last month |
| `growth.period.custom` | مدة تانية | Custom |
| `growth.period.from` | من | From |
| `growth.period.to` | لحد | To |
| `growth.period.from_help` | أول يوم في الفترة بتوقيت العيادة. | The first clinic day of the period. |
| `growth.period.to_help` | آخر يوم في الفترة (400 يوم بالكتير بعد أول يوم). | The last clinic day of the period (at most 400 days after the first). |
| `growth.period.too_long` | اختاري 400 يوم بالكتير | Choose at most 400 days |
| `growth.branch.label` | الفرع | Branch |
| `growth.branch.all` | كل الفروع | All branches |
| `growth.branch.help` | بيفلتر كل الأرقام ما عدا صرف الإعلانات والعائد ورقم الواتساب، دول للعيادة كلها. | Filters every figure but ad spend, return on ad spend and the WhatsApp number, which are for the whole clinic. |
| `growth.whole_clinic` | العيادة كلها | Whole clinic |
| `growth.card.title` | Synapse كسّبك | Synapse earned you |
| `growth.card.sentence` | فلوس دفعها ناس Synapse جابهم أو رجّعهم. كل دفعة بتتحسب مرة واحدة، وممكن بعضهم كان هييجي لوحده. | Money paid by people Synapse brought or brought back. Each payment is counted once; some of them might have come anyway. |
| `growth.card.this_period` | {} | {} |
| `growth.card.since_start` | من {} | Since {} |
| `growth.card.people` | {} شخص | {} people |
| `growth.card.people_help` | الناس اللي فلوسهم المحسوبة في الجزء ده والفترة دي أكتر من صفر. | People whose counted payments in this part and period add up to more than zero. |
| `growth.part.ads` | مرضى جداد من الإعلانات | New patients from ads |
| `growth.part.ads_help` | اتدفعت خلال 90 يوم من أول رسالة جت من إعلان (البوست المموّل مش إعلان). اللي كان زار قبل كده عمره ما بيتحسب هنا. | Paid within 90 days of a person's first message from an ad (a boosted post is not an ad). People who had already visited never count here. |
| `growth.part.flows` | ليدز كسبناهم بالمتابعة | Leads won by follow-up flows |
| `growth.part.flows_help` | اتدفعت خلال 120 يوم بعد ما شخص جديد دخل flow متابعة وحجز بعد ما دخل. | Paid within 120 days after a new person entered a follow-up flow and booked after entering. |
| `growth.part.brought_back` | مرضى رجعوا | Patients brought back |
| `growth.part.brought_back_help` | نفس حساب الـ flow، لناس كانوا زاروا قبل كده (متابعة، علاج جاي). | The same as a flow, for people who had visited before (recall, next treatment). |
| `growth.still_counting` | لسه بيتحسب | Still counting |
| `growth.still_counting_help` | فيه ناس من الفترة دي لسه جوه الـ 90 أو 120 يوم بتوعهم، فالرقم ممكن يزيد. | Some people of this period are still inside their 90 or 120 days, so the figure can grow. |
| `growth.spent_line` | اتصرف عن طريق Synapse {} ← بعده {} | Spent through Synapse {} → after it {} |
| `growth.spent_help` | صرف الإعلانات وتكلفة رسايل الـ flows في نفس الفترة بعملة العيادة. اشتراك Synapse مش متخصوم. | Ad spend and the cost of flow messages in the same period, in the clinic's currency. The Synapse subscription is not taken off. |
| `growth.no_rate` | السعر مش متسجّل | Rate not entered |
| `growth.no_rate_help` | تكلفة الرسايل بالدولار ومفيش سعر للشهر ده، فالرقم بعد الصرف بيبان شَرطة لحد ما فريق Synapse يسجّله. | Message cost is in dollars and this month has no rate yet; the figure after spending shows a dash until the Synapse team enters it. |
| `growth.last_month_rate` | سعر الشهر اللي فات | Last month's rate |
| `growth.prepared_on` | من ساعة ما بدأ، اتجهز {} | Since the start prepared on {} |
| `growth.prepared_help` | الشهور اللي خلصت جاية من السيرفر وبتتجهز كل ليلة، والشهر ده بيتحسب على الجهاز ده. | Closed months come from the server, prepared every night; this month is counted on this PC. |
| `growth.starts_from` | Synapse بيبدأ يحسب من {} | Synapse starts counting from {} |
| `growth.starts_when_connected` | Synapse بيبدأ يحسب من يوم ما الواتساب يتربط | Synapse starts counting from the day WhatsApp is connected |
| `growth.how.title` | بيتحسب إزاي؟ | How is this counted? |
| `growth.how.ads` | مرضى جداد من الإعلانات: فلوس اتدفعت خلال 90 يوم من أول رسالة من إعلان. البوست المموّل مش إعلان، واللي كان زار قبل كده مبيتحسبش هنا. | New patients from ads: money paid within 90 days of a person's first message from an ad. A boosted post is not an ad, and people who had already visited never count here. |
| `growth.how.flows` | ليدز كسبناهم بالمتابعة: فلوس اتدفعت خلال 120 يوم بعد ما شخص جديد دخل flow متابعة، ووصلته، وحجز بعد ما دخل. | Leads won by follow-up flows: money paid within 120 days after a new person entered a follow-up flow, reached them, and they booked after entering. |
| `growth.how.brought_back` | مرضى رجعوا: نفس الكلام لناس كانوا زاروا قبل كده (متابعة، علاج جاي). | Patients brought back: the same, for people who had visited before (recall, next treatment). |
| `growth.how.order` | كل دفعة بتتحسب مرة: الإعلان الأول، وبعده آخر flow قبل الحجز. الأسباب التانية بتتكتب «كمان» ومبتتجمعش. | Each payment is counted once: an ad first, else the latest flow before the booking. Other reasons are shown as "also", never added. |
| `growth.how.refunds` | المرتجع بيقلّل الفترة اللي اتسجل فيها، في نفس جزء الدفعة اللي رجّعها. | A refund lowers the period it is recorded in, in the same part as the payment it gives back. |
| `growth.how.never` | عمرها ما بتتحسب: flows التذكير والرعاية، والحجوزات اللي قبل الـ flow، وأرقام وتجارب الاختبار، والردود بالإيد في الرسايل. | Never counted: reminders and care flows, bookings made before a flow, test numbers and test runs, and replies by hand in the Inbox. |
| `growth.earned.title` | Synapse كسّبك — التفاصيل | Synapse earned you — detail |
| `growth.earned.month` | الشهر | Month |
| `growth.earned.total` | الإجمالي | Total |
| `growth.earned.spent` | اتصرف | Spent |
| `growth.earned.after` | بعد الصرف | After spending |
| `growth.earned.people` | الناس | People |
| `growth.earned.source` | جه عن طريق | Came through |
| `growth.earned.also` | كمان: {} | Also: {} |
| `growth.earned.payments` | الدفعات والمرتجعات المحسوبة | Counted payments and refunds |
| `growth.tiles.title` | بنظرة سريعة | At a glance |
| `growth.tile.leads` | ليدز | Leads |
| `growth.tile.leads_help` | ناس جداد أول مرة كتبوا في الفترة دي (من غير زيارة أو تذكرة أو دفع قبلها)، متقسمين حسب جم منين. | New people who first wrote in this period (no visit, ticket or payment before), split by where they came from. |
| `growth.tile.bookings` | حجوزات | Bookings |
| `growth.tile.bookings_help` | المواعيد اللي اتعملت في الفترة دي مهما كانت حالتها، والملغية لوحدها. | Appointments made in this period, whatever their status; cancellations are shown apart. |
| `growth.tile.arrivals` | حضور | Arrivals |
| `growth.tile.arrivals_help` | الناس اللي وصلوا العيادة في الفترة دي، جداد أو قدام. | People who arrived at the clinic in this period, new or seen before. |
| `growth.tile.revenue` | الإيراد | Revenue |
| `growth.tile.revenue_help` | إجمالي تقرير الدخل لنفس الفترة والفرع، علشان الاتنين ميختلفوش أبدًا. | The Income report's total for the same period and branch, so the two never differ. |
| `growth.tile.spend` | صرف الإعلانات | Ad spend |
| `growth.tile.spend_help` | الحسابات الإعلانية المتربطة صرفت كام في الفترة دي بعملة العيادة (من الإعلان للخزنة). | What the connected ad accounts spent in this period, in the clinic's currency (From ad to cash). |
| `growth.tile.roas` | العائد على الإعلانات | Return on ad spend |
| `growth.tile.roas_help` | الفلوس اللي دفعها ناس جداد من الإعلانات خلال 90 يوم مقسومة على الصرف (×1.8 = جنيه و80 قرش لكل جنيه). | Money paid within 90 days by new people from ads, divided by the ad spend (×1.8 = 1.8 pounds back for each pound). |
| `growth.tile.pending` | فلوس معلقة | Pending money |
| `growth.tile.pending_help` | اللي على المرضى دلوقتي (تقرير المديونيات) والعلاج المقترح اللي لسه ما اتعملش بسعره في اللستة. | What patients owe now (the Debts report) and planned services not done yet, at their list price. |
| `growth.tile.recall` | متابعة ما حجزوش | Recall not booked |
| `growth.tile.recall_help` | ناس وصلهم flow رجوع أو علاج جاي ولسه ما حجزوش من ساعة ما دخلوه. | People a bring-back or next-treatment flow reached who have not booked since they entered it. |
| `growth.tile.unanswered` | من غير رد | Unanswered |
| `growth.tile.unanswered_help` | المحادثات المستنية دلوقتي واللي عدّت حد الرد، وفي الفترة نسبة اللي اتردّ عليها متأخر ومتوسط أول رد. | Conversations waiting now and those past the reply limit; for the period, the share answered late and the median first reply. |
| `growth.tile.whatsapp` | رقم الواتساب | WhatsApp number |
| `growth.tile.whatsapp_help` | جودة الرقم والحد اليومي لحساب البيزنس، بيتقروا من ميتا مرة كل يوم. | The number's quality and the business account's daily limit, read from Meta once a day. |
| `growth.tile.leads_split` | {} من إعلانات · {} بوست مموّل · {} مباشر · {} مش معروف | {} from ads · {} boosted post · {} direct · {} unknown |
| `growth.tile.new_existing` | {} جديد · {} قديم | {} new · {} existing |
| `growth.tile.cancelled` | {} ملغي | {} cancelled |
| `growth.tile.pending_split` | {} عليهم · {} علاج مقترح | {} owed · {} planned |
| `growth.tile.planned_no_item` | {} خطة من غير خدمة | {} plans without a service |
| `growth.tile.waiting_late` | {} مستني · {} متأخر | {} waiting · {} late |
| `growth.tile.late_share` | {} اتردّ عليهم متأخر · المتوسط {} | {} answered late · median {} |
| `growth.tile.wa_quality` | الجودة {} · {} في اليوم | Quality {} · {} a day |
| `growth.tile.wa_read` | اتقرا {} | Read {} |
| `growth.quality.high` | عالية | High |
| `growth.quality.medium` | متوسطة | Medium |
| `growth.quality.low` | ضعيفة | Low |
| `growth.quality.unknown` | لسه متقيّمش | Not rated yet |
| `growth.open_list` | افتحي | Open |
| `growth.dash.ads_not_connected` | الإعلانات مش متربطة | Ads not connected |
| `growth.dash.needs_internet` | المدة دي محتاجة نت | This period needs the internet |
| `growth.dash.not_read` | لسه متقريش | Not read yet |
| `growth.dash.not_connected` | الواتساب مش متربط | WhatsApp not connected |
| `growth.dash.no_previous` | مفيش حاجة في الفترة اللي قبلها نقارن بيها | Nothing in the period before to compare with |
| `growth.delta.up` | زاد | up |
| `growth.delta.down` | قلّ | down |
| `growth.delta.same` | زي ما هو | same |
| `growth.delta.vs_before` | مقارنة بالـ {} يوم اللي قبلها | Compared with the {} days before |
| `growth.offline` | من غير نت: الأرقام من الجهاز ده. «من ساعة ما بدأ» من الشهور اللي اتجهزت {}. | Offline: figures from this PC. Since the start uses the months prepared on {}. |
| `growth.checked_here` | اتشيك على الجهاز ده | Checked on this PC |
| `growth.checked_here_help` | الجهاز ده لقاه من بياناته، والسيرفر هيأكّده بالليل. | This PC found it from its own data; the server confirms it tonight. |
| `growth.funnel.title` | القمع | Funnel |
| `growth.funnel.help` | الناس اللي أول مرة كتبوا في الفترة ووصلوا لحد فين. كل شخص بيتحسب في كل خطوة وصلها، والخطوات اللي عدّاها بتبان «عدّوا الخطوة». | People who first wrote in the period, and how far each got. A person counts at every step they reached; earlier steps they skipped are shown as skipped. |
| `growth.funnel.source` | المصدر | Source |
| `growth.funnel.source_help` | أول رسالة للشخص جت منين. | Where the person's first message came from. |
| `growth.source.all` | الكل | All |
| `growth.source.ads` | من إعلانات | From ads |
| `growth.source.post` | بوست مموّل | Boosted post |
| `growth.source.direct` | مباشر | Direct |
| `growth.source.unknown` | مش معروف | Unknown |
| `growth.funnel.campaign` | الحملة | Campaign |
| `growth.funnel.campaign_help` | بس الناس اللي أول رسالة ليهم جت من إعلان في الحملة دي. | Only people whose first message came from an ad of this campaign. |
| `growth.step.lead` | ليدز | Leads |
| `growth.step.talked` | اتكلموا | Talked |
| `growth.step.ready` | جاهزين | Ready |
| `growth.step.booked` | حجزوا | Booked |
| `growth.step.arrived` | جم | Came |
| `growth.step.paid` | دفعوا | Paid |
| `growth.step.count` | {} · {} من الليدز | {} · {} of leads |
| `growth.step.skipped` | {} عدّوا الخطوة | {} skipped |
| `growth.funnel.median` | متوسط أول رسالة ← الحجز: {} | Median first message → booking: {} |
| `growth.loss.title` | الناس ضاعت ليه | Why people were lost |
| `growth.loss.help` | ناس الفترة اللي ما حجزوش، حسب السبب. اللي يحجز بعدين بيخرج من الجدول. | People of the period who have not booked, by reason. Someone who books later leaves the table. |
| `growth.loss.reason` | السبب | Reason |
| `growth.loss.people` | الناس | People |
| `growth.lost.price` | السعر | Price |
| `growth.lost.other_clinic` | راح عيادة تانية | Went to another clinic |
| `growth.lost.far_or_timing` | بعيد أو الميعاد مش مناسب | Far or bad timing |
| `growth.lost.fear` | خوف | Fear |
| `growth.lost.later` | بعدين | Later |
| `growth.lost.no_answer` | مبيردش | No answer |
| `growth.lost.wrong_number` | رقم غلط | Wrong number |
| `growth.lost.not_interested` | مش مهتم | Not interested |
| `growth.lost.other` | سبب تاني | Other |
| `growth.lost.other_written` | سبب تاني (مكتوب) | Other (written) |
| `growth.lost.stop` | مش مهتم أو طلب يوقف | Not interested or asked to stop |
| `growth.lost.cant_reach` | مش عارفين نوصله | Can't reach |
| `growth.lost.went_quiet` | سكتوا | Went quiet |
| `growth.lost.ai_concern` | قلقان من حاجة (الذكاء الاصطناعي قراها) | Worried about something (read by AI) |
| `growth.lost.dialog_title` | الرحلة ضاعت | Mark journey lost |
| `growth.lost.reason_label` | السبب | Reason |
| `growth.lost.reason_help` | السبب الأساسي. بيظهر في جدول الناس ضاعت ليه في القمع. | The main reason. It feeds the funnel's table of why people were lost. |
| `growth.lost.note_label` | ملاحظة (اختياري) | Note (optional) |
| `growth.lost.note_help` | أي حاجة تستاهل تتفتكر، لحد 200 حرف. | Anything worth remembering, up to 200 characters. |
| `growth.lost.need_reason` | اختاري سبب الأول | Choose a reason first |
| `growth.flows.title` | الـ flows والرسايل | Flows and messages |
| `growth.flows.brought_back` | Synapse رجّعلك {} مرضى في الفترة دي ({} من ساعة ما بدأ) | Synapse brought you back {} patients this period ({} since the start) |
| `growth.flows.brought_back_money` | دفعوا {} | who paid {} |
| `growth.flows.brought_back_help` | ناس كانوا زاروا قبل كده ورجعوا تاني بعد ما flow رجوع أو علاج جاي وصلهم؛ كل واحد مرة. | People who had visited before and came again after a bring-back or next-treatment flow reached them; each counted once. |
| `growth.col.entered` | دخلوا | Entered |
| `growth.col.sent` | اتبعت | Sent |
| `growth.col.delivered` | وصلت | Delivered |
| `growth.col.read` | اتقرت | Read |
| `growth.col.replied` | ردوا | Replied |
| `growth.col.stopped` | مش مهتم أو وقف | Not interested or stop |
| `growth.col.booked_after` | حجزوا بعدها | Booked after |
| `growth.col.arrived_after` | جم بعدها | Came after |
| `growth.col.paid_after` | بعد الـ flow | After the flow |
| `growth.col.cost` | تكلفة الرسايل | Message cost |
| `growth.col.help` | بيتعدّوا لكل خطوة من أرقام الـ flow نفسه، و«حجزوا/جم بعدها» للناس اللي دخلوا في الفترة. | Counted per step from the flow's own numbers; booked and came after count people who entered in the period. |
| `growth.messages.title` | الرسايل | Messages |
| `growth.messages.help` | كل خطوة وقالب بنسبهم من الرسايل اللي اتبعتت، والتحذيرات بتظهر من {} رسالة. | Each step and template with its rates over the messages sent; warnings appear from {} sent. |
| `growth.warn.many_stop` | ناس كتير بتوقف بعد الرسالة دي | Many people stop after this message |
| `growth.warn.read_no_reply` | اتقرت ومحدش رد | Read but not answered |
| `growth.open_step` | افتحي الخطوة | Open the step |
| `growth.group.new_leads` | ليدز جداد | New leads |
| `growth.group.bring_back` | رجوع | Bring back |
| `growth.group.next_treatment` | علاج جاي | Next treatment |
| `growth.group.care` | تذكير ورعاية | Reminders and care |
| `growth.group.label` | مجموعة التقرير | Report group |
| `growth.group.help` | التذكير والرعاية عمرهم ما بيتحسبوا في «Synapse كسّبك». متقترحة من القاعدة اللي بتشغّل الـ flow. | Reminders and care never count in "Synapse earned you". Suggested from the rule that starts the flow. |
| `growth.alerts.title` | تنبيهات | Alerts |
| `growth.alert.hide` | خبّيه 7 أيام | Hide for 7 days |
| `growth.alert.hidden` | اتخبّى 7 أيام | Hidden for 7 days |
| `growth.alert.undo` | تراجع | Undo |
| `growth.alert.ad_no_result` | إعلان «{}» صرف {} أيام من غير ولا ليد | Ad «{}» spent {} days with no lead |
| `growth.alert.ad_cost` | إعلان «{}» صرف {} من غير حجز، {} أضعاف تكلفة الحجز العادية | Ad «{}» spent {} with no booking, {} times the usual cost of a booking |
| `growth.alert.ad_action` | افتحي الإعلان | Open the ad |
| `growth.alert.late` | {} من {} استنوا أكتر من حد الرد امبارح | {} of {} people waited longer than the reply limit yesterday |
| `growth.alert.late_one` | فيه حد استنى أكتر من {} ساعات علشان يتردّ عليه امبارح | Someone waited more than {} hours for a reply yesterday |
| `growth.alert.late_action` | افتحي الرسايل | Open the Inbox |
| `growth.alert.noshow` | الغياب زاد لـ {} آخر {} يوم (العادي {}) | No-shows rose to {} in the last {} days (usually {}) |
| `growth.alert.noshow_action` | شوفي التذكير | See reminders |
| `growth.alert.tracking_ids` | بس {} من ليدز الواتساب امبارح جم برقم إعلان والإعلانات كانت بتصرف | Only {} of yesterday's WhatsApp leads came with an ad id while ads were spending |
| `growth.alert.tracking_stale` | صرف الإعلانات متحدّثش من {} ساعة | Ad spend has not been updated for {} hours |
| `growth.alert.tracking_ads` | ربط الإعلانات بايظ | The ad connection is broken |
| `growth.alert.tracking_wa` | ربط الواتساب بايظ | The WhatsApp connection is broken |
| `growth.alert.tracking_action` | كلّمي فريق Synapse | Ask the Synapse team |
| `growth.alert.quality` | جودة رقم الواتساب بقت {} | The WhatsApp number's quality is {} |
| `growth.alert.quality_drop` | جودة رقم الواتساب نزلت من {} لـ {} | The WhatsApp number's quality dropped from {} to {} |
| `growth.alert.limit_down` | حد الرسايل اليومي نزل لـ {} | The daily messaging limit went down to {} |
| `growth.alert.quality_action` | رتّبي الرسايل حسب اللي وقفوا | Sort messages by stops |
| `growth.alert.weekly` | التقرير الأسبوعي جاهز | Your weekly report is ready |
| `growth.alert.weekly_action` | افتحي التقرير | Open the report |
| `growth.sugg.title` | مقترحات | Suggestions |
| `growth.sugg.help` | تعملي إيه بعد كده، مترتبة حسب الفلوس اللي على المحك. مفيش زرار بيبعت أو بيدفع حاجة. | What to do next, ordered by the money at stake. Nothing is sent or paid by a button. |
| `growth.sugg.estimate` | تقدير | Estimate |
| `growth.sugg.estimate_help` | عدد الناس × متوسط اللي بيدفعه المريض اللي بيحضر في 90 يوم. | People × the clinic's average paid per arriving patient over 90 days. |
| `growth.sugg.done` | تم | Done |
| `growth.sugg.not_now` | مش دلوقتي | Not now |
| `growth.sugg.mark_help` | هتستخبى 14 يوم، وترجع لو لسه تنطبق. | Hidden for 14 days; it comes back if it still holds. |
| `growth.sugg.nothing` | مفيش مقترحات دلوقتي | Nothing to suggest now |
| `growth.sugg.nothing_why` | كل القواعد اتشيكت ومفيش حاجة تنطبق على العيادة. | Every rule was checked; none holds for the clinic. |
| `growth.sugg.ask_team` | اطلبي من فريق Synapse يشغّله | Ask the Synapse team to turn it on |
| `growth.sugg.no_longer` | مبقاش محتاج | No longer needed |
| `growth.sugg.answer_faster` | {} شخص استنوا كتير علشان يتردّ عليهم الأسبوع ده | {} people waited too long for a reply this week |
| `growth.sugg.answer_faster_action` | افتحي اللي مستنيين | Open the waiting list |
| `growth.sugg.turn_on_race` | {} ليد جديد في {} يوم ومفيش flow ليدز جداد شغال | {} new leads in {} days and no new-leads flow is on |
| `growth.sugg.turn_on_race_action` | شغّليه | Turn on |
| `growth.sugg.turn_on_reminders` | الغياب {} والتذكير مقفول | No-shows are {} and reminders are off |
| `growth.sugg.turn_on_reminders_action` | شغّليه | Turn on |
| `growth.sugg.call_ready` | {} شخص جاهز ما حجزوش من {} ساعة | {} Ready people have not booked in {} hours |
| `growth.sugg.call_ready_action` | اعملي مهام اتصال | Make call tasks |
| `growth.sugg.recall_not_booked` | {} في المتابعة ما حجزوش | {} people in recall have not booked |
| `growth.sugg.recall_not_booked_action` | اعملي مهام اتصال | Make call tasks |
| `growth.sugg.plan_not_done` | {} علاج مقترح ما اتعملش من {} يوم | {} planned services not done for {} days |
| `growth.sugg.plan_not_done_action` | اعملي مهام اتصال | Make call tasks |
| `growth.sugg.service_no_next_step` | {} شخص عملوا «{}» ومفيش خطوة بعدها | {} people had «{}» and no next step |
| `growth.sugg.service_no_next_step_action` | افتحي الجاهز | Open the presets |
| `growth.sugg.weak_ad` | إعلان «{}» بيكلّف {} أضعاف متوسط الحجز | Ad «{}» costs {} times the average per booking |
| `growth.sugg.weak_ad_action` | افتحي الإعلان | Open the ad |
| `growth.sugg.change_message` | {} رسايل محتاجة مراجعة: الناس بتوقف أو مبتردش | {} messages need a look: people stop or do not answer |
| `growth.sugg.change_message_action` | افتحي الرسالة | Open the message |
| `growth.sugg.old_balances` | {} شخص عليهم فلوس من أكتر من {} يوم | {} people owe money for more than {} days |
| `growth.sugg.old_balances_action` | اعملي مهام اتصال | Make call tasks |
| `growth.calls.ask` | نعمل {} مهام اتصال للريسبشن؟ | Make {} call tasks for reception? |
| `growth.calls.ask_body` | اللي عنده مهمة أصلًا مش هيتكرر، ومفيش حاجة هتتبعت لحد. | People who already have one are skipped. Nothing is sent to anyone. |
| `growth.calls.make` | اعملي المهام | Make tasks |
| `growth.calls.made` | اتعمل {} مهام اتصال | {} call tasks made |
| `growth.calls.none` | كلهم عندهم مهمة اتصال أصلًا | Everyone already has a call task |
| `growth.task.title` | مكالمة {} — {} (مقترح) | Call {} — {} (suggestion) |
| `growth.weekly.title` | التقارير الأسبوعية | Weekly reports |
| `growth.weekly.week_of` | أسبوع {} | Week of {} |
| `growth.weekly.ready` | جاهز | Ready |
| `growth.weekly.no_activity` | مفيش نشاط | No activity |
| `growth.weekly.clinic_off` | العيادة واقفة | Clinic off |
| `growth.weekly.late` | وصل {} حاجة متأخرة بعد ما التقرير اتجهز | {} late entries arrived after this report was prepared |
| `growth.weekly.late_help` | دفعات أو حجوزات أو حضور للأسبوع ده اتسجلوا بعد ما اتجهز. التقرير زي ما هو، والداشبورد بيوري الأرقام الجديدة. | Payments, bookings or arrivals of this week recorded after it was prepared. The report stays as it was; the dashboard shows the updated figures. |
| `growth.weekly.prepared` | اتجهز {} | Prepared {} |
| `growth.weekly.before` | الأسبوع اللي قبله | Week before |
| `growth.weekly.top` | أهم المقترحات | Top suggestions |
| `growth.weekly.alerts` | تنبيهات الأسبوع | Alerts of the week |
| `growth.weekly.empty` | أول تقرير أسبوعي هيتجهز أول يوم الصبح في الأسبوع الجاي. | The first weekly report is prepared on the first morning of next week. |
| `growth.weekly.notice_title` | التقرير الأسبوعي جاهز | Your weekly report is ready |
| `growth.weekly.notice_body` | أسبوع {}: Synapse كسّبك {} | Week of {}: Synapse earned you {} |
| `growth.loading` | بنحسب… | Counting… |
| `growth.error.title` | الأرقام دي ماتحسبتش | These figures could not be counted |
| `growth.error.retry` | جرّبي تاني | Try again |
| `growth.not_allowed` | التقرير ده لصاحب العيادة وفريق Synapse بس | This report is for the clinic owner and the Synapse team |
| `gallery.growth_reports` | تقارير النمو (specs/019) | Growth reports (specs/019) |
| `gallery.delta_chip` | التغيير عن الفترة اللي قبلها | Change against the period before |
| `gallery.funnel` | القمع | Funnel |
| `gallery.suggestion_card` | كارت المقترح | Suggestion card |
| `growth.earned.more` | اعرض 50 كمان | Show 50 more |
| `growth.earned.nobody` | لسه مفيش فلوس حد محسوبة في الفترة دي. | Nobody's money counts in this period yet. |
| `growth.earned.from_pc` | محسوب على الجهاز ده | Counted on this PC |
| `growth.earned.from_pc_help` | الشهر ده بيتحسب على الجهاز ده من بياناته، والسيرفر بيجهّزه الليلة اللي بعد ما يخلص. | This month is counted on this PC from its own records; the server prepares it the night after it ends. |
| `growth.earned.months_help` | كل شهر من ساعة ما بدأ، بالتلات أجزاء، واللي اتصرف عن طريق Synapse، والرقم بعده. الشهر بيفتح الناس اللي وراه. | Every month since the start, with its three parts, what was spent through Synapse and the figure after it. A month opens the people behind it. |
| `growth.earned.people_of` | الناس اللي ورا {} | People behind {} |
| `growth.earned.open_detail` | الشهور والناس | Months and people |
| `growth.earned.open_detail_help` | كل شهر من ساعة ما بدأ، والناس اللي ورا كل رقم بدفعاتهم. | Every month since the start, and the people behind each figure with their payments. |
| `growth.flows.empty` | مفيش flow بعت رسالة أو دخّل حد في الفترة دي. | No flow sent a message or took anyone in during this period. |
| `growth.flows.total` | إجمالي المجموعة | Group total |
| `growth.flows.flow` | الـ flow | Flow |
| `growth.flows.paused` | متوقف | Paused |
| `growth.flows.online` | من السيرفر: الفترة دي أقدم من اللي الجهاز ده محتفظ بيه. | From the server: this period is older than this PC keeps. |
| `growth.messages.message` | الرسالة | Message |
| `growth.messages.booked` | حجزوا | Booked |
| `growth.messages.sort` | رتّب حسب | Sort by |
| `growth.messages.sort_help` | رتّبي الرسايل حسب الـ flow، أو حسب نسبة الوقف أو القراية أو الرد، الأعلى الأول. | Sort the messages by flow, or by their stop, read or reply rate, highest first. |
| `growth.messages.sort_flow` | الـ flow | Flow |
| `growth.messages.sort_stops` | نسبة الوقف | Stop rate |
| `growth.messages.sort_read` | نسبة القراية | Read rate |
| `growth.messages.sort_replied` | نسبة الرد | Reply rate |
| `growth.alerts.help` | بنراجعها كل ليلة، والتنبيه بيتقفل لوحده لما المشكلة تخلص. الإخفاء بيخفيه ٧ أيام بس. | Checked every night; an alert closes by itself when the problem ends. Hiding one only hides it for 7 days. |
| `growth.alert.notice` | تنبيه النمو | Growth alert |
| `inbox.temperature.ai_switch` | تقييم المحادثات بالـ AI | Rate conversations with AI |
| `inbox.temperature.ai_switch_desc` | في آخر يوم العيادة الـ AI بيقرا المحادثات اللي الطرفين كتبوا فيها ويقول الشخص قريب من الحجز قد إيه. لو مقفولة، مفيش حاجة بتتبعت للـ AI من العيادة دي والتقييم بيبقى باليد بس. | At the end of the clinic's day the AI reads the conversations where both sides wrote and suggests how close each person is to booking. Off: nothing is sent to the AI from this clinic and ratings are by hand only. |
| `inbox.temperature.ai_switch_help` | ده مفتاح العيادة نفسها. فريق Synapse كمان يقدر يقفل تقييم الـ AI لكل العيادات، ووقتها المفتاح ده بيفضل مقفول لحد ما الفريق يفتحه تاني. الأسماء وأرقام التليفونات بتتشال قبل ما المحادثة تتبعت. زرار التقييم في الرسايل ماشي على نفس المفتاح. | This is the clinic's own switch. The Synapse team can also turn AI rating off for every clinic; then this switch stays off until the team turns it on again. Names and phone numbers are removed before a conversation is sent. Rating now from the Inbox follows this switch too. |
| `inbox.temperature.ai_platform_off` | فريق Synapse قافل الخاصية دي | The Synapse team has turned this feature off |
| `inbox.temperature.ai_on` | تقييم الـ AI اشتغل للعيادة. | AI rating is on for the clinic. |
| `inbox.temperature.ai_off` | تقييم الـ AI اتقفل للعيادة. | AI rating is off for the clinic. |
| `growth.sugg.service_open` | افتحي الخطوات الجاية | Open Next steps |
| `growth.sugg.debts_open` | افتحي المديونيات | Open the debts |
| `growth.task.topic_ready` | جاهز وما حجزش | ready and not booked |
| `growth.task.topic_recall` | متابعة ما اتحجزتش | recall not booked |
| `growth.task.topic_plan` | علاج ما اتعملش | treatment not done |
| `growth.task.topic_other` | مقترح | a suggestion |
| `growth.weekly.noshow` | نسبة اللي ما جوش | No-show rate |
| `growth.weekly.noshow_help` | اللي ما جوش ÷ المواعيد المستحقة في الأسبوع (من غير الملغية). | People who did not come ÷ appointments due in the week (cancellations left out). |
| `growth.weekly.no_alerts` | ما كانش فيه تنبيه مفتوح الأسبوع ده | No alert was open this week |
| `growth.weekly.not_here` | تقرير الأسبوع ده مش على الجهاز ده | This week's report is not on this PC |
| `growth.weekly.clinic_off_body` | شغل النمو في Synapse كان مقفول للعيادة الأسبوع ده، فما اتحسبش حاجة. | Synapse's growth work was off for the clinic that week, so nothing was worked out. |
| `growth.weekly.no_activity_body` | ما كانش فيه عملاء جداد ولا حجوزات ولا حضور ولا دفع الأسبوع ده. | No lead, booking, arrival or payment in this week. |
| `gallery.frame_meter` | مقياس الإطارات | Frame meter |
| `gallery.frame_meter_intro` | بيشغّل سيناريو جاهز (تمرير 500 صف، فتح نافذة جانبية 10 مرات، تبديل 10 عناصر في الشريط، فتح البحث) ويعرض الجهاز ده بيرسمه بسلاسة قد إيه عند مستوى المؤثرات اللي متظبط دلوقتي. | Runs a scripted scenario (scroll 500 rows, open a side sheet 10 times, switch 10 rail items, open search) and shows how smoothly this PC draws it at the current effects level. |
| `gallery.frame_meter_run` | تشغيل السيناريو | Run the scenario |
| `gallery.frame_meter_running` | بيشتغل… | Running… |
| `gallery.frame_meter_copy` | نسخ النتائج | Copy results |
| `gallery.frame_meter_copied` | اتنسخت النتائج | Results copied |
| `gallery.frame_meter_level` | مستوى المؤثرات دلوقتي: {} | Effects level now: {} |
| `gallery.frame_meter_build` | وقت البناء (مللي ثانية): p50 {} · p90 {} · p99 {} | Build time (ms): p50 {} · p90 {} · p99 {} |
| `gallery.frame_meter_raster` | وقت الرسم (مللي ثانية): p50 {} · p90 {} · p99 {} | Raster time (ms): p50 {} · p90 {} · p99 {} |
| `gallery.frame_meter_over` | إطارات أبطأ من 16.7 مللي ثانية: {}% من {} | Frames over 16.7 ms: {}% of {} |
| `gallery.frame_meter_dropped` | إطارات ضايعة في كل فتحة نافذة جانبية: {} | Dropped frames per side sheet open: {} |
| `gallery.frame_meter_none` | ماتقاسش أي إطار. سيب الشاشة دي قدامك وشغّل السيناريو تاني. | No frames were measured. Keep this window in front and run the scenario again. |
| `devices.this_pc.effects` | التأثيرات البصرية | Visual effects |
| `devices.this_pc.effects_description` | قد إيه زجاج وغبش وإضاءة الجهاز ده بيرسمها. التلقائي بيراقب الجهاز وبينزّل المستوى لو الشاشة بتهنّج. | How much glass, blur and glow this PC draws. Automatic watches this PC and lowers it if the screen stutters. |
| `devices.this_pc.effects_help` | كامل بيرسم زجاج مغبّش على النوافذ واللوحات الجانبية وإضاءة ناعمة ورا الصفحة. خفيف بيرسم نفس الشكل من غير الغبش. إيقاف بيرسم أسطح سادة، وده الأخف على الجهاز القديم. التلقائي بيبدأ بكامل وبينزّل لوحده لو الجهاز مش قادر يواكب. الاختيار ده بيفضل على الجهاز ده بس. | Full draws blurred glass on dialogs and side sheets and soft light behind the page. Light draws the same look without the blur. Off draws plain solid surfaces, the lightest on an older PC. Automatic starts at Full and steps down by itself if this PC cannot keep up. This choice stays on this PC only. |
| `devices.this_pc.effects_auto` | تلقائي | Automatic |
| `devices.this_pc.effects_full` | كامل | Full |
| `devices.this_pc.effects_light` | خفيف | Light |
| `devices.this_pc.effects_off` | إيقاف | Off |
| `devices.this_pc.effects_auto_full` | التلقائي دلوقتي على كامل. | Automatic is at Full now. |
| `devices.this_pc.effects_auto_stepped` | التلقائي نزّل التأثيرات لـ {} لأن الجهاز كان بيرسم الإطارات ببطء. | Automatic lowered the effects to {} because this PC drew frames slowly. |
| `devices.this_pc.reduce_motion` | تقليل الحركة | Reduce motion |
| `devices.this_pc.reduce_motion_description` | حركة أقل: الصفحات بتظهر بنعومة بدل الانزلاق، ومفيش غبش دخول، والرسومات بتفضل ثابتة. | Less movement: pages fade in instead of sliding, there is no blur-in, and the drawings stay still. |
| `devices.this_pc.reduce_motion_help` | بيوقّف الانزلاق والتكبير وغبش دخول الصفحة، والحاجات بتظهر بنعومة. وكمان بيتبع إعداد النظام. الاختيار ده بيفضل على الجهاز ده بس. | Turns off sliding, zooming and the page blur-in; things fade instead. It also follows the system's own setting. This choice stays on this PC only. |
| `gallery.glass` | الزجاج | Glass |
| `gallery.glass_intro` | أنواع الزجاج الأربعة عند كل مستوى تأثيرات، فوق صفحة زحمة. الطبقة العايمة بس هي اللي بتغبّش، وفي كامل بس. | The four glass kinds at each effects level, over a busy page. Only the floating layer blurs, and only at Full. |
| `gallery.glass_panel` | لوحة | Panel |
| `gallery.glass_bar` | شريط | Bar |
| `gallery.glass_pane` | جزء | Pane |
| `gallery.glass_overlay` | طبقة عايمة | Floating layer |
| `gallery.motion` | الحركة | Motion |
| `gallery.motion_intro` | دوس شغّل عشان تشوف المدد التلاتة على المنحنيين. لو تقليل الحركة شغّال، مفيش حاجة بتنزلق والكارت بيتلاشى بس. | Press Play to run the three durations on both curves. With Reduce motion on, nothing slides and a card only fades. |
| `gallery.motion_play` | شغّل | Play |
| `gallery.motion_card` | كارت بيدخل | A card enters |
| `common.hairline.terrain` | حقل من الأعمدة بيطلع حوالين الماوس | A field of pillars that rises around the pointer |
| `common.hairline.vault` | باب خزنة: لفّ القرص بالماوس والمزاليج بترجع لما توصل للرقم الصح | A vault door: turn the dial with the pointer and the bolts draw back on the right number |
| `common.hairline.phone` | موبايل طبقات: الزجاج واللوحة والبطارية والغلاف بيتباعدوا مع حركة الماوس | A phone in layers: glass, board, battery and shell move apart with the pointer |
| `common.hairline.hub` | مركز بتمان بلاطات على خطوط متقطعة: البلاطة اللي تحت الماوس بتعلى | A hub with eight tiles on dashed links: the tile under the pointer rises |
| `common.hairline.plot` | رسم أعمدة لسه من غير بيانات: سبع ألسنة مسطحة بتعلى شوية لما الماوس يعدّي عليها | A bar chart with no data yet: seven flat tabs that lift a little when the pointer brushes them |
| `gallery.hairline` | رسومات Hairline | Hairline figures |
| `gallery.hairline_intro` | رسومات خطية للحظات الفاضية بس: الحالات الفاضية وشاشة القفل وأغلفة الأقسام والبداية. حرّك الماوس عليها. عمرها ما تبقى على شاشة فيها بيانات. | Line figures for empty moments only: empty states, the lock screen, section heroes and onboarding. Move the pointer over them. Never on a screen that shows data. |
| `gallery.hairline_intensity` | الشدة | Intensity |
| `gallery.hairline_play` | تتحرك لوحدها | Play by itself |
| `gallery.hairline_surfaces` | لون اللوح زي السطح اللي تحته | The plate matches the surface beneath |
| `gallery.hairline_surface_canvas` | خلفية الصفحة | Canvas |
| `gallery.hairline_surface_card` | كارت | Card |
| `gallery.hairline_surface_sunken` | سطح غاطس | Sunken |
| `growth.roas.title` | الإعلانات رجّعتلك كام · {} | What your ads brought back · {} |
| `growth.roas.sentence` | كل 1 {} صرفتيه على الإعلانات رجّعلك {} {}. | Every 1 {} you spent on ads brought you back {} {}. |
| `growth.roas.spent_paid` | المصروف على الإعلانات {} · المرضى الجداد من الإعلانات دفعوا {} | Spent on ads {} · new patients from ads paid {} |
| `growth.roas.help` | اللي دفعه المرضى الجداد اللي جم من إعلان خلال 90 يوم، مقسوم على اللي الإعلانات كلّفته في الفترة دي، للعيادة كلها. نفس أرقام «من الإعلان للخزنة». | What new patients who came from an ad paid within 90 days, divided by what the ads cost in this period, for the whole clinic. The same figures as From ad to cash. |
| `growth.roas.still_counting` | فيه مرضى من دول لسه جوه الـ 90 يوم بتوعهم، فاللي الإعلانات رجّعته ممكن يزيد. | Some of these patients are still inside their 90 days, so what the ads brought back can still grow. |
| `growth.roas.campaigns` | حسب الحملة، الأحسن الأول | By campaign, best return first |
| `growth.roas.col_campaign` | الحملة | Campaign |
| `growth.roas.col_spent` | المصروف | Spent |
| `growth.roas.col_back` | رجّعت | Brought back |
| `growth.roas.col_return` | المضاعف | Return |
| `growth.roas.more` | {} حملات تانية في «من الإعلان للخزنة» | {} more campaigns in From ad to cash |
| `growth.roas.open` | افتح «من الإعلان للخزنة» | Open From ad to cash |
| `growth.roas.not_connected` | ميتا لسه مش مربوطة | Meta isn't connected yet |
| `growth.roas.not_connected_body` | لما فريق سينابس يربط حساب إعلانات ميتا بتاع العيادة، الكارت ده هيوريكي كل جنيه اتصرف على الإعلانات رجّع كام، وأنهي حملة كانت الأحسن. | When the Synapse team connects the clinic's Meta ad account, this card shows what every pound spent on ads brought back, and which campaign did best. |
| `growth.roas.no_spend` | مفيش صرف على الإعلانات في الفترة دي، فلسه مفيش حاجة نقارنها. | No ad spend in this period, so there is nothing to compare yet. |
| `growth.roas.no_rate` | حساب الإعلانات بيصرف بعملة تانية وفيه شهر في الفترة دي لسه من غير سعر صرف؛ فريق سينابس بيدخّله. | The ad account spends in another currency and a month of this period has no exchange rate yet; the Synapse team enters it. |
| `growth.roas.currency.egp` | جنيه | EGP |
| `growth.roas.currency.sar` | ريال | SAR |
| `growth.roas.currency.aed` | درهم | AED |
| `growth.roas.currency.qar` | ريال | QAR |
| `growth.roas.currency.omr` | ريال | OMR |
| `growth.roas.currency.dinar` | دينار | dinars |
| `growth.roas.currency.usd` | دولار | USD |
| `adcash.share.label` | المشاركة مع ميتا | Share with Meta |
| `adcash.share.desc` | بتعرّف ميتا مرة كل ليلة لما المريض ده يحجز لأول مرة أو يدفع، علشان تشوفي الإعلانات بتجيب إيه. بس رقم متشفّر والتاريخ والمبلغ؛ عمره ما بيتبعت اسم أو حاجة طبية. لو مقفولة: مفيش حاجة بتتبعت عن المريض ده. | Tells Meta, once a night, when this patient books for the first time or pays, so you see what your ads bring. Only a scrambled phone, the date and the amount; never a name or anything medical. Off: nothing is sent for this patient. |
| `adcash.share.on_saved` | المشاركة مع ميتا اشتغلت للمريض ده. اتحفظ على الجهاز ده. | Sharing with Meta is on for this patient. Saved on this PC. |
| `adcash.share.off_saved` | مفيش حاجة تانية هتتبعت لميتا عن المريض ده. اتحفظ على الجهاز ده. | Nothing more will be sent to Meta for this patient. Saved on this PC. |
| `approvals.err_pin_not_here` | الرقم السري بتاع اللي هيوافق مش متسجل على الجهاز ده. يدخل على الجهاز ده مرة، أو يوافق من جهازه. | This approver's PIN isn't on this PC. They sign in here once, or approve from their own device. |
| `desk.nothing_to_undo` | مفيش حاجة ترجع. الرجوع شغّال ٥ ثواني بعد أي تغيير في الأوضة؛ بعدها استخدمي ↶ جنب المريض. | Nothing to undo. Undo works for 5 seconds after a room change; after that, use ↶ on the patient. |
| `desk.undo_step_none` | مفيش خطوة ترجع لـ {}. الوصول الغلط بيتلغي من «ألغي الوصول» في الطابور مع السبب. | No step to undo for {}. A wrong arrival is taken back with “Undo arrival” in Queue, with a reason. |
| `doctors.shift.bad_start` | الوصول لازم يكون بين {} و{} | The arrival must be between {} and {} |
| `doctors.shift.bad_end` | الخروج لازم يكون بعد {} ومش بعد {} | Leaving must be after {} and no later than {} |
| `doctors.shift.after_midnight` | مواعيده بتكمّل بعد نص الليل: ميعاد بعد ١٢ بالليل لسه مينفعش يتسجل هنا. سجّلي غياب من الوقت ده بدلها. | His hours run past midnight: a time after 12 am can't be recorded here yet. Record an absence from that time instead. |
| `doctors.shift.nothing` | مفيش تغيير عن المتسجل | No change from what is saved |
| `doctors.shift.reason_needed` | اكتبي السبب علشان تحفظي | Write the reason to save |
| `doctors.shift.reason` | السبب | Reason |
| `doctors.shift.saved_now` | المتسجل لليوم ده: من {} لـ {} | Saved for this day: from {} to {} |
| `doctors.shift.reset` | رجّعي مواعيده الأصلية | Back to his scheduled hours |
| `doctors.shift.preview_title` | مين هيتأثر | Who this touches |
| `doctors.shift.preview_none` | مفيش مريض محجوز هيتأثر. | No booked patient is affected. |
| `doctors.shift.preview_listed` | {} برّه المواعيد الجديدة: هتقرري لكل واحد بعد الحفظ | {} outside the new hours: you decide for each after saving |
| `doctors.shift.preview_later` | {} هنبلّغهم بميعاد البداية الجديد | {} will be told the new start |
| `catalog.specialty_form.name_ar` | الاسم بالعربي | Name in Arabic |
| `catalog.specialty_form.name_en` | الاسم بالإنجليزي (اختياري) | Name in English (optional) |
| `catalog.specialty_form.name_ar_needed` | اكتبي اسم التخصص بالعربي | Write the specialty's name in Arabic |
| `patients.merge.reason_hint` | مثلاً: نفس المريض اتسجل مرتين | e.g. the same patient was registered twice |
| `patients.merge.reason_needed` | اكتبي السبب (٣ حروف على الأقل) علشان تدمجي | Write the reason (at least 3 letters) to merge |
| `inbox.manual.not_sent` | ماقدرتش أبعت | Couldn't send |
| `inbox.manual.not_sent_done` | اتسجل إنها مااتبعتتش. مفيش حاجة اتغيرت في الرقم. | Noted: not sent. Nothing changed about this number. |
| `inbox.message.reason.not_sent` | مااتبعتتش (ماقدرناش نبعتها بإيدنا) | Not sent (couldn't send by hand) |
| `permissions.billing.price_edit.title` | تغيير السعر وقت التحصيل | Change a price at checkout |
| `permissions.billing.price_edit.hint` | كتابة سعر غير سعر القايمة. كل تغيير متسجّل باسم اللي عمله. | Charge a price other than the price list's. Every change is logged with a name. |
| `permissions.expenses.categories.title` | إدارة بنود المصروفات | Manage expense categories |
| `permissions.expenses.categories.hint` | إضافة بنود المصروفات وتغيير أسمائها وترتيبها وإخفاؤها. | Add, rename, order and hide the categories expenses are recorded under. |
| `permissions.roles.edit.title` | تعديل الأدوار | Edit roles |
| `permissions.roles.edit.hint` | عمل الأدوار وحذفها، وتحديد كل دور يقدر يعمل إيه وحدوده. | Make, change and remove roles: what each role may do and its limits. |
| `permissions.devices.manage.title` | إدارة الأجهزة | Manage devices |
| `permissions.devices.manage.hint` | عرض أجهزة العيادة ومين داخل على كل واحد، وتغيير اسم جهاز، أو شيله من العيادة. | See the clinic's PCs and who is signed in on each, rename one, or remove one from the clinic. |
| `permissions.reports.export.title` | تنزيل التقارير | Export reports |
| `permissions.reports.export.hint` | تنزيل التقارير كملفات Excel بتطلع برّه البرنامج. | Download reports as Excel files that leave the app. |
| `reports.export.not_allowed` | حفظ التقارير كملفات محتاج صلاحية «تنزيل التقارير». اطلبيها من صاحب العيادة. | Saving reports as files needs the "Export reports" permission. Ask the clinic owner. |
| `pc_clock.banner.ahead` | ساعة الجهاز ده متقدمة {} دقيقة. اضبطيها من إعدادات ويندوز: لحد ما تتظبط، الفلوس والخزنة والموافقات وتسجيل الحضور واقفين. الحجز شغّال عادي. | This PC's clock is {} minutes ahead. Fix it in Windows settings: until then money, the cash day, approvals and check-in are paused. Booking still works. |
| `pc_clock.banner.behind` | ساعة الجهاز ده متأخرة {} دقيقة. اضبطيها من إعدادات ويندوز: لحد ما تتظبط، الفلوس والخزنة والموافقات وتسجيل الحضور واقفين. الحجز شغّال عادي. | This PC's clock is {} minutes behind. Fix it in Windows settings: until then money, the cash day, approvals and check-in are paused. Booking still works. |
| `pc_clock.banner.set_back` | تاريخ ووقت الجهاز ده اترجعوا لورا. اضبطيهم من إعدادات ويندوز: لحد ما يتظبطوا، الفلوس والخزنة والموافقات وتسجيل الحضور واقفين. الحجز شغّال عادي. | This PC's date and time were set back. Fix them in Windows settings: until then money, the cash day, approvals and check-in are paused. Booking still works. |
| `pc_clock.banner.open_settings` | افتحي إعدادات الوقت | Open time settings |
| `pc_clock.blocked` | مش هينفع دلوقتي: ساعة الجهاز مش مظبوطة. اضبطي التاريخ والوقت الأول. | Not now: this PC's clock is wrong. Fix the date and time first. |
| `billing.review.rule.clock_backdated` | اتسجل بوقت قبل اللي قبله على نفس الجهاز. ممكن الساعة اتغيّرت. | Recorded with a time earlier than the entry before it on the same PC. The clock may have been changed. |
| `billing.review.rule.clock_future` | وقته بعد وقت وصوله للسيرفر: ساعة الجهاز كانت متقدمة. | Its time is after it reached the server: the PC's clock was ahead. |
| `auth.errors.sign_in_wait_seconds` | محاولات غلط كتير. جرّبي تاني بعد {} ثانية. | Too many wrong tries. Try again in {} seconds. |
| `auth.errors.sign_in_wait_minutes` | محاولات غلط كتير. جرّبي تاني بعد {} دقيقة، أو كلّمي صاحب العيادة يفتح الحساب. | Too many wrong tries. Try again in {} minutes, or ask the clinic owner to unlock your account. |
| `auth.errors.sign_in_locked` | محاولات غلط كتير: الدخول واقف {} دقيقة. صاحب العيادة يقدر يفتح الحساب من المستخدمين. | Too many wrong tries: signing in is paused for {} minutes. The clinic owner can unlock your account from Users. |
| `auth.errors.pin_wait` | استنّي {} ثانية وجرّبي تاني. | Wait {} seconds, then try again. |
| `auth.validation.pin_six` | الرقم السري ٦ أرقام لأن عندك صلاحيات حساسة. | Your PIN needs 6 digits because you can approve sensitive actions. |
| `auth.pin_upgrade.prompt` | عندك صلاحية الموافقة، فالرقم السري لازم يبقى ٦ أرقام. غيّريه من «حسابي». | You can approve sensitive actions, so your PIN should have 6 digits. Change it from My panel. |
| `auth.pin_upgrade.action` | غيّري الرقم السري | Change PIN |
| `staff.unlock.action` | افتح الحساب | Unlock account |
| `staff.unlock.locked` | الدخول واقف بعد كلمات سر غلط | Sign-in paused after wrong passwords |
| `staff.unlock.reason` | ليه بتفتحه؟ (مثلاً: اتأكدت إنها هي) | Why? (e.g. I checked it was her) |
| `staff.unlock.done` | اتفتح. يقدر يدخل دلوقتي. | Unlocked. They can sign in now. |
| `devices.manage.title` | الأجهزة | Devices |
| `devices.manage.intro` | الأجهزة اللي بتشتغل على عيادتك، ومين داخل على كل واحد. | The PCs that work on your clinic, and who is signed in on each. |
| `devices.manage.home` | كل أجهزة العيادة، ومين عليها، وتغيير اسم جهاز أو شيله. | Every PC of the clinic, who is on it, rename or remove one. |
| `devices.manage.last_seen` | آخر ظهور: من {} | Last seen {} ago |
| `devices.manage.never_seen` | لسه ماظهرش | Not seen yet |
| `devices.manage.online_now` | متصل دلوقتي | Online now |
| `devices.manage.version` | نسخة {} | Version {} |
| `devices.manage.this_pc` | الجهاز ده | This PC |
| `devices.manage.removed` | اتشال | Removed |
| `devices.manage.wiped` | اتمسح | Erased |
| `devices.manage.leaving` | بيبعت آخر شغل عليه | Sending its last work |
| `devices.manage.signed_in` | داخلين: {} | Signed in: {} |
| `devices.manage.nobody` | محدش داخل | Nobody signed in |
| `devices.manage.last_member` | آخر واحد استخدمه: {} | Last used by {} |
| `devices.manage.clock_off` | الساعة فرقها {} دقيقة | Clock {} minutes off |
| `devices.manage.rename` | غيّر الاسم | Rename |
| `devices.manage.rename_title` | اسم جديد لـ «{}» | New name for “{}” |
| `devices.manage.remove` | شيل الجهاز من العيادة | Remove from clinic |
| `devices.manage.remove_title` | تشيلي «{}» من العيادة؟ | Remove “{}” from the clinic? |
| `devices.manage.remove_body` | كل اللي داخلين عليه هيخرجوا، ومش هيتزامن تاني، وأول ما يتصل بالنت بيانات العيادة هتتمسح منه. | Everyone on it is signed out, it stops syncing, and the clinic's data is erased from it the next time it connects. |
| `devices.manage.mode_stolen` | اتسرق أو ضاع: اقفله حالاً | Lost or stolen: cut it off now |
| `devices.manage.mode_replaced` | هيتغيّر: خليه يبعت الشغل اللي عليه الأول | Being replaced: let it send its waiting work first |
| `devices.manage.reason_hint` | السبب (مثلاً: الجهاز اتسرق) | Reason (e.g. the PC was stolen) |
| `devices.manage.confirm_name` | اكتبي اسم الجهاز للتأكيد | Type the PC's name to confirm |
| `devices.manage.removed_toast` | اتشال. هيتمسح أول ما يتصل. | Removed. It will be erased when it next connects. |
| `devices.manage.renamed_toast` | اتغيّر الاسم. | Renamed. |
| `devices.manage.empty` | مفيش أجهزة لسه. | No PCs yet. |
| `devices.manage.load_failed` | ماقدرناش نجيب الأجهزة. محتاجة نت. | The devices could not be loaded. They need the internet. |
| `devices.manage.retry` | جرّبي تاني | Try again |
| `devices.manage.cancel` | إلغاء | Cancel |
| `devices.manage.save` | حفظ | Save |
| `devices.manage.not_this_pc` | الجهاز ده مايقدرش يشيل نفسه. علشان تسيبيه، اخرجي من «الجهاز ده». | This PC cannot remove itself. To leave it, sign out from This PC. |
| `devices.manage.pc_removed_notice` | الجهاز ده اتشال من {}، واتمسحت بيانات العيادة منه. | This PC was removed from {}, and the clinic's data was erased from it. |
| `devices.manage.ago_minutes` | {} دقيقة | {} min |
| `devices.manage.ago_hours` | {} ساعة | {} h |
| `devices.manage.ago_days` | {} يوم | {} days |
| `devices.manage.remove_action` | شيله | Remove |
| `devices.manage.name_mismatch` | الاسم مش مطابق. | The name does not match. |
| `auth.brand.eyebrow` | نظام إدارة العيادات | Clinic management system |
| `auth.brand.headline` | عيادة ماشية بنظام… وكل جنيه معروف راح فين. | A clinic that runs to plan — and every payment accounted for. |
| `auth.brand.subline` | الحجز والطابور والفلوس ومتابعة المرضى في مكان واحد، وبيشتغل حتى لو النت قطع. | Bookings, the queue, money and patient follow-up in one place — and it keeps working when the internet doesn't. |
| `auth.brand.p_offline_title` | النت قطع؟ الشغل ماوقفش. | Internet down? Work goes on. |
| `auth.brand.p_offline_body` | كل جهاز شغّال لوحده، وأول ما النت يرجع كل حاجة بتتزامن لوحدها. | Every PC keeps working on its own and catches up by itself when you're back online. |
| `auth.brand.p_money_title` | فلوسك واضحة لآخر قرش. | Every payment accounted for. |
| `auth.brand.p_money_body` | الخزنة والخصومات والمرتجعات متسجّلة بسببها واسم اللي عملها. | Cash drawer, discounts and refunds — each with a reason and a name. |
| `auth.brand.p_growth_title` | كل مريض معروف جه منين. | Know where every patient came from. |
| `auth.brand.p_growth_body` | من الإعلان للحجز للكشف للفلوس، ومفيش متابعة بتتنسي. | From the ad to the booking, the visit and the payment — and no follow-up forgotten. |
| `auth.brand.p_team_title` | كل واحد بصلاحياته. | Everyone sees only what they should. |
| `auth.brand.p_team_body` | الاستقبال بيشوف اللي يخصه بس، وأي تعديل حساس متسجّل باسم اللي عمله. | Reception sees its own work; every sensitive change is logged with a name. |
| `auth.brand.trust` | متشفّر على جهازك · عربي وإنجليزي · معمول مع عيادات حقيقية | Encrypted on this PC · Arabic & English · Built with real clinics |
| `auth.brand.clinic_branch` | فرع {} | {} branch |
| `auth.brand.greet_morning` | صباح الخير | Good morning |
| `auth.brand.greet_evening` | مساء الخير | Good evening |
| `auth.brand.ready` | كل حاجة جاهزة لشغل النهارده. | Everything's ready for today. |
| `auth.brand.sync_ok` | متزامن · من {} | Up to date · {} ago |
| `auth.brand.sync_offline` | شغّال من غير نت · هيتزامن أول ما النت يرجع | Working offline · will sync when back online |
| `auth.brand.daily_1` | الطابور ماشي بالدور، وأي تقديم مكتوب سببه. | The queue runs in order; every move has a reason. |
| `auth.brand.daily_2` | الإيصال بيتطبع حتى لو النت قاطع. | Receipts print even when the internet is down. |
| `auth.brand.daily_3` | كل خطوة متسجّلة باسم اللي عملها. | Every step is saved under the name of who did it. |
| `auth.brand.powered_by` | شغّال بـ {} | Runs on {} |
| `booking_policy.key.estimate_times` | قول للمريض ميعاد تقريبي | Tell an estimated time |
| `booking_policy.key.walk_in_cutoff_min` | آخر واحد من غير حجز قبل ما الدكتور يمشي (دقيقة) | Last walk-in before the doctor leaves (minutes) |
| `booking_policy.key.confirm_bookings` | تأكيد الحجوزات بالتليفون | Confirm bookings by phone |
| `booking_policy.key.attendance_check` | تأكيد حضور الدكتور | Check the doctor arrived |
| `booking_policy.info.estimate_times` | للحجز بالفترة أو بالرقم: لما الحجز يتحفظ، بيظهر ميعاد المريض التقريبي محسوب من بداية الفترة ومدة الخانة. مثال: رابع مريض في فترة تبدأ 7 بخانة 15 دقيقة هيتقاله «حوالي 7:45». | For a period or a number: when the booking is saved, the sheet shows the patient's estimated time, worked out from the period start and the slot length. Example: the 4th patient of a 7:00 evening with 15-minute slots hears «about 7:45». |
| `booking_policy.info.walk_in_cutoff_min` | اللي من غير حجز بيقف قبل آخر مواعيد الدكتور بالدقايق دي، عشان الدكتور ميتأخرش. الاستقبال تقدر تضيف حد برضه بـ«ضيفي برضه» لو الدكتور وافق. صفر يعني بياخد لحد آخر ميعاد. | Walk-ins stop this many minutes before the doctor's day ends, so the doctor is not kept late. Reception can still add one with «Add anyway» when the doctor agrees. 0 means walk-ins are taken until the end. |
| `booking_policy.info.confirm_bookings` | الاستقبال تكلم مرضى الدكتور ده تأكد حجزهم ولا لأ. «اليوم اللي قبله»: من الضهر شاشة الاستقبال بتعرض حجوزات بكره اللي لسه متأكدتش. «نفس اليوم الصبح»: بتعرض حجوزات النهارده قبل أول فترة للدكتور. «لأ»: محدش بيتطلب منه يكلم. | Whether reception phones this doctor's patients to confirm their bookings. «The day before»: from midday the Desk lists tomorrow's bookings still not confirmed. «Same morning»: the Desk lists today's bookings before the doctor's first period. «No»: nobody is asked to call. |
| `booking_policy.info.attendance_check` | كل يوم شغل، قبل أول فترة للدكتور بساعة، شاشة الاستقبال بتعرض كارت «د. فلان وصل؟». الاستقبال تدوس «وصل» أو «هيتأخر…» أو «مش جاي». ولو لسه موصلش وقت البداية، الكارت بيبقى عاجل. | Each working day, an hour before the doctor's first period, the Desk shows a card «Did Dr X arrive?». Reception taps «Arrived», «Will be late…» or «Not coming». If the doctor has not arrived by the start, the card turns urgent. |
| `booking_policy.desc.estimate_times` | بيتستخدم في الحجز بالفترة أو بالرقم: بيظهر الميعاد التقريبي. | Used when a period or a number is booked: the estimated time is shown. |
| `booking_policy.desc.walk_in_cutoff_min` | بيتستخدم لما حد من غير حجز يتضاف قرب آخر مواعيد الدكتور. | Used when a walk-in is added near the end of the doctor's day. |
| `booking_policy.desc.confirm_bookings` | بيتستخدم في «المطلوب دلوقتي» في الاستقبال: مكالمات تأكيد الحجز. | Used in Reception's «Do now» list: the calls to confirm bookings. |
| `booking_policy.desc.attendance_check` | بيتستخدم في شاشة الاستقبال: كارت لكل دكتور يتأكد إنه وصل. | Used on the Desk: a card per doctor to confirm they arrived. |
| `booking_policy.confirm.day_before` | اليوم اللي قبله | The day before |
| `booking_policy.confirm.same_day` | نفس اليوم الصبح | Same morning |
| `booking_policy.confirm.none` | لأ | No |
| `queue.walk_in.book_later` | احجزيله يوم تاني بدل كده | Book another day instead |
| `queue.errors.bookings_only` | الدكتور ده شغال بمواعيد بس دلوقتي. احجزي للمريض بدل كده. | This doctor sees booked patients only now. Book the patient instead. |
| `queue.errors.after_cutoff` | الدكتور بياخد من غير حجز لحد {}. ضيفي برضه لو الدكتور وافق بس. | The doctor takes walk-ins until {}. Add anyway only if the doctor agrees. |
| `queue.errors.day_over` | مواعيد الدكتور خلصت {}. ضيفي برضه لو الدكتور لسه موجود ووافق بس. | The doctor's hours ended at {}. Add anyway only if the doctor is still here and agrees. |
| `booking.source.from` | جاي منين: | Came through: |
| `booking.source.whatsapp` | واتساب | WhatsApp |
| `booking.saved.estimate` | دوره تقريبًا {}. | Expected around {}. |
| `doctors.period.policy` | الفترة دي بتتحجز إزاي | How this period books |
| `doctors.period.policy_doctor` | زي قاعدة الدكتور | Like the doctor's rule |
| `doctors.info.period_policy` | الفترة ممكن تتحجز بطريقة غير قاعدة الدكتور العادية. مثال: الصبح بمواعيد وبالليل اللي ييجي الأول يدخل الأول. «زي قاعدة الدكتور» بتمشي على تاب الحجز بتاع الدكتور. | A period can book differently from the doctor's usual rule. Example: the morning by appointment and the evening first come, first served. «Like the doctor's rule» follows the doctor's booking tab. |
| `doctors.desc.period_policy` | بيتستخدم في الحجز واللي من غير حجز للفترة دي بس. | Used in booking and walk-ins for this period only. |
| `catalog.service.slots` | الكشف بياخد كام خانة | Slots per booking |
| `catalog.info.slots` | حجز الخدمة دي بياخد العدد ده من خانات الدكتور ورا بعض. لو الخانة 15 دقيقة، خانتين محجوزين 6:00 بيخلصوا 6:30. «تلقائي» بيحسبها من المدة (لحد 4). | A booking of this service takes this many of the doctor's slots in a row. With 15-minute slots, 2 slots booked at 6:00 end at 6:30. «Automatic» works it out from the length (at most 4). |
| `catalog.desc.slots` | بيتستخدم في الحجز: الميعاد بيقفل الدكتور قد إيه. | Used in booking: how long the appointment blocks the doctor. |
| `catalog.service.slots_auto` | تلقائي | Automatic |
| `catalog.service.slots_n` | {} خانة | {} slots |
| `permissions.visits.record_past.title` | تسجيل زيارة فاتت | Record a past visit |
| `permissions.visits.record_past.hint` | تسجيل زيارة حصلت في يوم فات (السيستم كان واقع). لازم سبب، وصاحب العيادة بيتبلغ. | Enter a visit of an earlier day (the system was down). A reason is required and the owner is told. |
| `time.hour` | الساعة | Hour |
| `time.minute` | الدقايق | Minutes |
| `time.am_long` | الصبح (ص) | Morning (AM) |
| `time.pm_long` | الضهر / بالليل (م) | Afternoon / evening (PM) |
| `time.pick_this` | اختاري الوقت ده | Use this time |
| `time.read_as` | = {} ({}) | = {} ({}) |
| `time.suggest.start` | بداية مواعيده {} | His start {} |
| `time.suggest.end` | نهاية مواعيده {} | His end {} |
| `time.suggest.now` | دلوقتي | Now |
| `doctors.profile.tab_booking` | الحجز والمتابعة | Booking and follow-up |
| `doctors.profile.tab_pay` | الحساب | Pay |
| `doctors.booking.section_way` | طريقة الحجز | How patients book |
| `doctors.booking.section_slots` | الخانات والعدد | Slots and numbers |
| `doctors.booking.section_calls` | التأكيد والحضور | Confirming and attendance |
| `doctors.booking.section_follow_up` | المتابعة | Follow-up |
| `doctors.booking.src_doctor` | خاص بالدكتور | This doctor's own |
| `doctors.booking.src_specialty` | من التخصص: {} | From the specialty: {} |
| `doctors.booking.src_branch` | من الفرع: {} | From the branch: {} |
| `doctors.booking.src_branch_any` | من الفرع | From the branch |
| `doctors.booking.src_clinic` | من العيادة | From the clinic |
| `doctors.booking.src_default` | الافتراضي | Default |
| `doctors.booking.all_branches` | كل الفروع | All branches |
| `doctors.booking.branch` | القواعد لـ | Rules for |
| `doctors.booking.branch_desc` | القيمة اللي تتحدد لفرع بتتطبق فيه بس؛ «كل الفروع» بتحدد القاعدة العادية للدكتور. | A value set for one branch wins there; «All branches» sets the doctor's usual rule. |
| `doctors.booking.read_only` | تغيير القواعد دي محتاج صلاحية «سياسات الحجز». | Changing these needs the «Booking policies» permission. |
| `doctors.follow_up.src_specialty` | زي التخصص ({}) | Like the specialty ({}) |
| `doctors.follow_up.src_clinic` | زي العيادة | Like the clinic |
| `doctors.follow_up.inherit_shows` | {}: {} | {}: {} |
| `doctors.follow_up.explain_auto` | تلقائي: أي حجز مع {} خلال {} يوم من آخر كشف بيتسجل متابعة لوحده — الاستقبال مش محتاجة تسأل. السعر: {}. | Automatic: any booking with {} within {} days of the last visit is a follow-up by itself — reception does not need to ask. Fee: {}. |
| `doctors.follow_up.explain_doctor` | المتابعة بتتحسب بس لو الدكتور كتبها في آخر الكشف («متابعة لحد يوم …»). السعر: {}. | A follow-up counts only when the doctor writes it at the end of the visit («follow-up until …»). Fee: {}. |
| `doctors.follow_up.explain_none` | مفيش متابعات: كل زيارة كشف جديد بسعره. | No follow-ups: every visit is a new one at its price. |
| `doctors.pay_tab.title` | الدكتور بياخد حسابه إزاي | How the doctor is paid |
| `doctors.pay_tab.body` | نسبة {} أو مبلغ ثابت أو الاتنين، وبتتحسب لما الفلوس تتقبض. افتحي الخطة عشان تشوفيها أو تغيريها. | {}'s share, fixed amount or both, worked out when money is collected. Open the plan to see or change it. |
| `catalog.specialty.consult_price` | سعر الكشف | Consultation price |
| `catalog.info.specialty_consult_price` | ده اللي المريض بيدفعه في الكشف الجديد في التخصص ده. سعر الدكتور أو الفرع لو متحدد بيفضل هو اللي يتطبق. لو سبتيه فاضي مفيش حاجة بتتغير. | What a patient pays for a new visit in this specialty. A doctor's or a branch's own price still wins where set. Left empty, nothing changes. |
| `catalog.desc.specialty_consult_price` | بيتستخدم لما الزيارة تتفتح: سعر الكشف. | Used when a visit opens: the consultation's price. |
| `catalog.specialty.consult_name` | كشف ({}) | Consultation ({}) |
| `catalog.auto.charge` | بيتحسب تلقائي مع زيارات {} | Charged automatically with {} visits |
| `catalog.info.auto_charge` | لما الزيارة تتفتح (عند الوصول أو لما تتسجل) الخدمة دي بتتضاف للحساب لوحدها، بسعرها العادي (سعر الدكتور أو الفرع أو العيادة). الاستقبال تقدر تشيلها قبل الحفظ. مثال: «فتح ملف» أول زيارة بس. | When a visit opens (on arrival, or when it is recorded) this service is added to the bill by itself, priced like any service (doctor, branch or clinic price). Reception can still remove it before saving. Example: «Open a file» on the first visit only. |
| `catalog.desc.auto_charge` | بيتستخدم عند الوصول وفي تسجيل الزيارة: الحساب بيبدأ بيها. | Used on arrival and in Record visit: the bill starts with it. |
| `catalog.auto.every` | كل زيارة | Every visit |
| `catalog.auto.new` | الكشف الجديد بس | New visits only |
| `catalog.auto.first` | أول زيارة بس | First visit only |
| `doctors.auto.label` | بيتحسب تلقائي للدكتور ده | Charged automatically for this doctor |
| `doctors.auto.inherit` | زي التخصص ({}) | Like the specialty ({}) |
| `doctors.auto.every` | كل زيارة | Every visit |
| `doctors.auto.new` | الكشف الجديد بس | New visits only |
| `doctors.auto.first` | أول زيارة بس | First visit only |
| `doctors.auto.no` | مش بيتحسب | not charged |
| `doctors.auto.off` | لأ للدكتور ده | Not for this doctor |
| `desk.do_now.doctor_arrival` | {} — المواعيد {}–{}. وصل/ت؟ | {} — hours {}–{}. Arrived? |
| `desk.do_now.doctor_late` | {} متأخر/ة (الميعاد كان {}، ولحد {}). وصل/ت؟ | {} is late (the start was {}, hours until {}). Arrived? |
| `desk.act.doctor_arrived` | وصل | Arrived |
| `desk.act.doctor_late` | هيتأخر / مش جاي… | Late / not coming… |
| `desk.do_now.confirm_today` | أكدي حجز {} النهارده {} | Confirm {}'s booking today {} |
| `doctors.shift.preview_moved` | {} هيتأخروا بالترتيب (أول واحد {} بدل {}) | {} move later in order (the first at {} instead of {}) |
| `doctors.shift.preview_moved_row` | {}: {} ← {} | {}: {} → {} |
| `doctors.shift.preview_waiting` | {} موجودين في الانتظار دلوقتي (مش هيتنقلوا — بلّغيهم) | {} already waiting here (not moved — tell them) |
| `booking.past.title` | تسجيل زيارة فاتت | Record a past visit |
| `booking.past.intro` | لزيارة حصلت في يوم فات ومتسجلتش (السيستم كان واقع، النور قطع). صاحب العيادة بيتبلغ. | For a visit that happened on an earlier day and was not entered (the system was down, the power was cut). The owner is told. |
| `booking.past.day` | يوم الزيارة | The visit's day |
| `booking.past.time` | الساعة كام تقريبًا | About what time |
| `booking.past.doctor` | الدكتور | Doctor |
| `booking.past.reason` | ليه بتتسجل متأخر؟ | Why is it recorded late? |
| `booking.past.reason_down` | السيستم كان واقع | The system was down |
| `booking.past.reason_power` | النور قطع | Power cut |
| `booking.past.reason_forgot` | اتنسيت ساعتها | Forgotten at the time |
| `booking.past.save` | سجّليها وافتحي الزيارة | Record it and open the visit |
| `booking.past.reason_needed` | اكتبي ليه بتتسجل متأخر. | Write why it is recorded late. |
| `booking.past.not_past` | اختاري يوم فات: زيارات النهارده بتتضاف بالطريقة العادية. | Pick an earlier day: today's visits are added the usual way. |
| `booking.past.too_old` | ينفع تسجلي هنا آخر 30 يوم بس. | Only the last 30 days can be recorded here. |
| `booking.past.owner_title` | زيارة فاتت اتسجلت: {} يوم {} | Past visit recorded: {} on {} |
| `booking.past.owner_note` | سجّلها {} عند {}. السبب: {} | Recorded by {} with {}. Reason: {} |
| `booking.past.action` | تسجيل زيارة فاتت | Record a past visit |
| `booking.past.reason_help` | كلمتين؛ صاحب العيادة بيشوفهم مع الزيارة. مثال: السيستم كان واقع من 6 لـ 8. | A few words; the owner sees them with the visit. Example: the system was down from 6 to 8. |
| `billing.record.kind_differs` | اتحجز {}، بس المريض النهارده {}. | Booked as {}, but today it is {} for this patient. |
| `permissions.tts.words.title` | تعلّمي صوت النداء | Teach the caller voice |
| `permissions.tts.words.hint` | تصليح نطق اسم أو كلمة في النداء، لكل أجهزة العيادة. | Fix how the voice says a name or word, for every PC in the clinic. |
| `patients.quick_register.address_as` | بنناديه/بنناديها إزاي؟ | How do we address them? |
| `patients.quick_register.mr` | أستاذ | Mr |
| `patients.quick_register.ms` | أستاذة | Ms |
| `patients.quick_register.address_guessed` | اختارناه من الاسم، غيّريه لو غلط | Picked from the name, change it if wrong |
| `patients.fields.spoken_name` | النطق في النداء | How the caller says it |
| `patients.fields.spoken_name_hint` | سيبيه فاضي إلا لو الصوت بينطق الاسم غلط، ساعتها اكتبيه زي ما بيتقال. | Leave it empty unless the voice says the name wrong; then write it the way it is said. |
| `doctors.form.gender` | بنقول عليه/عليها | Called as |
| `doctors.form.gender_male` | دكتور | Dr (man) |
| `doctors.form.gender_female` | دكتورة | Dr (woman) |
| `doctors.form.gender_help` | عشان النداء والرسايل. لو سيبتيه بنختاره من الاسم. | For the call and the messages. Picked from the name when you leave it. |
| `automation.help.variable.salutation.name` | طريقة المناداة | How we address them |
| `automation.help.variable.salutation.description` | «أستاذ أحمد» أو «أستاذة منى» حسب نوع الشخص؛ ولو مش معروف «حضرتك». | «Mr Ahmed» or «Ms Mona» from the person's gender; when it is not known, a neutral «حضرتك». |
| `automation.help.variable.salutation.example` | أستاذة سارة | أستاذة سارة |
| `automation.help.variable.please.name` | اتفضل / اتفضلي | Please (by gender) |
| `automation.help.variable.please.description` | «اتفضل» أو «اتفضلي» حسب نوع الشخص؛ ولو مش معروف «اتفضل حضرتك». | «اتفضل» or «اتفضلي» from the person's gender; when it is not known, «اتفضل حضرتك». |
| `automation.help.variable.please.example` | اتفضلي | اتفضلي |
| `tags.form.group` | مجموعة (واحد بس منها) | Group (one at a time) |
| `tags.form.group_desc` | التاجات اللي ليها نفس المجموعة مش بتتحط على نفس الشخص مع بعض: لما تضيفي واحد التاني بيتشال. مثال: «بييجي في معاده» و«يتأخر عادة» في مجموعة «المواعيد». | Tags with the same group never sit on one person together: adding one takes the other off. Example: «On time» and «Usually late» in the group «Punctuality». |
| `tags.picker.group_replaced` | شلنا «{}» عشان مينفعش مع «{}» | Removed «{}» because it can't go with «{}» |
| `booking.story.title` | تفاصيل الميعاد | Appointment details |
| `booking.story.timeline` | اللي حصل | What happened |
| `booking.story.empty` | لسه مفيش حاجة متسجلة عليه. | Nothing recorded for it yet. |
| `booking.story.booked` | اتحجز | Booked |
| `booking.story.confirmed` | اتأكد | Confirmed |
| `booking.story.confirm_call` | مكالمة تأكيد | Confirmation call |
| `booking.story.rescheduled` | اتأجل | Rescheduled |
| `booking.story.arrived` | وصل | Arrived |
| `booking.story.called` | اتنادى | Called |
| `booking.story.went_in` | دخل | Went in |
| `booking.story.out` | خرج | Came out |
| `booking.story.not_here` | مكانش موجود وقت النداء | Not there when called |
| `booking.story.left` | مشي | Left |
| `booking.story.doctor_changed` | الدكتور اتغير | Doctor changed |
| `booking.story.visit_recorded` | اتسجلت الزيارة | Visit recorded |
| `booking.story.cancelled` | اتلغى | Cancelled |
| `booking.story.no_show` | مجاش | Didn't come |
| `booking.story.waited` | استنى {} دقيقة | Waited {} min |
| `booking.story.inside` | قعد جوه {} دقيقة | Inside {} min |
| `booking.story.done` | اللي اتعمل | What was done |
| `booking.story.money` | الفلوس | Money |
| `booking.story.invoiced` | الفاتورة {} | Invoiced {} |
| `booking.story.paid` | اتدفع {} | Paid {} |
| `booking.story.owed` | باقي عليه {} | Still owed {} |
| `patients.phone_country.title` | الرقم من أنهي بلد؟ | Number from which country? |
| `patients.phone_country.search` | دوري على البلد أو الكود | Search the country or its code |
| `patients.phone_country.default` | {} (الفرع ده) | {} (this branch) |
| `patients.phone_country.none` | مفيش بلد بالاسم ده | No country matches |
| `setup_branches.field_country` | بلد أرقام التليفون | Country of the phone numbers |
| `setup_branches.field_country_desc` | الرقم اللي يتكتب من غير كود البلد بيتقري على البلد دي، وبيتحفظ بالصيغة الدولية. | A number typed without a country code is read in this country, and stored in its international form. |
| `setup_branches.country_clinic` | زي العيادة | Same as the clinic |
| `doctor_pay.stmt.heading` | كشف حساب | Statement |
| `permissions.doctors.pay_orders.title` | تبعت أوامر صرف للدكاترة | Send doctor pay orders |
| `permissions.doctors.pay_orders.hint` | تسوية آخر الشهر: بتقول للاستقبال تصرف كام لكل دكتور شهري. | Month-end settlement: tells reception how much to pay each monthly doctor. |
| `permissions.cash.cash_in.title` | تدخّل فلوس للدرج | Put money into the drawer |
| `permissions.cash.cash_in.hint` | فكة أو فلوس من المالك أو الخزنة أو البنك، مع السبب. المالك بيأكدها. | Change, or money from the owner, the safe or the bank, with a reason. The owner confirms it. |
| `doctor_pay.preview.badge` | مثال بس | Example only |
| `doctor_pay.preview.sentence` | د. {}: {} | Dr {}: {} |
| `doctor_pay.preview.procedure_no_lab` | إجراء {} (المعمل مش بيتخصم في الطريقة دي) | Procedure {} (lab is not deducted in this way) |
| `doctor_pay.preview.rate` | ← {} = {} | → {} = {} |
| `doctor_pay.preview.per_visit` | ← {} للواحد = {} | → {} each = {} |
| `doctor_pay.preview.no_share` | مفيش نسبة على دي | no share on this |
| `doctor_pay.preview.fixed_day` | مبلغ ثابت لليوم | Fixed for the day |
| `doctor_pay.preview.clinic_keeps` | يفضل للعيادة | Clinic keeps |
| `doctor_pay.preview.clinic_keeps_help` | اللي المرضى دفعوه ناقص نصيب الدكتور والمعمل. | What patients paid, less the doctor's share and the lab. |
| `doctor_pay.preview.day` | يوم | Day |
| `doctor_pay.preview.month` | شهر | Month |
| `doctor_pay.preview.work_days` | أيام الشغل في الشهر | Working days a month |
| `doctor_pay.preview.month_days` | {} يوم × {} | {} days × {} |
| `doctor_pay.preview.month_top_up` | تكملة لحد المضمون الشهري: {} − {} | Top-up to the month guarantee: {} − {} |
| `doctor_pay.preview.target` | فوق الهدف: ({} − الهدف {}) × {} | Above the target: ({} − target {}) × {} |
| `doctor_pay.preview.target_not_reached` | موصلش للهدف {}: مفيش نسبة الشهر ده | Target {} not reached: no percent this month |
| `doctor_pay.preview.withholding` | وقت الصرف بيتخصم {}% ضريبة، فيستلم {} | At payout {}% tax is withheld; receives {} |
| `doctor_pay.preset.salary_target` | مرتب + نسبة بعد الهدف | Salary + percent above a target |
| `doctor_pay.preset.salary_target_example` | مثلًا 8,000 في الشهر، و30% من اللي فوق 40,000 | e.g. 8,000 a month, and 30% of what is above 40,000 |
| `doctor_pay.field.target` | الهدف في الشهر | Monthly target |
| `doctor_pay.field.target_help` | النسبة بتتحسب على اللي فوق الهدف بس. مثال: هدف 40,000 ونسبة 30%: لو دخل 50,000 ياخد 30% من 10,000 = 3,000 فوق المرتب. | The percent counts only on what is above the target. Example: target 40,000 and 30%: if 50,000 comes in, he gets 30% of 10,000 = 3,000 on top of the salary. |
| `doctor_pay.schedule.title` | ميعاد الصرف | When paid |
| `doctor_pay.schedule.help` | الاستقبال بيظهر لها الصرف على الميعاد ده بس. الدكتور الشهري بيتصرف له بأمر صرف آخر الشهر. | Reception is offered a payout only on this rhythm. Monthly doctors are paid through month-end pay orders. |
| `doctor_pay.schedule.day` | كل يوم بعد ما يخلّص | Daily, when he finishes |
| `doctor_pay.schedule.week` | كل أسبوع | Weekly |
| `doctor_pay.schedule.month` | آخر الشهر | Monthly |
| `doctor_pay.schedule.on_request` | لما يطلب | On request |
| `doctor_pay.schedule.pay_day` | يوم كام في الشهر (فاضي = آخر يوم) | Day of the month (empty = last day) |
| `doctor_pay.desk.monthly` | شهري · بيتصرف يوم {} | Monthly · paid on {} |
| `doctor_pay.desk.month_end` | آخر الشهر | the month's last day |
| `doctor_pay.kind.target_commission` | نسبة فوق الهدف ({} من {}) | Percent above the target ({} of {}) |
| `doctor_pay.stmt.target_progress` | وصل {} من هدف {} | Reached {} of the {} target |
| `doctor_pay.words.salary_target` | مرتب {} + {}% من اللي فوق {} في الشهر | Salary {} + {}% above {} a month |
| `cash.in.action` | دخّلي فلوس للدرج | Add money to the drawer |
| `cash.in.help` | فكة، أو فلوس من المالك أو الخزنة أو البنك. بتتزود على اللي المفروض في الدرج، والمالك بيأكدها. | Change, or cash from the owner, the safe or the bank. It adds to what the drawer should hold; the owner confirms it. |
| `cash.in.from` | الفلوس جاية منين؟ | Where is it from? |
| `cash.in.source.owner` | من المالك | The owner |
| `cash.in.source.safe` | من الخزنة | The safe |
| `cash.in.source.bank` | من البنك | The bank |
| `cash.in.source.change` | فكة | Change |
| `cash.in.source.other` | حاجة تانية | Other |
| `cash.in.amount` | المبلغ | Amount |
| `cash.in.reason` | السبب (لازم) | Why (required) |
| `cash.in.reason_help` | مثال: فكة لليوم، أو علشان فاتورة الكهربا. | Example: change for the day, or to cover an electricity bill. |
| `cash.in.reason_needed` | اكتبي الفلوس دخلت ليه (لحد 200 حرف). | Write why the money came in (up to 200 letters). |
| `cash.in.save` | ضيفيها للدرج | Add to the drawer |
| `cash.in.done` | اتضافت للدرج. المالك هيأكدها. | Added to the drawer. The owner will confirm it. |
| `cash.review.cash_in_moves` | فلوس دخلت الدرج | Money added |
| `cash.in.confirm_title` | فلوس دخلت الأدراج: إنتي اللي سلّمتيها؟ | Money added to drawers: did you hand it over? |
| `cash.in.confirm_line` | {} · {} · سجّلها {}: {} | {} · {} · by {}: {} |
| `cash.in.confirm_ok` | أيوه، وصلت | Received |
| `cash.in.confirm_no` | لأ، مش مني | Not from me |
| `cash.in.confirm_no_body` | هتفضل متسجلة وعليها علامة للمراجعة. | It stays recorded and is marked for review. |
| `doctor_pay.desk.pay_order` | أمر صرف: {} (لحد {}) | Pay order: {} (to {}) |
| `doctor_pay.desk.day_sheet` | كشف اليوم | Today's sheet |
| `doctor_pay.desk.day_sheet_help` | مرضى النهارده ونصيبه من كل واحد، للطباعة والإمضا. | Today's patients, each with its share, to print and sign. |
| `doctor_pay.orders.title` | تسوية الشهر | Month-end settlement |
| `doctor_pay.orders.help` | الدكاترة اللي بيتصرف لهم شهري ومستحق كل واحد لحد آخر الشهر. علّمي على اللي هيتصرف له، والاستقبال هيلاقي أمر صرف على كارت الدكتور ويصرفه من الدرج. | Doctors paid monthly and what each is due up to the month's end. Tick who to pay; reception sees a pay order on the doctor's card and pays it from the drawer. |
| `doctor_pay.orders.month` | الشهر اللي بيخلص يوم | Month ending |
| `doctor_pay.orders.send` | ابعتي أوامر الصرف ({}) | Send {} pay orders |
| `doctor_pay.orders.sent` | اتبعتت. الاستقبال هيشوفها على كروت الدكاترة. | Sent. Reception will see them on the doctors' cards. |
| `doctor_pay.orders.none` | مفيش دكتور شهري ليه مستحقات الشهر ده. | No monthly doctor has money due for this month. |
| `doctor_pay.orders.open` | أوامر صرف لسه متصرفتش | Open pay orders |
| `expenses.quick.add_chip` | بند جديد | New item |
| `expenses.quick.edit_chips` | تعديل الاختيارات السريعة | Edit quick choices |
| `expenses.quick.edit_done` | خلصت | Done |
| `expenses.quick.remove_chip` | شيليه من الاختيارات السريعة | Remove from quick choices |
| `expenses.quick.duplicate` | «{}» موجود بالفعل. تختاريه؟ | "{}" already exists. Use it? |
| `expenses.quick.use_it` | اختاريه | Use it |
| `expenses.quick.chip_help` | اختاري الفلوس اتصرفت في إيه. «+» بيضيف بند جديد، والقلم بيغيّر الاسم أو يشيل الاختيار. | Pick what it was for. "+" adds a new item; the pencil renames or hides the quick choices. |
| `expenses.photo.add_later` | ضيفي صورة للفاتورة | Attach bill photo |
| `expenses.photo.added` | الصورة اتضافت، وهتترفع أول ما الجهاز يتصل بالنت. | Photo attached. It uploads when this PC is online. |
| `expenses.photo.state_waiting` | مستنية تترفع (محاولة {}) | Waiting to upload (try {}) |
| `expenses.photo.state_failed` | الرفع فشل: {}. هيتجرب تاني. | Upload failed: {}. It is tried again. |
| `expenses.photo.state_uploaded` | اترفعت | Uploaded |
| `expenses.photo.uploaded_offline` | الصورة على مساحة العيادة. افتحيها لما النت يرجع. | Saved in clinic storage; opens when online. |
| `desk.undo_last.too_old` | آخر حركة ليكي عدّى عليها أكتر من 5 دقايق. صحّحيها من ↶ على المريض. | Your last action was more than 5 minutes ago. Correct it with ↶ on the patient. |
| `desk.undo_last.changed` | مترجعتش: {} اتغيّر بعدها، هنا أو على جهاز تاني. | Not undone: {} was changed since, here or on another PC. |
| `common.lead_badge` | عميل محتمل | Lead |
| `common.lead_badge_tip` | كلّم العيادة ولسه ما حجزش ولا زار. بيبقى مريض من أول حجز أو زيارة. | Contacted the clinic but has no booking or visit yet. Becomes a patient at the first one. |
| `inbox.channel.messenger` | ماسنجر | Messenger |
| `inbox.channel.instagram` | إنستجرام | Instagram |
| `inbox.filters.people` | عملاء محتملين ولا مرضى | Leads or patients |
| `inbox.filters.people_leads` | عملاء محتملين | Leads |
| `inbox.filters.people_patients` | مرضى | Patients |
| `inbox.composer.meta_window_closed` | عدّى أكتر من ٢٤ ساعة من آخر رسالة. ماسنجر وإنستجرام مش بيسمحوا بالرد إلا لما الشخص يكتب تاني. | More than 24 hours since their last message. Messenger and Instagram allow a reply only after they write again. |
| `inbox.settings.meta_title` | فيسبوك وإنستجرام | Facebook & Instagram |
| `inbox.settings.meta_help` | رسايل صفحة العيادة على فيسبوك وإنستجرام بتيجي هنا في الرسايل جنب واتساب. | Messages to the clinic's Facebook Page and Instagram come into this Inbox, next to WhatsApp. |
| `inbox.settings.meta_connect` | اربطي فيسبوك وإنستجرام | Connect Facebook & Instagram |
| `inbox.settings.meta_connected` | متربط: {} | Connected: {} |
| `inbox.settings.meta_not_connected` | لسه مش متربط | Not connected yet |
| `inbox.settings.meta_no_instagram` | مفيش حساب إنستجرام متربط بالصفحة. اربطيه من ميتا وبعدين اربطي تاني. | No Instagram account is linked to the Page yet. Link it in Meta, then connect again. |
| `inbox.settings.meta_refused` | ميتا رفضت: المفتاح محتاج صلاحية {}. | Meta refused: the key needs the {} permission. |
| `inbox.settings.meta_refused_other` | ميتا رفضت الربط. راجعي صلاحيات التطبيق على الصفحة. | Meta refused the connection. Check the app's permissions for the Page. |
| `inbox.settings.meta_needs_ads` | اربطي ميتا من الإعدادات › الإعلانات الأول: مفتاح الصفحة بييجي من هناك. | Connect Meta in Settings › Ads first: the Page key comes from there. |
| `inbox.settings.meta_done` | فيسبوك وإنستجرام اتربطوا | Facebook & Instagram connected |
| `permissions.sites.view.title` | عرض الموقع | See the website |
| `permissions.sites.view.hint` | فتح الموقع: عرض الصفحات وأرقامها. من غير ما يتغيّر حاجة. | Open Website: see the sites, pages and their numbers. Nothing can be changed. |
| `permissions.sites.edit.title` | تعديل الموقع | Edit the website |
| `permissions.sites.edit.hint` | تعديل صفحات الموقع وأقسامه وإعداداته. النشر ليه صلاحية لوحده. | Change the website's pages, sections and settings. Publishing needs its own permission. |
| `permissions.sites.publish.title` | نشر الموقع | Publish the website |
| `permissions.sites.publish.hint` | نشر التعديلات على الموقع المباشر، أو إيقافه. | Put changes on the live website, or take it offline. |
| `permission_groups.sites` | الموقع | Website |
| `catalog.fields.shown_online` | يظهر على الموقع | Show on the website |
| `catalog.info.shown_online` | لما تكون شغالة، الخدمة دي ممكن تظهر على موقع العيادة. لو اتقفلت ما بتظهرش فيه، والحجز في البرنامج مش بيتأثر. | When on, this service can appear on the clinic's website. When off it stays off the site; booking in the app is not affected. |
| `catalog.desc.shown_online` | بتتستخدم في الموقع: الزائر يشوفها ولا لأ. | Used on the website: whether visitors see it. |
| `doctors.field.shown_online` | يظهر على الموقع | Show on the website |
| `doctors.info.shown_online` | لما تكون شغالة، الدكتور ده ممكن يظهر على موقع العيادة. لو اتقفلت ما بيظهرش فيه، والحجز في البرنامج مش بيتأثر. | When on, this doctor can appear on the clinic's website. When off the doctor stays off the site; booking in the app is not affected. |
| `doctors.desc.shown_online` | بتتستخدم في الموقع: الزائر يشوف الدكتور ولا لأ. | Used on the website: whether visitors see the doctor. |
| `desk.web_request.line` | طلب من الموقع: {} | Website request: {} |
| `desk.web_request.book` | حجز | Book |
| `desk.web_request.decline` | رفض | Decline |
| `desk.web_request.decline_title` | رفض الطلب ده؟ | Decline this request? |
| `desk.web_request.reason` | السبب (3 حروف على الأقل) | Reason (at least 3 letters) |
| `inbox.person.came_form` | من: {} | From: {} |
| `inbox.person.came_form_campaign` | من: {} · الحملة: {} | From: {} · Campaign: {} |
| `inbox.person.came_form_home` | الصفحة الرئيسية | Home page |
| `automation.help.event.form_filled.name` | اتملى الفورم | Form filled |
| `automation.help.event.form_filled.description` | حد ملا الفورم في موقع العيادة. | Someone filled in a form on the clinic's website. |
| `automation.help.event.form_filled.example` | سارة طلبت حجز من الصفحة الرئيسية | Sara asked for a booking on the home page |
| `automation.help.event.form_filled.when` | لرسالة ترحيب بعد الفورم على طول. | For a welcome message right after the form. |
| `sites.title` | المواقع | Websites |
| `sites.title_help` | العنوان والتصميم، وبعدين المعاينة والنشر. طلبات الموقع بتوصل للرسايل. | Pick an address and a design, preview it, then publish. Requests from the site reach the Inbox. |
| `sites.home_desc` | موقع العيادة: العنوان والمعاينة والنشر | The clinic's website: address, preview and publishing |
| `sites.load_failed` | مقدرناش نحمّل الموقع. | Could not load the website. |
| `sites.retry` | إعادة المحاولة | Try again |
| `sites.as_of` | آخر تحديث {} | As of {} |
| `sites.offline_view` | مفيش نت. ده آخر حاجة اتحمّلت. | No internet. This is what was loaded last. |
| `sites.view_only` | الموقع للعرض بس هنا. | The website is view-only here. |
| `sites.no_site_view` | العيادة لسه معندهاش موقع. | The clinic has no website yet. |
| `sites.create_title` | إنشاء موقع العيادة | Create the website |
| `sites.create_intro` | العنوان والتصميم. تغيير العنوان بعد كده بيتم من فريق التطبيق بس. | Pick the address and the design. Only the Synapse team can change the address later. |
| `sites.address_label` | العنوان | Address |
| `sites.address_hint` | اسم-العيادة | clinic-name |
| `sites.address_help` | حروف a–z وأرقام وشرطة، من 3 لـ 40 حرف. | Letters a–z, digits and hyphens, 3 to 40 characters. |
| `sites.address_shows` | الموقع هيكون على {} | The website will be at {} |
| `sites.template_title` | التصميم | Design |
| `sites.template_help` | النصوص والدكاترة والخدمات بتتاخد من بيانات العيادة. | Texts, doctors and services come from the clinic's data. |
| `sites.tpl_general` | الرئيسية والخدمات والدكاترة والمواعيد والتواصل واستمارة طلب. | Home, services, doctors, hours, contact and a request form. |
| `sites.tpl_dental` | لعيادات الأسنان: العلاجات واستمارة طلب. | For dental clinics: treatments and a request form. |
| `sites.tpl_landing` | صفحة واحدة لعرض واحد، فيها استمارة طلب. | One page for one offer, with a request form. |
| `sites.tpl_other` | موقع جاهز. | A ready-made website. |
| `sites.create_action` | إنشاء الموقع | Create website |
| `sites.created` | اتعمل الموقع | Website created |
| `sites.err_name_invalid` | من 3 لـ 40 حرف: a–z وأرقام وشرطة، من غير شرطة في الأول أو الآخر. | 3 to 40 characters: a–z, digits and hyphens, no hyphen at the start or end. |
| `sites.err_name_taken` | العنوان ده مستخدم. المطلوب عنوان تاني. | This address is taken. Pick another. |
| `sites.err_name_reserved` | الاسم ده محجوز. المطلوب اسم تاني. | This name is reserved. Pick another. |
| `sites.err_site_exists` | للعيادة موقع بالفعل. | The clinic already has a website. |
| `sites.err_invalid_value` | القيمة دي مش مقبولة. | This value is not accepted. |
| `sites.err_needs_site` | العيادة لسه معندهاش موقع. | The clinic has no website yet. |
| `sites.err_not_found` | مش موجود. | Not found. |
| `sites.err_version_conflict` | الموقع اتغيّر في الوقت ده. إعادة التحميل ثم المحاولة. | The website changed meanwhile. Reload, then try again. |
| `sites.err_invalid_site` | في مشكلة في الموقع ومينفعش يتنشر دلوقتي. | The website has a problem and cannot be published now. |
| `sites.err_too_large` | الموقع كبير أوي على النشر. | The website is too big to publish. |
| `sites.err_server` | مقدرناش نوصل لخدمة المواقع. إعادة المحاولة بعد شوية. | Could not reach the website service. Try again in a moment. |
| `sites.err_session` | الجلسة خلصت. الدخول من جديد مطلوب. | The session ended. Sign in again. |
| `sites.address_title` | عنوان الموقع | Website address |
| `sites.copy_address` | نسخ العنوان | Copy address |
| `sites.open_site` | فتح الموقع | Open website |
| `sites.copied` | اتنسخ العنوان | Address copied |
| `sites.state_draft` | مسودة | Draft |
| `sites.state_live` | منشور | Live |
| `sites.state_taken_down` | موقوف | Taken down |
| `sites.form_closed_cap` | الاستمارة مقفولة: وصلت للحد الشهري | Form closed: monthly limit reached |
| `sites.form_closed_admin` | الاستمارة مقفولة من فريق التطبيق | Form closed by the Synapse team |
| `sites.not_published` | لسه مفيش حاجة منشورة. المعاينة ثم النشر. | Nothing is published yet. Preview, then publish. |
| `sites.behind_draft` | في تغييرات لسه ما اتنشرتش. | Changes not published yet. |
| `sites.behind_data` | بيانات العيادة اتغيّرت (دكاترة أو خدمات أو مواعيد). النشر بيحدّث الموقع. | The clinic's data changed (doctors, services, hours). Publish to update the website. |
| `sites.lang_title` | اللغات | Languages |
| `sites.lang_help` | الموقع بيفتح باللغة الأساسية. الضغط على لغة بيضيفها أو بيشيلها. | The website opens in the default language. Tap a language to add or remove it. |
| `sites.lang_default` | {} (الأساسية) | {} (default) |
| `sites.lang_saved` | اتحفظت اللغات. النشر بيظهرها. | Languages saved. Publish to show them. |
| `sites.preview` | معاينة | Preview |
| `sites.publish` | نشر | Publish |
| `sites.preview_opened` | اتفتحت المعاينة في المتصفح | Preview opened in the browser |
| `sites.browser_failed` | مقدرناش نفتح المتصفح. | Could not open the browser. |
| `sites.published` | اتنشر كنسخة {} | Published as version {} |
| `sites.versions_title` | النسخ | Versions |
| `sites.version_row` | نسخة {} | Version {} |
| `sites.version_live` | المنشورة دلوقتي | Live now |
| `sites.version_by` | {} · بواسطة {} | {} · by {} |
| `sites.rollback` | الرجوع للنسخة دي | Go back to this version |
| `sites.rolled_back` | رجعنا لنسخة {} | Back to version {} |
| `sites.no_versions` | لسه مفيش نسخ. | No versions yet. |
| `sites.switch_template` | تغيير التصميم | Change design |
| `sites.switch_body` | صفحات المسودة بتتبدّل بصفحات التصميم. النسخ المنشورة بتفضل زي ما هي. | The draft pages are replaced by the design's pages. Published versions stay as they are. |
| `sites.switched` | اتغيّر التصميم. النشر بيظهره. | Design changed. Publish to show it. |
| `sites.numbers_title` | آخر 30 يوم | Last 30 days |
| `sites.num_visits` | الزيارات | Visits |
| `sites.num_requests` | الطلبات | Requests |
| `sites.num_leads` | ليد جديد | New leads |
| `sites.unpublish` | وقف النشر | Unpublish |
| `sites.unpublish_title` | توقف الموقع عن الظهور؟ | Take the website offline? |
| `sites.unpublish_body` | خلال دقيقة الزوار هيشوفوا صفحة "غير متاح" والاستمارة هتبطّل تستقبل طلبات. النسخ بتفضل محفوظة: انشر أو ارجع لنسخة عشان الموقع يرجع. | Within a minute visitors see a "not available" page and the form stops taking requests. Your versions stay: publish or go back to a version to bring the website back. |
| `sites.unpublished` | الموقع وقف عن الظهور | The website is offline |
| `sites.num_form_opens` | فتح الاستمارة | Form opens |
| `sites.cap_title` | طلبات الشهر ده | Requests this month |
| `sites.cap_of` | {} من {} | {} of {} |
| `sites.cap_none` | مفيش حد شهري | No monthly limit |
| `sites.cap_help` | لما الطلبات توصل للحد الشهري الاستمارة بتتقفل لحد الشهر الجاي، والزوار بيتطلب منهم يتصلوا أو يكتبوا على واتساب. فريق Synapse يقدر يرفع الحد. | When the monthly limit is reached the form closes until next month and visitors are asked to call or write on WhatsApp. The Synapse team can raise the limit. |
| `web.reload` | حمّل الصفحة تاني | Reload |
| `web.open_in_browser` | افتح في المتصفح | Open in browser |
| `web.width_label` | عرض الصفحة | Page width |
| `web.width_desktop` | كمبيوتر | Desktop |
| `web.width_tablet` | تابلت | Tablet |
| `web.width_phone` | موبايل | Phone |
| `web.unavailable_title` | الصفحة دي بتتفتح في المتصفح هنا | This page opens in your browser here |
| `web.load_failed_title` | الصفحة ماتفتحتش | This page did not load |
| `web.load_failed_body` | اتأكد من النت وبعدين حمّل الصفحة تاني. | Check the internet, then reload. |
| `web.runtime_missing` | ويندوز محتاج Microsoft Edge WebView2 علشان يفتح الصفحات جوه البرنامج. تقدر تفتح الصفحة في المتصفح بدل كده. | Windows needs Microsoft Edge WebView2 to show pages inside the app. You can open the page in the browser instead. |
| `web.browser_failed` | معرفناش نفتح المتصفح. | Could not open the browser. |
| `sites.problems_title` | اللي لازم يتصلّح | What to fix |
| `sites.problems_more` | …و{} كمان | …and {} more |
| `sites.problem_page` | صفحة {} | Page {} |
| `sites.problem_section` | قسم {} | Section {} |
| `sites.problem_language` | لغة {} | Language {} |
| `sites.problem_site` | الموقع | Website |
| `sites.problem_theme` | التصميم | Design |
| `sites.problem_settings` | الإعدادات | Settings |
| `sites.problem_pages` | الصفحات | Pages |
| `sites.problem_unknown` | مش مقبول ({}) | Not accepted ({}) |
| `sites.problem.unknown_field` | الخانة دي مش مسموحة هنا. | This field is not allowed here. |
| `sites.problem.not_text_map` | لازم النص يتكتب لكل لغة. | The text must be given for each language. |
| `sites.problem.unknown_language` | اللغة دي مش متاحة. | This language is not available. |
| `sites.problem.not_string` | ده لازم يبقى نص. | This must be text. |
| `sites.problem.too_long` | النص طويل أوي. | The text is too long. |
| `sites.problem.bad_character` | في النص حرف مش مسموح، زي سطر جديد في خانة سطر واحد. | The text has a character that is not allowed, such as a line break in a single line. |
| `sites.problem.not_bool` | ده لازم يبقى شغّال أو مقفول. | This must be on or off. |
| `sites.problem.bad_value` | القيمة دي مش من الاختيارات المسموحة. | This value is not one of the allowed choices. |
| `sites.problem.bad_date` | التاريخ مش صح. | The date is not valid. |
| `sites.problem.unknown_consent` | اختيار الموافقة ده مش موجود. | This consent option does not exist. |
| `sites.problem.bad_items` | قايمة العناصر مش صح. | The list of items is not valid. |
| `sites.problem.too_many` | العناصر كتير أوي. | There are too many items. |
| `sites.problem.bad_id` | في عنصر رقمه مش صح. | An item has an id that is not valid. |
| `sites.problem.duplicate_id` | نفس العنصر ظاهر مرتين. | The same item appears twice. |
| `sites.problem.not_list` | ده لازم يبقى قايمة. | This must be a list. |
| `sites.problem.not_object` | الجزء ده من الموقع شكله مش صح. | This part of the website is not in the right form. |
| `sites.problem.unknown_type` | نوع القسم ده مش موجود. | This section type does not exist. |
| `sites.problem.unknown_version` | الجزء ده اتعمل بنسخة مش مدعومة. | This part was made with a version that is not supported. |
| `sites.problem.bad_subdomain` | عنوان الموقع مش صح. | The website address is not valid. |
| `sites.problem.duplicate_language` | نفس اللغة مضافة مرتين. | The same language is added twice. |
| `sites.problem.bad_phone` | رقم التليفون مش صح. | The phone number is not valid. |
| `sites.problem.no_home` | الموقع محتاج صفحة رئيسية واحدة بالظبط. | The website needs exactly one home page. |
| `sites.problem.bad_slug` | عنوان الصفحة مش صح. | The page address is not valid. |
| `sites.problem.duplicate_slug` | صفحتين ليهم نفس العنوان. | Two pages have the same address. |
| `sync.table.contacts` | مريض | Patient |
| `sync.table.appointments` | حجز | Appointment |
| `sync.table.queue_tickets` | دور في الطابور | Queue ticket |
| `sync.table.queue_moves` | نقل في الطابور | Queue move |
| `sync.table.payments` | دفعة | Payment |
| `sync.table.invoices` | فاتورة | Invoice |
| `sync.table.invoice_lines` | بند في فاتورة | Invoice line |
| `sync.table.invoice_voids` | فاتورة ملغية | Cancelled invoice |
| `sync.table.expenses` | مصروف | Expense |
| `sync.table.visits` | زيارة | Visit |
| `sync.table.visit_items` | بند في زيارة | Visit item |
| `sync.table.staff_tasks` | مهمة | Task |
| `sync.table.task_routines` | مهمة متكررة | Task routine |
| `sync.table.reminder_calls` | مكالمة تذكير | Reminder call |
| `sync.table.call_items` | بند مكالمة | Call item |
| `sync.table.money_tasks` | مهمة فلوس | Money task |
| `sync.table.doctors` | دكتور | Doctor |
| `sync.table.doctor_absences` | غياب دكتور | Doctor's absence |
| `sync.table.doctor_day_status` | يوم دكتور | Doctor's day |
| `sync.table.doctor_schedules` | جدول دكتور | Doctor's schedule |
| `sync.table.doctor_periods` | فترة دكتور | Doctor's session |
| `sync.table.doctor_services` | خدمة دكتور | Doctor's service |
| `sync.table.catalog_items` | خدمة أو صنف | Service or item |
| `sync.table.item_prices` | سعر | Price |
| `sync.table.price_changes` | تغيير سعر | Price change |
| `sync.table.cash_accounts` | حساب كاش | Cash account |
| `sync.table.cash_ins` | إيداع كاش | Cash in |
| `sync.table.approvals` | طلب موافقة | Approval request |
| `sync.table.events` | ملاحظة في سجل مريض | Note in a patient's history |
| `sync.table.audit_log` | سجل إجراء | Record of an action |
| `sync.table.contact_flags` | علامة على مريض | Patient mark |
| `sync.table.patient_flags` | علامة على مريض | Patient mark |
| `sync.table.contact_alerts` | تنبيه على مريض | Patient alert |
| `sync.table.tags` | وسم | Tag |
| `sync.table.contact_tags` | وسم على مريض | Tag on a patient |
| `sync.table.conversations` | محادثة | Conversation |
| `sync.table.messages` | رسالة | Message |
| `sync.table.opportunities` | رحلة عميل محتمل | Lead journey |
| `sync.table.channel_consents` | موافقة على الرسايل | Messaging consent |
| `sync.table.consent_changes` | موافقة على الرسايل | Messaging consent |
| `sync.table.contact_merges` | دمج مرضى | Patient merge |
| `sync.table.payment_methods` | طريقة دفع | Payment method |
| `sync.table.payers` | جهة دفع | Payer |
| `sync.table.departments` | قسم | Department |
| `sync.table.other` | سجل | Record |
| `sync.op.put` | اتضاف | Added |
| `sync.op.patch` | اتغيّر | Changed |
| `sync.op.delete` | اتشال | Removed |
| `sync.item_title` | {} · {} | {} · {} |
| `sync.count_times` | ×{} | ×{} |
| `sync.amount_of` | المبلغ {} | Amount {} |
| `sync.on_date` | في {} | On {} |
| `sync.last_at` | آخر مرة: {} | Last: {} |
| `sync.by_who` | على إيد {} | By {} |
| `sync.code_line` | الكود: {} | Code: {} |
| `sync.records_count` | {} سجلات مختلفة | {} different records |
| `sync.sheet.kind` | نوع السجل | What kind of record |
| `sync.sheet.which` | أنهي واحد | Which one |
| `sync.sheet.action` | اتعمل فيه إيه | What was done |
| `sync.sheet.times` | اترفض | Refused |
| `sync.sheet.latest` | آخر مرة | Latest |
| `sync.sheet.code` | كود للدعم | Code for support |
| `sync.sheet.next` | تعملي إيه دلوقتي | What to do now |
| `sync.sheet.fields` | اللي كان بيتحفظ | What was being saved |
| `sync.sheet.records` | السجلات اللي في المجموعة دي | The records in this group |
| `sync.sheet.no_fields` | القيم ماتحفظتش للبند القديم ده. | The values were not kept for this older item. |
| `sync.sheet.dismiss` | شيله من القايمة | Dismiss |
| `sync.dismiss` | شيله | Dismiss |
| `sync.toast.dismissed` | اتشال من القايمة. | Notice cleared from this list. |
| `sync.dismiss_all` | امسح الكل | Clear all |
| `sync.clear.title` | تمسح كل الإشعارات؟ | Clear all notices? |
| `sync.clear.body` | ده هيشيل {} إشعار من القايمة دي، على الجهاز ده بس. مفيش حاجة هتتبعت للعيادة ومفيش حاجة هتتغير عندها. التعديلات دي مش هتتطبّق. | This clears {} notices from this list, on this PC only. Nothing is sent to the clinic and nothing at the clinic changes. These changes will not be applied. |
| `sync.clear.confirm` | امسح الكل | Clear all |
| `sync.toast.cleared_all` | كل الإشعارات اتمسحت. | All notices cleared. |
| `sync.sheet.group_retried` | اتبعتوا تاني: {} من {} اتقبلوا. | Sent again: {} of {} were accepted. |
| `sync.code.not_found` | السجل اللي التعديل ده عليه مش موجود عند العيادة. | The record this change is about is not at the clinic. |
| `sync.code.invalid_input` | العيادة مقبلتش قيمة في التعديل ده. | The clinic did not accept a value in this change. |
| `sync.code.bad_row` | التعديل مش بالشكل اللي العيادة مستنياه. | The change is not in the form the clinic expects. |
| `sync.code.invalid_op` | نوع الإجراء ده مش مسموح على السجل ده. | This kind of action is not allowed on this record. |
| `sync.code.actor_mismatch` | التعديل اتبعت باسم حد غير اللي عمله. | The change was sent under a different person than the one who made it. |
| `sync.code.reason_required` | التعديل ده محتاج سبب والسبب ناقص. | A reason is needed for this change and it was missing. |
| `sync.code.server_only` | السيرفر بتاع العيادة بس هو اللي يعمل التعديل ده. | Only the clinic's server can make this change. |
| `sync.code.not_author` | اللي عمل ده بس هو اللي يقدر يغيّره. | Only the person who made this can change it. |
| `sync.code.device_revoked` | الجهاز ده اتشال من العيادة، فتعديلاته مش بتتقبل. | This PC was removed from the clinic, so its changes are not accepted. |
| `sync.code.stale_decision` | حد تاني قرر في ده قبل كده. | Someone else already decided this. |
| `sync.code.already_decided` | حد تاني قرر في ده قبل كده. | Someone else already decided this. |
| `sync.code.version_conflict` | السجل ده اتغيّر في مكان تاني في الوقت ده. | This record was changed somewhere else in the meantime. |
| `sync.code.delete_not_allowed` | المزامنة مابتمسحش حاجة: المرضى والسجل بيفضلوا. | Nothing is deleted by sync: patients and history stay. |
| `sync.code.insert_only` | النوع ده من السجلات بيتضاف بس ومابيتغيّرش. | This kind of record is only ever added, never changed. |
| `sync.code.42501` | قواعد الصلاحيات في العيادة مش بتسمح للحساب ده يحفظ ده. | The clinic's permission rules do not let this account save this. |
| `sync.code.23505` | السجل ده موجود عند العيادة قبل كده. | This record already exists at the clinic. |
| `sync.code.23503` | بيشاور على سجل مش موجود عند العيادة. | It points to a record that is not at the clinic. |
| `sync.code.23502` | في قيمة مطلوبة ناقصة. | A required value is missing. |
| `sync.code.23514` | العيادة مقبلتش قيمة في التعديل ده. | The clinic did not accept a value in this change. |
| `sync.code.clock_off` | الوقت على الجهاز ده غلط، فالعيادة مقبلتش وقت التعديل. | The time on this PC is off, so the clinic did not accept the time of this change. |
| `sync.code.other` | العيادة رفضت ده من غير ما تقول ليه. | The clinic refused this without saying why. |
| `sync.next.permission` | اطلبي من صاحب العيادة يدّي الدور ده الصلاحية وجرّبي تاني. لو التعديل مش لازم، شيليه. | Ask the clinic owner to give this role the permission, then try again. If the change is not needed, dismiss it. |
| `sync.next.signin` | اطلبي من اللي عمل التعديل يسجّل دخول على الجهاز ده. التعديل هيتبعت لوحده. | Ask the person who made it to sign in on this PC. The change then goes by itself. |
| `sync.next.account` | اطلبي من صاحب العيادة يفتح الحساب تاني، أو شيلي ده لو مش لازم. | Ask the clinic owner to turn the account on again, or dismiss this if it is not needed. |
| `sync.next.elsewhere` | افتحي السجل وبصّي هو عامل إزاي دلوقتي. لو التعديل لسه لازم، اعمليه تاني وبعدين شيلي ده. | Open the record and look at how it is now. If the change is still needed, make it again, then dismiss this. |
| `sync.next.value` | افتحي السجل وصحّحي القيمة واحفظي تاني. وبعدين شيلي ده. | Open the record, correct the value and save again. Then dismiss this. |
| `sync.next.device` | الجهاز ده اتشال من العيادة. اطلبي من صاحب العيادة يسجّله تاني وبعدين اعملي الشغل تاني. | This PC was removed from the clinic. Ask the clinic owner to register it again, then redo the work. |
| `sync.next.clock` | ظبّطي التاريخ والوقت على الجهاز ده وجرّبي تاني. | Set the right date and time on this PC, then try again. |
| `sync.next.generic` | جرّبي تاني. لو لسه بيفشل، ابعتي الكود للدعم، أو شيلي ده لو التعديل مش لازم. | Try again. If it keeps failing, give the code to support, or dismiss this if the change is not needed. |
| `online_booking.title` | الحجز أونلاين | Online booking |
| `online_booking.intro` | المرضى بيحجزوا إزاي من موقعك. اختاري طريقة، وبعدين غيّري أي تفصيلة تحت. | How patients book from your website. Pick one way, then change any detail below. |
| `online_booking.read_only` | تقدري تشوفيها بس. تغييرها محتاج صلاحية «تغيير الحجز أونلاين». | You can see these. Changing them needs «Change online booking». |
| `online_booking.now` | دلوقتي: {} | Now: {} |
| `online_booking.own_mix` | اختيارات خاصة | Your own mix |
| `online_booking.patient_sees` | المريض بيشوف: {} | Patient sees: {} |
| `online_booking.preset.request.name` | اطلب حجز وهنكلمك | Ask, we call you |
| `online_booking.preset.request.desc` | بيختار يوم ويسيب رقمه، والاستقبال يأكد. | Picks a day and leaves a phone; reception confirms. |
| `online_booking.preset.request.sees` | يوم ورقم موبايل | A day and a phone number |
| `online_booking.preset.exact_time.name` | احجز ميعادك | Book your time |
| `online_booking.preset.exact_time.desc` | بيختار ميعاد فاضي ويتحجز على طول. | Picks a free time; booked at once. |
| `online_booking.preset.exact_time.sees` | المواعيد الفاضية في كل يوم | Free times of each day |
| `online_booking.preset.queue.name` | احجز دورك | Book your turn |
| `online_booking.preset.queue.desc` | بيختار يوم وفترة، وياخد رقم ووقت تقريبي. | Picks a day and a period; gets a number and a rough time. |
| `online_booking.preset.queue.sees` | الفترات اللي فيها أماكن | Periods with free places |
| `online_booking.preset.day.name` | احجز يوم بس | Book a day only |
| `online_booking.preset.day.desc` | بيختار يوم، وييجي في مواعيد الشغل. | Picks a day; comes during working hours. |
| `online_booking.preset.day.sees` | الأيام اللي فيها أماكن | Days with free places |
| `online_booking.preset.walk_in.name` | بالدور من غير حجز | Walk in, no booking |
| `online_booking.preset.walk_in.desc` | مفيش حجز، ييجي على طول. | Nothing to book; just come. |
| `online_booking.preset.walk_in.sees` | المواعيد وزرار واتساب | Hours and the WhatsApp button |
| `online_booking.misfit.title` | مش مناسبة للدكتور ده | Does not fit this doctor |
| `online_booking.misfit.no_times` | الدكتور ده بيحجز بالفترة، من غير مواعيد بالساعة. | This doctor books by period, without clock times. |
| `online_booking.misfit.needs_time` | الدكتور ده بيحجز بميعاد بالساعة. | This doctor books by clock time. |
| `online_booking.misfit.walk_in` | الدكتور ده بالدور بس، من غير حجز. | This doctor takes walk-ins only. |
| `online_booking.misfit.pick` | الطرق المناسبة: | Ways that fit: |
| `online_booking.misfit.fallback` | الموقع هيستخدم «{}» للدكتور ده بدالها. | The website uses «{}» for this doctor instead. |
| `online_booking.misfit.some` | مش مناسبة لـ {} دكاترة | Does not fit {} doctors |
| `online_booking.misfit.list` | الدكاترة دول بيحجزوا بطريقة تانية، والموقع هيستخدم المناسب لكل واحد: | These doctors book another way; the website uses what fits each one: |
| `online_booking.apply` | طبّقي | Apply |
| `online_booking.saved` | اتحفظ الحجز أونلاين | Online booking saved |
| `online_booking.group.way` | بيحجزوا إزاي | How they book |
| `online_booking.group.places` | الأماكن والأيام | Places and days |
| `online_booking.group.holds` | الطلبات | Requests |
| `online_booking.group.other` | حاجات تانية | Other |
| `booking_policy.key.online_mode` | الحجز من الموقع | Booking from the website |
| `booking_policy.info.online_mode` | مقفول: الموقع مش بياخد حجز. طلب: الاستقبال بيأكد كل واحد. على طول: الحجز بيتعمل فورًا. | Off: the website takes no bookings. Request: reception confirms each one. At once: booked right away. |
| `booking_policy.key.online_pick` | المريض بيختار إيه | What the patient picks |
| `booking_policy.info.online_pick` | اللي المريض بيختاره على الموقع قبل ما يبعت. | What the patient chooses on the website before sending. |
| `booking_policy.key.online_cap` | أماكن الأونلاين في الميعاد أو الفترة | Online places per slot or period |
| `booking_policy.info.online_cap` | أقصى عدد حجوزات أونلاين في الميعاد أو الفترة. من غير حد: النسبة اللي تحت هي اللي بتحدد. | Most online bookings in one slot or period. No limit: the share below decides. |
| `booking_policy.key.online_share_pct` | نسبة الأماكن للأونلاين (%) | Share open online (%) |
| `booking_policy.info.online_share_pct` | الباقي بيفضل للحجز بالتليفون ومن الاستقبال. | The rest stays for phone and desk bookings. |
| `booking_policy.key.online_confirm` | التأكيد | Confirmation |
| `booking_policy.info.online_confirm` | كود واتساب: المريض بيكتب كود بيوصله على واتساب قبل ما الحجز يتسجل. مقفول لحد ما تفتحيه. | WhatsApp code: the patient types a code sent by WhatsApp before the booking counts. Off until you turn it on. |
| `booking_policy.key.online_ahead_days` | أقصى مدة للحجز قدّام (أيام) | How far ahead (days) |
| `booking_policy.info.online_ahead_days` | آخر يوم المريض يقدر يحجزه أونلاين. | The furthest day a patient can book online. |
| `booking_policy.key.online_min_notice_min` | أقل وقت قبل الميعاد (دقايق) | Minimum notice (minutes) |
| `booking_policy.info.online_min_notice_min` | مفيش حجز أونلاين أقرب من كده للميعاد. | No online booking closer than this to the time. |
| `booking_policy.key.online_who` | مين يقدر يحجز | Who can book |
| `booking_policy.info.online_who` | أي حد تاني بيبعت طلب بدل الحجز. | Anyone else sends a request instead. |
| `booking_policy.key.online_show_prices` | إظهار الأسعار | Show prices |
| `booking_policy.info.online_show_prices` | بيظهر سعر كل خدمة على الموقع. | Shows each service's price on the website. |
| `booking_policy.key.online_request_hold` | الطلب يحجز مكان | A request holds a place |
| `booking_policy.info.online_request_hold` | المكان بيفضل محجوز لحد ما الاستقبال يأكد أو يرفض، أو الوقت يخلص. | The place stays taken until reception confirms or declines, or the time runs out. |
| `booking_policy.key.online_hold_counts` | المكان المحجوز بيتحسب | A held place counts |
| `booking_policy.info.online_hold_counts` | مكان حقيقي: محدش ياخده. من نصيب الأونلاين: الاستقبال لسه يقدر يحجزه. برّه العدد: مش بياخد مكان. | Real place: nobody else takes it. Online share: the desk may still fill it. Outside: it takes no place. |
| `booking_policy.key.online_hold_max` | أقصى أماكن محجوزة بطلبات | Most held places |
| `booking_policy.info.online_hold_max` | في الفترة لو الدكتور شغال بفترات، وإلا في اليوم. الطلبات الزيادة بتوصل برضه من غير ما تحجز مكان. | Per period where the doctor works in periods, else per day. More requests still arrive, without holding. |
| `booking_policy.key.online_hold_expire_min` | الحجز المؤقت بيخلص بعد (دقايق) | A held place ends after (minutes) |
| `booking_policy.info.online_hold_expire_min` | لو محدش أكّد قبلها، المكان بيفضى والاستقبال بياخد مهمة يكلّم المريض. | If nobody confirms by then, the place is freed and reception gets a call-back task. |
| `booking_policy.key.online_no_show_limit` | مرات الغياب قبل ما يبقى طلب بس | No-shows before request only |
| `booking_policy.info.online_no_show_limit` | الرقم اللي غاب العدد ده في 90 يوم يقدر يبعت طلب بس. 0 = مقفول. | A phone with this many no-shows in 90 days can only send a request. 0 = off. |
| `booking_policy.desc.online` | بيستخدمه الحجز على موقعك. | Used by the booking on your website. |
| `booking_policy.online_mode.off` | مقفول | Off |
| `booking_policy.online_mode.request` | طلب | Request |
| `booking_policy.online_mode.instant` | على طول | At once |
| `booking_policy.online_pick.day` | يوم | A day |
| `booking_policy.online_pick.day_period` | يوم وفترة | Day and period |
| `booking_policy.online_pick.exact_time` | ميعاد بالظبط | Exact time |
| `booking_policy.online_pick.queue_number` | رقم في الدور | Queue number |
| `booking_policy.online_confirm.reception` | من الاستقبال | By reception |
| `booking_policy.online_confirm.instant` | على طول | At once |
| `booking_policy.online_confirm.wa_code` | كود واتساب | WhatsApp code |
| `booking_policy.online_who.all` | الكل | Everyone |
| `booking_policy.online_who.new` | مرضى جداد | New patients |
| `booking_policy.online_who.existing` | مرضانا | Our patients |
| `booking_policy.online_hold_counts.capacity` | مكان حقيقي | As a real place |
| `booking_policy.online_hold_counts.online_share` | من نصيب الأونلاين | From the online share |
| `booking_policy.online_hold_counts.outside` | برّه العدد | Outside the count |
| `permissions.booking.online_settings.title` | تغيير الحجز أونلاين | Change online booking |
| `permissions.booking.online_settings.hint` | اختيار المرضى بيحجزوا إزاي من الموقع: الطريقة والأماكن والطلبات. | Choose how patients book from the website: the way, places and requests. |
| `desk.web_request.held` | ماسك مكان: {} | Holds a place: {} |
| `desk.web_request.confirm` | تأكيد | Confirm |
| `booking.status.requested` | طلب من الموقع · مستني تأكيد | Website request · waiting to confirm |
| `booking.request.not_held` | الطلب ده اتردّ عليه خلاص. حدّث الصفحة وبص تاني. | This request was already answered. Refresh and look again. |
| `booking.request.confirmed` | الطلب اتأكد وبقى حجز | Request confirmed: it is a booking now |
| `booking.request.declined` | الطلب اترفض والمكان فضي | Request declined: the place is free |
| `booking.story.requested` | طلب من الموقع | Website request |
| `booking.story.request_confirmed` | الطلب اتأكد | Request confirmed |
| `booking.story.request_declined` | الطلب اترفض | Request declined |
| `booking.story.request_expired` | الطلب انتهى | Request expired |
| `patients.timeline.t_requested` | طلب من الموقع | Website request |
| `patients.timeline.t_request_declined` | الطلب اترفض | Request declined |
| `patients.timeline.t_request_expired` | الطلب انتهى | Request expired |
| `sites.edit_site` | تعديل الموقع | Edit website |
| `sites.editor_title` | محرر الموقع | Website editor |
| `sites.err_limited` | محاولات كتير. استنى كام دقيقة وجرب تاني. | Too many tries. Wait a few minutes, then try again. |
| `sites.editor_in_browser` | المحرر اتفتح في المتصفح. النشر بيتم من البرنامج ده لما تخلص. | The editor opened in your browser. Publish from this app when you finish. |
| `sites.editor_no_view` | الجهاز ده مش بيعرض المحرر هنا. افتحه في المتصفح، والنشر بيتم من البرنامج. | This PC can't show the editor here. Open it in your browser; publishing is done from this app. |
| `sites.editor_leave_title` | تخرج من غير حفظ؟ | Leave without saving? |
| `sites.editor_leave_body` | آخر تعديل ممكن ما يتحفظش. | The last change may not be saved. |
| `sites.editor_leave` | اخرج | Leave |
| `sites.editor_stay` | خليك | Stay |
| `booking.source.website` | من الموقع | From the website |
| `guide.hints.att_doctor_arrival` | قولي لو الدكتور وصل، عشان اليوم يبدأ في ميعاده. | Say whether the doctor has come, so the day starts on time. |
| `guide.hints.att_web_request` | حد طلب ميعاد من الموقع. احجزيله أو اعتذري. | Someone asked for a time on the website. Book them in, or decline. |
| `guide.hints.att_confirm_today` | حجز النهارده لسه ما اتأكدش، والمكالمة بتقلل الغياب. | Today's booking is not confirmed yet; a call cuts no-shows. |
| `sites.tab_site` | الموقع | Website |
| `sites.tab_report` | النتايج | Results |
| `sites.tab_qr` | أكواد QR | QR codes |
| `sites.tab_tracking` | التتبّع | Tracking |
| `sites.rep_title` | الصفحة كسّبتك كام | What the page earned you |
| `sites.rep_intro` | الناس اللي وصلت للموقع، وجِه منهم إيه. | People who reached the website, and what came of them. |
| `sites.rep_failed` | مقدرناش نحمّل النتايج. | The results could not be loaded. |
| `sites.range_this_month` | الشهر ده | This month |
| `sites.range_last_month` | الشهر اللي فات | Last month |
| `sites.range_90` | آخر 90 يوم | Last 90 days |
| `sites.range_custom` | تواريخ تانية | Other dates |
| `sites.range_from` | من | From |
| `sites.range_to` | إلى | To |
| `sites.range_show` | عرض | Show |
| `sites.range_bad` | البداية لازم تكون قبل النهاية، وفي حدود 400 يوم. | The start must come before the end, within 400 days. |
| `sites.tile_visits` | زيارات | Visits |
| `sites.tile_requests` | طلبات | Requests |
| `sites.tile_booked` | حجوزات | Booked |
| `sites.tile_came` | حضروا | Came |
| `sites.tile_cash` | دفعوا في 90 يوم | Paid within 90 days |
| `sites.tile_help` | كل شخص بيتعدّ مرة واحدة، من أول طلب ليه في التواريخ دي. | Each person is counted once, from their first request in these dates. |
| `sites.rep_funnel` | {} زاروا، {} طلبوا، {} حجزوا، {} حضروا | {} visited, {} asked, {} booked, {} came |
| `sites.still_counting` | لسه بنعدّ: آخر كام يوم بيزيدوا لما الحجوزات والدفع بيوصلوا. | Still counting: the latest days grow as bookings and payments come in. |
| `sites.no_money` | أعمدة الفلوس مخفية: دورك مبيشوفش تقارير الفلوس. | Money columns are hidden: your role does not see money reports. |
| `sites.pages_title` | حسب الصفحة | By page |
| `sites.sources_title` | حسب المصدر | By source |
| `sites.col_page` | الصفحة | Page |
| `sites.col_source` | المصدر | Source |
| `sites.col_paid` | دفعوا | Paid |
| `sites.col_spend` | المصروف | Spend |
| `sites.col_return` | العائد | Return |
| `sites.kind_qr` | QR | QR |
| `sites.kind_ad` | إعلان | Ad |
| `sites.kind_utm` | وسم لينك | Link tag |
| `sites.kind_none` | مباشر | Direct |
| `sites.direct_name` | زيارات مباشرة من غير مصدر | Direct visits, no source |
| `sites.variant_a` | نسخة A | Version A |
| `sites.variant_b` | نسخة B | Version B |
| `sites.rep_empty_title` | لسه مفيش حاجة تتعدّ | Nothing to count yet |
| `sites.rep_empty_body` | مشاركة لينك الموقع، أو عمل كود QR للاستقبال، أو تشغيل إعلان. وبعدها الزيارات بتظهر هنا. | Share the website link, make a QR code for the reception, or run an ad. Visits show up here. |
| `sites.rep_empty_copy` | نسخ لينك الموقع | Copy the website link |
| `sites.rep_empty_qr` | عمل كود QR | Make a QR code |
| `sites.qr_title` | أكواد QR | QR codes |
| `sites.qr_intro` | كود للبوستر أو الاستقبال. كل مسح بيتعدّ وبيفتح الصفحة المختارة. | A code for a poster or the reception. Each scan is counted and opens the page you pick. |
| `sites.qr_failed` | مقدرناش نحمّل الأكواد. | The codes could not be loaded. |
| `sites.qr_none_title` | لسه مفيش أكواد | No codes yet |
| `sites.qr_none_body` | كود لكل مكان فيه بوستر بيبيّن أنهي واحد شغّال. | One code for each place with a poster shows which one works. |
| `sites.qr_new` | كود جديد | New code |
| `sites.qr_name` | الاسم | Name |
| `sites.qr_name_hint` | بوستر الاستقبال | Reception poster |
| `sites.qr_page` | بيفتح الصفحة دي | Opens this page |
| `sites.qr_no_pages` | مفيش صفحات تتختار لسه. | No pages to pick yet. |
| `sites.qr_create` | عمل الكود | Make code |
| `sites.qr_created` | اتعمل الكود | Code made |
| `sites.qr_scans` | {} مسح، {} في 30 يوم | {} scans, {} in 30 days |
| `sites.qr_retired_chip` | موقوف | Retired |
| `sites.qr_active_chip` | شغّال | Active |
| `sites.qr_show` | عرض وطباعة | Show and print |
| `sites.qr_copy` | نسخ اللينك | Copy link |
| `sites.qr_copied` | اتنسخ اللينك | Link copied |
| `sites.qr_rename` | تغيير الاسم | Rename |
| `sites.qr_renamed` | اتغيّر الاسم | Name changed |
| `sites.qr_retire` | إيقاف | Retire |
| `sites.qr_restore` | تشغيل تاني | Restore |
| `sites.qr_retire_title` | إيقاف الكود ده؟ | Retire this code? |
| `sites.qr_retire_body` | النسخ المطبوعة هتفتح الصفحة الرئيسية ومش هتتعدّ. وممكن يتشغّل تاني في أي وقت. | Printed copies will open the home page and stop counting. It can be restored any time. |
| `sites.qr_restore_title` | تشغيل الكود ده تاني؟ | Restore this code? |
| `sites.qr_restore_body` | المسح هيفتح صفحته تاني وهيتعدّ. | Scans open its page again and are counted. |
| `sites.qr_retired` | اتوقّف الكود | Code retired |
| `sites.qr_restored` | اتشغّل الكود تاني | Code restored |
| `sites.qr_view_title` | كود QR | QR code |
| `sites.ab_title` | تجربة نسختين | Try two versions |
| `sites.ab_intro` | نص الزوار بيشوفوا نسخة A ونصهم نسخة B. بعد زيارات كفاية بتعرف أنهي أكتر حجوزات. | Half of the visitors see version A, half see version B. After enough visits you see which one brings more bookings. |
| `sites.ab_try` | تجربة نسخة تانية | Try a second version |
| `sites.ab_tried` | اتعملت نسخة B باسم {}. اختيارها من المحرّر. | Version B was made as page {}. Pick it in the editor. |
| `sites.ab_not_enough` | الزيارات لسه مش كفاية: لحد ما كل نسخة توصل {} زيارة. | Not enough visits yet: wait until each version has {} visits. |
| `sites.ab_win_a` | نسخة A في المقدمة | Version A is ahead |
| `sites.ab_win_b` | نسخة B في المقدمة | Version B is ahead |
| `sites.ab_no_clear` | لسه مفيش فايز واضح | No clear winner yet |
| `sites.ab_basis_bookings` | الحكم بالحجوزات | Judged by bookings |
| `sites.ab_basis_leads` | الحكم بالطلبات | Judged by requests |
| `sites.ab_row` | {} زيارة، {} طلب، {} حجز | {} visits, {} requests, {} bookings |
| `sites.ab_keep_a` | نخلّي A | Keep A |
| `sites.ab_keep_b` | نخلّي B | Keep B |
| `sites.ab_keep_a_title` | نخلّي نسخة A؟ | Keep version A? |
| `sites.ab_keep_b_title` | نخلّي نسخة B؟ | Keep version B? |
| `sites.ab_keep_a_body` | نسخة B بتتحفظ في الأرشيف. ونسخة A بتفضل زي ما هي. | Version B is archived. Version A stays as it is. |
| `sites.ab_keep_b_body` | نسخة A بتتحفظ في الأرشيف ونسخة B بتاخد مكانها. B بتظهر للزوار عند النشر الجاي. | Version A is archived and B takes its place. B goes live at the next publish. |
| `sites.ab_picked_title` | ننشر دلوقتي؟ | Publish now? |
| `sites.ab_picked_body` | الاختيار اتحفظ. الزوار بيشوفوه أول ما الموقع يتنشر. | The choice is saved. Visitors see it once the website is published. |
| `sites.ab_later` | بعدين | Later |
| `sites.ab_picked_toast` | اتحفظ. الزوار هيشوفوه بعد النشر. | Saved. Publish to put it live. |
| `sites.err_variant_exists` | الصفحة دي ليها نسخة تانية بالفعل. | This page already has a second version. |
| `sites.px_title` | بيكسل Meta | Meta Pixel |
| `sites.px_intro` | بيخلّي Meta تشوف الزيارات والطلبات اللي جاية من إعلاناتك. | Lets Meta see visits and requests that come from your ads. |
| `sites.px_label` | رقم البيكسل | Pixel number |
| `sites.px_help` | أرقام بس، من 5 لـ 20 رقم. | Digits only, 5 to 20 of them. |
| `sites.px_bad` | أرقام بس، من 5 لـ 20 رقم. | Digits only, from 5 to 20. |
| `sites.px_save` | حفظ الرقم | Save number |
| `sites.px_clear` | مسح الرقم | Remove number |
| `sites.px_saved` | اتحفظ رقم البيكسل | Pixel number saved |
| `sites.px_cleared` | اتمسح رقم البيكسل | Pixel number removed |
| `sites.px_on` | شغّال: الزيارات والطلبات بتتبعت لـ Meta. | On: visits and requests are sent to Meta. |
| `sites.px_off` | مقفول: {} | Off: {} |
| `sites.px_off_no_pixel` | مفيش رقم محفوظ | no number saved |
| `sites.px_off_not_connected` | حساب الإعلانات مش متوصّل | the ads account is not connected |
| `sites.px_off_sample` | حساب الإعلانات بيعرض بيانات تجريبية | the ads account shows sample data |
| `sites.px_off_ads_off` | الإعلانات مقفولة | ads are switched off |
| `sites.px_off_broken` | في مشكلة في توصيل الإعلانات | the ads connection has a problem |
| `sites.px_off_other` | لسه مش جاهز | not ready yet |
| `sites.px_test` | وضع التجربة: مفيش حاجة بتتبعت فعلًا. | Test mode: nothing is sent for real. |
| `sites.px_risky_title` | صفحات فيها كلمة صحية | Pages with a health word |
| `sites.px_risky_body` | Meta ممكن تقرا الكلمات دي كمعلومة صحية. تغيير الكلمة بيحمي البيكسل. | Meta may read these words as health information. Changing the word keeps the pixel safe. |
| `sites.px_risky_row` | {}: «{}» | {}: “{}” |
| `sites.px_limits` | Meta بتحدّ البيانات الصحية. التطبيق مبيبعتش أبدًا اسم خدمة ولا تشخيص ولا أي حاجة عن مريض، بيبعت بس إن فيه زيارة أو طلب حصل. الأرقام اللي في التطبيق هي الأساس، مش أرقام Meta. | Meta limits health data. The app never sends a service name, a diagnosis or anything about a patient, only that a visit or a request happened. The numbers in this app are the ones to trust, not Meta’s. |
| `sites.track_failed` | مقدرناش نحمّل حالة التتبّع. | The tracking state could not be loaded. |
| `booking_policy.key.online_urgent` | كشف مستعجل النهارده | Urgent visit today |
| `booking_policy.info.online_urgent` | عرض «كشف مستعجل النهارده» على الموقع بسعر أعلى. لازم خدمة من اللي تحت. | Offers «urgent visit today» on the website at a higher fee. It needs a service below. |
| `booking_policy.key.online_urgent_item` | خدمة الكشف المستعجل | Urgent visit service |
| `booking_policy.info.online_urgent_item` | الخدمة اللي سعرها هو سعر المستعجل. من غيرها المستعجل مش بيظهر. | The service whose price is the urgent fee. Without it, urgent is not offered. |
| `booking_policy.key.online_urgent_cap` | عدد المستعجل في اليوم | Urgent visits per day |
| `booking_policy.info.online_urgent_cap` | أقصى عدد مستعجل من الموقع للدكتور في اليوم (1–50). | Most urgent visits taken from the website per doctor in one day (1–50). |
| `booking_policy.key.online_urgent_hours` | ساعات المستعجل | Urgent hours |
| `booking_policy.info.online_urgent_hours` | الساعات اللي المستعجل بيظهر فيها. من غير تحديد: مواعيد الدكتور النهارده. | The hours the urgent visit is offered. Not set: the doctor's periods today. |
| `booking_policy.urgent.item_placeholder` | اختيار الخدمة | Choose a service |
| `booking_policy.urgent.item_none` | لسه مفيش خدمة: المستعجل مش بيظهر | No service yet: urgent is not offered |
| `booking_policy.urgent.hours_all` | مواعيد الدكتور | Doctor's periods |
| `booking_policy.urgent.from` | من | From |
| `booking_policy.urgent.to` | لحد | To |
| `booking_policy.urgent.hours_bad` | «من» لازم تبقى قبل «لحد». | «From» must be before «To». |
| `online_booking.group.urgent` | الكشف المستعجل | Urgent visit |
| `sites.hint_add_booking` | أونلاين متاح لـ {} دكتور، بس الموقع مفيهوش قسم الحجز: ضيفه من المحرّر وانشر | Online booking is on for {} doctors, but the website has no booking section. Add it in the editor, then publish. |
| `sites.hint_booking_no_doctors` | الموقع فيه قسم حجز، بس مفيش دكتور متاح أونلاين: الحجز أونلاين بيتفعّل من الإعدادات › الحجز. | The website has a booking section, but no doctor is offered online. Turn online booking on in Settings › Booking. |
| `sites.hint_open_booking` | إعدادات الحجز | Booking settings |
| `sites.err_consent_missing` | الموقع متنشرش: فيه آراء أو صور قبل وبعد من غير موافقة مسجّلة. | The website was not published: some testimonials or before / after photos have no recorded consent. |
| `sites.consent_title` | دول محتاجين موافقة مسجّلة | These need a recorded consent |
| `sites.consent_fix` | سجّل الموافقة من المحرّر وانشر تاني. | Record the consent in the editor (Consents), then publish again. |
| `sites.consent_page` | صفحة «{}» | Page «{}» |
| `sites.consent_testimonial` | رأي عميل | Testimonial |
| `sites.consent_before_after` | قبل وبعد | Before / after |
| `sites.consent_item` | رقم {} | number {} |
| `sites.consent_gap_missing` | مفيش موافقة مسجّلة | No consent recorded |
| `sites.consent_gap_unknown` | الموافقة المسجّلة مش موجودة | The recorded consent was not found |
| `sites.ai_quota_line` | مساعد الكتابة بالذكاء الاصطناعي: متبقي {} النهارده، واتستخدم {} من {} الشهر ده. | AI writing help: {} left today, {} of {} used this month. |
| `permissions.sites.custom_code.title` | كود مخصص في الموقع | Custom code on the website |
| `permissions.sites.custom_code.hint` | إضافة كتل HTML وCSS وJavaScript في الموقع. للناس اللي بتثقي فيهم بس. | Add HTML, CSS or JavaScript blocks to the website. Give it only to people you trust. |
| `settings.storage.title` | مساحة التخزين | Storage |
| `settings.storage.help` | صور الموقع وصور الفواتير وملفات الهوية كلها بتاخد من مساحة واحدة للعيادة. | Website pictures, bill photos and brand files all use one space for the clinic. |
| `settings.storage.of` | {} من {} | {} of {} |
| `settings.storage.mb` | {} ميجا | {} MB |
| `settings.storage.site_media` | صور الموقع | Website pictures |
| `settings.storage.bill_photos` | صور الفواتير | Bill photos |
| `settings.storage.brand` | ملفات الهوية (اللوجو) | Brand files |
| `settings.storage.other` | ملفات تانية | Other files |
| `settings.storage.warn` | المساحة قربت تخلص ({}٪). امسحي الصور القديمة اللي مش محتاجاها. | Storage is almost full ({}%). Delete old pictures you no longer need. |
| `settings.storage.full` | المساحة اتملت. مش هينفع ترفعي صور جديدة لحد ما تمسحي صور قديمة أو تكلمي الدعم. | Storage is full. New pictures cannot go up until you delete old ones or contact support. |
| `settings.storage.failed` | مقدرناش نقرا المساحة دلوقتي. | Could not read the storage right now. |
| `settings.storage.retry` | جرّبي تاني | Try again |
| `expenses.photo.quota` | مساحة العيادة {} ميجا اتملت: امسحي صور قديمة أو كلّمي الدعم. المصروف نفسه اتحفظ. | The clinic's {} MB of space is full: delete old pictures or contact support. The expense itself is saved. |
| `sites.editor_rollback_title` | ترجّع الموقع للنسخة {}؟ | Go back to version {}? |
| `sites.editor_rollback_body` | الموقع المنشور هيرجع للنسخة {}. النسخ الأحدث هتفضل في السجل. | The live website goes back to version {}. The newer versions stay in the history. |
| `sites.editor_rollback_confirm` | رجّع | Go back |
| `web.pick_too_large` | الملفات اللي أكبر من ٢٥ ميجا مينفعش تتضاف هنا. | Files over 25 MB cannot be added here. |
| `web.pick_failed` | مقدرناش نفتح الملفات من الجهاز. جرّب تاني. | Could not open the files on this device. Try again. |
| `web.pick_skipped` | فيه ملفات اتسابت: أكبر من ٢٥ ميجا أو نوعها مش مقبول في الصفحة دي. | Some files were left out: over 25 MB or a type this page does not take. |
| `permissions.billing.issue.title` | تطلع فواتير | Issue invoices |
| `permissions.billing.issue.hint` | إصدار فاتورة الزيارة وتسجيل الخدمات اللي عليها، من غير ملاحظات أو تشخيص. الدكاترة ومساعدين الغرفة مش معاهم الصلاحية دي إلا لو المالك فعّلها. | Issue a visit's invoice and record the services charged on it, without notes or diagnoses. Doctors and room assistants do not have it unless the owner turns it on. |
| `billing.review.reject` | ارفضي | Reject |
| `billing.review.held_note` | متعلّقة: مش محسوبة في أي إجمالي لحد ما تتقبل. | On hold: not counted in any total until it is approved. |
| `billing.review.own_operation` | العملية دي بتاعتك، فحد تاني هو اللي يبتّ فيها. | This entry is yours, so someone else decides it. |
| `billing.review.hold_pending` | ابتّي في العملية المتعلّقة الأول. | Decide the entry on hold first. |
| `billing.review.depends_on_held` | اقبلي العملية اللي دي تابعة لها الأول. | Approve the entry this one belongs to first. |
| `billing.review.release_failed` | العملية دي مينفعش تتضاف زي ما هي. ارفضيها بسبب. | This entry cannot be added as it is. Reject it with a reason. |
| `billing.record.done_services` | الخدمات اللي اتعملت | Services done |
| `billing.record.no_invoice` | فاتورة الخدمات دي بتطلع من الاستقبال. | The invoice for these services is issued at reception. |
| `money_settings.roles.perm_issue` | إصدار الفواتير | Issue invoices |
| `money_settings.info.perm_issue` | بتسمح للدور ده يطلّع فاتورة الزيارة ويسجّل الخدمات اللي عليها. الدكاترة ومساعدين الغرفة مش معاهم الصلاحية دي إلا لو فعّلتيها هنا. | Lets this role issue a visit's invoice and record the services charged on it. Doctors and room assistants do not have it unless you turn it on here. |
| `money_settings.desc.perm_issue` | إصدار فاتورة خدمات الزيارة. | Issuing the invoice for the visit's services. |
| `app_gate.lock.version.title` | هذا الإصدار لم يعد مدعومًا | This version is no longer supported |
| `app_gate.lock.version.body` | للمتابعة يحتاج SYNAPSE إلى الإصدار الجديد. العمل المسجّل على هذا الجهاز محفوظ. | To keep working, SYNAPSE needs the new version. Your work on this PC is safe. |
| `app_gate.lock.version.current` | الإصدار الحالي: {} | This version: {} |
| `app_gate.lock.version.required` | المطلوب: {} أو أحدث | Required: {} or newer |
| `app_gate.lock.offline.title` | يلزم الاتصال بالإنترنت للمتابعة | Connect to the internet to continue |
| `app_gate.lock.offline.body` | لم يتصل هذا الجهاز بالخادم خلال المدة المسموح بها. يلزم توصيله بالإنترنت ثم الضغط على «إعادة المحاولة». | This PC has been offline for longer than allowed. Connect it to the internet, then press Try again. |
| `app_gate.lock.clock.title` | تم تغيير تاريخ ووقت هذا الجهاز | The date and time of this PC were changed |
| `app_gate.lock.clock.body` | يلزم الاتصال بالإنترنت ليتحقق SYNAPSE من الوقت، ثم الضغط على «إعادة المحاولة». | Connect to the internet so SYNAPSE can check the time, then press Try again. |
| `app_gate.lock.no_lease.body` | يحتاج SYNAPSE إلى الاتصال بالخادم مرة واحدة على هذا الجهاز. يلزم توصيله بالإنترنت ثم الضغط على «إعادة المحاولة». | SYNAPSE needs to reach its server once on this PC. Connect it to the internet, then press Try again. |
| `app_gate.action.update_now` | التحديث الآن | Update now |
| `app_gate.action.download_site` | التنزيل من الموقع | Download from the website |
| `app_gate.action.try_again` | إعادة المحاولة | Try again |
| `app_gate.action.try_connect` | محاولة الاتصال | Try to connect |
| `app_gate.action.update` | تحديث | Update |
| `app_gate.action.later` | لاحقًا | Later |
| `app_gate.pending.version` | {} تغيير على هذا الجهاز لم يُرفع بعد، وهي محفوظة وستُرفع بعد التحديث. | {} changes made on this PC are not uploaded yet. They are kept safe and will upload after the update. |
| `app_gate.pending.offline` | {} تغيير على هذا الجهاز لم يُرفع بعد، وهي محفوظة وستُرفع عند الاتصال. | {} changes made on this PC are not uploaded yet. They are kept safe and will upload when it connects. |
| `app_gate.pending.none` | كل ما سُجّل على هذا الجهاز محفوظ. | Everything entered on this PC is saved. |
| `app_gate.check.checking` | جارٍ الاتصال… | Connecting… |
| `app_gate.check.failed` | تعذّر الاتصال. يلزم التأكد من الإنترنت ثم إعادة المحاولة. | Could not connect. Check the internet and try again. |
| `app_gate.support.title` | للمساعدة: دعم SYNAPSE | Need help? SYNAPSE support |
| `app_gate.support.call` | اتصال | Call |
| `app_gate.support.whatsapp` | واتساب | WhatsApp |
| `app_gate.support.email` | بريد إلكتروني | Email |
| `app_gate.notice.update` | الإصدار {} من SYNAPSE متاح (على هذا الجهاز {}). | SYNAPSE {} is available (this PC has {}). |
| `app_gate.notice.offline` | يلزم اتصال هذا الجهاز بالإنترنت خلال {} يوم، وإلا سيتوقف SYNAPSE حتى يتصل. | Connect this PC to the internet within {} days, or SYNAPSE will lock until it connects. |
| `app_gate.notice.red` | سيتوقف SYNAPSE في {} ما لم يتصل هذا الجهاز بالإنترنت. | SYNAPSE will lock on {} unless this PC connects to the internet. |
| `app_gate.notice.upcoming` | بدءًا من {} سيتوقف هذا الإصدار ({}). يلزم التحديث إلى {} أو أحدث قبل ذلك. | From {}, this version ({}) will stop working. Update to {} or newer before then. |
| `app_gate.update.downloading` | جارٍ تنزيل التحديث… {}% | Downloading the update… {}% |
| `app_gate.update.verifying` | جارٍ فحص الملف المنزَّل… | Checking the download… |
| `app_gate.update.starting` | جارٍ تشغيل برنامج التثبيت. سيُغلق SYNAPSE الآن. | Starting the installer. SYNAPSE will close now. |
| `app_gate.update.failed` | تعذّر تثبيت التحديث من هنا. يمكن التنزيل من الموقع. | The update could not be installed here. Use Download from the website. |
| `app_gate.update.mismatch` | الملف المنزَّل لا يطابق الملف المنشور فحُذف. يمكن إعادة المحاولة أو التنزيل من الموقع. | The download did not match the published file and was deleted. Try again, or use Download from the website. |
| `app_gate.update.opened` | صفحة التنزيل مفتوحة في المتصفح. | The download page is open in your browser. |
| `app_gate.errors.lease` | تعذّر التحقق من هذا الجهاز. يمكن التواصل مع الدعم. | This PC could not be checked. Contact support. |
| `app_gate.lock.install.title` | يلزم تثبيت SYNAPSE من {} | Install SYNAPSE from {} |
| `app_gate.lock.install.body` | لم تُثبَّت هذه النسخة من SYNAPSE من {}. للمتابعة على هذا الجهاز يلزم تثبيتها من هناك. | This copy of SYNAPSE was not installed from {}. To keep working on this device, install it from there. |
| `app_gate.action.open_store` | فتح {} | Open {} |
| `app_gate.pending.install` | {} تغيير على هذه النسخة لم يُرفع بعد. يلزم الإبقاء عليها والتواصل مع الدعم قبل حذفها حتى لا يضيع شيء. | {} changes made on this copy are not uploaded yet. Keep it installed and contact support before removing it, so nothing is lost. |
| `adcash.manage.insights.title` | الأرقام بتقول إيه | What the numbers say |
| `adcash.manage.insights.help` | قراءة بسيطة للمدة دي، محسوبة على الجهاز ده من نفس أرقام الجدول اللي تحت. من غير ذكاء اصطناعي ومن غير تكلفة. | A plain reading of this period, worked out on this PC from the same numbers as the table below. No AI is used and it costs nothing. |
| `adcash.manage.insights.cost_per_came` | تكلفة المريض اللي حضر | Cost of a patient who came |
| `adcash.manage.insights.cost_per_came_help` | صرف الإعلانات مقسوم على الناس اللي جت من الإعلانات وحضرت العيادة فعلًا. الشرطة معناها إن لسه محدش حضر، أو الصرف ملوش سعر صرف. | Ad spend divided by the people from ads who actually arrived at the clinic. A dash means nobody from ads has arrived yet, or the spend has no exchange rate. |
| `adcash.manage.insights.leak_title` | الناس وقعت فين | Where people were lost |
| `adcash.manage.insights.leak_help` | من الناس الجديدة اللي جت من الإعلانات في المدة دي: مين محجزش، مين حجز ومجاش، ومين حضر ولسه مدفعش. | Of the new people who came from ads in this period: who never booked, who booked and did not come, and who came and has not paid yet. |
| `adcash.manage.insights.leak_not_booked` | {} من {} عميل محتمل محجزوش | {} of {} leads did not book |
| `adcash.manage.insights.leak_no_show` | {} حجزوا ومجوش | {} booked and did not come |
| `adcash.manage.insights.leak_not_paid` | {} حضروا ولسه مدفعوش | {} came and have not paid yet |
| `adcash.manage.insights.best_ad` | أحسن إعلان: {} (رجّع {}) | Best ad: {} (returned {}) |
| `adcash.manage.insights.worst_ad` | أضعف إعلان: {} (رجّع {}) | Weakest ad: {} (returned {}) |
| `adcash.manage.advice.title` | المطلوب إيه | What to do |
| `adcash.manage.advice.pause_no_leads` | «{}» صرفت {} ومجابتش حد. الأفضل إيقافها. | “{}” spent {} and brought no one. Pause it. |
| `adcash.manage.advice.pause_losing` | «{}» صرفت {} ورجّعت {} لكل 1 اتصرف. الأفضل إيقافها أو تغيير الإعلان. | “{}” spent {} and returned {} for each 1 spent. Pause it or change the ad. |
| `adcash.manage.advice.leads_not_booking` | «{}»: {} من {} عميل محتمل محجزوش. الإعلان شغّال والمشكلة في المتابعة: رد أسرع واتصال تاني. | “{}”: {} of {} leads did not book. The ad works; the leak is in the follow-up. Answer faster and call them back. |
| `adcash.manage.advice.no_shows` | «{}»: {} من {} حجز مجوش. تشغيل التذكير والتأكيد قبلها بيوم هيفرق. | “{}”: {} of {} bookings did not come. Turn on reminders and confirm the day before. |
| `adcash.manage.advice.more_budget` | «{}» بترجّع {} لكل 1 بيتصرف. أي ميزانية زيادة تروح لها الأول. | “{}” returns {} for each 1 spent. More budget goes here first. |
| `adcash.manage.advice.weak_tracking` | {} من {} شخص جديد مصدرهم مش معروف، فالأرقام دي ناقصة. تسجيل «عرفنا منين» لكل مريض جديد بيكمّلها. | {} of {} new people have no known source, so these numbers are partial. Record how every new patient heard about the clinic. |
| `adcash.manage.advice.none` | مفيش حاجة محتاجة تغيير في المدة دي. | Nothing needs changing in this period. |
| `adcash.manage.advice.act` | فتح التحكم فيها | Open its controls |
| `adcash.manage.services.title` | مرضى الإعلانات دفعوا في إيه | What ad patients paid for |
| `adcash.manage.services.help` | الفلوس اللي اتحصّلت من المرضى الجداد اللي جم من الإعلانات في المدة دي، حسب الخدمة. الدفعة الجزئية بتتقسم على خدمات الفاتورة بنسبة أسعارها. | Money collected from the new patients who came from ads in this period, by service. A part payment is split over the invoice's services in proportion to their prices. |
| `adcash.manage.services.col_service` | الخدمة | Service |
| `adcash.manage.services.col_people` | المرضى | Patients |
| `adcash.manage.services.col_collected` | المتحصّل | Collected |
| `adcash.manage.services.empty` | لسه مفيش خدمة مدفوعة من مرضى الإعلانات في المدة دي. | No paid service from ad patients in this period yet. |
| `adcash.manage.services.other` | أخرى | Other |
| `adcash.manage.sample_banner` | بيانات تجربة. دي مش إعلانات العيادة الحقيقية ولا مرضاها ولا فلوسها. | SAMPLE DATA. These are not the clinic's real ads, patients or money. |
| `adcash.manage.open` | التحكم في الحملات | Campaign controls |
| `adcash.manage.open_help` | إيقاف حملة أو تشغيلها، تغيير ميزانيتها اليومية، تحديث الصرف دلوقتي، ومعرفة التغييرات اللي اتعملت من هنا. محتاج إنترنت. | Pause or resume a campaign, change its daily budget, update the spend now, and see the changes made from here. Needs the internet. |
| `adcash.manage.intro` | من هنا: إيقاف، تشغيل، أو تغيير الميزانية اليومية. أي حاجة تانية (إعلانات جديدة، جمهور، تصميمات) من مدير الإعلانات. | Pause, resume or change a daily budget here. Everything else (new ads, audiences, creatives) is done in Ads Manager. |
| `adcash.manage.offline` | تغيير الإعلانات محتاج إنترنت. التقرير نفسه شغّال من غير إنترنت. | Changing ads needs the internet. The report itself works offline. |
| `adcash.manage.sample` | عيادة تجربة: مفيش حاجة هنا بتوصل ميتا. أي تغيير بيتسجل كتجربة بس. | Sample clinic: nothing here reaches Meta. A change is only recorded as a trial. |
| `adcash.manage.read_only` | توصيل ميتا ده بيقرا الإعلانات بس ومبيغيّرهاش. الحل: توصيل ميتا تاني مع السماح بإدارة الإعلانات، أو استخدام مدير الإعلانات. | This Meta connection can read ads but not change them. Connect Meta again and allow managing ads, or use Ads Manager. |
| `adcash.manage.empty` | مفيش حملة شغّالة أو واقفة في حسابات الإعلانات المتوصّلة. | No running or paused campaign was found in the connected ad accounts. |
| `adcash.manage.status.running` | شغّالة | Running |
| `adcash.manage.status.paused` | واقفة | Paused |
| `adcash.manage.status.parent_paused` | مفتوحة بس حملتها واقفة | On, but its campaign is paused |
| `adcash.manage.status.review` | تحت المراجعة عند ميتا | In review at Meta |
| `adcash.manage.status.issue` | فيها مشكلة عند ميتا | Has a problem at Meta |
| `adcash.manage.pause` | إيقاف | Pause |
| `adcash.manage.resume` | تشغيل | Resume |
| `adcash.manage.pause_confirm_title` | إيقاف «{}»؟ | Pause “{}”? |
| `adcash.manage.pause_confirm_body` | هتقف عن الصرف دلوقتي. مفيش حاجة بتتمسح وممكن تتشغّل تاني في أي وقت. التغيير بيتسجل بالاسم. | It stops spending now. Nothing is deleted and it can be resumed any time. The change is recorded with your name. |
| `adcash.manage.resume_confirm_title` | تشغيل «{}»؟ | Resume “{}”? |
| `adcash.manage.resume_confirm_body` | هترجع تصرف بميزانيتها اليومية. التغيير بيتسجل بالاسم. | It starts spending again with its daily budget. The change is recorded with your name. |
| `adcash.manage.budget.daily` | {} في اليوم | {} a day |
| `adcash.manage.budget.elsewhere` | الميزانية متحددة على المجموعات الإعلانية | Budget is set on its ad sets |
| `adcash.manage.budget.lifetime` | ميزانية إجمالية (تتغير من مدير الإعلانات) | Lifetime budget (changed in Ads Manager) |
| `adcash.manage.budget.change` | تغيير الميزانية | Change budget |
| `adcash.manage.budget.dialog_title` | الميزانية اليومية لـ«{}» | Daily budget of “{}” |
| `adcash.manage.budget.now` | دلوقتي: {} في اليوم | Now: {} a day |
| `adcash.manage.budget.new_label` | الميزانية اليومية الجديدة | New daily budget |
| `adcash.manage.budget.new_help` | بعملة حساب الإعلانات. لحد 3 أضعاف الميزانية الحالية. القفزة الأكبر من مدير الإعلانات عن قصد، لأن ميتا بتتعلم من الأول بعد أي تغيير كبير. | In the ad account's currency. Up to 3 times the current budget; a bigger jump is made in Ads Manager on purpose, because Meta re-learns after a big change. |
| `adcash.manage.budget.confirm_title` | تغيير الميزانية اليومية؟ | Change the daily budget? |
| `adcash.manage.budget.confirm_body` | «{}»: من {} إلى {} في اليوم. يعني حوالي {} في الشهر. التغيير بيتسجل بالاسم. | “{}”: from {} to {} a day. That is about {} a month. The change is recorded with your name. |
| `adcash.manage.budget.invalid` | المبلغ لازم يكون أكبر من صفر. | Write an amount greater than zero. |
| `adcash.manage.done` | اتنفّذ عند ميتا. | Done at Meta. |
| `adcash.manage.done_sample` | اتسجل كتجربة. مفيش حاجة اتغيرت عند ميتا (عيادة تجربة). | Recorded as a trial. Nothing was changed at Meta (sample clinic). |
| `adcash.manage.open_ads_manager` | فتح مدير الإعلانات | Open Ads Manager |
| `adcash.manage.refresh` | قراءة تاني | Read again |
| `adcash.manage.sync_now` | تحديث الصرف دلوقتي | Update spend now |
| `adcash.manage.sync_now_help` | الصرف بيتقري من ميتا كل ليلة. ده بيقرا آخر 28 يوم تاني دلوقتي، بحد أقصى 4 مرات في الساعة. | Spend is read from Meta every night. This reads the last 28 days again now, at most 4 times an hour. |
| `adcash.manage.sync_done` | الصرف اتقرى تاني. التقرير هيتحدّث خلال لحظات. | Spend was read again. The report updates in a moment. |
| `adcash.manage.log.title` | التغييرات اللي اتعملت من هنا | Changes made from here |
| `adcash.manage.log.empty` | لسه مفيش تغيير اتعمل من هنا. | No change was made from here yet. |
| `adcash.manage.log.pause` | إيقاف «{}» | Paused “{}” |
| `adcash.manage.log.resume` | تشغيل «{}» | Resumed “{}” |
| `adcash.manage.log.budget` | الميزانية اليومية لـ«{}»: {} ← {} | Daily budget of “{}”: {} → {} |
| `adcash.manage.log.refused` | ميتا رفضت | Refused by Meta |
| `adcash.manage.log.sample` | تجربة | Trial |
| `adcash.manage.log.by` | {} · {} | {} · {} |
| `adcash.manage.leads.title` | العملاء من نماذج الإعلانات | Leads from ad forms |
| `adcash.manage.leads.help` | أي حد بيملا نموذج في إعلان بيوصل كعميل محتمل ومعاه الإعلان، وبتتفتح مهمة للرد عليه فورًا. كل ما الرد أسرع، الحجز بيزيد. | Someone who fills an instant form in an ad arrives as a lead with the ad attached, and a task to answer is opened right away. The sooner the answer, the more of them book. |
| `adcash.manage.leads.line` | {} في آخر 30 يوم · {} مستنيين رد | {} in the last 30 days · {} waiting for an answer |
| `adcash.manage.leads.median` | نصهم اترد عليهم خلال {} دقيقة. | Half of them were answered within {} minutes. |
| `adcash.manage.leads.sync` | قراءة العملاء الجداد دلوقتي | Read new leads now |
| `adcash.manage.leads.synced` | اتضاف {} شخص جديد. | {} new people added. |
| `adcash.manage.leads.no_page` | عشان عملاء النماذج يوصلوا، صفحة فيسبوك بتاعة العيادة لازم تكون ضمن توصيل ميتا. | To receive form leads, the clinic's Facebook Page must be part of the Meta connection. |
| `adcash.manage.connect.title` | حسابات إعلانات العيادة | The clinic's ad accounts |
| `adcash.manage.connect.intro` | هنا بيتحدد أنهي حسابات إعلانات على ميتا تبع العيادة دي (ممكن حساب لكل فرع، لحد 5). صرفها بيتقري كل ليلة وبيتربط بالمرضى اللي جابتهم. | Choose which Meta ad accounts belong to this clinic (one per branch is fine, up to 5). Their spend is read every night and matched to the patients they brought. |
| `adcash.manage.connect.need_meta` | الأول العيادة تتوصّل بميتا مرة واحدة، مع السماح بقراءة الإعلانات. نفس التوصيل بيخدم الواتساب والرسائل والإعلانات: من غير تسجيل دخول تاني. | First connect the clinic to Meta once, with permission to read ads. The same connection serves WhatsApp, the inbox and the ads: no second sign-in. |
| `adcash.manage.connect.open_meta` | فتح توصيل ميتا | Open the Meta connection |
| `adcash.manage.connect.choose` | اختيار حسابات الإعلانات | Choose ad accounts |
| `adcash.manage.connect.change` | تغيير حسابات الإعلانات | Change ad accounts |
| `adcash.manage.connect.save` | حفظ الحسابات | Save accounts |
| `adcash.manage.connect.saved` | اتوصّل. صرف الأيام اللي فاتت بيتقري دلوقتي. | Connected. The spend of the last days is being read now. |
| `adcash.manage.connect.none` | تسجيل ميتا ده مفيش عليه حساب إعلانات. اللي بيدير الإعلانات يقدر يدّيه صلاحية من إعدادات ميتا للأعمال، وبعدها هيظهر هنا. | This Meta sign-in has no ad account. The person who runs the ads can give it access in Meta Business settings, then it appears here. |
| `adcash.manage.connect.pick_one` | لازم حساب واحد على الأقل. | Tick at least one account. |
| `adcash.manage.connect.account_line` | {} · {} | {} · {} |
| `adcash.manage.connect.owner_only` | صاحب العيادة بس هو اللي بيحدد حسابات الإعلانات. | Only the clinic owner chooses the ad accounts. |
| `adcash.manage.connect.disconnect` | فصل | Disconnect |
| `adcash.manage.connect.disconnect_title` | فصل «{}»؟ | Disconnect “{}”? |
| `adcash.manage.connect.disconnect_body` | صرفه هيبطل يتقري. اللي اتقرى قبل كده هيفضل في التقارير. | Its spend stops being read. What was already read stays in the reports. |
| `adcash.manage.connect.disconnected` | اتفصل. | Disconnected. |
| `adcash.manage.connect.cap_manage` | الحملات ممكن تتوقف وميزانيتها تتغير من التقرير. | Campaigns can be paused and re-budgeted from the report. |
| `adcash.manage.connect.cap_read_only` | قراءة بس: الصرف والنتايج بيظهروا، والتغيير من مدير الإعلانات. | Read only: spend and results are shown; changes are made in Ads Manager. |
| `adcash.manage.connect.cap_events_off` | التوصيل ده لسه مبيبعتش النتايج لميتا، فميتا مش بتعرف مين بقى مريض دافع. | This connection cannot send outcomes to Meta yet, so Meta does not learn who became a paying patient. |
| `adcash.manage.problem.account_disabled` | ميتا قفلته | Disabled by Meta |
| `adcash.manage.problem.account_unpaid` | عليه فاتورة مش مدفوعة عند ميتا | Has an unpaid bill at Meta |
| `adcash.manage.problem.account_review` | تحت المراجعة عند ميتا | Under review at Meta |
| `adcash.manage.problem.account_closed` | مقفول | Closed |
| `adcash.manage.problem.unknown_currency` | عملته لسه مش مدعومة | Its currency is not supported yet |
| `adcash.manage.problem.account_in_other_clinic` | متوصّل بعيادة تانية | Already connected to another clinic |
| `adcash.manage.error.no_meta_connection` | العيادة لسه مش متوصّلة بميتا. التوصيل الأول وبعدين الرجوع هنا. | The clinic is not connected to Meta yet. Connect it first, then come back here. |
| `adcash.manage.error.token_expired` | تسجيل ميتا انتهى. توصيل ميتا تاني بيحلّها، ومفيش حاجة بتضيع. | The Meta sign-in has expired. Connect Meta again; nothing is lost. |
| `adcash.manage.error.token_revoked` | ميتا مبقتش تقبل التسجيل ده (كلمة السر اتغيرت أو الصلاحية اتشالت). الحل توصيل ميتا تاني. | Meta no longer accepts this sign-in (the password changed or the access was removed). Connect Meta again. |
| `adcash.manage.error.no_ads_read` | توصيل ميتا اتعمل من غير صلاحية قراءة الإعلانات. الحل توصيل ميتا تاني مع ترك «الإعلانات» متعلّمة. | The Meta connection was made without permission to read ads. Connect Meta again and keep “ads” ticked. |
| `adcash.manage.error.no_ads_manage` | ميتا رفضت التغيير: التوصيل ده بيقرا الإعلانات بس. الحل مدير الإعلانات، أو توصيل ميتا تاني مع السماح بإدارة الإعلانات. | Meta refused the change: this connection may read ads but not change them. Use Ads Manager, or connect Meta again and allow managing ads. |
| `adcash.manage.error.account_not_assigned` | تسجيل ميتا ده مبقاش له صلاحية على حساب الإعلانات ده. | This Meta sign-in has no access to that ad account any more. |
| `adcash.manage.error.account_in_other_clinic` | واحد من الحسابات دي متوصّل بعيادة تانية. حساب الإعلانات بيكون لعيادة واحدة بس. | One of these ad accounts is already connected to another clinic. An ad account belongs to one clinic only. |
| `adcash.manage.error.unknown_currency` | واحد من الحسابات دي بيدفع بعملة لسه مش مدعومة. | One of these ad accounts pays in a currency that is not supported yet. |
| `adcash.manage.error.too_many_accounts` | الحد الأقصى 5 حسابات إعلانات للعيادة. | At most 5 ad accounts per clinic. |
| `adcash.manage.error.sample_mode` | العيادة دي عليها بيانات تجربة. فريق سينابس بيحوّلها لإعلانات حقيقية الأول. | This clinic shows sample data. The Synapse team switches it to real ads first. |
| `adcash.manage.error.not_connected` | لسه مفيش حساب إعلانات متوصّل. اختيار حسابات العيادة من الإعدادات › الإعلانات. | No ad account is connected yet. Choose the clinic's ad accounts in Settings › Ads. |
| `adcash.manage.error.not_found` | الحملة دي لسه مش معروفة هنا. هتظهر بعد تحديث الصرف الجاي. | This campaign is not known here yet. It appears after the next spend update. |
| `adcash.manage.error.actions_limit` | تغييرات كتير في ساعة واحدة (30). شوية وقت، أو مدير الإعلانات. | Too many changes in one hour (30). Wait a little, or use Ads Manager. |
| `adcash.manage.error.pull_now_limit` | الصرف اتحدّث 4 مرات في الساعة دي. هيتقري تاني الليلة في كل الأحوال. | The spend was already updated 4 times this hour. It is read again tonight anyway. |
| `adcash.manage.error.no_daily_budget` | ملهاش ميزانية يومية هنا (الميزانية متحددة في مكان تاني أو إجمالية). التغيير من مدير الإعلانات. | It has no daily budget here (the budget is set elsewhere or is a lifetime budget). Change it in Ads Manager. |
| `adcash.manage.error.budget_too_big` | أكتر من 3 أضعاف الميزانية الحالية. قفزة بالحجم ده بتتعمل من مدير الإعلانات عن قصد. | More than 3 times the current budget. A jump this big is made in Ads Manager on purpose. |
| `adcash.manage.error.budget_currency` | الميزانيات بالعملة دي بتتغير من مدير الإعلانات. | Budgets in this currency are changed in Ads Manager. |
| `adcash.manage.error.same_budget` | دي الميزانية اليومية الحالية فعلًا. | That is already the daily budget. |
| `adcash.manage.error.busy` | ميتا طالبة تهدئة. المحاولة تاني بعد دقايق. | Meta is asking us to slow down. Try again in a few minutes. |
| `adcash.manage.error.no_page` | لسه مفيش صفحة فيسبوك مربوطة، فعملاء النماذج مينفعش يتقروا. | No Facebook Page is linked yet, so form leads cannot be read. |
| `adcash.manage.error.no_leads_permission` | توصيل ميتا ملوش صلاحية قراءة عملاء النماذج. الحل توصيل ميتا تاني مع السماح بالعملاء المحتملين. | The Meta connection may not read form leads. Connect Meta again and allow leads. |
| `adcash.manage.error.other` | ميتا مقبلتش ده. مفيش حاجة اتغيرت. المحاولة تاني، أو مدير الإعلانات. | Meta did not accept this. Nothing was changed. Try again, or use Ads Manager. |
| `patients.stage.new` | جديد | New |
| `patients.stage.contacted` | تم التواصل | Contacted |
| `patients.stage.booked` | حجز | Booked |
| `patients.stage.patient` | مريض | Patient |
| `patients.stage.in_treatment` | تحت العلاج | In treatment |
| `patients.stage.dormant` | مريض خامل | Dormant |
| `patients.stage.lost` | مش مهتم | Not interested |
| `patients.stage.archived` | مؤرشف | Archived |
| `patients.stage.tip` | بتتحسب لوحدها من اللي حصل فعلًا: الرسايل والحجوزات والزيارات وخطط العلاج. | Worked out from what really happened: messages, bookings, visits and treatment plans. |
| `patients.filter.stage` | المرحلة | Stage |
| `patients.filter.stage_help` | بيعرض الناس اللي في أي مرحلة من المختارة. | Shows people at any of the chosen stages. |
| `patients.stage.mark_lost` | مش مهتم… | Not interested… |
| `patients.stage.mark_contacted` | تم التواصل معاه | Mark as contacted |
| `patients.stage.clear_manual` | رجّعي المرحلة تلقائي | Back to automatic stage |
| `patients.stage.lost_title` | {} مش مهتم | Mark {} as not interested |
| `patients.stage.lost_body` | هيخرج من قوايم المتابعة. أي رسالة أو حجز جديد بيرجّعه لوحده. | They leave the follow-up lists. A new message or booking brings them back by itself. |
| `patients.stage.note_label` | ملاحظة (اختياري) | Note (optional) |
| `patients.stage.saved` | اتحفظت المرحلة | Stage saved |
| `patients.stage.reason_of` | السبب: {} | Reason: {} |
| `patients.relation.son` | ابن | Son |
| `patients.relation.daughter` | بنت | Daughter |
| `patients.relation.husband` | زوج | Husband |
| `patients.relation.wife` | زوجة | Wife |
| `patients.relation.father` | أب | Father |
| `patients.relation.mother` | أم | Mother |
| `patients.relation.brother` | أخ | Brother |
| `patients.relation.sister` | أخت | Sister |
| `patients.relation.relative` | قريب | Relative |
| `patients.relation.companion` | مرافق | Companion |
| `patients.relation.other` | أخرى | Other |
| `patients.relation.unknown` | لسه متأكدناش | Not confirmed |
| `patients.phones.title` | الأرقام | Numbers |
| `patients.phones.own` | رقمه | Own number |
| `patients.phones.through` | عن طريق {} ({}) | Through {} ({}) |
| `patients.phones.owner_badge` | المالك الرئيسي | Primary owner |
| `patients.phones.preferred` | المفضّل | Preferred |
| `patients.phones.make_preferred` | اتصلي بالرقم ده الأول | Call this number first |
| `patients.phones.people` | أشخاص على الرقم ده | People on this number |
| `patients.phones.make_owner` | خليه المالك الرئيسي | Make primary owner |
| `patients.phones.owner_title` | مين ماسك {} دلوقتي؟ | Who holds {} now? |
| `patients.phones.owner_family` | نفس العيلة: الكل يفضل على الرقم | Same family: everyone keeps the number |
| `patients.phones.owner_changed` | الرقم اتغيّر صاحبه: الباقيين يتشالوا منه | The number changed hands: the others lose it |
| `patients.phones.old_relation` | {} هيتوصل له عن طريقه بصفته | {} is now reached through them as |
| `patients.phones.owner_saved` | اتغيّر المالك الرئيسي | Primary owner changed |
| `patients.phones.needs_internet` | تغيير صاحب الرقم محتاج نت. | Changing the owner of a number needs the internet. |
| `patients.ask.title` | نفس الشخص، ولا فرد تاني على نفس الرقم؟ | Same person, or someone else on this number? |
| `patients.ask.body` | {} كتب من رقم {}. | {} wrote from the number of {}. |
| `patients.ask.same` | نفس الشخص: دمج | Same person: merge |
| `patients.ask.family` | شخص تاني: صلته بـ{} | Someone else: their relation to {} |
| `patients.ask.badge` | مين ده؟ | Who is this? |
| `patients.dup.title` | تكرار محتمل | Possible duplicates |
| `patients.dup.help` | ملفين على نفس الرقم وأساميهم ممكن تكون لنفس الشخص. الدمج بيحتفظ بكل الزيارات والمدفوعات والرسايل. | Two records on one number with names that can be the same person. Merging keeps every visit, payment and message. |
| `patients.dup.none` | مفيش تكرار محتمل. | No possible duplicates. |
| `patients.dup.merge` | دمج… | Merge… |
| `patients.dup.not_same` | مش نفس الشخص: من العيلة | Not the same: family |
| `patients.dup.open` | تكرار محتمل ({}) | Possible duplicates ({}) |
| `patients.phones.changed_hands` | الرقم اتغيّر صاحبه: بقى بتاعه | The number changed hands: it is theirs now |
| `patients.phones.changed_hands_body` | الناس اللي فوق هيتشال الرقم ده من ملفاتهم. | The people listed above lose this number on their files. |
| `patients.phones.family_relation` | صلته بصاحب الرقم | Their relation to the owner of the number |
| `plans.title` | خطط العلاج | Treatment plans |
| `plans.help` | الدكتور بيقترح الخطة، والمريض يوافق أو يرفض، وبعدها بتتنفذ خطوة خطوة. الخطة الموافق عليها واللي لسه فيها خطوات بتخلي المريض «تحت العلاج» وعلى لوحة المتابعة لحد ما تخلص. | A plan is proposed by the doctor, then accepted or declined by the patient, then done step by step. Accepted plans with steps left keep the patient 'in treatment' and on the follow-up board until they are finished. |
| `plans.none` | مفيش خطة علاج لسه. | No treatment plan yet. |
| `plans.new` | خطة جديدة | New plan |
| `plans.plan_title` | اسم الخطة | Plan name |
| `plans.plan_title_hint` | زرعات الفك السفلي | Implants, lower jaw |
| `plans.doctor` | الدكتور | Doctor |
| `plans.status.proposed` | مقترحة | Proposed |
| `plans.status.accepted` | موافق عليها | Accepted |
| `plans.status.declined` | مرفوضة | Declined |
| `plans.status.done` | خلصت | Finished |
| `plans.status.cancelled` | اتلغت | Cancelled |
| `plans.accept` | المريض وافق | Patient accepted |
| `plans.decline` | المريض رفض… | Patient declined… |
| `plans.decline_title` | رفض ليه؟ | Why did they decline? |
| `plans.cancel` | إلغاء الخطة | Cancel plan |
| `plans.add_step` | إضافة خطوة | Add step |
| `plans.service` | الخدمة | Service |
| `plans.or_words` | أو بكلمتين | Or in a few words |
| `plans.teeth` | الأسنان | Teeth |
| `plans.visit_no` | زيارة {} | Visit {} |
| `plans.visit_label` | في الزيارة رقم | In visit |
| `plans.price` | السعر المتوقع | Estimated price |
| `plans.progress` | {} من {} خطوات اتعملت | {} of {} steps done |
| `plans.total` | الإجمالي | Total |
| `plans.step_done` | اتعملت | Done |
| `plans.step_skip` | مش محتاجينها | Not needed |
| `plans.need_what` | اختاري خدمة أو اكتبي كلمتين. | Choose a service or write a few words. |
| `plans.saved` | اتحفظت الخطة | Plan saved |
| `plans.lab` | المعمل | Lab |
| `plans.lab_due` | المعمل يسلّم {} | Lab due {} |
| `plans.permanent` | دائمة | Permanent |
| `plans.primary` | لبنية | Milk teeth |
| `plans.upper` | فوق | Upper |
| `plans.lower` | تحت | Lower |
| `plans.tooth_tip` | سنة {} (FDI) | Tooth {} (FDI) |
| `patients.fu.title` | المتابعة | Follow up |
| `patients.fu.help` | الأماكن اللي المرضى بيضيعوا فيها من أول رسالة لحد ما العلاج يخلص. دوسي على قايمة وبعدين اتصلي أو ابعتي رسالة أو دخّليهم كلهم في مسار. | Where patients slip away between the first message and a finished treatment. Tap a list, then call, message or enter them all into a flow. |
| `patients.fu.leads_not_booked` | عملاء جداد ما حجزوش | New leads, not booked |
| `patients.fu.gone_quiet` | اختفوا | Gone quiet |
| `patients.fu.no_shows` | ما جوش ولا حجزوا تاني | No-shows, not rebooked |
| `patients.fu.examined_not_started` | اتكشفوا والخطة لسه من غير رد | Examined, plan not answered |
| `patients.fu.plans_not_finished` | خطط ما خلصتش | Plans not finished |
| `patients.fu.recall_due` | وقت المتابعة الدورية | Recall due |
| `patients.fu.count` | {} ({}) | {} ({}) |
| `patients.filter.plan` | خطة العلاج | Treatment plan |
| `patients.filter.plan_proposed` | مقترحة ومن غير رد | Proposed, not answered |
| `patients.filter.plan_unfinished` | موافق عليها وفاضل خطوات | Accepted, steps left |
| `patients.timeline.f_contact` | التواصل | Contact |
| `patients.timeline.t_messages_day` | {} رسايل على {} | {} messages on {} |
| `patients.timeline.t_messages_replies` | ردّينا {} مرة | {} replies from us |
| `patients.timeline.t_from_ad` | من إعلان | from an ad |
| `patients.timeline.t_form` | ملا فورم على الموقع | Filled a form on the website |
| `patients.timeline.t_comment` | علّق على {} | Commented on {} |
| `patients.timeline.t_call_logged` | مكالمة تليفون | Phone call |
| `patients.timeline.t_reminder_call` | مكالمة تذكير: {} | Reminder call: {} |
| `patients.timeline.t_touch` | تواصل معانا على {} | Got in touch on {} |
| `patients.timeline.t_source` | جه من: {} | Came from: {} |
| `patients.timeline.t_lead_created` | عميل جديد من {} | New lead from {} |
| `patients.timeline.t_note` | ملاحظة: {} | Note: {} |
| `patients.timeline.t_task` | مهمة: {} | Task: {} |
| `patients.timeline.t_task_done` | المهمة خلصت: {} | Task done: {} |
| `patients.timeline.t_task_call` | الاتصال بيه | Call the person |
| `patients.timeline.t_task_request` | طلب حجز من الموقع | Website booking request |
| `patients.timeline.t_plan_proposed` | اتعرضت خطة علاج: {} | Treatment plan proposed: {} |
| `patients.timeline.t_plan_accepted` | وافق على الخطة: {} | Plan accepted: {} |
| `patients.timeline.t_plan_declined` | رفض الخطة: {} | Plan declined: {} |
| `patients.timeline.t_plan_step_done` | خطوة في الخطة خلصت: {} | Plan step done: {} |
| `patients.timeline.t_stage_set` | المرحلة اتغيرت باليد: {} | Stage set by hand: {} |
| `patients.timeline.t_stage_auto` | المرحلة رجعت تلقائي | Stage back to automatic |
| `patients.timeline.t_phone_released` | الرقم بقى بتاع حد تاني | The number moved to someone else |
| `patients.timeline.t_balance_reminded` | اتفكّر بالمبلغ المتبقي | Reminded of the balance |
| `patients.card.title` | نظرة سريعة | At a glance |
| `patients.card.next` | الخطوة الجاية | Next step |
| `patients.card.nba_confirm_request` | فيه طلب حجز من الموقع مستني: كلّمه وأكّد | A website request is waiting: call and confirm it |
| `patients.card.nba_confirm_booking` | حاجز يوم {} ومأكّدش: كلّمه يأكّد | Booked for {} and not confirmed: call to confirm |
| `patients.card.nba_call_back` | طالب نكلّمه | Asked to be called back |
| `patients.card.nba_call_lead` | لسه ما حجزش: كلّمه واحجزله | Not booked yet: call and book |
| `patients.card.nba_answer_plan` | خطة «{}» مستنية رده | Plan «{}» is waiting for an answer |
| `patients.card.nba_book_next_step` | فاضل {} خطوات في الخطة ومفيش حجز | {} plan steps left and nothing booked |
| `patients.card.nba_collect` | عليه {} | Owes {} |
| `patients.card.nba_recall` | آخر زيارة {}: وقت المتابعة | Last visit {}: time for a check-up |
| `patients.card.nba_none` | مفيش حاجة مستنية | Nothing waiting |
| `patients.card.act_call` | اتصال | Call |
| `patients.card.act_whatsapp` | واتساب | WhatsApp |
| `patients.card.act_book` | حجز | Book |
| `patients.card.act_task` | مهمة | Task |
| `patients.card.act_note` | ملاحظة | Note |
| `patients.card.act_open` | افتح الملف | Open file |
| `patients.card.first_from` | أول مرة جه من | First came from |
| `patients.card.last_from` | آخر تواصل | Last contact |
| `patients.card.since` | معانا من | With us since |
| `patients.card.last_visit` | آخر زيارة | Last visit |
| `patients.card.next_booking` | الحجز الجاي | Next booking |
| `patients.card.no_booking` | مفيش | None |
| `patients.card.never` | لسه | Not yet |
| `patients.card.no_shows` | غاب عن {} مواعيد | No-shows: {} |
| `patients.card.assigned` | المسؤول عنه | Looked after by |
| `patients.card.nobody` | لسه محدش | Nobody yet |
| `patients.card.balance` | الحساب | Balance |
| `patients.card.credit` | ليه رصيد {} | In credit {} |
| `patients.card.settled` | مفيش عليه حاجة | Nothing owed |
| `patients.card.whatsapp` | رسايل واتساب | WhatsApp messages |
| `patients.card.consent_yes` | موافق | agreed |
| `patients.card.consent_no` | رافض | refused |
| `patients.card.consent_unknown` | لسه ما اتسألش | not asked yet |
| `patients.card.no_messages` | طالب ميتبعتلوش رسايل | Asked for no messages |
| `patients.card.last_note` | آخر ملاحظة | Latest note |
| `patients.card.src_walk_in` | من العيادة | At the clinic |
| `patients.card.src_import` | قايمة اتنقلت | Imported list |
| `patients.card.src_website` | الموقع | Website |
| `patients.card.src_phone` | مكالمة | Phone call |
| `patients.card.src_lead_form` | فورم إعلان | Ad form |
| `patients.card.src_unknown` | مش معروف | Not known |
| `patients.card.call_title` | المكالمة مع {} وصلت لإيه؟ | What came of the call with {}? |
| `patients.card.call_copied` | الرقم اتنسخ: {} | Number copied: {} |
| `patients.card.call_outcome` | النتيجة | Outcome |
| `patients.card.call_note` | ملاحظة (لو حابب) | Note (optional) |
| `patients.card.call_saved` | المكالمة اتسجلت في السجل | Call saved on the timeline |
| `patients.card.note_title` | ملاحظة عن {} | Note about {} |
| `patients.card.note_label` | الملاحظة | Note |
| `patients.card.note_saved` | الملاحظة اتحفظت | Note saved |
| `patients.card.task_title` | مهمة اتصال بـ{} | Call task for {} |
| `patients.card.task_what` | المطلوب | What to do |
| `patients.card.task_default` | نكلّمه تاني | Call back |
| `patients.card.task_when` | إمتى | When |
| `patients.card.task_today` | النهارده | Today |
| `patients.card.task_tomorrow` | بكرة | Tomorrow |
| `patients.card.task_next_week` | بعد أسبوع | In a week |
| `patients.card.task_saved` | اتضافت لمكالمات الاستقبال | Added to the calls in Reception |
| `plans.from_plan` | من خطة العلاج | From the treatment plan |
| `plans.from_plan_help` | دوسي على خطوة تتضاف للزيارة دي. لما تحفظي الزيارة الخطوة بتتعلّم إنها خلصت. | Tap a step to add it to this visit. Saving the visit marks the step done. |
| `plans.step_not_offered` | الدكتور ده مش بيقدّم «{}». اختاري الخدمة بإيدك. | This doctor does not offer «{}». Pick the service by hand. |
| `plans.choose_teeth` | الأسنان | Teeth |
| `plans.teeth_for` | أسنان {} | Teeth for {} |
| `plans.lab_title` | شغل المعمل: {} | Lab work: {} |
| `plans.lab_name` | المعمل | Lab |
| `plans.lab_pick` | اختاري معمل من معامل العيادة | Pick one of the clinic's labs |
| `plans.lab_sent` | اتبعت للمعمل | Sent to the lab |
| `plans.lab_due_back` | المفروض يرجع | Due back |
| `plans.lab_received` | رجع من المعمل | Back from the lab |
| `plans.lab_try_in` | البروفة | Try-in |
| `plans.lab_saved` | مواعيد المعمل اتحفظت | Lab dates saved |
| `plans.lab_open_account` | حساب المعمل وفواتيره | Lab's account and bills |
| `plans.lab_cases_title` | شغل المعامل | Lab cases |
| `plans.lab_case_late` | متأخر من {} | Late since {} |
| `plans.lab_case_due` | راجع {} | Due {} |
| `plans.lab_case_back` | رجع، البروفة {} | Back, try-in {} |
| `plans.lab_case_no_date` | في المعمل، من غير ميعاد | At the lab, no date |
| `plans.lab_date_order` | مينفعش يرجع من المعمل قبل ما يتبعت. | Back from the lab cannot be before it was sent. |
| `patients.card.nba_instalment_late` | أقساط متأخرة: {} | Instalments overdue: {} |
| `patients.card.nba_instalment_soon` | قسط {} ميعاده {} | Instalment of {} due {} |
| `desk.open_schedules` | افتح مواعيد الدكاترة | Open doctors' hours |
| `audit.range_today` | النهارده | Today |
| `audit.range_7` | 7 أيام | 7 days |
| `audit.range_30` | 30 يوم | 30 days |
| `audit.range_month` | الشهر ده | This month |
| `audit.range_custom` | فترة مخصصة | Custom |
| `audit.showing` | بنعرض من {} إلى {} | Showing {} to {} |
| `audit.all_dates` | كل التواريخ | All dates |
| `audit.empty_range` | مفيش نشاط من {} إلى {} | No activity from {} to {} |
| `audit.empty_filtered` | فيه فلتر شغّال (مين أو إيه). اختار «الكل» عشان تشوف كل حاجة في الأيام دي. | A filter (Who or What) is on. Choose All to see everything in these days. |
| `audit.show_month` | اعرض آخر 30 يوم | Show the last 30 days |
| `audit.error_detail` | التفصيل: {} | Detail: {} |
| `audit.pick_help` | اضغط على أول يوم ثم آخر يوم | Tap the first day, then the last day |
| `audit.raw` | تفاصيل تقنية | Technical details |
| `devices.manage.no_permission` | القايمة دي بيشوفها بس اللي عنده صلاحية «إدارة الأجهزة» | Only members with Manage devices can see this list |
| `devices.manage.load_offline` | مفيش نت: ماقدرناش نجيب الأجهزة. اتصل بالنت وجرّب تاني. | No internet: the devices could not be loaded. Connect and try again. |
| `devices.manage.load_detail` | التفصيل: {} | Detail: {} |
| `devices.manage.stale` | قديم | Stale |
| `devices.manage.stale_old_version` | شغال بنسخة {}، وأحدث نسخة في العيادة {}. | Runs version {}; the newest in the clinic is {}. |
| `devices.manage.sign_out_wipe` | اخرجي وامسحي | Sign out & wipe |
| `devices.manage.wipe_title` | تخرّج وتمسح «{}»؟ | Sign out and wipe “{}”? |
| `devices.manage.wipe_body` | كل اللي داخلين عليه هيخرجوا دلوقتي، وبيانات العيادة هتتمسح منه أول ما يتصل بالنت. أي شغل ماتبعتش هيضيع. | Everyone on it is signed out now and the clinic's data is erased from it the next time it connects. Work it has not sent is lost. |
| `devices.manage.wipe_reason` | جهاز قديم اتشال | Stale device removed |
| `devices.manage.stale_not_seen` | ماظهرش بقاله {} يوم. | Not seen for {} days. |
| `shell.no_access.title` | الصفحة دي لـ {} | This page is for {} |
| `shell.no_access.body` | إنت داخل بدور {}. لو محتاج الصفحة دي، اطلب من صاحب العيادة يفتحها لدورك. | You are signed in as {}. If you need this page, ask the clinic owner to open it for your role. |
| `shell.no_access.back` | ارجع | Go back |
| `shell.no_access.join` |  أو  |  or  |
| `doctor_pay.money.today_title` | المطلوب صرفه النهارده | To pay today |
| `doctor_pay.money.today_help` | أوامر الصرف اللي المحاسب أو المالك اعتمدها. كل أمر بيتصرف من هنا، ونسب الدكاترة وأرباحهم وأرصدتهم مش بتظهر لدورك. | The pay orders your accountant or the owner approved. Each one is paid from here; the doctors' shares, earnings and balances are not shown to your role. |
| `doctor_pay.money.today_empty` | مفيش حاجة تتصرف النهارده | Nothing to pay today |
| `doctor_pay.money.today_empty_hint` | لما المحاسب أو المالك يبعت أمر صرف هيظهر هنا. | When the accountant or the owner sends a pay order, it appears here. |
| `doctor_pay.money.today_period` | عن الفترة لحد {} | For the period up to {} |
| `doctor_pay.pay.order_line` | أمر صرف: {} عن الفترة لحد {} | Pay order: {} for the period up to {} |
| `doctor_pay.pay.from_drawer` | هيتصرف من درج الجهاز ده، وبيتحسب في يومية الخزنة النهارده، فلازم اليومية تكون مفتوحة. | Paid from this PC's drawer. It counts in today's cash day, so the day must be open. |
| `doctor_pay.pay.from_account` | هيتصرف من الحساب المحدد فوق. مش بيمس الدرج، فمش محتاج يومية خزنة مفتوحة. | Paid from the account selected above. It does not touch the drawer, so no cash day is needed. |
| `doctor_pay.pay.open_day` | فتح يومية الخزنة | Open the cash day |
| `billing.entry.day_closed` | يومية الخزنة مقفولة | The cash day is closed |
| `billing.entry.day_closed_body` | يومية الخزنة مقفولة فمينفعش نستلم كاش لسه. افتحي اليومية وإللي كتبتيه هيفضل زي ما هو. | The cash day is closed, so cash cannot be taken yet. Open the day and what you typed stays. |
| `billing.entry.day_closed_ask` | يومية الخزنة مقفولة. اطلبي من حد يقدر يفتحها. | The cash day is closed. Ask someone who can open it. |
| `billing.entry.no_destination_owner` | الطريقة دي لسه معندهاش حساب تروحله الفلوس. الدفعة هتتسجل، بس هتظهر "غير موزعة" لحد ما تختاري هتروح فين (الإعدادات > الفلوس). | This method has no account for its money yet. The payment is taken, but it shows as unassigned until you choose where it goes (Settings > Money). |
| `billing.entry.no_destination_ask` | اطلبي من المالك يختار الفلوس دي تروح فين. | Ask the owner to choose where this money goes. |
| `billing.review.rule.over_payout_limit` | صرف لدكتور فوق الحد | Doctor payout above the limit |
| `billing.review.rule.no_pay_order` | صرف لدكتور من غير أمر صرف | Doctor payout with no pay order |
| `billing.review.rule.account_not_allowed` | مدفوع من حساب مش مسموح لصاحب العملية | Paid from an account this person may not use |
| `billing.review.rule.bad_reversal` | عكس عملية مش مطابق للأصل | Reversal that does not match its entry |
| `billing.review.rule.over_expense_limit` | مصروف فوق الحد | Expense above the limit |
| `billing.review.waiting_days` | مستني من {} يوم | Waiting {} days |
| `billing.review.read_only` | مستني مدير يبتّ فيها. تقدري تشوفيها هنا من غير ما تبتّي. | Waiting for a manager to decide. You can see it here, not decide it. |
| `billing.review.same_person` | اتبتّ فيها من نفس الشخص اللي عملها | Decided by the same person who made the entry |
| `cash.open.absurd_title` | هل {} فعلاً مبلغ فتح اليومية؟ | Is {} really the opening amount? |
| `cash.open.absurd_body` | ده أكتر من {}. راجعي المبلغ: ممكن يكون عدد الورقات اتكتب كمبلغ، أو صفر زيادة. | That is more than {}. Check the amount: it may be the number of notes typed as an amount, or an extra zero. |
| `cash.open.absurd_yes` | أيوه، صح | Yes, it is right |
| `cash.open.absurd_change` | تعديل | Change it |
| `cash.open.amount_label` | مبلغ فتح اليومية | Opening amount |
| `cash.open.amount_is` | اليومية هتفتح بمبلغ | The day opens with |
| `cash.open.open_with` | فتح اليومية بمبلغ {} | Open the day with {} |
| `cash.open.change_amount` | تعديل المبلغ | Change the amount |
| `desk.do_now.review` | {} عمليات فلوس مستنية قرارك. | {} money entries wait for your decision. |
| `desk.do_now.review_old` | {} عمليات فلوس مستنية قرارك، وأقدمها مستني من {} يوم. | {} money entries wait for your decision; the oldest has waited {} days. |
| `permissions.doctors.earnings.title` | عرض أرباح الدكاترة | See doctors’ earnings |
| `permissions.doctors.earnings.hint` | نسبة كل دكتور وأرباحه الكلية ورصيده. من غيرها صفحة الفلوس بتعرض بس المطلوب صرفه النهارده، والجهاز مبيستلمش أرباح الدكاترة التانيين خالص. | Every doctor's share, total earnings and balance. Without it the Money page shows only what to pay today, and this PC does not receive other doctors' earnings at all. |
| `settings.desc.home_cash_days_report` | كل يومية خزنة: فتحت بكام، واتحصّل كام، واتصرف كام، وإيه اللي اتعدّ في القفل. | Each cash day: what was opened with, taken in, paid out and counted at the close. |
| `money_glance.leak.unassigned` | فلوس كارت ومحفظة مش متوزعة على حساب | Card and wallet money not assigned to an account |
| `money_glance.leak.unassigned_desc` | {} دفعة بمجموع {} عدّت من طريقة مالهاش حساب. اختار كل طريقة بتروح فين من الإعدادات > الفلوس. | {} payments, {} in all, went through a method with no account. Choose where each method pays in Settings > Money. |
| `cash.unassigned_note` | {} دفعة كارت أو محفظة ({}) في آخر ٣٠ يوم مش داخلة في أي حساب: الطريقة مالهاش وجهة. المالك بيختارها من الإعدادات > الفلوس. | {} card or wallet payments ({}) in the last 30 days are not in any account: their method has no destination. The owner chooses it in Settings > Money. |
| `cash.errors.confirm_in` | اللي قلته ما اتسجلش. جرّبي تاني. | Your answer was not saved. Try again. |
| `doctor_pay.pay.order_not_marked` | الصرف اتسجل، بس أمر الصرف ما اتعلّمش إنه اتدفع. راجعي الأمر قبل ما تصرفي تاني. | The payout is saved, but the pay order was not marked as paid. Check the order before paying again. |
| `doctor_pay.orders.today` | النهارده | Today |
| `inbox.message.reason_test_number` | الرقم ده مايقدرش يستقبل رسايل من رقم واتساب تجريبي | this number cannot receive messages from a test WhatsApp number |
| `inbox.message.reason_template_values` | قيم القالب مش زي اللي واتساب وافق عليه | the template values do not match what WhatsApp approved |
| `inbox.message.reason_quality` | واتساب وقّفها عشان يحمي جودة الرقم. استني شوية أو ابعتي قالب | WhatsApp held it back to protect the number's quality. Wait, or send a template |
| `inbox.message.reason_unsupported` | واتساب مش بيقبل النوع ده من الرسايل | WhatsApp does not accept this kind of message |
| `inbox.message.reason_rate` | واتساب طلب نبطّئ شوية. جرّبي تاني بعد دقايق | WhatsApp asked us to slow down. Try again in a few minutes |
| `inbox.message.send_template` | ابعتي قالب | Send a template |
| `inbox.composer.window_closed_why` | عدّى أكتر من 24 ساعة من آخر رسالة منهم. واتساب دلوقتي بيقبل قالب معتمد بس. الإرسال باليد بيتم من تليفون العيادة. | More than 24 hours since their last message. WhatsApp now only takes an approved template. Sending by hand uses the clinic's phone. |
| `inbox.composer.window_closed_no_templates` | القوالب بيبعتها اللي معاهم صلاحية الأتمتة. اطلبي منهم، أو ابعتي باليد. | Templates are sent by people with Automation access. Ask them, or send by hand. |
| `inbox.list.tab_not_delivered` | ماوصلتش | Not delivered |
| `inbox.list.tab_not_delivered_count` | ماوصلتش ({}) | Not delivered ({}) |
| `inbox.state.empty_not_delivered` | كل الرسايل اللي بعتّيها وصلت | Every message you sent was delivered |
| `inbox.list.overdue` | {} استنوا أكتر من حد الرد | {} waited longer than your reply limit |
| `tasks.overdue_replies` | {} مستنيين رد أكتر من الحد | {} waiting past the reply limit |
| `tasks.overdue_open` | افتحي «اعمل دلوقتي» | Open in Do now |
| `tasks.read_only` | الترخيص للقراءة بس: مش هينفع نحفظ مهام دلوقتي. | The licence is read-only: tasks cannot be saved now. |
| `desk.do_now.replies_overdue` | {} مستنيين رد | {} waiting for a reply |
| `automation.settings.cap_value_egp` | {} دولار في اليوم (حوالي {} جنيه)، بيحددها فريق Synapse | USD {} a day (about EGP {}), set by the Synapse team |
| `automation.settings.cap_why` | ميتا بتحاسب على واتساب بالدولار، عشان كده الحد بالدولار. رقم الجنيه للتقريب بس. | Meta bills WhatsApp in US dollars, so the cap is in dollars. The pound figure is only a guide. |
| `automation.settings.quiet_summary` | كل يوم من {} لحد {}، مفيش رسالة أوتوماتيك بتتبعت. | Every day from {} to {}, no automatic message is sent. |
| `inbox.settings.test_number` | رقم تجريبي: المرضى مش هيقدروا يوصلوا للعيادة من خلاله. اربطي رقم العيادة نفسها. | Test number: patients cannot reach this clinic through it. Connect your clinic's own number. |
| `inbox.meta.check_name` | اتأكدي إن دي صفحة العيادة نفسها. صفحة باسم تاني مش بتاعة عيادتك. | Check that this is your clinic's own page. A page with another name is not your clinic. |
| `ai_agent.conn_no_webhook` | لسه ماوصلتش أي رسالة من خلال الربط ده. هو محفوظ كمتصل لكن مش متأكد منه. | No message has arrived through this connection yet. It is saved as connected, but not proven. |
| `time.unit.second` | {} ثانية | {} seconds |
| `time.unit.minute` | {} دقيقة | {} minutes |
| `time.unit.hour` | {} ساعة | {} hours |
| `time.unit.day` | {} يوم | {} days |
| `time.unit.month` | {} شهر | {} months |
| `inbox.meta.name_mismatch` | الصفحة دي اسمها «{}» مش اسم عيادتك. المرضى اللي بيراسلوا عيادتك ممكن مايوصلوش للبرنامج ده. | This page is named {}, not your clinic. Patients who message your clinic may not reach this app. |
| `inbox.settings.name_mismatch` | الرقم ده اسمه «{}» مش اسم عيادتك. المرضى اللي بيراسلوا عيادتك ممكن مايوصلوش للبرنامج ده. | This number is named {}, not your clinic. Patients who message your clinic may not reach this app. |
| `inbox.settings.display_name` | الاسم اللي المرضى بيشوفوه | Name patients see |
| `guide.hints.att_review_waiting` | فيه عمليات فلوس مستنية قرار؛ افتحي القايمة وقرري في كل واحدة. | Money entries wait for someone to decide; open the list and decide each one. |

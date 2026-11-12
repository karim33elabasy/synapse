# SYNAPSE Glossary

Words come from here. Every label in the app uses the approved Arabic and English term below,
in everyday language a receptionist uses. A new label is added here in the same change that
adds it. Arabic is written for a female receptionist ("سجّلي") as the default voice of the
product; the wording is plain Egyptian Arabic, not formal terms.

Generated from `assets/translations` for slice 001 and then edited by hand; the key column is
the translation key. The design gallery's test texts are left out.

## App

| Key | Arabic | English |
| --- | --- | --- |
| `common.app_name` | سيناپس | SYNAPSE |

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
| `patients.quick_register.phone_hint` | مثال: 01012345678 | Example: 01012345678 |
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
| `patients.validation.phone_invalid` | رقم التليفون مش مظبوط. مثال: 01012345678 | This phone number is not valid. Example: 01012345678 |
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
| `auth.errors.pin_blocked` | جرّبتي رقم سري غلط كتير. سجّلي دخول من الأول علشان تفتحي. | Too many wrong PINs. Sign in again to unlock. |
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
| `sync.status.up_to_date` | كله متحدّث | Up to date |
| `sync.status.offline` | شغّالين من غير نت | Working offline |
| `sync.status.waiting` | {} تعديلات مستنية | {} changes waiting |
| `sync.status.needs_attention` | محتاج انتباه | Needs attention |

Terms used across slice 002 screens: sign in = سجّلي دخول; sign-in name = اسم الدخول; password = كلمة السر; PIN = الرقم السري; lock = اقفلي الشاشة; switch user = غيّري المستخدم; this PC = الجهاز ده; staff = الموظفين; needs attention = محتاج انتباه; up to date = كله متحدّث; working offline = شغّالين من غير نت; changes waiting = تعديلات مستنية.

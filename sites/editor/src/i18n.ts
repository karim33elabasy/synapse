// Editor interface strings (Arabic first; English). Section and field names follow the app's wording.

export type UiLang = "ar" | "en";

const AR = {
  pages: "الصفحات", theme: "الشكل", preview: "معاينة", close: "إغلاق", publish: "نشر", language: "لغة النص",
  saved: "محفوظ", saving: "جارٍ الحفظ…", failed: "لم يُحفظ — إعادة المحاولة", invalid: "لم يُحفظ: صحّح الأخطاء",
  dirty: "تغييرات غير محفوظة", desktop: "كمبيوتر", tablet: "تابلت", phone: "موبايل",
  fallback: "إن تُرك فارغًا يظهر النص بـ", home: "الرئيسية", addPage: "إضافة صفحة", addLanding: "إضافة صفحة هبوط",
  slug: "الرابط", title: "العنوان", open: "فتح", rename: "حفظ", del: "حذف", up: "أعلى", down: "أسفل",
  confirmDelete: "حذف هذه الصفحة؟ يمكن استعادتها من نسخة منشورة فقط.", cancel: "إلغاء", ok: "تم",
  conflictTitle: "تغيّرت هذه الصفحة أثناء تعديلك", conflictText: "عدّلها شخص آخر أو نافذة أخرى. لن نكتب فوق تعديله.",
  reload: "تحميل النسخة الأحدث", saveCopy: "حفظ نسختي كصفحة جديدة",
  palette: "الألوان", font: "الخط", corners: "الحواف", style: "التصميم",
  all: "الكل", choose: "اختيار", yes: "نعم", no: "لا", none: "بدون", byDefault: "افتراضي",
  hidden: "إخفاء على هذا المقاس", space: "المسافات", textSize: "حجم النص", cols: "الأعمدة", align: "المحاذاة",
  start: "البداية", center: "الوسط", small: "صغير", medium: "متوسط", large: "كبير",
  layout: "التنسيق حسب الشاشة", image: "صورة", chooseImage: "اختيار صورة", upload: "رفع صورة",
  uploading: "جارٍ الرفع…", remove: "إزالة", imageHint: "JPG أو PNG أو WebP، حتى 5 ميجابايت",
  noData: "لا توجد بيانات لهذا القسم بعد (يُخفى في الصفحة المنشورة)", errors: "أخطاء",
  closeHint: "يمكنك إغلاق هذه النافذة الآن.", publishing: "جارٍ النشر…", published: "تم النشر",
  publishFailed: "تعذّر النشر", loading: "جارٍ التحميل…", loadFailed: "تعذّر فتح المحرر",
  sessionEnded: "انتهت جلسة المحرر. افتحه من جديد من سينابس.", resize: "اسحب لتغيير العرض",
  kindPage: "صفحة", kindLanding: "صفحة هبوط", newSlugHint: "حروف إنجليزية صغيرة وأرقام وشرطة",
  sections: "الأقسام", outline: "ترتيب الصفحة", outlineEmpty: "الصفحة فارغة: اسحب قسمًا من القائمة إلى الصفحة.",
  pageSettings: "الصفحة", pickSection: "اختر قسمًا في الصفحة لتعديل نصوصه وصوره.", sectionsHint: "اسحب قسمًا إلى الصفحة",
  undo: "تراجع", redo: "إعادة", duplicate: "تكرار", del2: "حذف القسم", screen: "مقاس الشاشة", uiLang: "لغة المحرر",
  site: "الموقع", page: "الصفحة", bookingHint: "الحجز أونلاين متاح لأطباء العيادة: اسحب قسم «الحجز أونلاين» إلى الصفحة.",
  consentNone: "اختر موافقة مسجلة…", consentAdd: "تسجيل موافقة جديدة", consentWho: "الاسم الأول أو الحروف الأولى",
  consentWhat: "ما الذي وافق عليه", consentHow: "كيف أُخذت الموافقة", consentSave: "حفظ الموافقة",
  consentWhoHint: "بدون رقم تليفون أو رقم ملف أو اسم كامل", consentRecorded: "سُجلت في",
  how_paper: "ورقة موقعة", how_whatsapp: "رسالة واتساب", how_verbal: "شفهيًا أمام الطبيب", how_form: "نموذج إلكتروني",
  consentedLabel: "وافق صاحب الرأي على نشره", needsConsent: "لن يُنشر بدون موافقة",
  errCodes: {
    too_long: "النص أطول من المسموح", bad_character: "حرف غير مسموح", not_string: "قيمة غير صالحة",
    bad_value: "قيمة غير صالحة", bad_date: "تاريخ غير صالح", bad_image: "صورة غير صالحة", too_many: "عدد أكبر من المسموح",
    bad_slug: "رابط غير صالح", duplicate_slug: "الرابط مستخدم", slug_taken: "الرابط مستخدم", slug_reserved: "هذا الرابط محجوز",
    slug_invalid: "رابط غير صالح", unknown_field: "حقل غير معروف", duplicate_id: "قسم مكرر", unknown_consent: "نص موافقة غير معروف",
    bad_consent: "اختر موافقة مسجلة", not_a_name: "اسم أول أو حروف فقط، بدون أرقام", consent_missing: "بدون موافقة",
    consent_unknown: "الموافقة غير موجودة أو سُحبت",
  } as Record<string, string>,
};

const EN: typeof AR = {
  pages: "Pages", theme: "Look", preview: "Preview", close: "Close", publish: "Publish", language: "Text language",
  saved: "Saved", saving: "Saving…", failed: "Not saved — retry", invalid: "Not saved: fix the errors",
  dirty: "Unsaved changes", desktop: "Desktop", tablet: "Tablet", phone: "Phone",
  fallback: "Left empty, the page shows the text in", home: "Home", addPage: "Add page", addLanding: "Add landing page",
  slug: "Address", title: "Title", open: "Open", rename: "Save", del: "Delete", up: "Up", down: "Down",
  confirmDelete: "Delete this page? Only a published version can bring it back.", cancel: "Cancel", ok: "OK",
  conflictTitle: "This page changed while you were editing", conflictText: "Someone else (or another window) changed it. Nothing is overwritten.",
  reload: "Load the newer version", saveCopy: "Save my version as a new page",
  palette: "Colours", font: "Font", corners: "Corners", style: "Design",
  all: "All", choose: "Choose", yes: "Yes", no: "No", none: "None", byDefault: "Default",
  hidden: "Hide on this screen", space: "Spacing", textSize: "Text size", cols: "Columns", align: "Alignment",
  start: "Start", center: "Centre", small: "Small", medium: "Medium", large: "Large",
  layout: "Layout per screen", image: "Image", chooseImage: "Choose image", upload: "Upload image",
  uploading: "Uploading…", remove: "Remove", imageHint: "JPG, PNG or WebP, up to 5 MB",
  noData: "No data for this section yet (it is left out of the published page)", errors: "Errors",
  closeHint: "You can close this window now.", publishing: "Publishing…", published: "Published",
  publishFailed: "Could not publish", loading: "Loading…", loadFailed: "Could not open the editor",
  sessionEnded: "The editor session has ended. Open it again from Synapse.", resize: "Drag to change the width",
  kindPage: "Page", kindLanding: "Landing page", newSlugHint: "lower-case letters, digits and hyphens",
  sections: "Sections", outline: "On this page", outlineEmpty: "The page is empty: drag a section from the list onto the page.",
  pageSettings: "Page", pickSection: "Select a section on the page to edit its texts and pictures.", sectionsHint: "Drag a section onto the page",
  undo: "Undo", redo: "Redo", duplicate: "Duplicate", del2: "Delete section", screen: "Screen size", uiLang: "Editor language",
  site: "Site", page: "Page", bookingHint: "Online booking is on for the clinic's doctors: drag the “Online booking” section onto the page.",
  consentNone: "Choose a recorded consent…", consentAdd: "Record a new consent", consentWho: "First name or initials",
  consentWhat: "What they agreed to", consentHow: "How consent was given", consentSave: "Save consent",
  consentWhoHint: "No phone, file number or full name", consentRecorded: "Recorded on",
  how_paper: "Signed paper", how_whatsapp: "WhatsApp message", how_verbal: "Verbally, before the doctor", how_form: "Online form",
  consentedLabel: "The person agreed to publishing", needsConsent: "Not published without consent",
  errCodes: {
    too_long: "Text is too long", bad_character: "Character not allowed", not_string: "Invalid value",
    bad_value: "Invalid value", bad_date: "Invalid date", bad_image: "Invalid image", too_many: "Too many",
    bad_slug: "Invalid address", duplicate_slug: "Address in use", slug_taken: "Address in use", slug_reserved: "This address is reserved",
    slug_invalid: "Invalid address", unknown_field: "Unknown field", duplicate_id: "Duplicate section", unknown_consent: "Unknown consent text",
    bad_consent: "Choose a recorded consent", not_a_name: "A first name or initials, no digits", consent_missing: "No consent",
    consent_unknown: "Consent missing or withdrawn",
  },
};

export const STRINGS: Record<UiLang, typeof AR> = { ar: AR, en: EN };

export const SECTION_LABELS: Record<string, { ar: string; en: string }> = {
  hero: { ar: "الواجهة", en: "Hero" }, text: { ar: "نص", en: "Text" }, services: { ar: "الخدمات", en: "Services" },
  doctors: { ar: "الأطباء", en: "Doctors" }, hours: { ar: "المواعيد والعنوان", en: "Hours and address" },
  offer: { ar: "عرض", en: "Offer" }, faq: { ar: "أسئلة شائعة", en: "FAQ" }, form: { ar: "نموذج طلب", en: "Request form" },
  whatsapp: { ar: "واتساب", en: "WhatsApp" }, contact: { ar: "تواصل", en: "Contact" }, footer: { ar: "التذييل", en: "Footer" },
  gallery: { ar: "معرض صور", en: "Gallery" }, booking: { ar: "الحجز أونلاين", en: "Online booking" },
  testimonials: { ar: "آراء المرضى", en: "Testimonials" }, before_after: { ar: "قبل وبعد", en: "Before and after" },
};

export const FIELD_LABELS: Record<string, { ar: string; en: string }> = {
  title: { ar: "العنوان", en: "Title" }, subtitle: { ar: "النص التعريفي", en: "Subtitle" }, button: { ar: "الزر", en: "Button" },
  button_label: { ar: "نص الزر", en: "Button text" }, body: { ar: "النص", en: "Text" }, intro: { ar: "مقدمة", en: "Intro" },
  items: { ar: "العناصر", en: "Items" }, group_by_specialty: { ar: "تجميع حسب التخصص", en: "Group by specialty" },
  show_map_link: { ar: "رابط الخريطة", en: "Map link" }, note: { ar: "ملاحظة", en: "Note" }, until: { ar: "حتى تاريخ", en: "Until" },
  question: { ar: "السؤال", en: "Question" }, answer: { ar: "الإجابة", en: "Answer" }, ask_doctor: { ar: "سؤال عن الطبيب", en: "Ask for doctor" },
  ask_service: { ar: "سؤال عن الخدمة", en: "Ask for service" }, ask_day: { ar: "سؤال عن اليوم", en: "Ask for day" },
  consent: { ar: "نص الموافقة", en: "Consent text" }, label: { ar: "نص الزر", en: "Button text" }, text: { ar: "النص", en: "Text" },
  call: { ar: "زر الاتصال", en: "Call button" }, directions: { ar: "زر الاتجاهات", en: "Directions button" },
  image: { ar: "صورة", en: "Image" }, images: { ar: "الصور", en: "Images" }, src: { ar: "الصورة", en: "Picture" },
  alt: { ar: "وصف الصورة", en: "Caption" }, layout: { ar: "التنسيق حسب الشاشة", en: "Layout per screen" },
  name: { ar: "الاسم (الأول أو الحروف)", en: "Name (first name or initials)" }, consented: { ar: "الموافقة على النشر", en: "Consent to publish" },
  pairs: { ar: "الصور (قبل / بعد)", en: "Pairs (before / after)" }, before: { ar: "قبل", en: "Before" }, after: { ar: "بعد", en: "After" },
  caption: { ar: "وصف", en: "Caption" }, consent_ref: { ar: "الموافقة المسجلة", en: "Recorded consent" },
};

export const ENUM_LABELS: Record<string, { ar: string; en: string }> = {
  form: { ar: "نموذج الطلب", en: "Request form" }, whatsapp: { ar: "واتساب", en: "WhatsApp" }, call: { ar: "اتصال", en: "Call" },
};

export const THEME_LABELS: Record<string, { ar: string; en: string }> = {
  teal: { ar: "أخضر مزرق", en: "Teal" }, blue: { ar: "أزرق", en: "Blue" }, coral: { ar: "مرجاني", en: "Coral" },
  green: { ar: "أخضر", en: "Green" }, plum: { ar: "بنفسجي", en: "Plum" }, slate: { ar: "رمادي", en: "Slate" },
  sans: { ar: "عادي", en: "Sans" }, serif: { ar: "كلاسيكي", en: "Serif" }, rounded: { ar: "مستدير", en: "Rounded" },
  square: { ar: "حادة", en: "Square" }, soft: { ar: "ناعمة", en: "Soft" }, round: { ar: "دائرية", en: "Round" },
  classic: { ar: "كلاسيكي", en: "Classic" }, bold: { ar: "جريء", en: "Bold" }, landing: { ar: "صفحة هبوط", en: "Landing" },
};

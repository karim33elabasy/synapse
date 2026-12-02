// Editor strings added in spec 025 Phases C–D (picture library, history, library search, help, AI page tools).
// Arabic first (Egyptian wording), English second; same placeholders as i18n.ts (`fill`).

import { getState, useStore } from "./state.ts";

const AR = {
  // media library
  folders: "الفولدرات", allPictures: "كل الصور", noFolder: "من غير فولدر", newFolder: "فولدر جديد", folderName: "اسم الفولدر",
  rename: "غيّر الاسم", removeFolder: "شيل الفولدر (الصور بتفضل)", moveTo: "انقل لـ", moved: "اتنقلت {n} صورة",
  sort: "الترتيب", sort_new: "الأحدث", sort_old: "الأقدم", sort_big: "الأكبر حجمًا", sort_small: "الأصغر حجمًا",
  filter: "عرض", filter_all: "الكل", filter_used: "المستخدمة", filter_unused: "مش مستخدمة", filter_noalt: "من غير وصف",
  selected: "{n} مختارة", selectAll: "اختار الكل", clearSel: "إلغاء الاختيار", deleteN: "احذف {n}",
  confirmDel: "تحذف {n} صورة؟ مش هتقدر ترجعها، والمساحة هتفضى.", deletedN: "اتحذفت {n} صورة · فضي {size}",
  refusedTitle: "الصور دي مستخدمة ومينفعش تتحذف", refusedHint: "شيلها من الأماكن دي (واحفظ) وبعدين احذفها.",
  inUse: "مستخدمة في:", useDraft: "صفحة «{x}» (مسودة)", useVersion: "النسخة المنشورة رقم {x} (ممكن ترجعلها)",
  useTheme: "شكل الموقع (اللوجو أو الأيقونة)", useBlock: "بلوك محفوظ «{x}»", delBlocked: "مستخدمة — شيلها من الصفحات الأول",
  crop: "قص ولف", cropTitle: "قص الصورة ولفها", rotL: "لف شمال", rotR: "لف يمين", free: "حر",
  saveCopy: "احفظ نسخة جديدة", cropNote: "هنحفظ نسخة جديدة؛ الأصلية بتفضل لحد ما تبقى مش مستخدمة وتحذفها.",
  cropSaved: "اتحفظت النسخة الجديدة", derived: "نسخة مقصوصة من صورة تانية", sizes: "مقاسات للموبايل: {w}",
  noSizes: "مفيش مقاسات أصغر (الصورة صغيرة أصلًا)", addedBy: "رفعها {x}", replaceHint: "اختار الصورة الجديدة اللي هتحل محلها في كل الصفحات",
  storageKinds: "المساحة حسب النوع",
  // library
  libSearch: "دوّر: هيرو، أسعار، أطباء، أسنان…", purpose: "الغرض", vertical: "التخصص", templatesPages: "قوالب صفحات",
  vertical_all: "الكل", vertical_general: "عام", vertical_dental: "أسنان", vertical_derma: "جلدية وتجميل",
  vertical_pediatrics: "أطفال", vertical_physio: "علاج طبيعي",
  cat_hero: "هيرو", cat_services: "خدمات", cat_doctors: "أطباء", cat_trust: "ثقة", cat_offers: "عروض", cat_social: "آراء ونتايج",
  cat_faq: "أسئلة", cat_steps: "خطوات", cat_contact: "تواصل", cat_cta: "دعوة للحجز", cat_footer: "فوتر", cat_header: "هيدر",
  cat_about: "عن العيادة", cat_booking: "حجز", cat_media: "صور وفيديو", cat_other: "أخرى", cat_code: "كود",
  usePage: "استخدم الصفحة دي", useAs: "استخدمه", chromeSet: "اتغيّر في كل الصفحات · Ctrl+Z يرجعه", pageTemplateHint: "هتتضاف كصفحة جديدة؛ صفحاتك الحالية مش هتتغير",
  // blocks
  renameBlock: "غيّر اسم البلوك", deleteBlock: "احذف البلوك", copyToPage: "ضيفه لصفحة…", blockAddedTo: "اتضاف لصفحة «{x}»",
  confirmBlockDel: "تحذف البلوك «{x}»؟ الصفحات اللي استخدمته مش هتتأثر.",
  // history
  history: "السجل", historyTitle: "سجل النسخ", checkpoint: "علامة حفظ", checkpointName: "اسم العلامة (اختياري)",
  checkpointSaved: "اتحفظت العلامة", drafts: "مسودات محفوظة", versions: "نسخ منشورة", auto: "حفظ تلقائي", live: "المنشورة دلوقتي",
  compare: "قارن", restore: "رجّع المسودة دي", rollback: "رجّع الموقع للنسخة دي", restored: "رجعت المسودة · تقدر تتراجع بـ Ctrl+Z",
  rollbackAsk: "هنطلب من سينابس ترجع الموقع المنشور للنسخة {n}", nowLabel: "دلوقتي (اللي بتعدّله)", byAt: "{by} · {at}",
  noHistory: "لسه مفيش نسخ محفوظة لصفحة دي. دوس «علامة حفظ» عشان تحفظ نقطة ترجعلها.", historyOff: "السجل لسه مش متاح على السيرفر",
  pageMissing: "الصفحة دي مش موجودة في النسخة دي",
  // help
  help: "مساعدة", whatsNew: "الجديد", shortcutsTitle: "اختصارات الكيبورد",
  new1: "مكتبة الصور: فولدرات، حذف الصور اللي مش مستخدمة، قص ولف، ومقاسات أصغر للموبايل أوتوماتيك.",
  new2: "أكتر من ٤٠ سكشن جاهز بالغرض والتخصص، وبحث، وقوالب صفحات كاملة.",
  new3: "سجل النسخ: علامات حفظ، مقارنة جنب بعض، ورجوع لأي مسودة.",
  new4: "الذكاء الاصطناعي: صفحة كاملة من وصف واحد، تغيير ستايل سكشن، ونسخة موبايل أحسن.",
  new5: "تعديل نصوص الكروت والقوايم والأسئلة والتابات على الصفحة مباشرة.",
  kb: [
    ["Ctrl+Z / Ctrl+Shift+Z", "تراجع / إعادة"], ["Ctrl+C / Ctrl+X / Ctrl+V", "نسخ / قص / لصق"], ["Ctrl+D", "تكرار"],
    ["Delete", "حذف"], ["↑ ↓", "العنصر اللي قبل / بعد"], ["← →", "الأب / أول ابن"], ["Alt+↑ / Alt+↓", "حرّك لفوق / لتحت"],
    ["Enter", "عدّل النص"], ["Esc", "إلغاء / الأب"], ["Ctrl+S", "احفظ دلوقتي"], ["Ctrl+K", "دوّر في العناصر"], ["?", "المساعدة دي"],
  ] as [string, string][],
  // AI
  aiPage: "ابنيلي صفحة كاملة", aiPageHint: "اوصف الصفحة: لمين، إيه الخدمة، والعرض لو فيه. هنبنيها من سكشنات المكتبة بألوان عيادتك وبياناتها.",
  aiRestyle: "غيّر ستايل السكشن ده", aiRestyleHint: "نفس الكلام والصور، شكل جديد (مثلاً: أهدى، أفخم، بخلفية غامقة).",
  aiMobile: "اعمل نسخة للموبايل أحسن", aiMobileHint: "بنعدّل مقاسات الموبايل بس (مسافات، خطوط، ترتيب)، والكمبيوتر زي ما هو.",
  aiStyleWords: "الستايل اللي عايزه", aiNotDeployed: "الميزة دي لسه بتتفعّل على السيرفر. جرّب كمان شوية.",
  aiPageAdded: "اتضافت {n} سكشن", aiApplied: "اتطبق · Ctrl+Z يرجعه", aiWithImage: "صورة من المكتبة (اختياري)",
  // checks
  chk_img_heavy: "صورة تقيلة ({kb} KB) من غير مقاسات للموبايل", chk_img_total: "صور الصفحة كتير ({mb} MB) — صغّر أو شيل شوية",
  chk_media_gone: "صورة اتحذفت من المكتبة", sectionsCap: "الصفحة وصلت {n} سكشن (الحد)",
};

const EN: typeof AR = {
  folders: "Folders", allPictures: "All pictures", noFolder: "No folder", newFolder: "New folder", folderName: "Folder name",
  rename: "Rename", removeFolder: "Remove folder (pictures stay)", moveTo: "Move to", moved: "Moved {n} pictures",
  sort: "Sort", sort_new: "Newest", sort_old: "Oldest", sort_big: "Largest", sort_small: "Smallest",
  filter: "Show", filter_all: "All", filter_used: "Used", filter_unused: "Not used", filter_noalt: "No description",
  selected: "{n} selected", selectAll: "Select all", clearSel: "Clear selection", deleteN: "Delete {n}",
  confirmDel: "Delete {n} pictures? This cannot be undone; the space is freed.", deletedN: "Deleted {n} pictures · freed {size}",
  refusedTitle: "These pictures are in use and were not deleted", refusedHint: "Remove them from these places (and save), then delete.",
  inUse: "Used in:", useDraft: "Page “{x}” (draft)", useVersion: "Published version {x} (can be rolled back to)",
  useTheme: "Site theme (logo or icon)", useBlock: "Saved block “{x}”", delBlocked: "In use — remove it from the pages first",
  crop: "Crop & rotate", cropTitle: "Crop and rotate", rotL: "Rotate left", rotR: "Rotate right", free: "Free",
  saveCopy: "Save as a new picture", cropNote: "Saved as a new picture; the original stays until it is unused and you delete it.",
  cropSaved: "New picture saved", derived: "A cropped copy of another picture", sizes: "Phone sizes: {w}",
  noSizes: "No smaller sizes (the picture is small already)", addedBy: "Uploaded by {x}", replaceHint: "Pick the picture that replaces it on every page",
  storageKinds: "Storage by kind",
  libSearch: "Search: hero, prices, doctors, dental…", purpose: "Purpose", vertical: "Specialty", templatesPages: "Page templates",
  vertical_all: "All", vertical_general: "General", vertical_dental: "Dental", vertical_derma: "Dermatology & cosmetic",
  vertical_pediatrics: "Pediatrics", vertical_physio: "Physiotherapy",
  cat_hero: "Hero", cat_services: "Services", cat_doctors: "Doctors", cat_trust: "Trust", cat_offers: "Offers", cat_social: "Reviews & results",
  cat_faq: "FAQ", cat_steps: "Steps", cat_contact: "Contact", cat_cta: "Call to action", cat_footer: "Footer", cat_header: "Header",
  cat_about: "About", cat_booking: "Booking", cat_media: "Pictures & video", cat_other: "Other", cat_code: "Code",
  usePage: "Use this page", useAs: "Use it", chromeSet: "Changed on every page · Ctrl+Z undoes it", pageTemplateHint: "Added as a new page; your pages stay as they are",
  renameBlock: "Rename block", deleteBlock: "Delete block", copyToPage: "Add to page…", blockAddedTo: "Added to page “{x}”",
  confirmBlockDel: "Delete the block “{x}”? Pages that used it are not affected.",
  history: "History", historyTitle: "Version history", checkpoint: "Checkpoint", checkpointName: "Checkpoint name (optional)",
  checkpointSaved: "Checkpoint saved", drafts: "Saved drafts", versions: "Published versions", auto: "Autosave", live: "Live now",
  compare: "Compare", restore: "Restore this draft", rollback: "Roll the site back to this", restored: "Draft restored · Ctrl+Z undoes it",
  rollbackAsk: "Synapse will roll the published site back to version {n}", nowLabel: "Now (what you are editing)", byAt: "{by} · {at}",
  noHistory: "No saved versions of this page yet. Press “Checkpoint” to save a point to come back to.", historyOff: "History is not available on the server yet",
  pageMissing: "This page is not in that version",
  help: "Help", whatsNew: "What's new", shortcutsTitle: "Keyboard shortcuts",
  new1: "Picture library: folders, delete unused pictures, crop and rotate, smaller phone sizes made automatically.",
  new2: "More than 40 ready sections by purpose and specialty, search, and whole-page templates.",
  new3: "Version history: checkpoints, side-by-side compare, restore any draft.",
  new4: "AI: a whole page from one brief, restyle a section, a better phone version.",
  new5: "Edit card, list, FAQ and tab texts right on the page.",
  kb: [
    ["Ctrl+Z / Ctrl+Shift+Z", "Undo / redo"], ["Ctrl+C / Ctrl+X / Ctrl+V", "Copy / cut / paste"], ["Ctrl+D", "Duplicate"],
    ["Delete", "Delete"], ["↑ ↓", "Previous / next element"], ["← →", "Parent / first child"], ["Alt+↑ / Alt+↓", "Move up / down"],
    ["Enter", "Edit the text"], ["Esc", "Cancel / parent"], ["Ctrl+S", "Save now"], ["Ctrl+K", "Search elements"], ["?", "This help"],
  ],
  aiPage: "Build me a whole page", aiPageHint: "Describe the page: for whom, which service, the offer if any. Built from library sections with your clinic's colours and data.",
  aiRestyle: "Restyle this section", aiRestyleHint: "Same words and pictures, a new look (e.g. calmer, more premium, dark background).",
  aiMobile: "Make a better phone version", aiMobileHint: "Only the phone sizes change (spacing, type, order); desktop stays as it is.",
  aiStyleWords: "The style you want", aiNotDeployed: "This feature is still being switched on on the server. Try again later.",
  aiPageAdded: "Added {n} sections", aiApplied: "Applied · Ctrl+Z undoes it", aiWithImage: "A picture from the library (optional)",
  chk_img_heavy: "Heavy picture ({kb} KB) without phone sizes", chk_img_total: "Many picture bytes on the page ({mb} MB) — shrink or remove some",
  chk_media_gone: "A picture was deleted from the library", sectionsCap: "The page has reached {n} sections (the limit)",
};

export const STRINGS_C = { ar: AR, en: EN };
export type StringsC = typeof AR;
export const useTC = () => STRINGS_C[useStore((s) => s.ui)];
export const TC = () => STRINGS_C[getState().ui];

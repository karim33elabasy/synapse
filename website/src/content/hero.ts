import type { Locale } from './types';

export type StageCopy = { title: string; items: string[] };

export type HeroCopy = {
  locale: Locale;
  nav: { links: { href: string; label: string }[]; cta: string; switchLabel: string; switchHref: string; switchLang: string; home: string; open: string; close: string };
  eyebrow: string;
  headline: string[];
  body: string;
  primaryCta: string;
  secondaryCta: string;
  demoHref: string;
  facts: { value: string; label: string; icon: 'wallet' | 'calendar' | 'wifi' }[];
  stages: StageCopy[];
  stagesLabel: string;
  hintHover: string;
  hintTap: string;
  coreLabel: string;
  openLabel: string;
};

const DEMO_EN = 'mailto:support@bondxtech.com?subject=BondX%20demo%20request';
const DEMO_AR = 'mailto:support@bondxtech.com?subject=%D8%B9%D8%A7%D9%8A%D8%B2%20%D8%AF%D9%8A%D9%85%D9%88%20BondX';

export const heroEn: HeroCopy = {
  locale: 'en',
  nav: {
    links: [
      { href: '#platform', label: 'Platform' },
      { href: '#how', label: 'How we work' },
      { href: '#offer', label: 'Offer' },
      { href: '#faq', label: 'FAQ' },
    ],
    cta: 'Book a demo',
    switchLabel: 'عربي',
    switchHref: '/ar/',
    switchLang: 'ar',
    home: 'BondX home',
    open: 'Open menu',
    close: 'Close menu',
  },
  eyebrow: 'Built by dentists, for dental clinics',
  headline: ['Every patient,', 'followed through', 'to the final visit.'],
  body: 'BondX runs the whole patient journey for your clinic, from the first WhatsApp message to the last treatment step, and shows you the money every ad actually brought back.',
  primaryCta: 'Book a demo',
  secondaryCta: 'See how it works',
  demoHref: DEMO_EN,
  facts: [
    { value: 'No upfront fee', label: 'Pay once it pays off', icon: 'wallet' },
    { value: '90 days', label: 'To prove its value', icon: 'calendar' },
    { value: 'Works offline', label: 'Syncs when back online', icon: 'wifi' },
  ],
  stages: [
    { title: 'Every conversation', items: ['WhatsApp', 'Messenger', 'Instagram'] },
    { title: 'Clinic records', items: ['Bookings', 'Treatment plans', 'Payments'] },
    { title: 'BondX intelligence', items: ['Patient segments', 'Missed opportunities', 'Next best step'] },
    { title: 'Lifecycle flows', items: ['Reminders', 'Follow-ups', 'Recalls'] },
    { title: 'Collected revenue', items: ['Returning patients', 'Ad attribution', 'Reports'] },
  ],
  stagesLabel: 'How BondX works',
  hintHover: 'Hover to see inside BondX',
  hintTap: 'Tap to see inside BondX',
  coreLabel: 'The BondX core',
  openLabel: 'Show how BondX works inside',
};

export const heroAr: HeroCopy = {
  locale: 'ar',
  nav: {
    links: [
      { href: '#platform', label: 'المنصة' },
      { href: '#how', label: 'إزاي بنشتغل' },
      { href: '#offer', label: 'العرض' },
      { href: '#faq', label: 'أسئلة' },
    ],
    cta: 'احجز ديمو',
    switchLabel: 'English',
    switchHref: '/',
    switchLang: 'en',
    home: 'الصفحة الرئيسية لـ BondX',
    open: 'افتح القائمة',
    close: 'اقفل القائمة',
  },
  eyebrow: 'من أطباء أسنان، لعيادات الأسنان',
  headline: ['مفيش مريض', 'هيضيع منك تاني.'],
  body: 'BondX بيمسك رحلة المريض كلها في عيادتك، من أول رسالة واتساب لحد آخر خطوة في العلاج، وبيوريك كل إعلان رجّعلك كام فعلًا.',
  primaryCta: 'احجز ديمو',
  secondaryCta: 'شوف إزاي بيشتغل',
  demoHref: DEMO_AR,
  facts: [
    { value: 'من غير دفع مقدّم', label: 'بتدفع لما يجيب تمنه', icon: 'wallet' },
    { value: '90 يوم', label: 'يثبت فيهم قيمته', icon: 'calendar' },
    { value: 'شغّال من غير نت', label: 'وبيزامن أول ما يرجع', icon: 'wifi' },
  ],
  stages: [
    { title: 'كل المحادثات', items: ['واتساب', 'ماسنجر', 'إنستجرام'] },
    { title: 'ملفات العيادة', items: ['الحجوزات', 'خطط العلاج', 'المدفوعات'] },
    { title: 'ذكاء BondX', items: ['شرائح المرضى', 'الفرص الضايعة', 'الخطوة الجاية'] },
    { title: 'رحلات المتابعة', items: ['تذكيرات', 'متابعات', 'استدعاء دوري'] },
    { title: 'إيراد اتحصّل', items: ['مرضى رجعوا', 'مصدر كل حجز', 'تقارير'] },
  ],
  stagesLabel: 'إزاي BondX بيشتغل',
  hintHover: 'عدّي بالماوس عشان تشوف جوّه BondX',
  hintTap: 'دوس عشان تشوف جوّه BondX',
  coreLabel: 'قلب BondX',
  openLabel: 'وريني BondX بيشتغل إزاي من جوّه',
};

export const heroCopy = { en: heroEn, ar: heroAr } as const;

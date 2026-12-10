import type { MarketingFeatureBentoProps } from '@/components/ui/marketing-feature-bento';

export const featuresEn: MarketingFeatureBentoProps = {
  id: 'platform',
  eyebrow: 'The platform',
  title: 'A growth system for your clinic, not just practice software.',
  description:
    'Clinic management is part of BondX, but it is not why BondX exists. It exists to bring back the patients you are already losing, and to show you the money they bring.',
  cta: { label: 'See the offer', href: '#offer' },
  features: [
    {
      id: 'flows',
      size: 'lg',
      title: 'Follow-up flows for every treatment stage',
      description:
        'Each patient gets the right message at the right moment, based on what was done and what is left. Written in your clinic’s voice, educational, never a sales pitch.',
      visual: {
        type: 'flow',
        total: 6,
        ticks: ['Consult', 'Week 1', 'Month 1', 'Month 3', 'Month 6'],
        currentTag: 'Sending today',
        spans: [
          { label: 'Thank-you after consult', start: 0, duration: 0.5 },
          { label: 'Why the plan matters', start: 0.5, duration: 1.1, current: true },
          { label: 'Visit reminder', start: 1.6, duration: 0.5 },
          { label: 'Aftercare check-in', start: 2.1, duration: 1.4 },
          { label: 'Next treatment step', start: 3.5, duration: 1.2 },
          { label: 'Six-month recall', start: 5.3, duration: 0.7 },
        ],
      },
    },
    {
      id: 'inbox',
      size: 'tall',
      title: 'Every conversation in one inbox',
      description:
        'WhatsApp, Messenger and Instagram in one place, each message tied to the patient’s file. No enquiry gets forgotten.',
      visual: {
        type: 'inbox',
        messages: [
          { channel: 'whatsapp', channelLabel: 'WhatsApp', text: 'I’d like to book an ortho consult', meta: 'new patient, now' },
          { channel: 'messenger', channelLabel: 'Messenger', text: 'How much is teeth whitening?', meta: '4 min ago' },
          { channel: 'instagram', channelLabel: 'Instagram', text: 'Any slots this Saturday?', meta: '12 min ago' },
        ],
        file: { label: 'Patient file', title: 'Ortho consult, Sat 11:00', status: 'Booked' },
      },
    },
    {
      id: 'attribution',
      size: 'lg',
      title: 'Every ad pound, followed to the till',
      description:
        'From the ad to the message to the booking to the paid invoice. Finally see what each campaign actually brought in, not just how many people clicked.',
      visual: {
        type: 'attribution',
        currency: 'EGP',
        caption: 'Illustrative numbers',
        steps: [
          { label: 'Ad spend', value: '12,000', share: 0.2 },
          { label: 'Conversations', value: '214', share: 0.62 },
          { label: 'Bookings', value: '46', share: 0.4 },
          { label: 'Collected from these patients', value: '61,500', share: 1 },
        ],
      },
    },
  ],
};

export const featuresAr: MarketingFeatureBentoProps = {
  id: 'platform',
  eyebrow: 'المنصة',
  title: 'نظام نمو لعيادتك، مش مجرد برنامج إدارة.',
  description:
    'إدارة العيادة جزء من BondX، بس مش هي سبب وجوده. BondX موجود عشان يرجّعلك المرضى اللي بتخسرهم فعلًا، ويوريك الفلوس اللي بيجيبوها.',
  cta: { label: 'شوف العرض', href: '#offer' },
  features: [
    {
      id: 'flows',
      size: 'lg',
      title: 'متابعة لكل مرحلة في العلاج',
      description:
        'كل مريض بتوصله الرسالة الصح في الوقت الصح، على حسب اللي اتعمل واللي فاضل. بأسلوب عيادتك، رسائل توعية مش بيع.',
      visual: {
        type: 'flow',
        total: 6,
        ticks: ['الكشف', 'أسبوع', 'شهر', '3 شهور', '6 شهور'],
        currentTag: 'بتتبعت النهارده',
        spans: [
          { label: 'شكر بعد الكشف', start: 0, duration: 0.5 },
          { label: 'ليه الخطة مهمة', start: 0.5, duration: 1.1, current: true },
          { label: 'تذكير بالميعاد', start: 1.6, duration: 0.5 },
          { label: 'اطمئنان بعد العلاج', start: 2.1, duration: 1.4 },
          { label: 'الخطوة الجاية', start: 3.5, duration: 1.2 },
          { label: 'متابعة الـ 6 شهور', start: 5.3, duration: 0.7 },
        ],
      },
    },
    {
      id: 'inbox',
      size: 'tall',
      title: 'كل المحادثات في مكان واحد',
      description: 'واتساب وماسنجر وإنستجرام في صندوق واحد، وكل رسالة مربوطة بملف المريض. مفيش استفسار بيتنسي.',
      visual: {
        type: 'inbox',
        messages: [
          { channel: 'whatsapp', channelLabel: 'واتساب', text: 'عايز أحجز كشف تقويم', meta: 'مريض جديد، دلوقتي' },
          { channel: 'messenger', channelLabel: 'ماسنجر', text: 'التبييض بكام؟', meta: 'من 4 دقايق' },
          { channel: 'instagram', channelLabel: 'إنستجرام', text: 'فيه مواعيد يوم السبت؟', meta: 'من 12 دقيقة' },
        ],
        file: { label: 'ملف المريض', title: 'كشف تقويم، السبت 11 الصبح', status: 'اتحجز' },
      },
    },
    {
      id: 'attribution',
      size: 'lg',
      title: 'كل جنيه إعلانات، لحد الخزنة',
      description:
        'من الإعلان للرسالة للحجز للفاتورة اللي اتدفعت. أخيرًا تعرف كل حملة جابت كام فعلًا، مش بس كام واحد داس.',
      visual: {
        type: 'attribution',
        currency: 'ج.م',
        caption: 'أرقام توضيحية',
        steps: [
          { label: 'مصروف الإعلانات', value: '12,000', share: 0.2 },
          { label: 'محادثات', value: '214', share: 0.62 },
          { label: 'حجوزات', value: '46', share: 0.4 },
          { label: 'اتحصّل من المرضى دول', value: '61,500', share: 1 },
        ],
      },
    },
  ],
};

import type { Dict } from './types';

const DEMO = 'mailto:support@bondxtech.com?subject=BondX%20demo%20request';

export const en: Dict = {
  meta: {
    title: 'BondX — The growth platform for dental clinics',
    description:
      'BondX runs the whole patient journey, from the first message to a loyal patient, and ties every ad pound to money actually collected. No upfront payment.',
  },
  nav: {
    links: [
      { href: '#leak', label: 'The problem' },
      { href: '#platform', label: 'Platform' },
      { href: '#signature', label: 'How we work' },
      { href: '#offer', label: 'Offer' },
      { href: '#faq', label: 'FAQ' },
    ],
    cta: 'Book a demo',
    switchLabel: 'عربي',
    switchHref: '/ar/',
    menu: 'Menu',
    close: 'Close',
  },
  hero: {
    eyebrow: 'Clinic growth platform · Built by dentists, for dentists',
    titleA: 'No patient slips away.',
    titleB: 'No revenue leaks out.',
    lead: 'BondX runs the entire patient journey, from the first message to a loyal patient who refers friends, and shows you exactly what every ad pound brought back to the till.',
    primary: 'Book a demo',
    secondary: 'See how it works',
    assurances: ['No upfront payment', 'Pay once it pays for itself', '90 days to prove it'],
  },
  console: {
    title: 'Revenue recovery',
    live: 'Live',
    illustrative: 'Illustrative demo',
    recovered: 'Recovered this month',
    recoveredSub: 'from patients who were already lost',
    currency: 'EGP',
    stages: [
      { label: 'Asked, never booked', count: 38 },
      { label: 'Booked, no-show', count: 14 },
      { label: 'Consulted, never started', count: 21 },
      { label: 'Started, never finished', count: 9 },
    ],
    events: [
      { who: 'Ahmed S.', what: 'came back to finish his root canal', amount: '+2,400' },
      { who: 'Nourhan A.', what: 'booked a cleaning after a reminder', amount: '+650' },
      { who: 'Mahmoud K.', what: 'received his 6-month check-up message' },
      { who: 'Sara F.', what: 'started her orthodontic plan', amount: '+4,000' },
    ],
    flowsTitle: 'Flows running now',
    flows: ['Post-consultation follow-up', '6-month cleaning reminder', 'Treatment plan completion'],
  },
  facts: [
    'Built by practising dentists',
    'Keeps working when the internet drops',
    'WhatsApp, Messenger and Instagram in one inbox',
    'Arabic and English from day one',
    'Every ad pound tracked to payment',
    'Flows by treatment stage',
  ],
  leak: {
    eyebrow: 'The real problem',
    title: 'You don’t need more new patients as much as you need to stop losing the ones you have.',
    lead: 'Clinics pay for ads to bring new patients in, while quietly losing money at every stage of the patient journey.',
    stages: [
      { stage: 'Enquiry', leak: 'Reception called back too late, no booking' },
      { stage: 'Booked', leak: 'Forgot the appointment, no-show' },
      { stage: 'Consulted', leak: 'Took the treatment plan home, never started' },
      { stage: 'In treatment', leak: 'Stopped halfway, never finished' },
      { stage: 'Completed', leak: 'Nobody reminded them about check-ups' },
      { stage: 'Past patient', leak: 'Drifted away, never came back or referred' },
    ],
    note: 'Conceptual illustration of leakage stages, not real conversion rates.',
    outcome: 'BondX seals every one of these leaks, automatically.',
  },
  platform: {
    eyebrow: 'Platform',
    title: 'A complete growth system. Not just practice software.',
    lead: 'Clinic management is part of BondX, but it is not why BondX exists. It exists to turn every patient into revenue you can measure.',
    cards: {
      lifecycle: {
        title: 'Flows by treatment stage',
        body: 'Timed messages for each patient based on what was done and what is left. Educational content in your clinic’s voice, never a sales pitch.',
        steps: ['After consult', 'Day 3', 'Before visit', 'Month 6'],
      },
      attribution: {
        title: 'Every ad pound, all the way to the till',
        body: 'From ad to message to booking to paid invoice. Finally know what an ad actually brought in.',
        rows: [
          { label: 'Ad spend', value: '12,000' },
          { label: 'Bookings', value: '46' },
          { label: 'Collected', value: '61,500' },
        ],
      },
      inbox: {
        title: 'Every conversation, one inbox',
        body: 'WhatsApp, Messenger and Instagram in a single inbox tied to the patient file. No lead forgotten.',
        messages: [
          { ch: 'WhatsApp', text: 'I’d like to book an ortho consult' },
          { ch: 'Messenger', text: 'How much is whitening?' },
          { ch: 'Instagram', text: 'Any slots on Saturday?' },
        ],
      },
      clinic: {
        title: 'Full clinic management',
        body: 'Bookings, queue, invoices, cash and doctor accounts, in an interface reception understands without training.',
        chips: ['Bookings', 'Queue', 'Invoices', 'Cash', 'Doctors', 'Reports'],
      },
      offline: {
        title: 'Internet down? Work goes on',
        body: 'The clinic keeps running offline, and everything syncs the moment the connection returns.',
        status: 'Offline · 12 changes waiting to sync',
      },
      intel: {
        title: 'Numbers you can act on',
        body: 'Your most profitable services, the patients due a follow-up, and where opportunities are slipping. Powered by AI.',
        insight: '27 patients are due a routine cleaning this month',
      },
    },
  },
  signature: {
    eyebrow: 'BondX Signature',
    title: 'We build the system. You receive it running.',
    lead: 'Most software hands you empty tools and leaves you to learn and build. The BondX team sets everything up for your clinic, and you stay free to change any of it.',
    diyLabel: 'Typical software',
    diy: ['Receive empty tools', 'Learn it all yourself', 'Write messages and build flows alone', 'Hope it works'],
    bondxLabel: 'With BondX',
    steps: [
      { title: 'We analyse your clinic', body: 'We segment your patients and surface the lost opportunities at every stage.' },
      { title: 'We build in your voice', body: 'Messages, content, flows and funnels, written in the style of your clinic and doctors.' },
      { title: 'We launch and track', body: 'We switch it on and track recovered revenue as it comes in.' },
      { title: 'You own it', body: 'A ready system under your name. Edit it or extend it any time.' },
    ],
  },
  offer: {
    eyebrow: 'The offer',
    title: 'You don’t pay until BondX pays for itself.',
    lead: 'We grow when you grow. We sign and launch with no upfront payment, and BondX has to prove its value within the first 90 days.',
    zero: '0',
    zeroCaption: 'paid upfront',
    timeline: [
      { day: 'Day 0', title: 'Sign and launch', body: 'A contract with no upfront payment. We set the system up for your clinic.' },
      { day: 'First 90 days', title: 'Every pound counted', body: 'Revenue actually collected from patients BondX brought back is tracked in front of you.' },
      { day: 'Value moment', title: 'Clear maths', body: 'Once recovered revenue passes the subscription value, the annual subscription begins.' },
    ],
    yes: 'Paid for itself? Your subscription runs to the end of the year.',
    no: 'Didn’t within 90 days? We remove the system and you pay nothing.',
    fine: [
      'We count revenue actually collected, not the value of booked treatment.',
      'WhatsApp messaging costs are separate and paid by the clinic.',
      'We don’t promise a fixed growth rate. We promise you won’t pay before you see the value.',
    ],
  },
  founders: {
    eyebrow: 'Who is behind BondX',
    title: 'From one dentist to another.',
    lead: 'We are dentists first. We lived the clinic’s problems from the inside, then built the system we wished we had.',
    people: [
      {
        name: 'Dr. Sherif Farag Marwan',
        initials: 'S',
        role: 'Co-Founder · Dentist & performance marketer',
        bio: 'Media buying, lifecycle/CRM and funnels. Turns clinic marketing experience into a growth method measured in money.',
      },
      {
        name: 'Dr. Karim Elabasy',
        initials: 'K',
        role: 'Co-Founder · Dentist & builds the technology',
        bio: 'Builds the BondX platform itself: offline-first, Arabic and English, designed for real clinic reception teams.',
      },
    ],
    quote: 'Marketing agencies are our partners, not our competitors. We carry the work on from the lead all the way to the till.',
  },
  faq: {
    eyebrow: 'FAQ',
    title: 'What most doctors ask us.',
    items: [
      {
        q: 'Is BondX practice management software?',
        a: 'It includes full clinic management (bookings, queue, invoices, cash), but that is only part of it. Its main job is to recover lost opportunities and turn your patients into revenue you can measure.',
      },
      {
        q: 'How can I not pay until it pays for itself?',
        a: 'We sign and launch with no upfront payment, then track revenue actually collected from patients BondX brought back. If it passes the subscription value within 90 days the subscription starts; if not, we remove the system and you pay nothing.',
      },
      {
        q: 'Do I need to be good with technology or marketing?',
        a: 'No. Our team prepares everything: messages, content and flows. Reception uses the interface without training.',
      },
      {
        q: 'What if the clinic’s internet goes down?',
        a: 'Work carries on. BondX runs offline and syncs everything as soon as the connection is back.',
      },
      {
        q: 'What do the patient messages look like?',
        a: 'Educational, not salesy, written in your clinic’s voice. For example why a cleaning every six months matters, or a reminder of the next treatment step.',
      },
      {
        q: 'Is patient data safe?',
        a: 'Each clinic controls its own patients’ data, data is isolated between clinics and encrypted on every device, and we never use patient data or photos without consent.',
      },
    ],
  },
  final: {
    eyebrow: 'Founding clinics programme',
    title: 'Be one of the first clinics to grow with BondX.',
    lead: 'We are working with a limited number of clinics in the first phase. Book a 30-minute demo and we’ll show you where your clinic is losing opportunities.',
    primary: 'Book a demo',
    secondary: 'Email us',
    email: 'support@bondxtech.com',
  },
  footer: {
    tagline: 'The growth platform for dental clinics. Built by dentists, for dentists.',
    cols: [
      {
        title: 'Platform',
        links: [
          { href: '#platform', label: 'Features' },
          { href: '#signature', label: 'BondX Signature' },
          { href: '#offer', label: 'Offer' },
        ],
      },
      {
        title: 'Company',
        links: [
          { href: '#founders', label: 'Founders' },
          { href: DEMO, label: 'Contact' },
        ],
      },
      {
        title: 'Legal',
        links: [
          { href: '/privacy/', label: 'Privacy policy' },
          { href: '/data-deletion/', label: 'Data deletion' },
        ],
      },
    ],
    legal: 'All rights reserved.',
    entity: 'Bondx LLC',
  },
};

export const DEMO_HREF_EN = DEMO;

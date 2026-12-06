import type { Metadata } from 'next';
import { LegalPage } from '@/components/LegalPage';

export const metadata: Metadata = {
  title: 'Privacy Policy — BondX',
  description: 'How BondX handles personal data received through WhatsApp, Facebook Messenger and Instagram.',
  icons: { icon: '/favicon.svg' },
};

const MAIL = 'support@bondxtech.com';

export default function Privacy() {
  return (
    <LegalPage
      title="Privacy Policy"
      updated="Last updated: 6 December 2026"
      arTitle="سياسة الخصوصية"
      ar={
        <>
          <p>BondX برنامج لإدارة ونمو العيادات: الحجز وملفات المرضى والفواتير والرسايل على واتساب وماسنجر وإنستجرام. البيانات ملك العيادة، وإحنا بنستخدمها بس عشان نقدّم الخدمة للعيادة.</p>
          <p>بنستقبل رقم أو معرّف الشخص واسمه (لو المنصة بعتته)، والرسايل اللي بعتها للعيادة وحالتها، ولو جه من إعلان بنستقبل مرجع الإعلان. بنستخدمها عشان العيادة ترد وتربط المحادثة بالحجز وتعرف أنهي إعلان جاب مرضى. مابنبيعش أي بيانات.</p>
          <p>تقدر تطلب نسخة من بياناتك أو مسحها في أي وقت: <a href="/data-deletion/">مسح البيانات</a> أو راسلنا على <a href={`mailto:${MAIL}`}>{MAIL}</a>.</p>
        </>
      }
    >
      <p>BondX is clinic management and growth software used by medical clinics for bookings, patient records, billing and patient messaging on WhatsApp, Facebook Messenger and Instagram. BondX is operated by Bondx LLC. This policy explains what BondX does with personal data received through Meta platforms.</p>
      <h2>Who is responsible</h2>
      <p>Each clinic that uses BondX controls its patients&apos; data. BondX processes that data on the clinic&apos;s behalf, only to provide the service to that clinic.</p>
      <h2>What we receive</h2>
      <ul>
        <li>The person&apos;s platform ID (phone number, Page-scoped ID or Instagram-scoped ID) and, where the platform provides it, their profile name.</li>
        <li>Messages and attachments sent to the clinic, and their delivery and read status.</li>
        <li>If the conversation started from an ad, the ad reference Meta provides.</li>
      </ul>
      <h2>How we use it</h2>
      <p>Only to let the clinic&apos;s staff read and reply to messages, link a conversation to the person&apos;s booking or patient record, send reminders the person agreed to, and measure which ads brought patients to the clinic. We do not sell personal data or use it for any other purpose.</p>
      <h2>Sharing</h2>
      <p>Data is stored with our infrastructure provider (Supabase) and is visible only to the clinic&apos;s authorised staff. Events sent back to Meta contain hashed identifiers only, and a clinic can switch them off for any person.</p>
      <h2>Retention</h2>
      <p>Messages are kept while the clinic uses BondX, or until the person or the clinic asks for deletion.</p>
      <h2>Your rights</h2>
      <p>You can ask for a copy of your data or for its deletion at any time. See <a href="/data-deletion/">Data deletion</a>, or contact the clinic you messaged.</p>
      <h2>Contact</h2>
      <p><a href={`mailto:${MAIL}`}>{MAIL}</a> · Bondx LLC, 30 N Gould St, Ste R, Sheridan, WY 82801, USA</p>
    </LegalPage>
  );
}

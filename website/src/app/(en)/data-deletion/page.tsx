import type { Metadata } from 'next';
import { LegalPage } from '@/components/LegalPage';

export const metadata: Metadata = {
  title: 'Data Deletion — BondX',
  description: 'How to ask BondX to delete your data.',
  icons: { icon: '/favicon.svg' },
};

const MAIL = 'support@bondxtech.com';
const DEL = `mailto:${MAIL}?subject=Delete%20my%20data`;

export default function DataDeletion() {
  return (
    <LegalPage
      title="Data Deletion Instructions"
      updated="Last updated: 6 December 2026"
      arTitle="مسح البيانات"
      ar={
        <ol>
          <li>ابعت إيميل على <a href={DEL}>{MAIL}</a> بعنوان «Delete my data».</li>
          <li>اكتب اسم العيادة والرقم أو اسم الحساب اللي كلّمتها منه.</li>
          <li>هنرد عليك خلال ٧ أيام ونمسح رسايلك وبياناتك خلال ٣٠ يوم، ما عدا السجلات اللي العيادة لازم تحتفظ بيها بالقانون (زي الملفات الطبية والفواتير).</li>
        </ol>
      }
    >
      <p>If you messaged a clinic that uses BondX on WhatsApp, Facebook Messenger or Instagram and want your data deleted:</p>
      <ol>
        <li>Email <a href={DEL}>{MAIL}</a> with the subject “Delete my data”.</li>
        <li>Include the clinic&apos;s name and the phone number, Facebook name or Instagram username you used.</li>
        <li>We confirm within 7 days and delete your messages, contact details and any linked lead record within 30 days. Records a clinic must keep by law, such as medical or invoice records, are kept only as long as the law requires.</li>
      </ol>
      <p>You can also ask the clinic you contacted; they can delete your conversation from BondX.</p>
    </LegalPage>
  );
}

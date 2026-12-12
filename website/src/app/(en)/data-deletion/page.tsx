import { LegalPage } from '@/components/LegalPage';
import { COMPANY, EMAILS, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'Data Deletion',
  description: 'How to ask BondX, operated by Bondx LLC, to delete your data.',
  path: '/data-deletion/',
});

const DEL = `mailto:${EMAILS.general}?subject=Delete%20my%20data`;

export default function DataDeletion() {
  return (
    <LegalPage title="Data Deletion Instructions" updated="Last updated: December 10, 2026">
      <p>
        BondX is operated by {COMPANY.legal}, {COMPANY.entity}. If you messaged a clinic that uses BondX on WhatsApp, Facebook Messenger or Instagram and want your data deleted:
      </p>
      <ol>
        <li>Email <a href={DEL}>{EMAILS.general}</a> with the subject “Delete my data”.</li>
        <li>Include the clinic&apos;s name and the phone number, Facebook name or Instagram username you used.</li>
        <li>We confirm within 7 days and delete your messages, contact details and any linked lead record within 30 days. Records a clinic must keep by law, such as medical or invoice records, are kept only as long as the law requires.</li>
      </ol>
      <p>You can also ask the clinic you contacted; they can delete your conversation from BondX.</p>
      <h2>Postal address</h2>
      <p>{COMPANY.legal}, {COMPANY.addressLine}</p>
    </LegalPage>
  );
}

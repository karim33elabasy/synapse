import Link from 'next/link';
import { LegalPage } from '@/components/LegalPage';
import { COMPANY, EMAILS, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'Privacy Policy',
  description: 'How BondX, operated by Bondx LLC, handles personal data received through WhatsApp, Facebook Messenger and Instagram.',
  path: '/privacy/',
});

const META_ROWS = [
  ['Message content', 'Text, images and files a person sends to the clinic.', 'Shown to the clinic’s staff so they can reply, and used by the automated assistant to answer. Replies written by the assistant are disclosed to the person as automated.'],
  ['Sender ID and profile name', 'Phone number, Page-scoped ID or Instagram-scoped ID, and the name on the profile where the platform provides it.', 'To keep one conversation and one patient record per person, so a booking or reminder reaches the right person.'],
  ['Ad referral', 'The reference to the ad a conversation started from.', 'To measure which ads brought patients to the clinic and what they paid, shown to the clinic only.'],
  ['Delivery status', 'Sent, delivered and read events for messages.', 'To show staff whether a message arrived and to avoid sending duplicates.'],
  ['Comments on the clinic’s posts', 'Comments left on the clinic’s Facebook or Instagram posts.', 'So the clinic can reply to the commenter and, where the person agrees, continue the conversation.'],
];

export default function Privacy() {
  return (
    <LegalPage
      title="Privacy Policy"
      updated="Last updated: December 10, 2026"
      intro={<>BondX is clinic management and growth software, operated by {COMPANY.legal}, {COMPANY.entity}. This policy explains what BondX does with personal data received through Meta platforms: WhatsApp, Facebook Messenger and Instagram.</>}
    >
      <h2>Who is responsible</h2>
      <p>Each clinic that uses BondX is the controller of its patients&apos; data. BondX is the processor: it processes that data on the clinic&apos;s behalf and only to provide the service to that clinic.</p>
      <h2>Data we receive from Meta platforms and how we use it</h2>
      <p>Everything below is used only so the clinic can reply, book, remind (with opt-in) and measure its ads. We never sell it. When the assistant replies, the person is told the reply is automated.</p>
      <div className="table-wrap">
        <table>
          <thead>
            <tr><th>Data</th><th>What it is</th><th>How it is used</th></tr>
          </thead>
          <tbody>
            {META_ROWS.map((r) => (
              <tr key={r[0]}><td>{r[0]}</td><td>{r[1]}</td><td>{r[2]}</td></tr>
            ))}
          </tbody>
        </table>
      </div>
      <h2>How we use it</h2>
      <p>Only to let the clinic&apos;s staff read and reply to messages, link a conversation to the person&apos;s booking or patient record, send reminders the person agreed to receive, and measure which ads brought patients to the clinic. We do not sell personal data or use it for any other purpose.</p>
      <h2>Sharing</h2>
      <p>Data is stored with our infrastructure provider (Supabase) and is visible only to the clinic&apos;s authorised staff. Events sent back to Meta contain hashed identifiers only, and a clinic can switch them off for any person.</p>
      <h2>Retention</h2>
      <p>Messages are kept while the clinic uses BondX, or until the person or the clinic asks for deletion.</p>
      <h2>Your rights</h2>
      <p>You can ask for a copy of your data or for its deletion at any time. See <Link href="/data-deletion/">Data deletion</Link>, or contact the clinic you messaged.</p>
      <h2>Contact</h2>
      <p><a href={`mailto:${EMAILS.general}`}>{EMAILS.general}</a><br />{COMPANY.legal}, {COMPANY.addressLine}</p>
    </LegalPage>
  );
}

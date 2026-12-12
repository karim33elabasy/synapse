import Link from 'next/link';
import { LegalPage } from '@/components/LegalPage';
import { COMPANY, EMAILS, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'Terms of Service',
  description: 'The terms under which Bondx LLC provides BondX, clinic growth and management software, to dental clinics.',
  path: '/terms/',
});

export default function Terms() {
  return (
    <LegalPage
      title="Terms of Service"
      updated="Last updated: December 10, 2026"
      intro={<>These Terms govern use of BondX, provided by {COMPANY.legal}, {COMPANY.entity} (“BondX”, “we”, “us”). By creating an account or using the service, the clinic (“you”) agrees to them.</>}
    >
      <h2>1. The service</h2>
      <p>BondX is software for dental clinics. It brings messages from WhatsApp, Messenger and Instagram into one inbox, offers an automated assistant, keeps one record per person from first message to last visit, attributes ad spend to collected revenue, schedules follow-up by treatment stage, and provides clinic management tools such as appointments, patient files, invoices, doctor earnings and a clinic website builder. We may improve, change or retire features, and will give reasonable notice of changes that materially reduce the service you pay for.</p>

      <h2>2. Accounts</h2>
      <ul>
        <li>You must be authorised to act for the clinic and give us accurate information.</li>
        <li>You are responsible for your users, for keeping credentials confidential, and for activity under your account.</li>
        <li>Tell us promptly at <a href={`mailto:${EMAILS.support}`}>{EMAILS.support}</a> if you suspect unauthorised access.</li>
      </ul>

      <h2>3. Clinic responsibilities</h2>
      <ul>
        <li><strong>Patient consent.</strong> You are responsible for having a lawful basis to contact each person, and for obtaining and recording opt-in before sending any message that requires it, including WhatsApp reminders and follow-ups. Do not message people who have not agreed or who have opted out.</li>
        <li><strong>Accuracy and care.</strong> You are responsible for the content you send, for your clinical decisions, and for the accuracy of the records you keep in BondX.</li>
        <li><strong>Laws and regulations.</strong> You must comply with the laws that apply to your clinic, including health-data, privacy, advertising and messaging rules.</li>
        <li><strong>Assistant.</strong> The automated assistant identifies itself as automated. You must not configure it to present itself as a person or to give medical advice.</li>
      </ul>

      <h2>4. Acceptable use</h2>
      <p>You may not use BondX to send spam or unlawful, deceptive or harassing content; to break the terms of a third-party platform; to probe, disrupt or reverse engineer the service; to upload malware; or to process data you have no right to process.</p>

      <h2>5. Fees</h2>
      <p>There is no upfront fee. BondX offers one plan. The subscription becomes due only once BondX has recovered its cost in collected revenue within 90 days of the start of service, as described in the offer agreed with you. WhatsApp message costs are charged separately and are not part of the subscription. We will tell you the amounts before they apply.</p>

      <h2>6. Third-party platforms</h2>
      <p>BondX works with platforms we do not control, including Meta (WhatsApp, Messenger, Instagram and Facebook). Your use of them is subject to their own terms and policies, which you must follow. Those platforms may change or restrict access, and we are not responsible for their availability or decisions. A connected platform account remains yours.</p>

      <h2>7. Data and privacy</h2>
      <p>The clinic is the controller of the personal data of its patients and contacts, and BondX is the processor: we process that data on your behalf, on your documented instructions, to provide the service. We do not sell it. We keep it confidential, apply appropriate security measures, and help you respond to requests from the people concerned. How we handle personal data is described in the <Link href="/privacy/">Privacy Policy</Link>, and deletion requests are handled as described in <Link href="/data-deletion/">Data deletion</Link>.</p>

      <h2>8. Intellectual property</h2>
      <p>BondX, its software, design and documentation belong to {COMPANY.legal} and its licensors. We give you a limited, non-exclusive, non-transferable right to use the service during your subscription. You keep ownership of your data and content and give us the right to host and process it only to provide the service.</p>

      <h2>9. Disclaimers</h2>
      <p>BondX is business software. It is not medical advice and does not diagnose, treat or replace the judgment of a clinician. The service is provided “as is” and “as available”. We do not guarantee any particular result, including patient numbers or revenue, or that the service will be uninterrupted or error-free. Illustrative figures shown on our website are examples, not promises.</p>

      <h2>10. Limitation of liability</h2>
      <p>To the maximum extent permitted by law, BondX is not liable for indirect, incidental, special or consequential damages, or for lost profits, revenue or data. Our total liability arising out of these Terms or the service is limited to the amount you paid to us in the 12 months before the event that gave rise to the claim. Nothing in these Terms limits liability that cannot be limited by law.</p>

      <h2>11. Term and termination</h2>
      <p>These Terms apply until terminated. You may stop using the service and close your account at any time. We may suspend or terminate access if you materially breach these Terms, if required by law or a platform, or for non-payment of an amount that has become due, after reasonable notice where possible. On termination you may export your data for a reasonable period, after which we delete it as set out in the Privacy Policy, except records we must keep by law.</p>

      <h2>12. Changes to these Terms</h2>
      <p>We may update these Terms. We will post the new version here with its date and, for material changes, notify you. Continued use after the change means you accept it.</p>

      <h2>13. Governing law</h2>
      <p>These Terms are governed by the laws of the State of Wyoming, USA, without regard to conflict-of-law rules. The courts located in Wyoming have exclusive jurisdiction, except where the law gives you the right to bring a claim elsewhere.</p>

      <h2>14. Contact</h2>
      <p>{COMPANY.legal}<br />{COMPANY.addressLine}<br /><a href={`mailto:${EMAILS.support}`}>{EMAILS.support}</a> (support) · <a href={`mailto:${EMAILS.general}`}>{EMAILS.general}</a> (general)</p>
    </LegalPage>
  );
}

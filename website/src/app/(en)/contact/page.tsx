import { ContactForm } from '@/components/ContactForm';
import { COMPANY, EMAILS, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'Contact and Book a demo',
  description: 'Book a BondX demo or write to Bondx LLC for support and privacy requests.',
  path: '/contact/',
});

const WHO = [
  { k: 'General and demos', e: EMAILS.general },
  { k: 'Support', e: EMAILS.support },
  { k: 'Privacy and data requests', e: EMAILS.privacy },
];

export default function Contact() {
  return (
    <main className="pb-24 pt-[120px] lg:pt-[160px]">
      <div className="container-x grid gap-14 lg:grid-cols-12 lg:gap-20">
        <div className="lg:col-span-5">
          <p className="eyebrow">Contact</p>
          <h1 className="mt-5 text-balance font-display text-[clamp(40px,5.4vw,68px)] font-semibold leading-[1.02] tracking-[-0.045em]">Talk to a dentist who built it.</h1>
          <p className="mt-6 max-w-[44ch] text-[17px] leading-relaxed text-muted">Tell us about your clinic and we will set up a short call. Or write to the address that fits.</p>
          <dl className="mt-12 divide-y divide-line border-y border-line">
            {WHO.map((w) => (
              <div key={w.e} className="grid gap-1 py-5 sm:grid-cols-[190px_1fr] sm:gap-4">
                <dt className="text-[14px] text-muted">{w.k}</dt>
                <dd><a href={`mailto:${w.e}`} className="text-[16px] font-medium text-ink underline decoration-line underline-offset-4 hover:decoration-blue">{w.e}</a></dd>
              </div>
            ))}
            <div className="grid gap-1 py-5 sm:grid-cols-[190px_1fr] sm:gap-4">
              <dt className="text-[14px] text-muted">Address</dt>
              <dd className="text-[16px] leading-relaxed">{COMPANY.legal}<br />{COMPANY.address[0]}<br />{COMPANY.address[1]}</dd>
            </div>
          </dl>
        </div>
        <div id="demo" className="scroll-mt-28 lg:col-span-7">
          <div className="rounded-panel border border-line bg-white p-6 sm:p-10">
            <h2 className="font-display text-[26px] font-semibold tracking-[-0.03em]">Book a demo</h2>
            <p className="mb-8 mt-2 text-[15px] text-muted">A short call. We show the inbox, the patient record and the numbers.</p>
            <ContactForm />
          </div>
        </div>
      </div>
    </main>
  );
}

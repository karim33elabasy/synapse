import Link from 'next/link';
import { Reveal } from '@/components/Reveal';
import { Section } from '@/components/sections/shared';
import { COMPANY, DEMO_HREF, EMAILS, TAGLINE, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'About BondX',
  description: 'BondX is a clinic growth platform built by two dentists. Operated by Bondx LLC, a Wyoming limited liability company.',
  path: '/about/',
});

const FOUNDERS = [
  { initials: 'KE', name: 'Dr. Karim Adel Elabasy', role: 'Co-Founder', line: 'Dentist. Builds the technology.' },
  { initials: 'SM', name: 'Dr. Sherif Farag Marwan', role: 'Co-Founder', line: 'Dentist. Performance marketer.' },
];

const DOES = [
  ['Inbox and assistant', 'WhatsApp, Messenger and Instagram in one screen, with an assistant that answers and books.'],
  ['One record', 'The same person from the first message to the last visit.'],
  ['Ads to revenue', 'Ad spend set against revenue the clinic actually collected.'],
  ['Follow-up', 'The next step after each treatment, sent on its own to patients who agreed to it.'],
  ['Clinic management', 'Appointments, patient files and x-rays, invoices, doctor earnings and a clinic website. Works offline.'],
];

export default function About() {
  return (
    <main>
      <section className="pb-16 pt-[120px] lg:pb-24 lg:pt-[160px]">
        <div className="container-x grid gap-10 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <p className="eyebrow">Company</p>
            <h1 className="mt-5 max-w-[18ch] text-balance font-display text-[clamp(40px,6vw,76px)] font-semibold leading-[1.02] tracking-[-0.045em]">Built by dentists, for dental clinics.</h1>
            <p className="mt-8 max-w-[56ch] text-[19px] leading-relaxed text-muted">
              BondX is a clinic growth platform. We started it because we run clinics: we know where patients are lost between the first message and the last visit, and what it takes to stop that.
            </p>
          </div>
        </div>
      </section>

      <Section className="border-t border-line bg-white">
        <div className="grid gap-12 lg:grid-cols-12">
          <div className="lg:col-span-4">
            <p className="eyebrow">What we do</p>
            <h2 className="mt-5 max-w-[16ch] font-display text-[clamp(28px,3.4vw,40px)] font-semibold leading-[1.08] tracking-[-0.035em]">One system from the first message to the last visit.</h2>
          </div>
          <Reveal className="lg:col-span-8">
            <dl className="divide-y divide-line border-y border-line">
              {DOES.map(([k, v]) => (
                <div key={k} className="grid gap-1 py-5 sm:grid-cols-[200px_1fr] sm:gap-8">
                  <dt className="font-display text-[18px] font-semibold tracking-[-0.02em]">{k}</dt>
                  <dd className="text-[15.5px] leading-relaxed text-muted">{v}</dd>
                </div>
              ))}
            </dl>
          </Reveal>
        </div>
      </Section>

      <Section>
        <p className="eyebrow">Founders</p>
        <ul className="mt-8 grid gap-6 md:grid-cols-2">
          {FOUNDERS.map((f) => (
            <li key={f.name} className="flex items-center gap-6 rounded-card border border-line bg-white p-6 sm:p-8">
              <span aria-hidden className="inline-flex size-20 shrink-0 items-center justify-center rounded-full bg-tint font-display text-[26px] font-semibold tracking-[-0.03em] text-navy">{f.initials}</span>
              <div>
                <h3 className="font-display text-[21px] font-semibold tracking-[-0.025em]">{f.name}</h3>
                <p className="mt-1 font-mono text-[12px] uppercase tracking-[0.08em] text-blue">{f.role}</p>
                <p className="mt-2 text-[15px] text-muted">{f.line}</p>
              </div>
            </li>
          ))}
        </ul>
      </Section>

      <Section className="border-t border-line bg-white !py-[72px]">
        <div className="grid gap-10 lg:grid-cols-12">
          <div className="lg:col-span-4">
            <p className="eyebrow">Legal entity</p>
          </div>
          <dl className="grid gap-y-5 sm:grid-cols-[180px_1fr] lg:col-span-8">
            <dt className="text-[14px] text-muted">Company</dt>
            <dd className="text-[16px]">{COMPANY.legal}, {COMPANY.entity}</dd>
            <dt className="text-[14px] text-muted">Product</dt>
            <dd className="text-[16px]">BondX · {TAGLINE}</dd>
            <dt className="text-[14px] text-muted">Address</dt>
            <dd className="text-[16px]">{COMPANY.address[0]}<br />{COMPANY.address[1]}</dd>
            <dt className="text-[14px] text-muted">Email</dt>
            <dd className="text-[16px]"><a className="text-blue underline decoration-blue/30 underline-offset-4 hover:decoration-blue" href={`mailto:${EMAILS.general}`}>{EMAILS.general}</a></dd>
          </dl>
        </div>
        <div className="mt-12 flex flex-wrap gap-3">
          <Link href={DEMO_HREF} className="inline-flex h-12 items-center rounded-full bg-blue px-7 text-[15px] font-medium text-white hover:bg-[#1f62e0]">Book a demo</Link>
          <Link href="/contact/" className="inline-flex h-12 items-center rounded-full border border-line px-7 text-[15px] font-medium hover:border-ink/30">Contact</Link>
        </div>
      </Section>
    </main>
  );
}

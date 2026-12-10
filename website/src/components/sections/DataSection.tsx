import Link from 'next/link';
import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';

const ROWS = [
  { t: 'The clinic owns the data', d: 'Your patients’ data belongs to your clinic. BondX processes it on your behalf, to run the service for you.' },
  { t: 'We never sell data', d: 'Not to advertisers, not to anyone else.' },
  { t: 'Meta messages have one purpose', d: 'They are used only to reply, to book and to remind. Reminders go to patients who agreed to them.' },
  { t: 'Patients can ask for deletion', d: 'A patient or the clinic can ask for a copy or for deletion at any time.' },
];

export function DataSection() {
  return (
    <Section id="data" className="border-t border-line bg-white">
      <div className="grid gap-12 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-5">
          <SectionHead index="08" eyebrow="Data" title="Your data, and your patients’ data." />
          <Reveal delay={0.1} className="mt-8 flex flex-wrap gap-x-6 gap-y-3 text-[15px]">
            <Link href="/privacy/" className="font-medium text-blue underline decoration-blue/30 underline-offset-4 hover:decoration-blue">Privacy Policy</Link>
            <Link href="/data-deletion/" className="font-medium text-blue underline decoration-blue/30 underline-offset-4 hover:decoration-blue">Data deletion</Link>
          </Reveal>
        </div>
        <Reveal className="lg:col-span-7" delay={0.1}>
          <ul className="divide-y divide-line border-y border-line">
            {ROWS.map((r) => (
              <li key={r.t} className="grid gap-2 py-6 sm:grid-cols-[1fr_1.3fr] sm:gap-8">
                <h3 className="font-display text-[19px] font-semibold tracking-[-0.01em]">{r.t}</h3>
                <p className="text-[15.5px] leading-relaxed text-muted">{r.d}</p>
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </Section>
  );
}

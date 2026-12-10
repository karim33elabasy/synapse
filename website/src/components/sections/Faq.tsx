import { Plus } from 'lucide-react';
import { Section, SectionHead } from './shared';
import { Reveal } from '../Reveal';

export const FAQS = [
  { q: 'What does BondX cost?', a: 'There is no upfront fee. There is one plan, and its subscription becomes due only once BondX has recovered its cost in collected revenue within 90 days. WhatsApp message costs are separate.' },
  { q: 'What if it does not recover its cost in 90 days?', a: 'Then the subscription does not become due.' },
  { q: 'Does the assistant talk to my patients?', a: 'It answers common questions and books visits. It tells people it is automated, gives no medical advice, and hands the conversation to your staff when it should.' },
  { q: 'How do I connect WhatsApp, Messenger and Instagram?', a: 'You connect WhatsApp and your Facebook and Instagram pages in one click, through Meta’s own sign-in.' },
  { q: 'Who owns the patient data?', a: 'Your clinic does. BondX processes it on your behalf and never sells it. Patients can ask for a copy or for deletion at any time.' },
  { q: 'Who receives the reminders?', a: 'Only patients who agreed to receive messages from your clinic. Getting and recording that consent is the clinic’s responsibility, and BondX keeps the record with the patient.' },
  { q: 'Does it work without internet?', a: 'Yes. You keep working offline, and everything syncs when the connection returns.' },
  { q: 'Is BondX only for dental clinics?', a: 'It is built by dentists, for dental clinics, and the follow-up flows follow dental treatments.' },
];

export function Faq() {
  return (
    <Section id="faq">
      <div className="grid gap-12 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-4">
          <SectionHead index="09" eyebrow="FAQ" title="Questions clinics ask first." />
        </div>
        <Reveal className="lg:col-span-8" delay={0.1}>
          <div className="divide-y divide-line border-y border-line">
            {FAQS.map((f) => (
              <details key={f.q} className="group py-1">
                <summary className="flex cursor-pointer list-none items-center justify-between gap-6 py-5 text-left [&::-webkit-details-marker]:hidden">
                  <span className="font-display text-[19px] font-semibold tracking-[-0.02em]">{f.q}</span>
                  <Plus className="size-5 shrink-0 text-muted transition-transform duration-300 group-open:rotate-45" strokeWidth={1.6} aria-hidden />
                </summary>
                <p className="max-w-[62ch] pb-6 text-[16px] leading-relaxed text-muted">{f.a}</p>
              </details>
            ))}
          </div>
        </Reveal>
      </div>
    </Section>
  );
}

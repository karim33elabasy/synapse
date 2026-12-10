import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';

const STEPS = [
  { n: '1', t: 'Connect', d: 'Connect WhatsApp and your Facebook and Instagram pages in one click, through Meta’s own sign-in.' },
  { n: '2', t: 'We set it up', d: 'We set up the follow-ups, the content and the clinic website with you.' },
  { n: '3', t: 'You run the clinic', d: 'You treat patients and watch the numbers. The follow-up runs in the background.' },
];

export function HowItStarts() {
  return (
    <Section id="how" className="border-t border-line bg-white">
      <SectionHead index="07" eyebrow="How we start" title="Three steps, and the first is one click." />
      <ol className="relative mt-10 grid gap-9 lg:mt-16 lg:grid-cols-3 lg:gap-10">
        <span aria-hidden className="absolute start-0 top-[22px] hidden h-px w-full bg-line lg:block" />
        {STEPS.map((s, i) => (
          <Reveal key={s.n} delay={i * 0.1}>
            <li className="relative">
              <span className="relative z-10 inline-flex size-11 items-center justify-center rounded-full border border-line bg-white font-mono text-[14px] text-blue">{s.n}</span>
              <h3 className="mt-4 font-display text-[22px] lg:mt-6 lg:text-[24px] font-semibold tracking-[-0.01em]">{s.t}</h3>
              <p className="mt-3 max-w-[38ch] text-[16px] leading-relaxed text-muted">{s.d}</p>
            </li>
          </Reveal>
        ))}
      </ol>
    </Section>
  );
}

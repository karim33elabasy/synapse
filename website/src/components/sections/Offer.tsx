import Link from 'next/link';
import { Reveal } from '../Reveal';
import { Section } from './shared';
import { DEMO_HREF } from '@/lib/site';

const TERMS = [
  { k: 'Upfront', v: 'No fee to start.' },
  { k: 'Window', v: 'BondX has 90 days to recover its cost in collected revenue.' },
  { k: 'Then', v: 'The subscription becomes due only once it has. One plan.' },
  { k: 'Messages', v: 'WhatsApp message costs are separate.' },
];

export function Offer() {
  return (
    <Section id="offer" className="!pt-0">
      <Reveal>
        <div className="relative overflow-hidden rounded-panel bg-deep px-6 py-14 text-white sm:px-12 lg:px-16 lg:py-20">
          <div aria-hidden className="absolute -right-32 -top-32 size-[480px] rounded-full bg-[radial-gradient(closest-side,rgb(34_184_216/0.22),transparent)]" />
          <div aria-hidden className="absolute -bottom-40 left-1/3 size-[420px] rounded-full bg-[radial-gradient(closest-side,rgb(91_69_232/0.28),transparent)]" />
          <div className="relative grid gap-12 lg:grid-cols-12">
            <div className="lg:col-span-6">
              <p className="eyebrow !text-white/50">Offer</p>
              <h2 className="mt-5 text-balance font-display text-[clamp(36px,5vw,64px)] font-semibold leading-[1.02] tracking-[-0.014em] !text-white">Pay once it pays for itself.</h2>
              <p className="mt-6 max-w-[44ch] text-[17px] leading-relaxed text-white/65">There is no price list because there is nothing to pay before BondX has earned it back for your clinic.</p>
              <Link href={DEMO_HREF} className="mt-9 inline-flex h-12 items-center rounded-full bg-white px-7 text-[15px] font-medium text-deep transition-colors hover:bg-tint">
                Book a demo
              </Link>
            </div>
            <dl className="divide-y divide-white/10 border-y border-white/10 lg:col-span-6 lg:col-start-7 lg:self-center">
              {TERMS.map((t) => (
                <div key={t.k} className="grid gap-1 py-5 sm:grid-cols-[120px_1fr] sm:gap-6">
                  <dt className="font-mono text-[12px] uppercase tracking-[0.08em] text-cyan">{t.k}</dt>
                  <dd className="text-[16px] leading-relaxed text-white/85">{t.v}</dd>
                </div>
              ))}
            </dl>
          </div>
        </div>
      </Reveal>
    </Section>
  );
}

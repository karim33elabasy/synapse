import type { ReactNode } from 'react';
import { Reveal } from '../Reveal';

export function SectionHead({ index, eyebrow, title, lead, className = '' }: { index?: string; eyebrow: string; title: ReactNode; lead?: ReactNode; className?: string }) {
  return (
    <Reveal className={className}>
      <p className="eyebrow flex items-center gap-3">
        {index && <span className="text-blue">{index}</span>}
        <span aria-hidden className="h-px w-8 bg-line" />
        {eyebrow}
      </p>
      <h2 className="mt-5 max-w-[22ch] text-balance font-display text-[clamp(32px,4.2vw,52px)] font-semibold leading-[1.05] tracking-[-0.018em]">{title}</h2>
      {lead && <p className="mt-6 max-w-[56ch] text-[17px] leading-relaxed text-muted">{lead}</p>}
    </Reveal>
  );
}

export function Proof({ items }: { items: { k: string; v: string }[] }) {
  return (
    <dl className="mt-10 divide-y divide-line border-y border-line">
      {items.map((i) => (
        <div key={i.k} className="grid gap-1 py-4 sm:grid-cols-[160px_1fr] sm:gap-6">
          <dt className="font-mono text-[12px] uppercase tracking-[0.08em] text-ink">{i.k}</dt>
          <dd className="text-[15px] leading-relaxed text-muted">{i.v}</dd>
        </div>
      ))}
    </dl>
  );
}

/** The simulations draw their own window and carry their own "Illustrative data" tag, so no second frame or caption here. */
export function SimFrame({ children }: { children: ReactNode; caption?: string }) {
  return <div className="relative">{children}</div>;
}

export function Section({ id, children, className = '' }: { id?: string; children: ReactNode; className?: string }) {
  return (
    <section id={id} className={`py-16 md:py-24 lg:py-[128px] ${className}`}>
      <div className="container-x">{children}</div>
    </section>
  );
}

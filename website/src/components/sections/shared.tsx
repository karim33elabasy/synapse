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
      <h2 className="mt-5 max-w-[22ch] text-balance font-display text-[clamp(32px,4.2vw,52px)] font-semibold leading-[1.05] tracking-[-0.035em]">{title}</h2>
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

export function SimFrame({ children, caption }: { children: ReactNode; caption?: string }) {
  return (
    <div className="relative">
      <div aria-hidden className="absolute -inset-4 -z-10 rounded-[32px] bg-tint/70 sm:-inset-6" />
      <div className="overflow-hidden rounded-card border border-line bg-white shadow-[0_30px_60px_-40px_rgb(20_39_90/0.35)]">{children}</div>
      {caption && <p className="mt-6 font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted/80">{caption}</p>}
    </div>
  );
}

export function Section({ id, children, className = '' }: { id?: string; children: ReactNode; className?: string }) {
  return (
    <section id={id} className={`py-[88px] lg:py-[128px] ${className}`}>
      <div className="container-x">{children}</div>
    </section>
  );
}

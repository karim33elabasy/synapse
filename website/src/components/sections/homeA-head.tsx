'use client';

import type { ReactNode } from 'react';
import { Reveal } from '../Reveal';

/** Section heading in the live site's style, with a dark variant. Eyebrows are Latin product phrases in both locales. */
export function HomeAHead({ eyebrow, title, lead, dark = false, className = '', wide = false }: { eyebrow: string; title: ReactNode; lead?: ReactNode; dark?: boolean; className?: string; wide?: boolean }) {
  return (
    <Reveal className={className}>
      <p className={`eyebrow flex items-center gap-3 ${dark ? '!text-white/60' : ''}`}>
        <span aria-hidden className="h-px w-8 bg-gradient-to-r from-blue to-violet rtl:bg-gradient-to-l" />
        <span dir="ltr">{eyebrow}</span>
      </p>
      <h2 className={`mt-5 text-balance font-display text-[clamp(30px,4.2vw,52px)] font-semibold leading-[1.06] tracking-[-0.018em] rtl:leading-[1.35] rtl:tracking-normal ${wide ? 'max-w-[24ch]' : 'max-w-[20ch]'} ${dark ? '!text-white' : ''}`}>{title}</h2>
      {lead && <p className={`mt-6 max-w-[58ch] text-[17px] leading-relaxed ${dark ? 'text-white/65' : 'text-muted'}`}>{lead}</p>}
    </Reveal>
  );
}

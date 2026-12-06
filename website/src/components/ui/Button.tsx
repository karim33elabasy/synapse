import clsx from 'clsx';
import { ArrowRight } from 'lucide-react';
import type { ReactNode } from 'react';

type Props = { href: string; children: ReactNode; variant?: 'primary' | 'secondary' | 'ghost'; size?: 'md' | 'lg'; arrow?: boolean; className?: string };

export function Button({ href, children, variant = 'primary', size = 'md', arrow, className }: Props) {
  return (
    <a
      href={href}
      className={clsx(
        'group relative inline-flex items-center justify-center gap-2 whitespace-nowrap rounded-full font-medium transition-all duration-200 ease-out',
        size === 'lg' ? 'h-12 px-6 text-[15px]' : 'h-10 px-4 text-sm',
        variant === 'primary' &&
          'bg-brand-500 text-white shadow-glow-brand hover:bg-brand-400 [box-shadow:inset_0_1px_0_rgba(255,255,255,.25),0_0_0_1px_rgba(255,77,94,.5),0_10px_36px_-10px_rgba(238,27,46,.8)]',
        variant === 'secondary' && 'border border-line-strong bg-white/[0.04] text-fg backdrop-blur hover:bg-white/[0.08]',
        variant === 'ghost' && 'text-fg-2 hover:text-fg',
        className,
      )}
    >
      {children}
      {arrow && (
        <ArrowRight className="rtl-flip h-4 w-4 transition-transform duration-200 group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
      )}
    </a>
  );
}

export function Eyebrow({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <span className={clsx('inline-flex items-center gap-2 rounded-full border border-line-strong bg-white/[0.03] px-3 py-1 text-[13px] text-fg-2', className)}>
      <span className="relative flex h-1.5 w-1.5">
        <span className="absolute inset-0 animate-pulse-ring rounded-full bg-navy-500" />
        <span className="relative h-1.5 w-1.5 rounded-full bg-navy-400" />
      </span>
      {children}
    </span>
  );
}

export function SectionHeader({ eyebrow, title, lead, className, center }: { eyebrow: string; title: string; lead?: string; className?: string; center?: boolean }) {
  return (
    <div className={clsx('max-w-3xl', center && 'mx-auto text-center', className)}>
      <Eyebrow>{eyebrow}</Eyebrow>
      <h2 className="mt-5 font-display text-[32px] font-semibold leading-[1.1] tracking-[-0.025em] text-fg md:text-[46px]">{title}</h2>
      {lead && <p className={clsx('mt-5 text-[17px] leading-relaxed text-fg-2 md:text-lg', center ? 'mx-auto max-w-2xl' : 'max-w-2xl')}>{lead}</p>}
    </div>
  );
}

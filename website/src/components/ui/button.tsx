import Link from 'next/link';
import type { ReactNode } from 'react';
import { cn } from '@/lib/utils';

type Props = { href: string; children: ReactNode; variant?: 'primary' | 'secondary' | 'ghost' | 'onDark'; className?: string; external?: boolean };

const base = 'inline-flex h-12 items-center justify-center gap-2 rounded-full px-6 text-[15px] font-medium transition-[background-color,box-shadow,border-color,color] duration-200';
const styles = {
  primary: 'bg-blue text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_10px_24px_-12px_rgb(45_116_245/0.7)] hover:bg-[#1f62e0]',
  secondary: 'border border-line bg-white text-ink hover:border-ink/30',
  ghost: 'text-ink hover:text-blue',
  onDark: 'border border-white/20 text-white hover:border-white/50',
};

export function Button({ href, children, variant = 'primary', className, external }: Props) {
  const cls = cn(base, styles[variant], className);
  if (external || href.startsWith('mailto:') || href.startsWith('http')) {
    return (
      <a href={href} className={cls} {...(external ? { rel: 'noopener' } : {})}>
        {children}
      </a>
    );
  }
  return (
    <Link href={href} className={cls}>
      {children}
    </Link>
  );
}

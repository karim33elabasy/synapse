import clsx from 'clsx';

/** BondX mark: a navy crescent bonded to a red disc, separated by a thin gap. */
export function LogoMark({ className, tone = 'dark' }: { className?: string; tone?: 'dark' | 'light' }) {
  const crescent = tone === 'dark' ? '#EEF1FA' : '#06215F';
  return (
    <svg viewBox="0 0 520 340" className={className} aria-hidden="true">
      <defs>
        <mask id={`bx-gap-${tone}`}>
          <rect width="520" height="340" fill="#fff" />
          <circle cx="345" cy="170" r="183" fill="#000" />
        </mask>
      </defs>
      <circle cx="170" cy="170" r="165" fill={crescent} mask={`url(#bx-gap-${tone})`} />
      <circle cx="345" cy="170" r="165" fill="#EE1B2E" />
    </svg>
  );
}

export function Logo({ className, tone = 'dark' }: { className?: string; tone?: 'dark' | 'light' }) {
  return (
    <span className={clsx('inline-flex items-center gap-2.5', className)} dir="ltr">
      <LogoMark tone={tone} className="h-[18px] w-auto" />
      <span
        className={clsx(
          'font-logo text-[15px] font-semibold tracking-[0.16em]',
          tone === 'dark' ? 'text-fg' : 'text-navy-900',
        )}
      >
        BONDX
      </span>
    </span>
  );
}

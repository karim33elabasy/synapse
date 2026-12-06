export function Facts({ items }: { items: string[] }) {
  const row = [...items, ...items];
  return (
    <section className="relative border-y border-line bg-ink-900/40 py-5" aria-label="BondX">
      <div className="overflow-hidden [mask-image:linear-gradient(90deg,transparent,#000_12%,#000_88%,transparent)]" dir="ltr">
        <ul className="flex w-max animate-marquee gap-12 pe-12 hover:[animation-play-state:paused]">
          {row.map((f, i) => (
            <li key={i} className="flex items-center gap-12 whitespace-nowrap text-[15px] text-fg-2">
              <span>{f}</span>
              <svg viewBox="0 0 520 340" className="h-2 w-auto opacity-60" aria-hidden>
                <circle cx="170" cy="170" r="165" fill="#4F74FF" />
                <circle cx="345" cy="170" r="165" fill="#EE1B2E" />
              </svg>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}

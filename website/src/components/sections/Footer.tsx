import type { Dict } from '@/content';
import { Logo } from '../ui/Logo';

export function Footer({ t, home }: { t: Dict['footer']; home: string }) {
  const resolve = (href: string) => (href.startsWith('#') ? `${home}${href}` : href);
  return (
    <footer className="border-t border-line">
      <div className="container grid gap-12 py-16 md:grid-cols-[1.5fr_repeat(3,1fr)]">
        <div>
          <a href={home} aria-label="BondX"><Logo /></a>
          <p className="mt-4 max-w-xs text-[14px] leading-relaxed text-fg-3">{t.tagline}</p>
        </div>
        {t.cols.map((c) => (
          <div key={c.title}>
            <p className="text-[13px] font-medium text-fg">{c.title}</p>
            <ul className="mt-4 space-y-2.5">
              {c.links.map((l) => (
                <li key={l.label}>
                  <a href={resolve(l.href)} className="text-[14px] text-fg-3 transition-colors hover:text-fg">{l.label}</a>
                </li>
              ))}
            </ul>
          </div>
        ))}
      </div>
      <div className="container flex flex-col justify-between gap-2 border-t border-line py-6 text-[13px] text-fg-3 sm:flex-row">
        <p>© 2026 {t.entity}. {t.legal}</p>
        <p dir="ltr">bondxtech.com</p>
      </div>
    </footer>
  );
}

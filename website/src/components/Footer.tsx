import Link from 'next/link';
import { Logo } from './Logo';
import { APP_URL, COMPANY, EMAILS, LEGAL_LINKS, STORE_URL, TAGLINE } from '@/lib/site';

export function Footer() {
  return (
    <footer className="bg-deep text-white/70">
      <div className="container-x pb-28 pt-16 sm:pb-24 lg:pt-20">
        <div className="grid gap-12 lg:grid-cols-[1.3fr_1fr_1fr_1fr]">
          <div>
            <Logo onDark />
            <p className="mt-5 max-w-[30ch] text-[15px] leading-relaxed text-white/60">{TAGLINE}</p>
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">Company</h3>
            <address className="mt-4 text-[15px] not-italic leading-relaxed">
              {COMPANY.legal}
              <br />
              {COMPANY.address[0]}
              <br />
              {COMPANY.address[1]}
            </address>
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">Write to us</h3>
            <ul className="mt-3 text-[15px] [&_a]:inline-flex [&_a]:min-h-11 [&_a]:items-center">
              {Object.values(EMAILS).map((e) => (
                <li key={e}>
                  <a href={`mailto:${e}`} className="text-white/85 underline decoration-white/20 underline-offset-4 transition-colors hover:text-white hover:decoration-white/60">
                    {e}
                  </a>
                </li>
              ))}
            </ul>
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">Links</h3>
            <ul className="mt-3 text-[15px] [&_a]:inline-flex [&_a]:min-h-11 [&_a]:items-center">
              {LEGAL_LINKS.map((l) => (
                <li key={l.href}>
                  <Link href={l.href} className="transition-colors hover:text-white">
                    {l.label}
                  </Link>
                </li>
              ))}
              <li>
                <a href={APP_URL} rel="noopener" className="transition-colors hover:text-white">
                  Log in
                </a>
              </li>
              <li>
                <a href={STORE_URL} target="_blank" rel="noopener" className="transition-colors hover:text-white">
                  Download for Windows
                </a>
              </li>
            </ul>
          </div>
        </div>
        <div className="mt-14 flex flex-col gap-2 border-t border-white/10 pt-6 text-[13.5px] text-white/50 sm:flex-row sm:justify-between">
          <p>© 2026 {COMPANY.legal}. All rights reserved.</p>
          <p>BondX is a product of {COMPANY.legal}, {COMPANY.entity}.</p>
        </div>
      </div>
    </footer>
  );
}

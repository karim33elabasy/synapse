'use client';

import Link from 'next/link';
import { Logo } from './Logo';
import { useT } from '@/lib/i18n';
import { APP_URL, BASE, COMPANY, EMAILS, STORE_URL, path, type PageKey } from '@/lib/site';

const PAGES: PageKey[] = ['home', 'features', 'partnership', 'about', 'contact', 'demo'];

export function Footer() {
  const t = useT();
  const ar = t.locale === 'ar';
  const L = ar
    ? { company: 'الشركة', write: 'راسلنا', terms: 'الشروط والأحكام', login: 'تسجيل الدخول', download: 'تحميل لويندوز', product: 'بوندكس منتج من', demo: t.cta }
    : { company: 'Company', write: 'Write to us', terms: 'Terms', login: 'Log in', download: 'Download for Windows', product: 'BondX is a product of', demo: t.cta };
  const pageLabel = (p: PageKey) => (p === 'demo' ? L.demo : t.nav[p as 'home' | 'features' | 'partnership' | 'about' | 'contact']);
  const a = 'transition-colors hover:text-white';

  return (
    <footer className="bg-deep text-white/70">
      <div className="container-x pb-28 pt-16 sm:pb-24 lg:pt-20">
        <div className="grid gap-12 sm:grid-cols-2 lg:grid-cols-[1.3fr_1fr_1fr_1fr]">
          <div>
            <Logo onDark />
            <p className="mt-5 max-w-[30ch] text-[17px] font-medium leading-relaxed text-white/85">{t.slogan}</p>
            <p className="eyebrow mt-3 !text-white/45" dir="ltr">{t.brandLine}</p>
            {BASE && <p className="mt-5 inline-flex rounded-full border border-white/15 px-3 py-1 text-[12px] text-white/55">{t.footer.preview}</p>}
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">{t.footer.pages}</h3>
            <ul className="mt-3 text-[15px] [&_a]:inline-flex [&_a]:min-h-11 [&_a]:items-center">
              {PAGES.map((p) => (
                <li key={p}>
                  <Link href={path(t.locale, p)} className={a}>{pageLabel(p)}</Link>
                </li>
              ))}
            </ul>
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">{t.footer.legal}</h3>
            <ul className="mt-3 text-[15px] [&_a]:inline-flex [&_a]:min-h-11 [&_a]:items-center">
              <li><Link href={path('en', 'privacy')} className={a}>{t.footer.privacy}</Link></li>
              <li><Link href={path('en', 'terms')} className={a}>{L.terms}</Link></li>
              <li><Link href={path('en', 'deletion')} className={a}>{t.footer.deletion}</Link></li>
              <li><a href={APP_URL} rel="noopener" className={a}>{L.login}</a></li>
              <li><a href={STORE_URL} target="_blank" rel="noopener" className={a}>{L.download}</a></li>
            </ul>
          </div>
          <div>
            <h3 className="eyebrow !text-white/45">{L.write}</h3>
            <ul className="mt-3 text-[15px] [&_a]:inline-flex [&_a]:min-h-11 [&_a]:items-center">
              {Object.values(EMAILS).map((e) => (
                <li key={e}>
                  <a href={`mailto:${e}`} dir="ltr" className="text-white/85 underline decoration-white/20 underline-offset-4 transition-colors hover:text-white hover:decoration-white/60">{e}</a>
                </li>
              ))}
            </ul>
            <h3 className="eyebrow mt-6 !text-white/45">{L.company}</h3>
            <address dir="ltr" className="mt-3 text-[14.5px] not-italic leading-relaxed text-start">
              {COMPANY.legal}
              <br />
              {COMPANY.address[0]}
              <br />
              {COMPANY.address[1]}
            </address>
          </div>
        </div>
        <div className="mt-14 flex flex-col gap-2 border-t border-white/10 pt-6 text-[13.5px] text-white/50 sm:flex-row sm:justify-between">
          <p>{t.footer.rights}</p>
          {ar ? <p>بوندكس منتج من <span dir="ltr">{COMPANY.legal}</span>، شركة ذات مسؤولية محدودة في ولاية وايومنغ.</p> : <p>BondX is a product of {COMPANY.legal}, {COMPANY.entity}.</p>}
        </div>
      </div>
    </footer>
  );
}

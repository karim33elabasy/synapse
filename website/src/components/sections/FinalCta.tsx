import Link from 'next/link';
import { Reveal } from '../Reveal';
import { Mark } from '../Logo';
import { DEMO_HREF, EMAILS, STORE_URL } from '@/lib/site';

export function FinalCta() {
  return (
    <section className="border-t border-line bg-white py-[88px] lg:py-[128px]">
      <div className="container-x">
        <Reveal className="grid items-center gap-10 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <Mark className="h-9 w-auto" />
            <h2 className="mt-8 max-w-[18ch] text-balance font-display text-[clamp(36px,5.2vw,68px)] font-semibold leading-[1.02] tracking-[-0.014em]">See your own clinic in BondX.</h2>
            <p className="mt-6 max-w-[50ch] text-[17px] leading-relaxed text-muted">A short call with the team that built it. We show the inbox, the record and the numbers, and answer what you ask.</p>
          </div>
          <div className="flex flex-col items-start lg:col-span-4 lg:justify-self-end">
            <Link href={DEMO_HREF} className="inline-flex h-14 items-center rounded-full bg-blue px-9 text-[16px] font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_14px_30px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0]">
              Book a demo
            </Link>
            <a href={STORE_URL} target="_blank" rel="noopener" className="mt-3 inline-flex h-14 items-center gap-2.5 rounded-full border border-line bg-white px-7 text-[16px] font-medium text-ink transition-colors hover:border-ink/30">
              <svg aria-hidden="true" viewBox="0 0 24 24" className="size-[18px]" fill="currentColor"><path d="M3 5.5 10.5 4.4v7H3zm8.5-1.2L21 3v8.4h-9.5zM3 12.6h7.5v7L3 18.5zm8.5 0H21V21l-9.5-1.3z"/></svg>
              <span className="flex flex-col leading-tight"><span className="text-[11px] font-normal text-muted">Get it from</span>Microsoft Store</span>
            </a>
            <p className="mt-4 text-[14px] text-muted">or write to <a className="text-ink underline decoration-line underline-offset-4 hover:decoration-ink" href={`mailto:${EMAILS.general}`}>{EMAILS.general}</a></p>
          </div>
        </Reveal>
      </div>
    </section>
  );
}

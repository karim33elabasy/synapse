'use client';

import { useRef, type MouseEvent } from 'react';
import Link from 'next/link';
import { Plus } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';
import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';
import { Fwd } from './homeB-kit';

const BO = {
  en: 'Is your question not here? Tap me and ask. I answer about the platform right away.',
  ar: 'سؤالك مش موجود هنا؟ دوس عليّا واسألني، وأنا أرد عليك عن المنصة على طول.',
};

/** One question. A native <details>, so it works without scripts; with them it opens and closes smoothly. */
function Item({ q, a }: { q: string; a: string }) {
  const details = useRef<HTMLDetailsElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const anim = useRef<Animation | null>(null);

  const toggle = (e: MouseEvent) => {
    const d = details.current;
    const b = body.current;
    if (!d || !b || typeof b.animate !== 'function' || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    e.preventDefault();
    anim.current?.cancel();
    const opening = !d.open || d.dataset.closing === '1';
    const from = d.open ? b.getBoundingClientRect().height : 0;
    if (opening) {
      d.open = true;
      delete d.dataset.closing;
    } else {
      d.dataset.closing = '1';
    }
    const to = opening ? b.scrollHeight : 0;
    const an = b.animate(
      [
        { height: `${from}px`, opacity: opening ? 0 : 1 },
        { height: `${to}px`, opacity: opening ? 1 : 0 },
      ],
      { duration: 340, easing: 'cubic-bezier(0.22, 1, 0.36, 1)' },
    );
    anim.current = an;
    an.onfinish = () => {
      if (!opening) {
        d.open = false;
        delete d.dataset.closing;
      }
      anim.current = null;
    };
  };

  return (
    <details ref={details} className="group py-1">
      <summary onClick={toggle} className="flex min-h-11 cursor-pointer list-none items-center justify-between gap-6 rounded-control py-5 text-start [&::-webkit-details-marker]:hidden">
        <span className="font-display text-[18px] font-semibold leading-snug tracking-[-0.01em] transition-colors group-open:text-blue group-data-[closing]:text-ink lg:text-[19px]">{q}</span>
        <span className="grid size-9 shrink-0 place-items-center rounded-full border border-line text-muted transition-colors duration-300 group-open:border-blue/30 group-open:bg-tint group-open:text-blue group-data-[closing]:border-line group-data-[closing]:bg-transparent group-data-[closing]:text-muted">
          <Plus className="size-[18px] transition-transform duration-300 group-open:rotate-45 group-data-[closing]:rotate-0" strokeWidth={1.6} aria-hidden />
        </span>
      </summary>
      <div ref={body} className="overflow-hidden">
        <p className="max-w-[62ch] pb-6 text-[16px] leading-relaxed text-muted">{a}</p>
      </div>
    </details>
  );
}

/** 10. FAQs. */
export function Faq() {
  const site = useT();
  const t = site.faq;
  return (
    <Section id="faq">
      <div className="grid gap-12 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-4">
          <div className="lg:sticky lg:top-28">
            <SectionHead eyebrow={t.eyebrow} title={t.title} />
            <Reveal delay={0.1} className="mt-8">
              <p className="max-w-[36ch] text-[16px] leading-relaxed text-muted">{t.more}</p>
              <Link href={path(site.locale, 'contact')} className="group mt-3 inline-flex min-h-11 items-center gap-2 text-[15px] font-medium text-blue">
                <span className="underline decoration-blue/30 underline-offset-4 transition-colors group-hover:decoration-blue">{site.nav.contact}</span>
                <Fwd className="transition-transform duration-300 group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
              </Link>
            </Reveal>
            <BoGuide text={BO} size={52} className="mt-8" />
          </div>
        </div>
        <Reveal className="lg:col-span-8" delay={0.1}>
          <div className="divide-y divide-line border-y border-line">
            {t.items.map(([q, a]) => (
              <Item key={q} q={q} a={a} />
            ))}
          </div>
        </Reveal>
      </div>
    </Section>
  );
}

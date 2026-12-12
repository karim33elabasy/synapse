'use client';

import { Check, MessageCircle } from 'lucide-react';
import { BoAvatar } from '@/components/orb/BoAvatar';
import { openBoChat } from '@/lib/bo';
import { useT } from '@/lib/i18n';
import { cn } from '@/lib/utils';
import { Mark } from '../Logo';
import { Reveal } from '../Reveal';
import { Bi, DemoButton } from './homeB-kit';

const BO = {
  en: { ask: 'Ask Bo', line: 'Not ready to book yet? Ask me anything about the platform first.' },
  ar: { ask: 'اسأل Bo', line: 'لسه مش جاهز تحجز؟ اسألني الأول أي حاجة عن المنصة.' },
};

/**
 * 11. The closing call to action.
 * `minimal` is the compact band other pages mount at their end.
 */
export function FinalCta({ minimal = false }: { minimal?: boolean }) {
  const site = useT();
  const t = site.final;
  const bo = BO[site.locale];

  const pills = (
    <ul className="flex flex-wrap gap-x-5 gap-y-2">
      {t.pills.map((p) => (
        <li key={p} className="inline-flex items-center gap-2 text-[14px] text-muted">
          <span className="grid size-[18px] place-items-center rounded-full bg-success/12 text-success">
            <Check aria-hidden className="size-3" strokeWidth={2.6} />
          </span>
          <Bi>{p}</Bi>
        </li>
      ))}
    </ul>
  );

  const askBo = (
    <button
      type="button"
      onClick={openBoChat}
      className={cn(
        'inline-flex items-center gap-2.5 rounded-full border border-line bg-white ps-2 pe-6 font-medium text-ink transition-colors hover:border-ink/30',
        minimal ? 'h-12 text-[15px]' : 'h-14 text-[16px]',
      )}
    >
      <BoAvatar state="idle" size={minimal ? 32 : 38} follow={false} />
      {bo.ask}
    </button>
  );

  if (minimal) {
    return (
      <section id="demo-cta" className="border-t border-line bg-white py-14 lg:py-20">
        <div className="container-x">
          <Reveal className="relative overflow-hidden rounded-panel border border-line bg-gradient-to-br from-white via-white to-tint px-6 py-9 sm:px-10 lg:flex lg:items-center lg:justify-between lg:gap-12 lg:px-14 lg:py-12">
            <div aria-hidden className="hair-grid pointer-events-none absolute inset-0 [mask-image:radial-gradient(60%_120%_at_100%_50%,black,transparent)] rtl:[mask-image:radial-gradient(60%_120%_at_0%_50%,black,transparent)]" />
            <div className="relative">
              <p className="eyebrow !text-blue"><Bi>{t.kicker}</Bi></p>
              <h2 className="mt-3 max-w-[20ch] text-balance font-display text-[clamp(28px,3.4vw,40px)] font-semibold leading-[1.08] tracking-[-0.016em]">{t.title}</h2>
              <div className="mt-5">{pills}</div>
            </div>
            <div className="relative mt-8 flex flex-wrap items-center gap-3 lg:mt-0 lg:shrink-0">
              <DemoButton />
              {askBo}
            </div>
          </Reveal>
        </div>
      </section>
    );
  }

  return (
    <section id="demo-cta" className="relative overflow-hidden border-t border-line bg-white py-[88px] lg:py-[128px]">
      <div aria-hidden className="hair-grid pointer-events-none absolute inset-0 [mask-image:radial-gradient(55%_75%_at_50%_100%,black,transparent)]" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 bottom-0 h-[70%] bg-[radial-gradient(50%_80%_at_50%_100%,rgb(45_116_245/0.12),transparent_70%)]" />
      <div aria-hidden className="pointer-events-none absolute -end-24 top-10 size-[420px] rounded-full bg-[radial-gradient(closest-side,rgb(107_78_235/0.10),transparent)]" />

      <div className="container-x relative">
        <Reveal className="grid items-end gap-12 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <Mark className="h-9 w-auto" />
            <p className="eyebrow mt-8 flex items-center gap-3 !text-blue">
              <span aria-hidden className="h-px w-8 bg-blue/40" />
              <Bi>{t.kicker}</Bi>
            </p>
            <h2 className="mt-5 max-w-[16ch] text-balance font-display text-[clamp(38px,5.6vw,76px)] font-semibold leading-[1.02] tracking-[-0.018em]">{t.title}</h2>
            <p className="mt-6 max-w-[54ch] text-[17px] leading-relaxed text-muted lg:text-[18px]">{t.body}</p>
            <div className="mt-9 flex flex-wrap items-center gap-3">
              <DemoButton large />
              {askBo}
            </div>
            <div className="mt-6">{pills}</div>
          </div>

          {/* Bo, inviting a question before the booking */}
          <div className="lg:col-span-4">
            <div className="relative mx-auto flex max-w-[340px] flex-col items-center text-center lg:ms-auto lg:me-0">
              <p className="relative rounded-[20px] rounded-ee-[6px] border border-line bg-white px-5 py-4 text-start text-[15.5px] leading-relaxed text-ink shadow-[0_18px_40px_-22px_rgb(10_16_48/0.45)]">
                <MessageCircle aria-hidden className="mb-2 size-4 text-blue" strokeWidth={1.8} />
                {bo.line}
              </p>
              <button type="button" onClick={openBoChat} aria-label={bo.ask} title={bo.ask} className="group relative mt-5 self-end rounded-full transition-transform duration-300 hover:-translate-y-1 hover:scale-105">
                <span aria-hidden className="absolute inset-[-22%] rounded-full bg-blue/25 blur-2xl transition-opacity group-hover:opacity-100" />
                <BoAvatar state="happy" size={112} className="relative" />
              </button>
            </div>
          </div>
        </Reveal>

        <p className="mt-16 border-t border-line pt-6 font-mono text-[12px] uppercase tracking-[0.1em] text-muted lg:mt-24">
          <Bi>{t.commitment}</Bi>
        </p>
      </div>
    </section>
  );
}

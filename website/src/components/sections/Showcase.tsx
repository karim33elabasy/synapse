'use client';

import { useId, useRef, useState, type KeyboardEvent } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { Bot, ClipboardList, TrendingUp } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { useRtl, useT } from '@/lib/i18n';
import { path } from '@/lib/site';
import { cn } from '@/lib/utils';
import { Reveal } from '../Reveal';
import { AdsSimSlot, InboxSimSlot } from '../slots';
import PlatformDevice from '../ui/platform-device';
import { Section, SectionHead } from './shared';
import { Bi, EASE, TextLink } from './homeB-kit';

const ICONS = { mgmt: ClipboardList, mkt: TrendingUp, ai: Bot } as const;
type TabKey = keyof typeof ICONS;

/** What Bo says about the visual of each tab. */
const BO: Record<TabKey, { en: string; ar: string }> = {
  mgmt: { en: 'This is the clinic system everything else runs on. Hover or tap the device to look inside.', ar: 'ده سيستم العيادة اللي كل حاجة تانية شغالة عليه. قرّب من الجهاز أو دوس عليه وشوف اللي جواه.' },
  mkt: { en: 'Here every patient keeps the source they came from, so you can see what your marketing brings back.', ar: 'هنا كل مريض محتفظ بالمصدر اللي جه منه، فتقدر تشوف التسويق بيرجّعلك إيه.' },
  ai: { en: 'This is me at work: I answer common questions, book the visit, and hand over to your team when I should.', ar: 'ده أنا وأنا شغال: برد على الأسئلة المتكررة، بحجز الميعاد، وبسلّم المحادثة لفريقك وقت اللزوم.' },
};

/** 06. Features & Capabilities: three tabs, each with its points and a live product illustration. */
export function Showcase() {
  const site = useT();
  const t = site.showcase;
  const rtl = useRtl();
  const reduce = useReducedMotion();
  const uid = useId();
  const [tab, setTab] = useState(0);
  const tabs = useRef<(HTMLButtonElement | null)[]>([]);
  const cur = t.tabs[tab];
  const key = cur.key as TabKey;

  const onKey = (e: KeyboardEvent<HTMLButtonElement>) => {
    const fwd = rtl ? 'ArrowLeft' : 'ArrowRight';
    const back = rtl ? 'ArrowRight' : 'ArrowLeft';
    let next = -1;
    if (e.key === fwd) next = (tab + 1) % t.tabs.length;
    else if (e.key === back) next = (tab - 1 + t.tabs.length) % t.tabs.length;
    else if (e.key === 'Home') next = 0;
    else if (e.key === 'End') next = t.tabs.length - 1;
    if (next < 0) return;
    e.preventDefault();
    setTab(next);
    tabs.current[next]?.focus();
  };

  return (
    <Section id="features" className="overflow-x-clip">
      <div className="grid gap-8 lg:grid-cols-12 lg:items-end lg:gap-16">
        <SectionHead className="lg:col-span-7" eyebrow={t.eyebrow} title={t.title} />
        <Reveal className="lg:col-span-5" delay={0.1}>
          <p className="max-w-[52ch] text-[17px] leading-relaxed text-muted">{t.body}</p>
        </Reveal>
      </div>

      <Reveal delay={0.1} className="mt-10 lg:mt-14">
        <div role="tablist" aria-label={t.eyebrow} className="-mx-5 flex gap-2 overflow-x-auto px-5 pb-1 [scrollbar-width:none] sm:mx-0 sm:px-0 [&::-webkit-scrollbar]:hidden">
          {t.tabs.map((x, i) => {
            const Icon = ICONS[x.key as TabKey];
            const on = tab === i;
            return (
              <button
                key={x.key}
                ref={(el) => {
                  tabs.current[i] = el;
                }}
                type="button"
                role="tab"
                id={`${uid}-tab-${i}`}
                aria-selected={on}
                aria-controls={`${uid}-panel`}
                tabIndex={on ? 0 : -1}
                onClick={(e) => {
                  setTab(i);
                  e.currentTarget.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: reduce ? 'auto' : 'smooth' });
                }}
                onKeyDown={onKey}
                className={cn(
                  'relative inline-flex h-12 shrink-0 items-center gap-2.5 rounded-full border px-5 text-[15px] font-medium transition-colors duration-300',
                  on ? 'border-transparent text-white' : 'border-line bg-white text-ink hover:border-ink/30',
                )}
              >
                {on && <motion.span layoutId={`${uid}-pill`} className="absolute inset-0 rounded-full bg-navy shadow-[0_12px_26px_-14px_rgb(20_39_90/0.9)]" transition={{ duration: reduce ? 0 : 0.45, ease: EASE }} />}
                <Icon aria-hidden className="relative size-[18px]" strokeWidth={1.7} />
                <span className="relative"><Bi>{x.label}</Bi></span>
              </button>
            );
          })}
        </div>
      </Reveal>

      <div id={`${uid}-panel`} role="tabpanel" aria-labelledby={`${uid}-tab-${tab}`} tabIndex={0} className="mt-8 rounded-panel lg:mt-10">
        <AnimatePresence mode="wait" initial={false}>
          <motion.div
            key={cur.key}
            initial={reduce ? false : { opacity: 0, y: 14 }}
            animate={{ opacity: 1, y: 0 }}
            exit={reduce ? undefined : { opacity: 0, y: -8 }}
            transition={{ duration: 0.4, ease: EASE }}
            className="grid items-center gap-10 lg:grid-cols-12 lg:gap-12"
          >
            <div className="lg:col-span-4">
              <h3 className="font-display text-[26px] font-semibold tracking-[-0.015em] lg:text-[30px]"><Bi>{cur.label}</Bi></h3>
              <ul className="mt-6 divide-y divide-line border-y border-line">
                {cur.items.map((x, i) => (
                  <motion.li
                    key={x}
                    initial={reduce ? false : { opacity: 0, x: rtl ? 10 : -10 }}
                    animate={{ opacity: 1, x: 0 }}
                    transition={{ duration: 0.45, ease: EASE, delay: 0.08 + i * 0.05 }}
                    className="group flex items-center gap-4 py-3.5"
                  >
                    <span dir="ltr" className="font-mono text-[12px] text-blue">{String(i + 1).padStart(2, '0')}</span>
                    <span className="text-[16.5px] font-medium text-ink"><Bi>{x}</Bi></span>
                  </motion.li>
                ))}
              </ul>
              <TextLink href={path(site.locale, 'features')} className="mt-6">{t.explore}</TextLink>
            </div>

            <div className="min-w-0 lg:col-span-8">
              <div className="relative">
                <div aria-hidden className="pointer-events-none absolute -inset-8 -z-10 rounded-[40px] bg-[radial-gradient(closest-side,rgb(45_116_245/0.10),transparent)]" />
                {key === 'mgmt' && (
                  <div className="mx-auto w-full max-w-[560px] lg:-my-8 lg:max-w-[600px]">
                    <PlatformDevice />
                  </div>
                )}
                {key === 'mkt' && <AdsSimSlot className="w-full" />}
                {key === 'ai' && <InboxSimSlot className="w-full" />}
              </div>
              <BoGuide key={key} text={BO[key]} size={52} className="mt-6" />
            </div>
          </motion.div>
        </AnimatePresence>
      </div>
    </Section>
  );
}

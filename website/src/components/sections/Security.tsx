'use client';

import { useRef } from 'react';
import { useInView } from 'motion/react';
import { ClipboardList, Database, FileText, KeyRound, LockKeyhole, MessagesSquare, ShieldCheck, UserCheck, WalletCards } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';
import { cn } from '@/lib/utils';
import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';
import { Bi, TextLink } from './homeB-kit';

const ITEM_ICONS = [ShieldCheck, UserCheck, KeyRound, Database];
const CHIP_ICONS = [FileText, WalletCards, MessagesSquare, ClipboardList];

const CSS = `
@keyframes hb-orbit { to { transform: rotate(360deg); } }
@keyframes hb-orbit-back { to { transform: rotate(-360deg); } }
@keyframes hb-ring { 0% { transform: scale(0.55); opacity: 0.55; } 100% { transform: scale(1.5); opacity: 0; } }
.hb-orbit { animation: hb-orbit 44s linear infinite; }
.hb-orbit-back { animation: hb-orbit-back 44s linear infinite; }
.hb-ring { animation: hb-ring 4.2s ease-out infinite; }
.hb-paused .hb-orbit, .hb-paused .hb-orbit-back, .hb-paused .hb-ring { animation-play-state: paused; }
@media (prefers-reduced-motion: reduce) { .hb-orbit, .hb-orbit-back, .hb-ring { animation: none; } .hb-ring { opacity: 0; } }
`;

/** 09. Data & Security. */
export function Security() {
  const site = useT();
  const t = site.security;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.1 });

  return (
    <Section id="security" className="border-t border-line bg-white">
      <style dangerouslySetInnerHTML={{ __html: CSS }} />
      <div className="grid items-center gap-12 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-6">
          <SectionHead eyebrow={t.eyebrow} title={t.title} lead={t.body} />
          <Reveal delay={0.1}>
            <ul className="mt-10 grid border-s border-t border-line sm:grid-cols-2">
              {t.items.map((x, i) => {
                const Icon = ITEM_ICONS[i];
                return (
                  <li key={x.title} className="flex gap-4 border-b border-e border-line bg-white p-5">
                    <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-control bg-tint text-navy">
                      <Icon className="size-5" strokeWidth={1.6} aria-hidden />
                    </span>
                    <div className="min-w-0">
                      <h3 className="font-display text-[17px] font-semibold tracking-[-0.01em]"><Bi>{x.title}</Bi></h3>
                      <p className="mt-1 text-[14.5px] leading-relaxed text-muted">{x.body}</p>
                    </div>
                  </li>
                );
              })}
            </ul>
          </Reveal>
          <Reveal delay={0.15} className="mt-6 flex flex-wrap gap-x-8 gap-y-1">
            <TextLink href={path('en', 'privacy')}>{site.footer.privacy}</TextLink>
            <TextLink href={path('en', 'deletion')}>{site.footer.deletion}</TextLink>
          </Reveal>
        </div>

        {/* the shield, with what it protects in orbit around it */}
        <Reveal className="lg:col-span-6" delay={0.1}>
          <div ref={ref} dir="ltr" className={cn('relative mx-auto aspect-square w-full max-w-[520px]', !inView && 'hb-paused')}>
            <div aria-hidden className="absolute inset-0 rounded-full bg-[radial-gradient(closest-side,rgb(45_116_245/0.10),transparent_72%)]" />
            <svg aria-hidden viewBox="0 0 400 400" className="absolute inset-0 size-full">
              <circle cx="200" cy="200" r="162" fill="none" stroke="var(--color-line)" strokeDasharray="2 7" strokeLinecap="round" strokeWidth="1.5" />
              <circle cx="200" cy="200" r="112" fill="none" stroke="var(--color-line)" />
              <circle cx="200" cy="200" r="70" fill="none" stroke="rgb(45 116 245 / 0.25)" />
            </svg>
            <span aria-hidden className="hb-ring absolute inset-[30%] rounded-full border border-blue/40" />
            <span aria-hidden className="hb-ring absolute inset-[30%] rounded-full border border-blue/40 [animation-delay:2.1s]" />

            {/* orbit */}
            <ul className="hb-orbit absolute inset-[9.5%] m-0 list-none p-0">
              {t.protects.map((x, i) => {
                const Icon = CHIP_ICONS[i];
                const a = ((i / t.protects.length) * 360 + 45) * (Math.PI / 180);
                const left = (50 + 50 * Math.sin(a)).toFixed(2);
                const top = (50 - 50 * Math.cos(a)).toFixed(2);
                return (
                  <li key={x} className="absolute size-0" style={{ left: `${left}%`, top: `${top}%` }}>
                    <span className="hb-orbit-back absolute left-0 top-0 block size-0">
                      <span className="absolute left-0 top-0 inline-flex -translate-x-1/2 -translate-y-1/2 items-center gap-2 whitespace-nowrap rounded-full border border-line bg-white px-3 py-2 text-[12.5px] font-medium text-ink shadow-[0_10px_24px_-14px_rgb(10_16_48/0.5)] sm:px-3.5 sm:text-[13.5px]">
                        <Icon aria-hidden className="size-4 text-blue" strokeWidth={1.6} />
                        {x}
                      </span>
                    </span>
                  </li>
                );
              })}
            </ul>

            {/* shield */}
            <div className="absolute left-1/2 top-1/2 w-[34%] -translate-x-1/2 -translate-y-1/2">
              <svg aria-hidden viewBox="0 0 120 136" className="w-full drop-shadow-[0_22px_30px_rgb(45_116_245/0.35)]">
                <defs>
                  <linearGradient id="hb-sh" x1="0" y1="0" x2="1" y2="1">
                    <stop offset="0" stopColor="#2d74f5" />
                    <stop offset="1" stopColor="#6b4eeb" />
                  </linearGradient>
                  <linearGradient id="hb-sh2" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0" stopColor="#fff" stopOpacity="0.35" />
                    <stop offset="1" stopColor="#fff" stopOpacity="0" />
                  </linearGradient>
                </defs>
                <path d="M60 4 108 22v40c0 32-20 55-48 66C32 117 12 94 12 62V22z" fill="url(#hb-sh)" />
                <path d="M60 4 108 22v40c0 32-20 55-48 66z" fill="url(#hb-sh2)" />
                <path d="M60 14 99 28.5V62c0 26.500-16 46-39 55.500C37 108 21 88.500 21 62V28.500z" fill="none" stroke="#fff" strokeOpacity="0.35" />
              </svg>
              <LockKeyhole aria-hidden className="absolute left-1/2 top-[46%] size-[38%] -translate-x-1/2 -translate-y-1/2 text-white" strokeWidth={1.5} />
            </div>

            <p className="absolute inset-x-0 bottom-[19%] text-center font-mono text-[11px] uppercase tracking-[0.1em] text-navy sm:text-[12px]">
              <span className="rounded-full bg-white/80 px-3 py-1 backdrop-blur-sm">{t.tagline}</span>
            </p>
          </div>
        </Reveal>
      </div>
    </Section>
  );
}

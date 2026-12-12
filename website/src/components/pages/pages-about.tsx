'use client';

import { useRef } from 'react';
import { motion, useInView, useReducedMotion } from 'motion/react';
import { Cpu, HeartPulse, Megaphone } from 'lucide-react';
import { Mark } from '@/components/Logo';
import { OrbPoster } from '@/components/orb/OrbPoster';
import { useT } from '@/lib/i18n';
import { COMPANY, EMAILS } from '@/lib/site';
import { EASE } from './pages-shared';

const L = {
  en: {
    details: 'Company details',
    entity: 'Legal entity',
    entityValue: `${COMPANY.legal}, ${COMPANY.entity}`,
    address: 'Registered address',
    email: 'Email',
    support: 'Support',
  },
  ar: {
    details: 'بيانات الشركة',
    entity: 'الكيان القانوني',
    entityValue: `${COMPANY.legal}، شركة ذات مسؤولية محدودة مسجلة في ولاية وايومنغ، الولايات المتحدة`,
    address: 'العنوان المسجل',
    email: 'البريد الإلكتروني',
    support: 'الدعم',
  },
} as const;

/* Hero illustration: the Bondx orb, floating inside three slow orbits. */
export function BrandOrbit() {
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref);
  const run = !reduce && inView;
  const rings = [
    { k: 1, dot: 'bg-blue', dur: 46 },
    { k: 0.8, dot: 'bg-violet', dur: 34 },
    { k: 0.6, dot: 'bg-cyan', dur: 24 },
  ];
  return (
    <div ref={ref} aria-hidden className="relative mx-auto grid aspect-square w-full max-w-[440px] place-items-center">
      <div className="absolute inset-[8%] rounded-full bg-[radial-gradient(closest-side,rgb(107_78_235/0.16),transparent)]" />
      {rings.map((r, i) => (
        <motion.span
          key={r.k}
          className="absolute rounded-full border border-navy/10"
          style={{ width: `${r.k * 100}%`, height: `${r.k * 100}%`, rotate: i * 70 }}
          animate={run ? { rotate: i % 2 ? [i * 70, i * 70 - 360] : [i * 70, i * 70 + 360] } : undefined}
          transition={{ duration: r.dur, repeat: Infinity, ease: 'linear' }}
        >
          <span className={`absolute left-1/2 top-0 size-2.5 -translate-x-1/2 -translate-y-1/2 rounded-full ${r.dot} shadow-[0_0_0_5px_rgb(255_255_255/0.9)]`} />
          <span className={`absolute bottom-0 left-1/2 size-1.5 -translate-x-1/2 translate-y-1/2 rounded-full ${r.dot} opacity-50`} />
        </motion.span>
      ))}
      <motion.div
        className="relative w-[74%] drop-shadow-[0_34px_44px_rgb(20_39_90/0.35)]"
        animate={run ? { y: [0, -10, 0] } : undefined}
        transition={{ duration: 6, repeat: Infinity, ease: 'easeInOut' }}
      >
        <OrbPoster className="size-full" />
      </motion.div>
    </div>
  );
}

/* Healthcare + Marketing + Technology flow into one Bondx node. */
const ICONS = [HeartPulse, Megaphone, Cpu];
const TONES = ['text-blue bg-blue/10', 'text-violet bg-violet/10', 'text-cyan bg-cyan/10'];
const STROKES = ['var(--color-blue)', 'var(--color-violet)', 'var(--color-cyan)'];
const PTS = [
  [68, 62],
  [200, 62],
  [332, 62],
];

export function Converge() {
  const site = useT();
  const t = site.aboutPage;
  const ref = useRef<HTMLDivElement>(null);
  const once = useInView(ref, { once: true, amount: 0.4 });
  const visible = useInView(ref);
  const reduce = useReducedMotion();
  const flow = !reduce && visible && once;
  return (
    <div ref={ref} className="relative mx-auto w-full max-w-[540px]">
      <div className="relative">
        <svg viewBox="0 0 400 400" className="block w-full" aria-hidden>
          {PTS.map(([x, y], i) => {
            const d = `M${x} ${y + 44} C ${x} 200, 200 170, 200 262`;
            return (
              <g key={i}>
                <motion.path
                  d={d}
                  fill="none"
                  stroke={STROKES[i]}
                  strokeWidth="1.5"
                  strokeOpacity="0.35"
                  initial={reduce ? false : { pathLength: 0 }}
                  animate={once ? { pathLength: 1 } : {}}
                  transition={{ delay: 0.3 + i * 0.15, duration: 1.2, ease: EASE }}
                />
                {flow && (
                  <motion.path
                    d={d}
                    fill="none"
                    stroke={STROKES[i]}
                    strokeWidth="2.5"
                    strokeLinecap="round"
                    strokeDasharray="2 22"
                    initial={{ strokeDashoffset: 0, opacity: 0 }}
                    animate={{ strokeDashoffset: -240, opacity: 1 }}
                    transition={{ strokeDashoffset: { duration: 6, repeat: Infinity, ease: 'linear' }, opacity: { delay: 1.6, duration: 0.6 } }}
                  />
                )}
              </g>
            );
          })}
          <motion.circle
            cx="200"
            cy="312"
            fill="none"
            stroke="var(--color-blue)"
            strokeWidth="1"
            initial={{ r: 52, opacity: 0 }}
            animate={flow ? { r: [52, 84], opacity: [0.5, 0] } : { r: 52, opacity: 0 }}
            transition={{ duration: 2.6, repeat: flow ? Infinity : 0, delay: 1.6, ease: 'easeOut' }}
          />
        </svg>

        {t.perspectives.map((p, i) => {
          const Icon = ICONS[i];
          return (
            <motion.div
              key={p.title}
              initial={reduce ? false : { opacity: 0, y: 12 }}
              animate={once ? { opacity: 1, y: 0 } : {}}
              transition={{ delay: i * 0.12, duration: 0.6, ease: EASE }}
              className="absolute w-[31%] -translate-x-1/2 rounded-card border border-line bg-white px-1.5 py-3.5 text-center shadow-[0_20px_40px_-28px_rgb(20_39_90/0.5)] sm:py-4"
              style={{ left: `${(PTS[i][0] / 400) * 100}%`, top: '3%' }}
            >
              <span className={`mx-auto grid size-9 place-items-center rounded-control ${TONES[i]}`} aria-hidden>
                <Icon className="size-[18px]" strokeWidth={1.75} />
              </span>
              <p className="mt-2 text-[13.5px] font-semibold leading-tight text-ink sm:text-[15px]">{p.title}</p>
              <p className="mt-0.5 text-[10.5px] leading-snug text-muted sm:text-[12px]">{p.sub}</p>
            </motion.div>
          );
        })}

        <motion.div
          initial={reduce ? false : { opacity: 0, scale: 0.8 }}
          animate={once ? { opacity: 1, scale: 1 } : {}}
          transition={{ delay: reduce ? 0 : 1.3, duration: 0.6, ease: EASE }}
          className="absolute left-1/2 top-[78%] grid aspect-square w-[26%] -translate-x-1/2 -translate-y-1/2 place-items-center rounded-full border border-line bg-white shadow-[0_30px_60px_-24px_rgb(45_116_245/0.55)]"
        >
          <Mark className="h-auto w-[56%]" />
        </motion.div>
      </div>

      <motion.div
        initial={reduce ? false : { opacity: 0 }}
        animate={once ? { opacity: 1 } : {}}
        transition={{ delay: reduce ? 0 : 1.5, duration: 0.6 }}
        className="mt-1 text-center"
      >
        <p className="font-display text-[17px] font-semibold text-ink">{site.locale === 'ar' ? 'بوندكس' : 'Bondx'} | {site.brandLine}</p>
        <p dir="ltr" className="mt-1.5 font-mono text-[12px] uppercase tracking-[0.08em] text-blue">{t.perspectivesTag}</p>
      </motion.div>
    </div>
  );
}

/* Real company facts (used for business verification). Compact, at the end of the page. */
export function CompanyDetails() {
  const site = useT();
  const l = L[site.locale];
  const link = 'text-ink underline decoration-line underline-offset-4 transition-colors hover:decoration-blue';
  const dt = 'font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[13px] rtl:tracking-normal';
  return (
    <section aria-labelledby="company-details" className="border-t border-line bg-white py-12 lg:py-16">
      <div className="container-x grid gap-8 lg:grid-cols-12">
        <h2 id="company-details" className="eyebrow flex items-center gap-3 self-start lg:col-span-3">
          <span aria-hidden className="h-px w-8 bg-line" />
          {l.details}
        </h2>
        <dl className="grid gap-x-10 gap-y-7 sm:grid-cols-3 lg:col-span-9">
          <div>
            <dt className={dt}>{l.entity}</dt>
            <dd className="mt-2 text-[15.5px] leading-relaxed text-ink">{l.entityValue}</dd>
          </div>
          <div>
            <dt className={dt}>{l.address}</dt>
            <dd className="mt-2 text-[15.5px] leading-relaxed text-ink">
              <span dir="ltr" className="inline-block rtl:text-end">
                {COMPANY.address[0]}
                <br />
                {COMPANY.address[1]}
              </span>
            </dd>
          </div>
          <div>
            <dt className={dt}>{l.email}</dt>
            <dd className="mt-2 grid gap-1 text-[15.5px] leading-relaxed">
              <a dir="ltr" className={`${link} w-fit py-1`} href={`mailto:${EMAILS.general}`}>{EMAILS.general}</a>
              <a dir="ltr" className={`${link} w-fit py-1`} href={`mailto:${EMAILS.support}`}>{EMAILS.support}</a>
            </dd>
          </div>
        </dl>
      </div>
    </section>
  );
}

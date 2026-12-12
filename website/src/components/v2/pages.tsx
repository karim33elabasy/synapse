'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import type { FormEvent } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { CalendarCheck2, Check, Eye, HeartPulse, Mail, Megaphone, Cpu, ShieldCheck, Target } from 'lucide-react';
import { cn } from '@/lib/utils';
import { href } from '@/lib/site';
import { PageHero } from './chrome';
import { FinalCta } from './home-b';
import { WorkflowChain } from './home-a';
import { CtaButton, EASE, Head, Mark, Reveal, Section, frame, spot, useT } from './kit';

/* ================================================================
   Our Partnership Model
   ================================================================ */
export function PartnershipPage() {
  const t = useT().partnershipPage;
  return (
    <>
      <PageHero title={t.title} body={t.body} tagline={t.tagline} cta={false} aside={<ValueOrb />} />
      <HowPartnership />
      <FinalCta minimal />
    </>
  );
}

function ValueOrb() {
  const site = useT();
  const reduce = useReducedMotion();
  return (
    <div aria-hidden className="relative mx-auto aspect-square w-full max-w-[420px]">
      <svg viewBox="0 0 200 200" className="absolute inset-0 size-full">
        <defs>
          <linearGradient id="orb" x1="0" y1="1" x2="1" y2="0">
            <stop offset="0" stopColor="#1b52e8" />
            <stop offset="1" stopColor="#12b886" />
          </linearGradient>
        </defs>
        <circle cx="100" cy="100" r="86" fill="none" stroke="#d9dde7" strokeWidth="1" />
        <motion.circle
          cx="100"
          cy="100"
          r="86"
          fill="none"
          stroke="url(#orb)"
          strokeWidth="3"
          strokeLinecap="round"
          transform="rotate(-90 100 100)"
          initial={reduce ? false : { pathLength: 0 }}
          animate={{ pathLength: 1 }}
          transition={{ duration: 2.4, ease: EASE, delay: 0.4 }}
        />
        <circle cx="100" cy="100" r="62" fill="#fff" stroke="#e3e7ef" />
      </svg>
      <div className="absolute inset-0 grid place-items-center text-center">
        <div>
          <p className="font-mono text-[46px] leading-none tracking-[-0.04em] text-ink">90</p>
          <p className="mt-1 text-[13px] text-grey">{site.locale === 'ar' ? 'يوم لإثبات القيمة' : 'days to prove value'}</p>
        </div>
      </div>
    </div>
  );
}

function HowPartnership() {
  const t = useT().partnershipPage;
  const [scenario, setScenario] = useState<'yes' | 'no'>('yes');
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.4 });
  const reduce = useReducedMotion();
  // Symbolic only: where the collected-revenue line ends relative to the target (100) and the 90-day mark.
  const path = scenario === 'yes' ? 'M0 120 C60 112 110 86 160 60 S 240 20 280 14' : 'M0 120 C80 116 160 104 240 92 S 330 82 360 80';
  const outcomes = t.steps.slice(3);

  return (
    <Section id="how-it-works" tone="white" label="how-title">
      <div className={frame}>
        <Head id="how-title" eyebrow={t.howEyebrow} title={t.howTitle} />

        <ol className="mt-14 grid gap-3 md:grid-cols-3">
          {t.steps.slice(0, 3).map((s, i) => (
            <Reveal as="li" key={s.title} delay={i * 0.08}>
              <div onPointerMove={spot} className="bx-spot h-full rounded-2xl border border-line bg-page p-6">
                <p dir="ltr" className="font-mono text-[12px] text-accent rtl:text-end">{s.tag}</p>
                <p dir="ltr" className="mt-3 text-[19px] font-medium text-ink rtl:text-end">{s.title}</p>
                <p className="mt-2 text-[15px] leading-[1.65] text-grey">{s.body}</p>
              </div>
            </Reveal>
          ))}
        </ol>

        {/* symbolic meter */}
        <div ref={ref} className="mt-6 rounded-3xl border border-line bg-white p-6 sm:p-8">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <p className="text-[15px] font-medium text-ink">{t.meterLabel}</p>
            <div role="radiogroup" className="inline-flex rounded-full border border-line bg-page p-1">
              {(['yes', 'no'] as const).map((k, i) => (
                <button
                  key={k}
                  role="radio"
                  aria-checked={scenario === k}
                  onClick={() => setScenario(k)}
                  className={cn('relative h-9 rounded-full px-4 text-[13px] transition-colors', scenario === k ? 'text-white' : 'text-grey hover:text-ink')}
                >
                  {scenario === k && <motion.span layoutId="scn" className={cn('absolute inset-0 rounded-full', k === 'yes' ? 'bg-mint' : 'bg-ink')} />}
                  <span dir="ltr" className="relative">{outcomes[i].title}</span>
                </button>
              ))}
            </div>
          </div>

          <div dir="ltr" className="relative mt-6">
            <svg viewBox="0 0 400 140" preserveAspectRatio="none" className="h-44 w-full sm:h-56" aria-hidden>
              <line x1="0" y1="14" x2="400" y2="14" stroke="#e3192c" strokeDasharray="4 5" strokeWidth="1" vectorEffect="non-scaling-stroke" />
              <line x1="360" y1="0" x2="360" y2="130" stroke="#0b1736" strokeOpacity="0.25" strokeDasharray="2 4" vectorEffect="non-scaling-stroke" />
              <line x1="0" y1="130" x2="400" y2="130" stroke="#d9dde7" vectorEffect="non-scaling-stroke" />
              <motion.path
                key={scenario}
                d={path}
                fill="none"
                stroke={scenario === 'yes' ? '#12b886' : '#1b52e8'}
                strokeWidth="3"
                strokeLinecap="round"
                vectorEffect="non-scaling-stroke"
                initial={reduce ? false : { pathLength: 0 }}
                animate={inView ? { pathLength: 1 } : {}}
                transition={{ duration: 1.6, ease: EASE }}
              />

            </svg>
            <motion.span
              key={`${scenario}-dot`}
              aria-hidden
              className="absolute size-3.5 -translate-x-1/2 -translate-y-1/2 rounded-full ring-4 ring-white"
              style={{ left: scenario === 'yes' ? '70%' : '90%', top: `${((scenario === 'yes' ? 14 : 80) / 140) * 100}%`, background: scenario === 'yes' ? '#12b886' : '#1b52e8' }}
              initial={reduce ? false : { scale: 0 }}
              animate={inView ? { scale: 1 } : {}}
              transition={{ delay: 1.5, duration: 0.3 }}
            />
            <span className="absolute top-0 left-0 -translate-y-full pb-1 text-[11.5px] text-brand">{t.target}</span>
            <span className="absolute right-[10%] bottom-0 translate-x-1/2 translate-y-full pt-1 font-mono text-[11px] text-grey">Day 90</span>
            <span className="absolute bottom-0 left-0 translate-y-full pt-1 font-mono text-[11px] text-grey">Day 01</span>
          </div>

          <AnimatePresence mode="wait">
            <motion.div
              key={scenario}
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -6 }}
              transition={{ duration: 0.35 }}
              className={cn('mt-10 rounded-2xl p-5', scenario === 'yes' ? 'bg-[#ecfaf4]' : 'bg-page')}
            >
              <p dir="ltr" className="text-[17px] font-medium text-ink rtl:text-end">
                {outcomes[scenario === 'yes' ? 0 : 1].title}
              </p>
              <p className="mt-1 text-[15px] leading-[1.7] text-grey">{outcomes[scenario === 'yes' ? 0 : 1].body}</p>
            </motion.div>
          </AnimatePresence>
          <p className="mt-4 text-[12.5px] text-grey">{t.meterNote}</p>
        </div>

        {/* revenue transparency */}
        <div className="bx-dark relative mt-6 overflow-hidden rounded-3xl p-6 sm:p-10">
          <div aria-hidden className="bx-dark-grid pointer-events-none absolute inset-0" />
          <div className="relative grid items-center gap-8 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)]">
            <div>
              <h3 className="text-[26px] font-medium leading-[1.35] text-white">{t.transparencyTitle}</h3>
              <p className="mt-3 text-[16px] leading-[1.7] text-white/65">{t.transparencyBody}</p>
            </div>
            <TransparencyFlow steps={t.transparencyChain} />
          </div>
        </div>
      </div>
    </Section>
  );
}

function TransparencyFlow({ steps }: { steps: string[] }) {
  const reduce = useReducedMotion();
  return (
    <div dir="ltr" className="relative">
      <div className="absolute top-1/2 right-6 left-6 h-px -translate-y-1/2 bg-white/15 max-sm:hidden" />
      {!reduce && (
        <motion.span
          aria-hidden
          className="absolute top-1/2 size-2 -translate-y-1/2 rounded-full bg-mint shadow-[0_0_14px_#12b886] max-sm:hidden"
          animate={{ left: ['4%', '96%'] }}
          transition={{ duration: 3.2, repeat: Infinity, ease: 'easeInOut' }}
        />
      )}
      <ol className="relative grid gap-3 sm:grid-cols-4">
        {steps.map((s, i) => (
          <Reveal as="li" key={s} delay={i * 0.1}>
            <div className={cn('rounded-2xl px-4 py-4 text-center text-[13.5px] font-medium', i === steps.length - 1 ? 'bg-mint text-white' : 'bx-glass text-white')}>
              <span className="block font-mono text-[11px] opacity-60">{String(i + 1).padStart(2, '0')}</span>
              {s}
            </div>
          </Reveal>
        ))}
      </ol>
    </div>
  );
}

/* ================================================================
   About Us
   ================================================================ */
const PERSPECTIVE_ICONS = [HeartPulse, Megaphone, Cpu];

export function AboutPage() {
  const site = useT();
  const t = site.aboutPage;
  return (
    <>
      <PageHero title={t.title} body={t.body} tagline={t.tagline} cta={false} aside={<MarkOrbit />} />

      <Section id="why" tone="white" label="why-title">
        <div className={cn(frame, 'grid items-center gap-14 lg:grid-cols-2 lg:gap-20')}>
          <div>
            <Reveal>
              <h2 id="why-title" className="bx-h2 font-normal text-ink">
                {t.whyTitle}
              </h2>
            </Reveal>
            <div className="mt-8 grid gap-5">
              {t.why.map((p, i) => (
                <Reveal key={i} delay={0.06 * i}>
                  <p className={cn('text-[17px] leading-[1.8]', i === t.why.length - 1 ? 'text-ink' : 'text-grey')}>{p}</p>
                </Reveal>
              ))}
            </div>
          </div>
          <Converge />
        </div>
      </Section>

      <Section id="vision" label="vm-title">
        <div className={frame}>
          <h2 id="vm-title" className="sr-only">
            {t.visionTitle} · {t.missionTitle}
          </h2>
          <div className="grid gap-4 md:grid-cols-2">
            {[
              [t.visionTitle, t.vision, Eye],
              [t.missionTitle, t.mission, Target],
            ].map(([title, body, Icon], i) => {
              const I = Icon as typeof Eye;
              return (
                <Reveal key={title as string} delay={i * 0.08}>
                  <div className="bx-card h-full rounded-3xl p-8 sm:p-10">
                    <span className="grid size-12 place-items-center rounded-2xl bg-accent/10 text-accent">
                      <I className="size-6" strokeWidth={1.6} />
                    </span>
                    <h3 className="mt-6 text-[24px] font-medium text-ink">{title as string}</h3>
                    <p className="mt-3 text-[17px] leading-[1.85] text-grey">{body as string}</p>
                  </div>
                </Reveal>
              );
            })}
          </div>
        </div>
      </Section>

      <FinalCta minimal />
    </>
  );
}

function Converge() {
  const t = useT().aboutPage;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.4 });
  const reduce = useReducedMotion();
  const pts = [
    [70, 70],
    [200, 40],
    [330, 70],
  ];
  return (
    <div ref={ref} dir="ltr" className="relative mx-auto w-full max-w-[520px]">
      <svg viewBox="0 0 400 380" className="w-full" aria-hidden>
        {pts.map(([x, y], i) => (
          <motion.path
            key={i}
            d={`M${x} ${y + 34} C ${x} 190, 200 170, 200 248`}
            fill="none"
            stroke="#1b52e8"
            strokeWidth="1.5"
            strokeOpacity="0.6"
            initial={reduce ? false : { pathLength: 0 }}
            animate={inView ? { pathLength: 1 } : {}}
            transition={{ delay: 0.3 + i * 0.15, duration: 1.2, ease: EASE }}
          />
        ))}
        <circle cx="200" cy="290" r="44" fill="#0b1736" />
        <motion.circle cx="200" cy="290" r="44" fill="none" stroke="#1b52e8" initial={false} animate={inView && !reduce ? { r: [44, 70], opacity: [0.6, 0] } : {}} transition={{ duration: 2.4, repeat: Infinity, delay: 1.6 }} />
        <g transform="translate(200 290) scale(0.95)">
          <path d="M -1.94 -15.96 A 17.6 17.6 0 1 0 -1.94 15.96 A 19.55 19.55 0 0 1 -1.94 -15.96 Z" fill="#fff" />
          <circle cx="9.35" cy="0" r="17.6" fill="#E3192C" />
        </g>
      </svg>
      {t.perspectives.map((p, i) => {
        const Icon = PERSPECTIVE_ICONS[i];
        return (
          <motion.div
            key={p.title}
            initial={reduce ? false : { opacity: 0, y: 10 }}
            animate={inView ? { opacity: 1, y: 0 } : {}}
            transition={{ delay: i * 0.12, duration: 0.6, ease: EASE }}
            className="bx-card absolute w-[30%] -translate-x-1/2 -translate-y-1/2 rounded-2xl px-2 py-3 text-center"
            style={{ left: `${(pts[i][0] / 400) * 100}%`, top: `${(pts[i][1] / 380) * 100}%` }}
          >
            <Icon className="mx-auto size-5 text-accent" strokeWidth={1.6} />
            <p className="mt-1.5 text-[13.5px] font-medium text-ink">{p.title}</p>
            <p className="text-[11px] text-grey">{p.sub}</p>
          </motion.div>
        );
      })}
      <motion.div
        initial={reduce ? false : { opacity: 0 }}
        animate={inView ? { opacity: 1 } : {}}
        transition={{ delay: 1.5 }}
        className="mt-2 text-center"
      >
        <p className="text-[15px] font-medium text-ink">Bondx | Clinic Growth Technology</p>
        <p className="mt-1 text-[13px] text-accent">{t.perspectivesTag}</p>
      </motion.div>
    </div>
  );
}

/* ================================================================
   Contact Us
   ================================================================ */
export function ContactPage() {
  const site = useT();
  const t = site.contactPage;
  const l = site.locale;
  return (
    <>
      <PageHero title={t.title} body={t.body} cta={false} />
      <Section tone="white" className="pt-0 sm:pt-0 lg:pt-0">
        <div className={cn(frame, 'grid gap-4 pt-16 md:grid-cols-3')}>
          <Reveal>
            <a href={`mailto:${t.email}`} onPointerMove={spot} className="bx-spot bx-card group flex h-full flex-col rounded-3xl p-7">
              <Mail className="size-6 text-accent" strokeWidth={1.6} />
              <p className="mt-6 text-[13px] text-grey">{t.emailLabel}</p>
              <p dir="ltr" className="mt-1 text-[19px] font-medium text-ink group-hover:text-accent rtl:text-end">
                {t.email}
              </p>
            </a>
          </Reveal>
          <Reveal delay={0.08}>
            <div className="bx-dark relative flex h-full flex-col overflow-hidden rounded-3xl p-7">
              <CalendarCheck2 className="size-6 text-[#7393ff]" strokeWidth={1.6} />
              <p className="mt-6 text-[13px] text-white/60">{t.demoLabel}</p>
              <p className="mt-1 text-[16px] leading-[1.6] text-white">{t.demoBody}</p>
              <CtaButton href={href(l, 'demo')} size="md" className="mt-6 self-start">
                {site.cta}
              </CtaButton>
            </div>
          </Reveal>
          <Reveal delay={0.16}>
            <div className="bx-card flex h-full flex-col rounded-3xl p-7">
              <ShieldCheck className="size-6 text-accent" strokeWidth={1.6} />
              <p className="mt-6 text-[13px] text-grey">{t.privacyLabel}</p>
              <p className="mt-1 text-[15.5px] leading-[1.6] text-ink">{t.privacyBody}</p>
              <div className="mt-auto flex flex-wrap gap-x-5 gap-y-2 pt-6 text-[14px]">
                <a href={href(l, 'privacy')} className="text-accent underline decoration-accent/30 underline-offset-4">
                  {site.footer.privacy}
                </a>
                <a href={href(l, 'deletion')} className="text-accent underline decoration-accent/30 underline-offset-4">
                  {site.footer.deletion}
                </a>
              </div>
            </div>
          </Reveal>
        </div>
      </Section>
    </>
  );
}

/* ================================================================
   Book a Free Demo
   ================================================================ */
type Form = { name: string; whatsapp: string; clinic: string; role: string; type: string; country: string; dial: string };

export function DemoPage() {
  const site = useT();
  const t = site.demoPage;
  const reduce = useReducedMotion();
  const [step, setStep] = useState<1 | 2 | 3>(1);
  const [f, setF] = useState<Form>({ name: '', whatsapp: '', clinic: '', role: '', type: '', country: t.countries[0][0], dial: t.countries[0][1] });
  const [errors, setErrors] = useState<Partial<Record<keyof Form, string>>>({});
  const [day, setDay] = useState<number | null>(null);
  const [slot, setSlot] = useState<string | null>(null);
  const firstError = useRef<HTMLElement | null>(null);

  const days = useMemo(() => {
    const out: Date[] = [];
    const d = new Date();
    for (let i = 1; out.length < 6; i++) out.push(new Date(d.getFullYear(), d.getMonth(), d.getDate() + i));
    return out;
  }, []);
  const fmt = (d: Date) => d.toLocaleDateString(site.locale === 'ar' ? 'ar-EG' : 'en-GB', { weekday: 'short', day: 'numeric', month: 'short' });

  const set = (k: keyof Form, v: string) => {
    setF(prev => ({ ...prev, [k]: v }));
    if (errors[k]) setErrors(e => ({ ...e, [k]: undefined }));
  };

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const err: typeof errors = {};
    (['name', 'whatsapp', 'clinic', 'role', 'type', 'country'] as const).forEach(k => {
      if (!f[k].trim()) err[k] = t.required;
    });
    if (f.whatsapp && !/^[0-9\s-]{6,15}$/.test(f.whatsapp.trim())) err.whatsapp = t.invalidPhone;
    setErrors(err);
    const first = Object.keys(err)[0];
    if (first) {
      document.getElementById(`demo-${first}`)?.focus();
      return;
    }
    setStep(2);
  };

  const send = () => {
    const lines = [
      `Name: ${f.name}`,
      `WhatsApp: ${f.dial} ${f.whatsapp}`,
      `Clinic: ${f.clinic}`,
      `Role: ${f.role}`,
      `Clinic type: ${f.type}`,
      `Country: ${f.country}`,
      `Preferred day: ${day !== null ? days[day].toDateString() : '-'}`,
      `Preferred time: ${slot ?? '-'}`,
    ];
    window.location.href = `mailto:support@bondxtech.com?subject=${encodeURIComponent('Bondx free demo request')}&body=${encodeURIComponent(lines.join('\n'))}`;
    setStep(3);
  };

  const field = 'mt-2 h-12 w-full rounded-xl border bg-white px-4 text-[15.5px] text-ink outline-none transition-colors focus:border-accent focus:ring-4 focus:ring-accent/10';

  return (
    <section className="relative isolate overflow-hidden">
      <div aria-hidden className="pointer-events-none absolute inset-0 -z-10 bg-[radial-gradient(ellipse_60%_60%_at_15%_10%,rgb(27_82_232/0.10),transparent_70%)]" />
      <div className={cn(frame, 'grid gap-12 pt-12 pb-24 sm:pt-16 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:gap-16')}>
        <div className="lg:sticky lg:top-32 lg:self-start">
          <motion.h1
            initial={reduce ? false : { opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, ease: EASE }}
            className="bx-h1 max-w-[18ch] font-normal text-ink"
          >
            {t.title}
          </motion.h1>
          <p className="mt-6 max-w-[52ch] text-[17px] leading-[1.7] text-grey">{t.body}</p>
          <ul className="mt-8 grid gap-3 sm:grid-cols-2">
            {t.pills.map(p => (
              <li key={p} className="flex items-center gap-3 text-[15px] text-ink">
                <span className="grid size-6 place-items-center rounded-full bg-mint/15 text-[#0b8a63]">
                  <Check className="size-3.5" strokeWidth={2.5} />
                </span>
                <span dir="ltr">{p}</span>
              </li>
            ))}
          </ul>
          <div className="mt-10 hidden rounded-2xl border border-line bg-white/70 p-5 lg:block">
            <WorkflowChain k="demo" steps={['Book a Free Demo', 'Registration', 'Select Your Slot', 'Confirmation', 'Reminders', 'Attend the Demo']} />
          </div>
        </div>

        <div className="bx-card rounded-3xl p-6 sm:p-9">
          {/* stepper */}
          <ol className="flex items-center gap-3 text-[13px]">
            {[t.step1, t.step2].map((s, i) => {
              const n = i + 1;
              const on = step >= n;
              return (
                <li key={s} className="flex flex-1 items-center gap-3">
                  <span className={cn('grid size-8 shrink-0 place-items-center rounded-full font-mono text-[12px] transition-colors', on ? 'bg-ink text-white' : 'bg-ink/6 text-grey')}>
                    {step > n ? <Check className="size-4" /> : `0${n}`}
                  </span>
                  <span className={cn('font-medium', on ? 'text-ink' : 'text-grey')}>{s}</span>
                  {i === 0 && <span className={cn('h-px flex-1', step > 1 ? 'bg-ink' : 'bg-line')} />}
                </li>
              );
            })}
          </ol>

          <AnimatePresence mode="wait">
            {step === 1 && (
              <motion.form
                key="s1"
                noValidate
                onSubmit={submit}
                initial={{ opacity: 0, x: 12 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -12 }}
                transition={{ duration: 0.35, ease: EASE }}
                className="mt-8 grid gap-5 sm:grid-cols-2"
              >
                <Field id="name" label={t.fields.name} error={errors.name} className="sm:col-span-2">
                  <input id="demo-name" autoComplete="name" value={f.name} onChange={e => set('name', e.target.value)} aria-invalid={!!errors.name} aria-describedby={errors.name ? 'demo-name-err' : undefined} className={cn(field, errors.name ? 'border-brand' : 'border-line')} />
                </Field>
                <Field id="country" label={t.fields.country} error={errors.country}>
                  <select
                    id="demo-country"
                    value={f.country}
                    onChange={e => {
                      const c = t.countries.find(x => x[0] === e.target.value);
                      setF(p => ({ ...p, country: e.target.value, dial: c ? c[1] : p.dial }));
                    }}
                    className={cn(field, 'border-line')}
                  >
                    {t.countries.map(([c]) => (
                      <option key={c}>{c}</option>
                    ))}
                  </select>
                </Field>
                <Field id="whatsapp" label={t.fields.whatsapp} error={errors.whatsapp}>
                  <div dir="ltr" className="flex gap-2">
                    <input aria-label="Country code" value={f.dial} onChange={e => set('dial', e.target.value)} className={cn(field, 'w-20 shrink-0 border-line px-3 text-center font-mono')} />
                    <input id="demo-whatsapp" type="tel" inputMode="tel" autoComplete="tel-national" value={f.whatsapp} onChange={e => set('whatsapp', e.target.value)} aria-invalid={!!errors.whatsapp} aria-describedby={errors.whatsapp ? 'demo-whatsapp-err' : undefined} className={cn(field, 'font-mono', errors.whatsapp ? 'border-brand' : 'border-line')} />
                  </div>
                </Field>
                <Field id="clinic" label={t.fields.clinic} error={errors.clinic} className="sm:col-span-2">
                  <input id="demo-clinic" autoComplete="organization" value={f.clinic} onChange={e => set('clinic', e.target.value)} aria-invalid={!!errors.clinic} aria-describedby={errors.clinic ? 'demo-clinic-err' : undefined} className={cn(field, errors.clinic ? 'border-brand' : 'border-line')} />
                </Field>
                <Choice id="role" label={t.fields.role} options={t.roles} value={f.role} onChange={v => set('role', v)} error={errors.role} />
                <Choice id="type" label={t.fields.type} options={t.types} value={f.type} onChange={v => set('type', v)} error={errors.type} />
                <p className="text-[13px] leading-[1.6] text-grey sm:col-span-2">
                  {t.consent}{' '}
                  <a href={href(site.locale, 'privacy')} className="text-accent underline underline-offset-4">
                    {t.privacy}
                  </a>
                  .
                </p>
                <button type="submit" className="bx-cta group inline-flex h-14 items-center justify-center gap-2.5 rounded-full px-7 text-[16px] font-medium sm:col-span-2">
                  <span dir="ltr">{t.submit}</span> <span aria-hidden className="rtl:-scale-x-100">→</span>
                </button>
              </motion.form>
            )}

            {step === 2 && (
              <motion.div key="s2" initial={{ opacity: 0, x: 12 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -12 }} transition={{ duration: 0.35, ease: EASE }} className="mt-8">
                <h2 className="text-[22px] font-medium text-ink">{t.step2Title}</h2>
                <p className="mt-2 rounded-xl bg-accent/[0.06] p-3 text-[13.5px] leading-[1.6] text-ink/80">{t.step2Note}</p>
                <p className="mt-6 text-[13px] font-medium text-grey">{t.days}</p>
                <div className="mt-2 grid grid-cols-3 gap-2 sm:grid-cols-6">
                  {days.map((d, i) => (
                    <button
                      key={i}
                      type="button"
                      aria-pressed={day === i}
                      onClick={() => setDay(i)}
                      className={cn('rounded-xl border px-2 py-3 text-[13px] transition-colors', day === i ? 'border-ink bg-ink text-white' : 'border-line bg-white text-ink hover:border-ink/40')}
                    >
                      {fmt(d)}
                    </button>
                  ))}
                </div>
                <p className="mt-6 text-[13px] font-medium text-grey">{t.slots}</p>
                <div className="mt-2 grid grid-cols-3 gap-2">
                  {[t.morning, t.afternoon, t.evening].map(s => (
                    <button
                      key={s}
                      type="button"
                      aria-pressed={slot === s}
                      onClick={() => setSlot(s)}
                      className={cn('h-12 rounded-xl border text-[14px] transition-colors', slot === s ? 'border-ink bg-ink text-white' : 'border-line bg-white text-ink hover:border-ink/40')}
                    >
                      {s}
                    </button>
                  ))}
                </div>
                <div className="mt-8 flex flex-wrap items-center gap-3">
                  <button type="button" onClick={send} disabled={day === null || !slot} className="bx-cta inline-flex h-14 items-center rounded-full px-7 text-[16px] font-medium disabled:opacity-40">
                    {t.send}
                  </button>
                  <button type="button" onClick={() => setStep(1)} className="h-14 rounded-full px-5 text-[15px] text-grey hover:text-ink">
                    {t.back}
                  </button>
                </div>
              </motion.div>
            )}

            {step === 3 && (
              <motion.div key="s3" initial={{ opacity: 0, scale: 0.98 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 0.4, ease: EASE }} className="mt-10 text-center">
                <span className="mx-auto grid size-14 place-items-center rounded-full bg-accent/10 text-accent">
                  <Mail className="size-6" />
                </span>
                <h2 className="mt-5 text-[22px] font-medium text-ink">{t.sentTitle}</h2>
                <p className="mx-auto mt-2 max-w-[44ch] text-[15px] leading-[1.7] text-grey">{t.sentBody}</p>
                <a href={href(site.locale, 'home')} className="mt-6 inline-flex h-12 items-center rounded-full border border-line px-6 text-[15px] text-ink hover:border-ink/40">
                  {site.nav.home}
                </a>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
    </section>
  );
}

function Field({ id, label, error, className, children }: { id: string; label: string; error?: string; className?: string; children: React.ReactNode }) {
  return (
    <div className={className}>
      <label htmlFor={`demo-${id}`} className="text-[13.5px] font-medium text-ink">
        {label}
      </label>
      {children}
      {error && (
        <p id={`demo-${id}-err`} className="mt-1.5 text-[12.5px] text-brand">
          {error}
        </p>
      )}
    </div>
  );
}

function Choice({ id, label, options, value, onChange, error }: { id: string; label: string; options: string[]; value: string; onChange: (v: string) => void; error?: string }) {
  return (
    <fieldset className="sm:col-span-2">
      <legend className="text-[13.5px] font-medium text-ink">{label}</legend>
      <div className="mt-2 grid grid-cols-2 gap-2 sm:grid-cols-4">
        {options.map((o, i) => (
          <label
            key={o}
            className={cn(
              'flex h-11 cursor-pointer items-center justify-center rounded-xl border text-[14px] transition-colors has-[:focus-visible]:ring-4 has-[:focus-visible]:ring-accent/15',
              value === o ? 'border-ink bg-ink text-white' : error ? 'border-brand/60 bg-white text-ink' : 'border-line bg-white text-ink hover:border-ink/40',
            )}
          >
            <input id={i === 0 ? `demo-${id}` : undefined} type="radio" name={id} value={o} checked={value === o} onChange={() => onChange(o)} className="sr-only" />
            <span dir="ltr">{o}</span>
          </label>
        ))}
      </div>
      {error && <p className="mt-1.5 text-[12.5px] text-brand">{error}</p>}
    </fieldset>
  );
}

function MarkOrbit() {
  const reduce = useReducedMotion();
  return (
    <div aria-hidden className="relative mx-auto grid aspect-square w-full max-w-[400px] place-items-center">
      {[1, 0.74, 0.5].map((k, i) => (
        <motion.span
          key={k}
          className="absolute rounded-full border border-accent/20"
          style={{ width: `${k * 100}%`, height: `${k * 100}%` }}
          animate={reduce ? {} : { rotate: i % 2 ? -360 : 360 }}
          transition={{ duration: 50 + i * 15, repeat: Infinity, ease: 'linear' }}
        >
          <span className="absolute -top-1 left-1/2 size-2 -translate-x-1/2 rounded-full bg-accent" />
        </motion.span>
      ))}
      <div className="grid size-[34%] place-items-center rounded-full bg-white shadow-[0_30px_80px_-30px_rgb(27_82_232/0.55)]">
        <Mark className="h-10 w-auto text-navy" />
      </div>
    </div>
  );
}

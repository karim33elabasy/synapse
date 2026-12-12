'use client';

import Link from 'next/link';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { useCallback, useMemo, useRef, useState, type FormEvent, type ReactNode } from 'react';
import { AlertCircle, ArrowLeft, ArrowRight, Check, ChevronDown, Copy, Info, Loader2, MailCheck, Moon, Pencil, Sun, Sunrise } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { useT } from '@/lib/i18n';
import { CONTACT_ENDPOINT, EMAILS, path } from '@/lib/site';
import { DemoJourney } from './forms-demo-journey';

const EASE = [0.22, 1, 0.36, 1] as const;
const ENDPOINT: string = CONTACT_ENDPOINT;

type Form = { name: string; country: string; dial: string; whatsapp: string; clinic: string; role: string; type: string };
type Key = 'name' | 'whatsapp' | 'clinic' | 'role' | 'type';
type Status = 'idle' | 'sending' | 'mailto' | 'sent' | 'error';

/** Small UI labels the approved copy has no keys for. */
const L = {
  en: {
    allRequired: 'All fields are required.',
    dial: 'Country code',
    stepOf: (n: number) => `Step ${n} of 2`,
    pick: 'Please choose a preferred day and time.',
    yours: 'Your details',
    edit: 'Edit',
    sending: 'Sending…',
    okTitle: 'Request sent.',
    okBody: 'The Bondx team will confirm your demo time with you on WhatsApp. Nothing is booked until the team confirms it.',
    error: 'Could not send. Please try again, or write to',
    again: 'Open the email again',
    copy: 'Copy the request',
    copied: 'Copied',
    nothing: 'Nothing opened? Copy the request and send it to',
    bo: 'Tell us a little about your clinic, then choose a time you prefer. The team confirms it with you on WhatsApp, and nothing is booked before that.',
  },
  ar: {
    allRequired: 'كل الخانات مطلوبة.',
    dial: 'كود الدولة',
    stepOf: (n: number) => `الخطوة ${n} من 2`,
    pick: 'من فضلك اختار اليوم والوقت المفضل.',
    yours: 'بياناتك',
    edit: 'تعديل',
    sending: 'جاري الإرسال…',
    okTitle: 'طلبك اتبعت.',
    okBody: 'فريق بوندكس هيأكد معاك ميعاد الديمو على الواتساب. مفيش حجز بيتم غير لما الفريق يأكده.',
    error: 'الطلب ما اتبعتش. جرّب تاني، أو راسلنا على',
    again: 'افتح الإيميل تاني',
    copy: 'انسخ الطلب',
    copied: 'اتنسخ',
    nothing: 'مفيش حاجة فتحت؟ انسخ الطلب وابعته على',
    bo: 'عرّفنا شوية عن عيادتك، وبعدين اختار الوقت اللي يناسبك. الفريق بيأكد معاك على الواتساب، ومفيش حجز بيتم قبل كده.',
  },
} as const;

const fieldCls =
  'h-12 w-full rounded-control border bg-white px-4 text-[16px] text-ink outline-none transition-[border-color,box-shadow] placeholder:text-muted/60 focus:ring-4';
const okCls = 'border-line hover:border-ink/25 focus:border-blue focus:ring-blue/12';
const badCls = 'border-danger focus:border-danger focus:ring-danger/12';

function ErrorText({ id, children }: { id: string; children?: string }) {
  return (
    <AnimatePresence initial={false}>
      {children && (
        <motion.p
          id={id}
          initial={{ opacity: 0, height: 0 }}
          animate={{ opacity: 1, height: 'auto' }}
          exit={{ opacity: 0, height: 0 }}
          transition={{ duration: 0.2 }}
          className="overflow-hidden text-[13.5px] font-medium text-danger"
        >
          <span className="flex items-center gap-1.5 pt-2">
            <AlertCircle aria-hidden className="size-4 shrink-0" />
            {children}
          </span>
        </motion.p>
      )}
    </AnimatePresence>
  );
}

function Field({ id, label, error, className = '', children }: { id: string; label: string; error?: string; className?: string; children: ReactNode }) {
  return (
    <div className={className}>
      <label htmlFor={id} className="mb-2 block text-[14px] font-medium text-ink">
        {label}
      </label>
      {children}
      <ErrorText id={`${id}-err`}>{error}</ErrorText>
    </div>
  );
}

/** A group of radio "chips": native radios, so arrows, space and form semantics work as usual. */
function Chips({
  id,
  legend,
  options,
  value,
  onChange,
  error,
  required,
  cols = 'grid-cols-2',
  className = '',
}: {
  id: string;
  legend: string;
  options: { value: string; label: ReactNode }[];
  value: string;
  onChange: (v: string) => void;
  error?: string;
  required?: boolean;
  cols?: string;
  className?: string;
}) {
  return (
    <fieldset className={`min-w-0 ${className}`} role="radiogroup" aria-required={required} aria-invalid={!!error} aria-describedby={error ? `${id}-err` : undefined}>
      <legend className="mb-2 block text-[14px] font-medium text-ink">{legend}</legend>
      <div className={`grid gap-2 ${cols}`}>
        {options.map((o, k) => (
          <label key={o.value} className="relative cursor-pointer">
            <input
              id={`${id}-${k}`}
              type="radio"
              name={id}
              value={o.value}
              checked={value === o.value}
              onChange={() => onChange(o.value)}
              className="peer absolute inset-0 size-full cursor-pointer opacity-0"
            />
            <span
              className={`flex min-h-12 items-center justify-center gap-2 rounded-control border bg-white px-2.5 py-2 text-center text-[14.5px] font-medium leading-tight text-ink transition-[border-color,background-color,box-shadow] peer-checked:border-blue peer-checked:bg-tint peer-checked:shadow-[0_0_0_1px_var(--color-blue)] peer-focus-visible:ring-4 peer-focus-visible:ring-blue/25 ${
                error ? 'border-danger' : 'border-line peer-hover:border-ink/25'
              }`}
            >
              {o.label}
            </span>
          </label>
        ))}
      </div>
      <ErrorText id={`${id}-err`}>{error}</ErrorText>
    </fieldset>
  );
}

export function DemoPage() {
  const site = useT();
  const t = site.demoPage;
  const l = L[site.locale];
  const reduce = useReducedMotion();

  const [step, setStep] = useState<1 | 2 | 3>(1);
  const [f, setF] = useState<Form>({ name: '', country: t.countries[0][0], dial: t.countries[0][1], whatsapp: '', clinic: '', role: '', type: '' });
  const [errors, setErrors] = useState<Partial<Record<Key, string>>>({});
  const [day, setDay] = useState('');
  const [slot, setSlot] = useState('');
  const [pickError, setPickError] = useState(false);
  const [status, setStatus] = useState<Status>('idle');
  const [copied, setCopied] = useState(false);
  const moved = useRef(false);
  // Move focus to the new step's heading once it mounts, so keyboard and screen-reader users follow the change.
  const headRef = useCallback(
    (node: HTMLHeadingElement | null) => {
      if (!node || !moved.current) return;
      node.focus({ preventScroll: true });
      const top = node.closest('[data-demo-card]')?.getBoundingClientRect().top ?? 0;
      if (top < 80) window.scrollBy({ top: top - 96, behavior: reduce ? 'auto' : 'smooth' });
    },
    [reduce],
  );
  const go = (s: 1 | 2 | 3) => {
    moved.current = true;
    setStep(s);
  };

  const days = useMemo(() => {
    const now = new Date();
    return Array.from({ length: 6 }, (_, k) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + k + 1));
  }, []);
  const loc = site.locale === 'ar' ? 'ar-EG' : 'en-GB';
  const dayKey = (d: Date) => d.toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });

  const set = (k: keyof Form, v: string) => {
    setF((p) => ({ ...p, [k]: v }));
    const ek = (k === 'dial' ? 'whatsapp' : k) as Key;
    if (errors[ek]) setErrors((e) => ({ ...e, [ek]: undefined }));
  };

  const submitDetails = (e: FormEvent) => {
    e.preventDefault();
    const err: Partial<Record<Key, string>> = {};
    if (!f.name.trim()) err.name = t.required;
    if (!f.whatsapp.trim()) err.whatsapp = t.required;
    else if (!/^[0-9\s-]{6,15}$/.test(f.whatsapp.trim()) || !/^\+\d{1,4}$/.test(f.dial.trim())) err.whatsapp = t.invalidPhone;
    if (!f.clinic.trim()) err.clinic = t.required;
    if (!f.role) err.role = t.required;
    if (!f.type) err.type = t.required;
    setErrors(err);
    const first = (['name', 'whatsapp', 'clinic', 'role', 'type'] as const).find((k) => err[k]);
    if (first) {
      const dialBad = first === 'whatsapp' && f.whatsapp.trim() && !/^\+\d{1,4}$/.test(f.dial.trim());
      const id = first === 'role' || first === 'type' ? `demo-${first}-0` : dialBad ? 'demo-dial' : `demo-${first}`;
      document.getElementById(id)?.focus();
      return;
    }
    go(2);
  };

  const requestLines = () => [
    `Name: ${f.name.trim()}`,
    `WhatsApp: ${f.dial.trim()} ${f.whatsapp.trim()}`,
    `Clinic: ${f.clinic.trim()}`,
    `Role: ${f.role}`,
    `Clinic type: ${f.type}`,
    `Country: ${f.country}`,
    `Preferred day: ${day}`,
    `Preferred time: ${slot}`,
    `Site language: ${site.locale}`,
  ];
  const mailto = () => `mailto:${EMAILS.support}?subject=${encodeURIComponent('Bondx free demo request')}&body=${encodeURIComponent(requestLines().join('\n'))}`;

  const send = async (e: FormEvent) => {
    e.preventDefault();
    if (!day || !slot) {
      setPickError(true);
      document.getElementById(!day ? 'demo-day-0' : 'demo-slot-0')?.focus();
      return;
    }
    if (ENDPOINT) {
      setStatus('sending');
      try {
        const r = await fetch(ENDPOINT, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ form: 'demo', ...f, whatsapp: `${f.dial.trim()} ${f.whatsapp.trim()}`, day, slot, locale: site.locale }),
        });
        if (!r.ok) throw new Error('bad status');
        setStatus('sent');
        go(3);
      } catch {
        setStatus('error');
      }
      return;
    }
    // No backend yet: open a prepared email. Nothing is sent until the visitor presses send in their mail app.
    window.location.href = mailto();
    setStatus('mailto');
    go(3);
  };

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(requestLines().join('\n'));
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2400);
    } catch {
      /* clipboard unavailable: the email link stays available */
    }
  };

  const slide = {
    initial: reduce ? false : ({ opacity: 0, x: 16 } as const),
    animate: { opacity: 1, x: 0 },
    exit: reduce ? undefined : { opacity: 0, x: -16, transition: { duration: 0.18 } },
    transition: { duration: 0.4, ease: EASE },
  };
  const slotIcons = [Sunrise, Sun, Moon];
  const eng = (s: string) => <span dir="ltr">{s}</span>;

  return (
    <main className="relative isolate overflow-clip pb-20 pt-[104px] lg:pb-28 lg:pt-[144px]">
      <div aria-hidden className="hair-grid absolute inset-x-0 top-0 -z-10 h-[720px] [mask-image:radial-gradient(ellipse_70%_70%_at_30%_25%,#000_10%,transparent_75%)] rtl:-scale-x-100" />
      <div aria-hidden className="pointer-events-none absolute -top-48 end-[-10%] -z-10 size-[760px] rounded-full bg-[radial-gradient(closest-side,rgb(45_116_245/0.11),transparent)]" />

      <div className="container-x grid gap-10 lg:grid-cols-[minmax(0,5fr)_minmax(0,6fr)] lg:grid-rows-[auto_1fr] lg:gap-x-16 lg:gap-y-10">
        {/* Message */}
        <header className="lg:col-start-1 lg:row-start-1 lg:pt-4">
          <motion.p
            initial={reduce ? false : { opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, ease: EASE }}
            className="eyebrow inline-flex items-center gap-2.5 rounded-full border border-line bg-white px-3.5 py-1.5"
          >
            <span className="size-1.5 rounded-full bg-blue" aria-hidden />
            {site.cta}
          </motion.p>
          <motion.h1
            initial={reduce ? false : { opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, ease: EASE, delay: 0.05 }}
            className="mt-6 text-balance font-display text-[clamp(34px,4.4vw,58px)] font-semibold leading-[1.05] tracking-[-0.018em] rtl:leading-[1.28] rtl:tracking-normal"
          >
            {t.title}
          </motion.h1>
          <motion.p
            initial={reduce ? false : { opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, ease: EASE, delay: 0.12 }}
            className="mt-5 max-w-[52ch] text-[17px] leading-relaxed text-muted"
          >
            {t.body}
          </motion.p>
          <ul className="mt-7 grid gap-x-6 gap-y-3 sm:grid-cols-2">
            {t.pills.map((p, k) => (
              <motion.li
                key={p}
                initial={reduce ? false : { opacity: 0, y: 10 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.6, ease: EASE, delay: 0.2 + k * 0.06 }}
                className="flex items-center gap-3 text-[15.5px] font-medium text-ink"
              >
                <span className="grid size-6 shrink-0 place-items-center rounded-full bg-success/12 text-success">
                  <Check aria-hidden className="size-3.5" strokeWidth={3} />
                </span>
                {p}
              </motion.li>
            ))}
          </ul>
        </header>

        {/* Form */}
        <motion.div
          data-demo-card
          initial={reduce ? false : { opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, ease: EASE, delay: 0.15 }}
          className="self-start rounded-panel border border-line bg-white p-5 shadow-[0_40px_80px_-48px_rgb(10_16_48/0.45)] sm:p-9 lg:col-start-2 lg:row-span-2 lg:row-start-1"
        >
          {/* Progress */}
          <div>
            <ol className="flex items-center gap-3 text-[13.5px]">
              {[t.step1, t.step2].map((s, k) => {
                const n = k + 1;
                const done = step > n && (n === 1 || status === 'sent');
                const on = step >= n;
                return (
                  <li key={s} aria-current={step === n ? 'step' : undefined} className={`flex items-center gap-2.5 ${k === 0 ? 'flex-1' : ''}`}>
                    <span
                      className={`grid size-8 shrink-0 place-items-center rounded-full font-mono text-[12px] transition-colors duration-300 ${
                        done ? 'bg-success text-white' : on ? 'bg-blue text-white' : 'bg-tint text-muted'
                      }`}
                    >
                      {done ? <Check aria-hidden className="size-4" strokeWidth={3} /> : `0${n}`}
                    </span>
                    <span className={`font-medium ${on ? 'text-ink' : 'text-muted'}`}>{s}</span>
                    {k === 0 && (
                      <span aria-hidden className="relative mx-1 h-[2px] min-w-4 flex-1 overflow-hidden rounded-full bg-line">
                        <span
                          className="absolute inset-0 origin-left bg-blue transition-transform duration-500 ease-out rtl:origin-right"
                          style={{ transform: `scaleX(${step > 1 ? 1 : 0.5})` }}
                        />
                      </span>
                    )}
                  </li>
                );
              })}
            </ol>
            <p className="sr-only" role="status">
              {step < 3 ? l.stepOf(step) : ''}
            </p>
          </div>

          <AnimatePresence mode="wait" initial={false}>
            {step === 1 && (
              <motion.form key="s1" noValidate onSubmit={submitDetails} {...slide} className="mt-8">
                <h2 ref={headRef} tabIndex={-1} className="font-display text-[24px] font-semibold tracking-[-0.01em] outline-none rtl:tracking-normal">
                  {t.step1}
                </h2>
                <p className="mt-1.5 text-[14px] text-muted">{l.allRequired}</p>

                <div className="mt-6 grid gap-x-4 gap-y-5 sm:grid-cols-2">
                  <Field id="demo-name" label={t.fields.name} error={errors.name} className="sm:col-span-2">
                    <input
                      id="demo-name"
                      name="name"
                      autoComplete="name"
                      required
                      value={f.name}
                      onChange={(e) => set('name', e.target.value)}
                      aria-invalid={!!errors.name}
                      aria-describedby={errors.name ? 'demo-name-err' : undefined}
                      className={`${fieldCls} ${errors.name ? badCls : okCls}`}
                    />
                  </Field>

                  <Field id="demo-country" label={t.fields.country}>
                    <div className="relative">
                      <select
                        id="demo-country"
                        name="country"
                        autoComplete="country-name"
                        value={f.country}
                        onChange={(e) => {
                          const c = t.countries.find((x) => x[0] === e.target.value);
                          setF((p) => ({ ...p, country: e.target.value, dial: c ? c[1] : p.dial }));
                          if (errors.whatsapp === t.invalidPhone) setErrors((er) => ({ ...er, whatsapp: undefined }));
                        }}
                        className={`${fieldCls} ${okCls} cursor-pointer appearance-none pe-10`}
                      >
                        {t.countries.map(([c]) => (
                          <option key={c}>{c}</option>
                        ))}
                      </select>
                      <ChevronDown aria-hidden className="pointer-events-none absolute end-3.5 top-1/2 size-4 -translate-y-1/2 text-muted" />
                    </div>
                  </Field>

                  <Field id="demo-whatsapp" label={t.fields.whatsapp} error={errors.whatsapp}>
                    <div dir="ltr" className="flex gap-2">
                      <input
                        id="demo-dial"
                        aria-label={l.dial}
                        inputMode="tel"
                        autoComplete="tel-country-code"
                        value={f.dial}
                        onChange={(e) => set('dial', e.target.value)}
                        aria-invalid={!!errors.whatsapp}
                        aria-describedby={errors.whatsapp ? 'demo-whatsapp-err' : undefined}
                        className={`${fieldCls} ${errors.whatsapp ? badCls : okCls} !w-[76px] shrink-0 !px-2 text-center font-mono text-[15px]`}
                      />
                      <input
                        id="demo-whatsapp"
                        name="whatsapp"
                        type="tel"
                        inputMode="tel"
                        autoComplete="tel-national"
                        required
                        value={f.whatsapp}
                        onChange={(e) => set('whatsapp', e.target.value)}
                        aria-invalid={!!errors.whatsapp}
                        aria-describedby={errors.whatsapp ? 'demo-whatsapp-err' : undefined}
                        className={`${fieldCls} ${errors.whatsapp ? badCls : okCls} min-w-0 font-mono text-[15px]`}
                      />
                    </div>
                  </Field>

                  <Field id="demo-clinic" label={t.fields.clinic} error={errors.clinic} className="sm:col-span-2">
                    <input
                      id="demo-clinic"
                      name="clinic"
                      autoComplete="organization"
                      required
                      value={f.clinic}
                      onChange={(e) => set('clinic', e.target.value)}
                      aria-invalid={!!errors.clinic}
                      aria-describedby={errors.clinic ? 'demo-clinic-err' : undefined}
                      className={`${fieldCls} ${errors.clinic ? badCls : okCls}`}
                    />
                  </Field>

                  <Chips
                    id="demo-role"
                    legend={t.fields.role}
                    required
                    options={t.roles.map((r) => ({ value: r, label: eng(r) }))}
                    value={f.role}
                    onChange={(v) => set('role', v)}
                    error={errors.role}
                    className="sm:col-span-2"
                    cols="grid-cols-2 sm:grid-cols-4"
                  />
                  <Chips
                    id="demo-type"
                    legend={t.fields.type}
                    required
                    options={t.types.map((r) => ({ value: r, label: eng(r) }))}
                    value={f.type}
                    onChange={(v) => set('type', v)}
                    error={errors.type}
                    className="sm:col-span-2"
                    cols="grid-cols-2 sm:grid-cols-4"
                  />
                </div>

                <button
                  type="submit"
                  className="group mt-8 inline-flex h-14 w-full items-center justify-center gap-2.5 rounded-full bg-blue px-8 text-[16px] font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_14px_30px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0]"
                >
                  {t.submit}
                  <ArrowRight aria-hidden className="size-[18px] transition-transform group-hover:translate-x-1 rtl:-scale-x-100 rtl:group-hover:-translate-x-1" />
                </button>
                <p className="mt-4 text-[13px] leading-relaxed text-muted">
                  {t.consent}{' '}
                  <Link href={path(site.locale, 'privacy')} className="font-medium text-ink underline decoration-line underline-offset-4 hover:decoration-blue">
                    {t.privacy}
                  </Link>
                  .
                </p>
              </motion.form>
            )}

            {step === 2 && (
              <motion.form key="s2" noValidate onSubmit={send} {...slide} className="mt-8">
                <h2 ref={headRef} tabIndex={-1} className="font-display text-[24px] font-semibold tracking-[-0.01em] outline-none rtl:tracking-normal">
                  {t.step2Title}
                </h2>
                <p className="mt-4 flex gap-3 rounded-card bg-tint/70 p-4 text-[14px] leading-relaxed text-navy">
                  <Info aria-hidden className="mt-0.5 size-[18px] shrink-0 text-blue" />
                  {t.step2Note}
                </p>

                <div className="mt-5 flex items-center justify-between gap-3 rounded-card border border-line px-4 py-3">
                  <div className="min-w-0">
                    <p className="text-[12.5px] text-muted">{l.yours}</p>
                    <p className="truncate text-[14.5px] font-medium text-ink">
                      {f.name.trim()} · {f.clinic.trim()}
                    </p>
                    <p dir="ltr" className="truncate font-mono text-[13px] text-muted rtl:text-right">
                      {f.dial.trim()} {f.whatsapp.trim()}
                    </p>
                  </div>
                  <button
                    type="button"
                    onClick={() => go(1)}
                    className="inline-flex h-11 shrink-0 items-center gap-1.5 rounded-full px-3 text-[14px] font-medium text-blue transition-colors hover:bg-tint"
                  >
                    <Pencil aria-hidden className="size-3.5" />
                    {l.edit}
                  </button>
                </div>

                <div className="mt-6 grid gap-6">
                  <Chips
                    id="demo-day"
                    legend={t.days}
                    required
                    cols="grid-cols-3"
                    value={day}
                    onChange={(v) => {
                      setDay(v);
                      if (slot) setPickError(false);
                    }}
                    options={days.map((d) => ({
                      value: dayKey(d),
                      label: (
                        <span className="flex flex-col items-center gap-0.5 py-1">
                          <span className="text-[12px] font-normal text-muted">{d.toLocaleDateString(loc, { weekday: 'short' })}</span>
                          <span className="text-[15px]">{d.toLocaleDateString(loc, { day: 'numeric', month: 'short' })}</span>
                        </span>
                      ),
                    }))}
                  />
                  <Chips
                    id="demo-slot"
                    legend={t.slots}
                    required
                    cols="grid-cols-3"
                    value={slot}
                    onChange={(v) => {
                      setSlot(v);
                      if (day) setPickError(false);
                    }}
                    options={(['Morning', 'Afternoon', 'Evening'] as const).map((v, k) => {
                      const Icon = slotIcons[k];
                      return {
                        value: v,
                        label: (
                          <span className="flex flex-col items-center gap-1 py-1 sm:flex-row sm:gap-2">
                            <Icon aria-hidden className="size-4 text-blue" />
                            {[t.morning, t.afternoon, t.evening][k]}
                          </span>
                        ),
                      };
                    })}
                  />
                </div>

                <div role="alert">
                  <ErrorText id="demo-pick-err">{pickError ? l.pick : undefined}</ErrorText>
                  {status === 'error' && (
                    <p className="flex items-start gap-1.5 pt-3 text-[13.5px] font-medium text-danger">
                      <AlertCircle aria-hidden className="mt-0.5 size-4 shrink-0" />
                      <span>
                        {l.error}{' '}
                        <a dir="ltr" href={`mailto:${EMAILS.support}`} className="underline underline-offset-4">
                          {EMAILS.support}
                        </a>
                        .
                      </span>
                    </p>
                  )}
                </div>

                <div className="mt-8 flex flex-col-reverse gap-3 sm:flex-row">
                  <button
                    type="button"
                    onClick={() => go(1)}
                    className="group inline-flex h-14 items-center justify-center gap-2 rounded-full border border-line bg-white px-7 text-[15.5px] font-medium text-ink transition-colors hover:border-ink/30"
                  >
                    <ArrowLeft aria-hidden className="size-[18px] transition-transform group-hover:-translate-x-0.5 rtl:-scale-x-100 rtl:group-hover:translate-x-0.5" />
                    {t.back}
                  </button>
                  <button
                    type="submit"
                    disabled={status === 'sending'}
                    className="group inline-flex h-14 shrink-0 items-center sm:flex-1 justify-center gap-2.5 rounded-full bg-blue px-8 text-[16px] font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_14px_30px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0] disabled:opacity-60"
                  >
                    {status === 'sending' ? l.sending : t.send}
                    {status === 'sending' ? (
                      <Loader2 aria-hidden className="size-[18px] animate-spin" />
                    ) : (
                      <ArrowRight aria-hidden className="size-[18px] transition-transform group-hover:translate-x-1 rtl:-scale-x-100 rtl:group-hover:-translate-x-1" />
                    )}
                  </button>
                </div>
              </motion.form>
            )}

            {step === 3 && (
              <motion.div key="s3" {...slide} className="mt-8">
                <motion.span
                  initial={reduce ? false : { scale: 0.5, opacity: 0 }}
                  animate={{ scale: 1, opacity: 1 }}
                  transition={{ type: 'spring', stiffness: 300, damping: 18, delay: 0.1 }}
                  className="grid size-14 place-items-center rounded-full bg-tint text-blue"
                >
                  <MailCheck aria-hidden className="size-7" />
                </motion.span>
                <h2 ref={headRef} tabIndex={-1} className="mt-5 font-display text-[26px] font-semibold leading-tight tracking-[-0.01em] outline-none rtl:leading-snug rtl:tracking-normal">
                  {status === 'sent' ? l.okTitle : t.sentTitle}
                </h2>
                <p className="mt-3 max-w-[52ch] text-[16px] leading-relaxed text-muted">{status === 'sent' ? l.okBody : t.sentBody}</p>

                <dl className="mt-6 grid gap-x-6 gap-y-3 rounded-card border border-line p-5 text-[14.5px] sm:grid-cols-2">
                  {(
                    [
                      [t.fields.name, f.name.trim(), false],
                      [t.fields.clinic, f.clinic.trim(), false],
                      [t.fields.whatsapp, `${f.dial.trim()} ${f.whatsapp.trim()}`, true],
                      [t.fields.country, f.country, false],
                      [t.days, days.find((d) => dayKey(d) === day)?.toLocaleDateString(loc, { weekday: 'long', day: 'numeric', month: 'long' }) ?? day, false],
                      [t.slots, { Morning: t.morning, Afternoon: t.afternoon, Evening: t.evening }[slot] ?? slot, false],
                    ] as [string, string, boolean][]
                  ).map(([k, v, ltr]) => (
                    <div key={k} className="min-w-0">
                      <dt className="text-[12.5px] text-muted">{k}</dt>
                      <dd dir={ltr ? 'ltr' : undefined} className={`mt-0.5 break-words font-medium text-ink ${ltr ? 'font-mono text-[13.5px] rtl:text-right' : ''}`}>
                        {v}
                      </dd>
                    </div>
                  ))}
                </dl>

                {status === 'mailto' && (
                  <>
                    <div className="mt-6 flex flex-col gap-3 sm:flex-row">
                      <a
                        href={mailto()}
                        className="inline-flex h-12 items-center justify-center gap-2 rounded-full bg-blue px-6 text-[15px] font-medium text-white transition-colors hover:bg-[#1f62e0]"
                      >
                        <MailCheck aria-hidden className="size-[18px]" />
                        {l.again}
                      </a>
                      <button
                        type="button"
                        onClick={copy}
                        className="inline-flex h-12 items-center justify-center gap-2 rounded-full border border-line bg-white px-6 text-[15px] font-medium text-ink transition-colors hover:border-ink/30"
                      >
                        {copied ? <Check aria-hidden className="size-[18px] text-success" /> : <Copy aria-hidden className="size-[18px]" />}
                        <span aria-live="polite">{copied ? l.copied : l.copy}</span>
                      </button>
                    </div>
                    <p className="mt-4 text-[13.5px] leading-relaxed text-muted">
                      {l.nothing}{' '}
                      <a dir="ltr" href={`mailto:${EMAILS.support}`} className="font-medium text-ink underline decoration-line underline-offset-4 hover:decoration-blue">
                        {EMAILS.support}
                      </a>
                      .
                    </p>
                  </>
                )}
                <button
                  type="button"
                  onClick={() => {
                    setStatus('idle');
                    go(2);
                  }}
                  className="group mt-5 inline-flex h-11 items-center gap-2 text-[14.5px] font-medium text-blue"
                >
                  <ArrowLeft aria-hidden className="size-4 transition-transform group-hover:-translate-x-0.5 rtl:-scale-x-100 rtl:group-hover:translate-x-0.5" />
                  {t.back}
                </button>
              </motion.div>
            )}
          </AnimatePresence>
        </motion.div>

        {/* What happens in the demo */}
        <div className="grid content-start gap-6 lg:col-start-1 lg:row-start-2">
          <BoGuide text={l.bo} size={56} />
          <DemoJourney />
        </div>
      </div>
    </main>
  );
}

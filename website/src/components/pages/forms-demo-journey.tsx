'use client';

import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { useEffect, useRef, useState } from 'react';
import { BellRing, Building2, CalendarCheck, Check, MousePointer2, Pause, Play, Video } from 'lucide-react';
import { OrbPoster } from '@/components/orb/OrbPoster';
import { useT } from '@/lib/i18n';

const EASE = [0.22, 1, 0.36, 1] as const;
const STEP_MS = 3000;

/** The approved booking chain (titles in both languages) with a one-line explanation. */
const STEPS = [
  { title: 'Book a Free Demo', titleAr: 'احجز ديمو مجاني', en: 'You are here.', ar: 'إنت هنا دلوقتي.' },
  { title: 'Registration Form', titleAr: 'استمارة التسجيل', en: 'Tell us about you and your clinic.', ar: 'عرّفنا بيك وبعيادتك.' },
  { title: 'Select Your Slot', titleAr: 'اختار ميعادك', en: 'Pick the day and time that suit you.', ar: 'اختار اليوم والساعة اللي يناسبوك.' },
  { title: 'Booking Confirmation', titleAr: 'تأكيد الحجز', en: 'The team confirms your demo time with you.', ar: 'الفريق بيأكد معاك ميعاد الديمو.' },
  { title: 'Automated Reminders', titleAr: 'تذكيرات تلقائية', en: 'A reminder on WhatsApp before the session.', ar: 'تذكير على الواتساب قبل الجلسة.' },
  { title: 'Attend the Demo', titleAr: 'حضور الديمو', en: 'We get to know your clinic and walk you through the system.', ar: 'نتعرف على عيادتك ونستعرض معاك إمكانيات المنظومة.' },
] as const;

const L = {
  en: {
    title: 'What happens next',
    play: 'Play the walkthrough',
    pause: 'Pause the walkthrough',
    steps: 'Demo booking steps',
    confirmed: 'Demo confirmed',
    date: 'Demo date',
    time: 'Demo time',
    meeting: 'Online meeting',
    reminder: 'Reminder: your Bondx demo is coming up.',
    team: 'Bondx team',
    clinic: 'Your clinic',
  },
  ar: {
    title: 'إيه اللي بيحصل بعد كده',
    play: 'شغّل العرض',
    pause: 'وقّف العرض',
    steps: 'خطوات حجز الديمو',
    confirmed: 'الديمو اتأكد',
    date: 'يوم الديمو',
    time: 'ساعة الديمو',
    meeting: 'اجتماع أونلاين',
    reminder: 'تذكير: ميعاد ديمو بوندكس قرّب.',
    team: 'فريق بوندكس',
    clinic: 'عيادتك',
  },
} as const;

/** Animated walkthrough of the demo booking flow. Autoplays in view, pauses on hover, focus or the pause button. */
export function DemoJourney({ className = '' }: { className?: string }) {
  const t = useT();
  const l = L[t.locale];
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { margin: '-10% 0px -10% 0px' });
  const [i, setI] = useState(2);
  const [userPaused, setUserPaused] = useState(false);
  const [hover, setHover] = useState(false);
  const playing = !reduce && !userPaused && !hover && inView;

  useEffect(() => {
    if (!playing) return;
    const id = window.setInterval(() => setI((v) => (v + 1) % STEPS.length), STEP_MS);
    return () => window.clearInterval(id);
  }, [playing]);

  const step = STEPS[i];
  const days = [0, 1, 2, 3, 4].map((d) => new Date(2024, 0, 7 + d).toLocaleDateString(t.locale === 'ar' ? 'ar-EG' : 'en-GB', { weekday: 'short' }));
  const slots = [t.demoPage.morning, t.demoPage.afternoon, t.demoPage.evening];

  return (
    <div
      ref={ref}
      className={`rounded-panel border border-line bg-white p-5 shadow-[0_24px_50px_-36px_rgb(10_16_48/0.35)] sm:p-6 ${className}`}
      onMouseEnter={() => setHover(true)}
      onMouseLeave={() => setHover(false)}
      onFocus={() => setHover(true)}
      onBlur={() => setHover(false)}
    >
      <div className="flex items-center justify-between gap-3">
        <h2 className="font-display text-[18px] font-semibold tracking-[-0.01em] rtl:tracking-normal">{l.title}</h2>
        <div className="flex items-center gap-2">
          {!reduce && (
            <button
              type="button"
              onClick={() => setUserPaused((p) => !p)}
              aria-label={userPaused ? l.play : l.pause}
              className="-m-1.5 grid size-11 place-items-center rounded-full text-muted transition-colors hover:text-ink"
            >
              <span className="grid size-8 place-items-center rounded-full border border-line bg-white">
                {userPaused ? <Play aria-hidden className="size-3.5 translate-x-px rtl:-scale-x-100" /> : <Pause aria-hidden className="size-3.5" />}
              </span>
            </button>
          )}
        </div>
      </div>

      {/* Scene */}
      <div className="relative mt-3 h-[224px] overflow-hidden rounded-card border border-line bg-tint/60">
        <span className="absolute start-3 top-3 z-10 whitespace-nowrap rounded-full border border-line bg-white/80 px-2.5 py-1 font-mono text-[10.5px] uppercase tracking-[0.08em] text-muted backdrop-blur rtl:font-sans rtl:text-[11.5px] rtl:tracking-normal">{t.illustrative}</span>
        <div aria-hidden className="hair-grid absolute inset-0 [background-size:32px_32px] [mask-image:radial-gradient(ellipse_80%_80%_at_50%_50%,#000_20%,transparent_85%)]" />
        <AnimatePresence mode="wait" initial={false}>
          <motion.div
            key={i}
            aria-hidden
            initial={reduce ? false : { opacity: 0, y: 14, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={reduce ? undefined : { opacity: 0, y: -10, scale: 0.98, transition: { duration: 0.2 } }}
            transition={{ duration: 0.45, ease: EASE }}
            className="absolute inset-0 grid place-items-center px-5 pb-4 pt-10"
          >
            {i === 0 && (
              <div className="relative">
                {!reduce && (
                  <motion.span
                    className="absolute inset-0 rounded-full bg-blue/30"
                    animate={{ scale: [1, 1.35], opacity: [0.7, 0] }}
                    transition={{ duration: 1.5, repeat: Infinity, ease: 'easeOut' }}
                  />
                )}
                <span className="relative inline-flex h-12 items-center rounded-full bg-blue px-7 text-[15px] font-medium text-white shadow-[0_14px_30px_-12px_rgb(45_116_245/0.75)]">{t.cta}</span>
                <motion.span
                  className="absolute -bottom-5 end-5 text-ink"
                  initial={reduce ? false : { x: 26, y: 22, opacity: 0 }}
                  animate={{ x: 0, y: 0, opacity: 1, scale: reduce ? 1 : [1, 1, 0.85, 1] }}
                  transition={{ duration: 1.1, ease: EASE, delay: 0.2 }}
                >
                  <MousePointer2 className="size-6 fill-white rtl:-scale-x-100" />
                </motion.span>
              </div>
            )}

            {i === 1 && (
              <div className="w-full max-w-[280px] rounded-card border border-line bg-white p-4 shadow-[0_18px_36px_-24px_rgb(10_16_48/0.4)]">
                {[t.demoPage.fields.name, t.demoPage.fields.whatsapp].map((f, k) => (
                  <div key={f} className={k ? 'mt-3' : ''}>
                    <p className="text-[11px] font-medium text-muted">{f}</p>
                    <div className="mt-1.5 flex h-8 items-center justify-between rounded-[8px] border border-line px-2.5">
                      <motion.span
                        className="h-1.5 origin-left rounded-full bg-ink/20 rtl:origin-right"
                        style={{ width: `${[58, 44, 50][k]}%` }}
                        initial={reduce ? false : { scaleX: 0 }}
                        animate={{ scaleX: 1 }}
                        transition={{ duration: 0.5, ease: EASE, delay: 0.25 + k * 0.5 }}
                      />
                      <motion.span
                        className="grid size-4 place-items-center rounded-full bg-success text-white"
                        initial={reduce ? false : { scale: 0 }}
                        animate={{ scale: 1 }}
                        transition={{ duration: 0.3, ease: EASE, delay: 0.7 + k * 0.5 }}
                      >
                        <Check className="size-2.5" strokeWidth={3.5} />
                      </motion.span>
                    </div>
                  </div>
                ))}
              </div>
            )}

            {i === 2 && (
              <div className="w-full max-w-[300px] rounded-card border border-line bg-white p-4 shadow-[0_18px_36px_-24px_rgb(10_16_48/0.4)]">
                <div className="grid grid-cols-5 gap-1.5">
                  {days.map((d, k) => (
                    <motion.span
                      key={k}
                      className="grid h-11 place-items-center rounded-[10px] border text-[11.5px] font-medium"
                      initial={false}
                      animate={
                        k === 2
                          ? { backgroundColor: '#2d74f5', borderColor: '#2d74f5', color: '#ffffff' }
                          : { backgroundColor: '#ffffff', borderColor: '#dfe3ee', color: '#5e6b8c' }
                      }
                      transition={{ duration: 0.3, delay: reduce ? 0 : 0.5 }}
                    >
                      {d}
                    </motion.span>
                  ))}
                </div>
                <div className="mt-3 grid grid-cols-3 gap-1.5">
                  {slots.map((s, k) => (
                    <motion.span
                      key={s}
                      className="grid h-9 place-items-center rounded-full border px-1 text-[11.5px] font-medium"
                      initial={false}
                      animate={
                        k === 1
                          ? { backgroundColor: '#eef1fd', borderColor: '#2d74f5', color: '#0b1235' }
                          : { backgroundColor: '#ffffff', borderColor: '#dfe3ee', color: '#5e6b8c' }
                      }
                      transition={{ duration: 0.3, delay: reduce ? 0 : 1.2 }}
                    >
                      {s}
                    </motion.span>
                  ))}
                </div>
              </div>
            )}

            {i === 3 && (
              <div className="w-full max-w-[290px] rounded-card border border-line bg-white p-4 text-center shadow-[0_18px_36px_-24px_rgb(10_16_48/0.4)]">
                <motion.span
                  className="mx-auto grid size-11 place-items-center rounded-full bg-success text-white"
                  initial={reduce ? false : { scale: 0.4, opacity: 0 }}
                  animate={{ scale: 1, opacity: 1 }}
                  transition={{ type: 'spring', stiffness: 320, damping: 16, delay: 0.15 }}
                >
                  <CalendarCheck className="size-5" />
                </motion.span>
                <p className="mt-2.5 text-[14.5px] font-semibold text-ink">{l.confirmed}</p>
                <div className="mt-3 grid grid-cols-3 gap-1.5">
                  {[l.date, l.time, l.meeting].map((x, k) => (
                    <motion.span
                      key={x}
                      className="grid min-h-9 place-items-center rounded-[8px] bg-tint px-1 py-1 text-[10.5px] font-medium leading-tight text-navy"
                      initial={reduce ? false : { opacity: 0, y: 6 }}
                      animate={{ opacity: 1, y: 0 }}
                      transition={{ duration: 0.4, ease: EASE, delay: 0.45 + k * 0.12 }}
                    >
                      {x}
                    </motion.span>
                  ))}
                </div>
              </div>
            )}

            {i === 4 && (
              <div className="flex w-full max-w-[300px] items-end gap-2.5">
                <motion.span
                  className="grid size-10 shrink-0 place-items-center rounded-full bg-[#25d366] text-white shadow-[0_10px_20px_-10px_rgb(37_211_102/0.9)]"
                  animate={reduce ? undefined : { rotate: [0, -14, 12, -8, 6, 0] }}
                  transition={{ duration: 0.9, delay: 0.4 }}
                >
                  <BellRing className="size-[18px]" />
                </motion.span>
                <motion.div
                  className="rounded-[18px] rounded-es-[6px] border border-line bg-white px-4 py-3 shadow-[0_18px_36px_-24px_rgb(10_16_48/0.4)]"
                  initial={reduce ? false : { opacity: 0, x: -10, scale: 0.96 }}
                  animate={{ opacity: 1, x: 0, scale: 1 }}
                  transition={{ duration: 0.45, ease: EASE, delay: 0.25 }}
                >
                  <p className="text-[13.5px] leading-snug text-ink">{l.reminder}</p>
                  <p className="mt-1 flex items-center justify-end gap-1 text-[10.5px] text-muted">
                    WhatsApp
                    <Check className="size-3 text-blue" strokeWidth={3} />
                  </p>
                </motion.div>
              </div>
            )}

            {i === 5 && (
              <div className="grid w-full max-w-[310px] grid-cols-2 gap-2.5">
                <div className="relative grid h-[136px] place-items-center overflow-hidden rounded-card bg-deep">
                  <motion.div animate={reduce ? undefined : { y: [0, -4, 0] }} transition={{ duration: 3, repeat: Infinity, ease: 'easeInOut' }}>
                    <OrbPoster className="size-[112px]" />
                  </motion.div>
                  <span className="absolute bottom-2 start-2 rounded-full bg-white/12 px-2 py-0.5 text-[10.5px] font-medium text-white backdrop-blur">{l.team}</span>
                </div>
                <div className="relative grid h-[136px] place-items-center overflow-hidden rounded-card border border-line bg-white">
                  <span className="grid size-14 place-items-center rounded-full bg-tint text-blue">
                    <Building2 className="size-6" />
                  </span>
                  <span className="absolute bottom-2 start-2 rounded-full bg-tint px-2 py-0.5 text-[10.5px] font-medium text-navy">{l.clinic}</span>
                  <span className="absolute end-2 top-2 inline-flex items-center gap-1 rounded-full bg-success/10 px-2 py-0.5 text-[10px] font-medium text-success">
                    <Video className="size-3" />
                    <span className="size-1.5 animate-[bx-pulse_1.4s_ease-in-out_infinite] rounded-full bg-success motion-reduce:animate-none" />
                  </span>
                </div>
              </div>
            )}
          </motion.div>
        </AnimatePresence>
      </div>

      {/* Steps */}
      <div role="group" aria-label={l.steps} className="relative mt-3 flex items-center justify-between">
        <span aria-hidden className="absolute inset-x-[22px] top-1/2 h-px -translate-y-1/2 bg-line" />
        <span
          aria-hidden
          className="absolute inset-x-[22px] top-1/2 h-[2px] origin-left -translate-y-1/2 bg-blue transition-transform duration-500 ease-out rtl:origin-right"
          style={{ transform: `scaleX(${i / (STEPS.length - 1)})` }}
        />
        {STEPS.map((s, k) => (
          <button
            key={s.title}
            type="button"
            aria-label={`${k + 1}. ${t.locale === 'ar' ? s.titleAr : s.title}`}
            aria-current={k === i ? 'step' : undefined}
            onClick={() => {
              setI(k);
              setUserPaused(true);
            }}
            className="group relative grid size-11 place-items-center rounded-full"
          >
            <span
              className={`grid size-7 place-items-center rounded-full border font-mono text-[11px] transition-all duration-300 group-hover:border-blue ${
                k === i
                  ? 'scale-110 border-blue bg-blue text-white shadow-[0_8px_18px_-8px_rgb(45_116_245/0.9)]'
                  : k < i
                    ? 'border-blue bg-white text-blue'
                    : 'border-line bg-white text-muted'
              }`}
            >
              {k < i ? <Check aria-hidden className="size-3.5" strokeWidth={3} /> : k + 1}
            </span>
          </button>
        ))}
      </div>

      <div aria-live={playing ? 'off' : 'polite'} className="mt-3 min-h-[68px]">
        <p className="text-[15.5px] font-semibold text-ink">
          <span>{t.locale === 'ar' ? step.titleAr : step.title}</span>
        </p>
        <p className="mt-1 text-[14.5px] leading-relaxed text-muted">{step[t.locale]}</p>
      </div>
    </div>
  );
}

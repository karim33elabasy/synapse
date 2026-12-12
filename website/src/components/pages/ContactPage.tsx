'use client';

import Link from 'next/link';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowRight, ArrowUpRight, CalendarCheck, Check, LifeBuoy, Mail, MapPin, MessageCircle, ShieldCheck } from 'lucide-react';
import { ContactForm } from '@/components/ContactForm';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '@/components/Reveal';
import { openBoChat } from '@/lib/bo';
import { useT } from '@/lib/i18n';
import { COMPANY, EMAILS, path } from '@/lib/site';

const EASE = [0.22, 1, 0.36, 1] as const;

/** Small UI labels the approved copy has no keys for. */
const L = {
  en: {
    general: 'Sales, demos, privacy and data requests',
    support: 'Support for subscribed clinics',
    address: 'Address',
    boKicker: 'Ask right now',
    boTitle: 'Chat with Bo',
    boLine: 'Hi, I am Bo, the Bondx assistant. Ask me anything about the system and I will answer right here.',
    boNote: 'Bo is an automated assistant and can make mistakes.',
    formTitle: 'Send us a message',
    formBody: 'Write to us and the team will reply by email.',
    direct: 'Reach us directly',
  },
  ar: {
    general: 'المبيعات، الديمو، الخصوصية وطلبات البيانات',
    support: 'الدعم للعيادات المشتركة',
    address: 'العنوان',
    boKicker: 'اسأل دلوقتي',
    boTitle: 'اتكلم مع Bo',
    boLine: 'أهلاً، أنا Bo، مساعد بوندكس. اسألني أي حاجة عن المنظومة وهرد عليك هنا على طول.',
    boNote: 'Bo مساعد آلي وممكن يغلط.',
    formTitle: 'ابعتلنا رسالة',
    formBody: 'اكتبلنا والفريق هيرد عليك بالإيميل.',
    direct: 'تواصل معانا مباشرة',
  },
} as const;

export function ContactPage() {
  const t = useT();
  const c = t.contactPage;
  const l = L[t.locale];
  const reduce = useReducedMotion();
  const rise = (delay: number) => ({
    initial: reduce ? false : ({ opacity: 0, y: 16 } as const),
    animate: { opacity: 1, y: 0 },
    transition: { duration: 0.7, ease: EASE, delay },
  });

  return (
    <main className="relative isolate overflow-clip pb-20 pt-[112px] lg:pb-28 lg:pt-[152px]">
      <div aria-hidden className="hair-grid absolute inset-x-0 top-0 -z-10 h-[620px] [mask-image:radial-gradient(ellipse_70%_70%_at_50%_20%,#000_10%,transparent_75%)]" />
      <div aria-hidden className="pointer-events-none absolute -top-40 start-1/2 -z-10 size-[720px] -translate-x-1/2 rounded-full bg-[radial-gradient(closest-side,rgb(45_116_245/0.10),transparent)] rtl:translate-x-1/2" />

      <div className="container-x">
        {/* Head */}
        <header className="max-w-[760px]">
          <motion.p {...rise(0)} className="eyebrow inline-flex items-center gap-2.5 rounded-full border border-line bg-white px-3.5 py-1.5">
            <span className="size-1.5 rounded-full bg-blue" aria-hidden />
            {t.nav.contact}
          </motion.p>
          <motion.h1 {...rise(0.05)} className="mt-6 text-balance font-display text-[clamp(38px,5.4vw,68px)] font-semibold leading-[1.04] tracking-[-0.018em] rtl:leading-[1.25] rtl:tracking-normal">
            {c.title}
          </motion.h1>
          <motion.p {...rise(0.12)} className="mt-6 max-w-[58ch] text-[17px] leading-relaxed text-muted lg:text-[18px]">
            {c.body}
          </motion.p>
        </header>

        {/* Two fast ways: the demo and Bo */}
        <div className="mt-12 grid gap-5 lg:mt-16 lg:grid-cols-12 lg:gap-6">
          {/* `id="demo"` keeps old /contact/#demo links working: they land on the card that leads to the demo page. */}
          <motion.section
            {...rise(0.18)}
            id="demo"
            aria-labelledby="contact-demo-title"
            className="group relative isolate scroll-mt-28 overflow-hidden rounded-panel bg-deep p-7 text-white shadow-[0_30px_60px_-30px_rgb(10_16_48/0.7)] sm:p-10 lg:col-span-7"
          >
            <div aria-hidden className="absolute inset-0 -z-10 bg-[radial-gradient(ellipse_80%_90%_at_100%_0%,rgb(45_116_245/0.55),transparent_60%),radial-gradient(ellipse_60%_70%_at_0%_100%,rgb(107_78_235/0.35),transparent_65%)] rtl:-scale-x-100" />
            <div aria-hidden className="absolute inset-0 -z-10 opacity-[0.18] [background-image:linear-gradient(to_right,rgb(255_255_255/0.5)_1px,transparent_1px),linear-gradient(to_bottom,rgb(255_255_255/0.5)_1px,transparent_1px)] [background-size:48px_48px] [mask-image:radial-gradient(ellipse_70%_80%_at_85%_20%,#000,transparent_75%)] rtl:-scale-x-100" />
            <div className="flex h-full flex-col">
              <p className="inline-flex items-center gap-2.5 self-start rounded-full border border-white/15 bg-white/[0.08] px-3.5 py-1.5 font-mono text-[12px] uppercase tracking-[0.08em] text-white/85 rtl:font-sans rtl:text-[13px] rtl:tracking-normal">
                <CalendarCheck aria-hidden className="size-3.5 text-cyan" />
                {c.demoLabel}
              </p>
              <h2 id="contact-demo-title" className="mt-6 font-display text-[clamp(28px,3.4vw,42px)] font-semibold leading-[1.08] tracking-[-0.014em] text-white rtl:leading-[1.3] rtl:tracking-normal">
                {t.cta}
              </h2>
              <p className="mt-4 max-w-[44ch] text-[16.5px] leading-relaxed text-white/75">{c.demoBody}</p>
              <ul className="mt-6 flex flex-wrap gap-x-5 gap-y-2 text-[14.5px] text-white/85">
                {t.final.pills.map((p) => (
                  <li key={p} className="inline-flex items-center gap-2">
                    <span className="grid size-5 place-items-center rounded-full bg-white/12">
                      <Check aria-hidden className="size-3 text-cyan" strokeWidth={3} />
                    </span>
                    {p}
                  </li>
                ))}
              </ul>
              <div className="mt-auto pt-9">
                <Link
                  href={path(t.locale, 'demo')}
                  className="inline-flex h-14 items-center gap-2.5 rounded-full bg-white px-8 text-[16px] font-semibold text-ink shadow-[0_14px_30px_-14px_rgb(0_0_0/0.6)] transition-transform duration-300 hover:-translate-y-0.5 focus-visible:outline-white"
                >
                  {t.cta}
                  <ArrowRight aria-hidden className="size-[18px] transition-transform group-hover:translate-x-1 rtl:-scale-x-100 rtl:group-hover:-translate-x-1" />
                </Link>
              </div>
            </div>
          </motion.section>

          <motion.section
            {...rise(0.26)}
            aria-labelledby="contact-bo-title"
            className="relative isolate flex flex-col overflow-hidden rounded-panel border border-line bg-white p-7 shadow-[0_24px_50px_-36px_rgb(10_16_48/0.35)] sm:p-10 lg:col-span-5"
          >
            <div aria-hidden className="absolute -end-24 -top-24 -z-10 size-[300px] rounded-full bg-[radial-gradient(closest-side,rgb(34_184_216/0.16),transparent)]" />
            <p className="eyebrow inline-flex items-center gap-2.5 rtl:tracking-normal">
              <span className="relative grid size-2 place-items-center" aria-hidden>
                <span className="absolute size-2 animate-ping rounded-full bg-success/50 motion-reduce:hidden" />
                <span className="size-1.5 rounded-full bg-success" />
              </span>
              {l.boKicker}
            </p>
            <h2 id="contact-bo-title" className="mt-4 font-display text-[26px] font-semibold tracking-[-0.01em] rtl:tracking-normal">
              {l.boTitle}
            </h2>
            <BoGuide className="mt-6" size={60} text={l.boLine} />
            <div className="mt-auto pt-8">
              <button
                type="button"
                onClick={openBoChat}
                className="inline-flex h-12 items-center gap-2.5 rounded-full border border-line bg-white px-6 text-[15px] font-medium text-ink transition-colors hover:border-blue hover:text-blue"
              >
                <MessageCircle aria-hidden className="size-[18px]" />
                {l.boTitle}
              </button>
              <p className="mt-4 text-[13px] leading-relaxed text-muted">{l.boNote}</p>
            </div>
          </motion.section>
        </div>

        {/* Direct contact and the message form */}
        <div className="mt-16 grid gap-12 lg:mt-24 lg:grid-cols-12 lg:gap-16">
          <Reveal className="lg:col-span-5">
            <h2 className="font-display text-[26px] font-semibold tracking-[-0.01em] rtl:tracking-normal">{l.direct}</h2>
            <dl className="mt-7 divide-y divide-line border-y border-line">
              {[
                { icon: Mail, k: l.general, e: EMAILS.general },
                { icon: LifeBuoy, k: l.support, e: EMAILS.support },
              ].map(({ icon: Icon, k, e }) => (
                <div key={e} className="flex gap-4 py-5">
                  <span className="mt-0.5 grid size-10 shrink-0 place-items-center rounded-control bg-tint text-blue">
                    <Icon aria-hidden className="size-[18px]" />
                  </span>
                  <div className="min-w-0">
                    <dt className="text-[14px] leading-snug text-muted">
                      <span className="sr-only">{c.emailLabel}: </span>
                      {k}
                    </dt>
                    <dd className="mt-1">
                      <a
                        href={`mailto:${e}`}
                        dir="ltr"
                        className="inline-flex min-h-[32px] items-center break-all text-[17px] font-medium text-ink underline decoration-line underline-offset-4 transition-colors hover:text-blue hover:decoration-blue"
                      >
                        {e}
                      </a>
                    </dd>
                  </div>
                </div>
              ))}
              <div className="flex gap-4 py-5">
                <span className="mt-0.5 grid size-10 shrink-0 place-items-center rounded-control bg-tint text-blue">
                  <MapPin aria-hidden className="size-[18px]" />
                </span>
                <div className="min-w-0">
                  <dt className="text-[14px] leading-snug text-muted">{l.address}</dt>
                  <dd dir="ltr" className="mt-1 text-[16px] leading-relaxed text-ink rtl:text-right">
                    {COMPANY.legal}
                    <br />
                    {COMPANY.address[0]}
                    <br />
                    {COMPANY.address[1]}
                  </dd>
                </div>
              </div>
            </dl>

            <div className="mt-8 rounded-card border border-line bg-white p-6">
              <h3 className="flex items-center gap-2.5 text-[16px] font-semibold">
                <ShieldCheck aria-hidden className="size-[18px] text-blue" />
                {c.privacyLabel}
              </h3>
              <p className="mt-2.5 text-[15px] leading-relaxed text-muted">{c.privacyBody}</p>
              <div className="mt-3 flex flex-wrap gap-x-6 gap-y-1">
                {(
                  [
                    ['privacy', t.footer.privacy],
                    ['deletion', t.footer.deletion],
                  ] as const
                ).map(([page, label]) => (
                  <Link
                    key={page}
                    href={path(t.locale, page)}
                    hrefLang="en"
                    className="group/l inline-flex min-h-[44px] items-center gap-1.5 text-[15px] font-medium text-blue underline decoration-blue/30 underline-offset-4 hover:decoration-blue"
                  >
                    {label}
                    <ArrowUpRight aria-hidden className="size-4 transition-transform group-hover/l:-translate-y-0.5 rtl:-scale-x-100" />
                  </Link>
                ))}
              </div>
            </div>
          </Reveal>

          <Reveal delay={0.08} className="lg:col-span-7">
            <section aria-labelledby="contact-form-title" className="rounded-panel border border-line bg-white p-6 shadow-[0_24px_50px_-36px_rgb(10_16_48/0.35)] sm:p-10">
              <h2 id="contact-form-title" className="font-display text-[26px] font-semibold tracking-[-0.01em] rtl:tracking-normal">
                {l.formTitle}
              </h2>
              <p className="mb-8 mt-2 text-[15px] text-muted">{l.formBody}</p>
              <ContactForm />
            </section>
          </Reveal>
        </div>
      </div>
    </main>
  );
}

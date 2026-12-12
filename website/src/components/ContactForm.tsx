'use client';

import Link from 'next/link';
import { useId, useState, type FormEvent } from 'react';
import { ArrowRight, Loader2 } from 'lucide-react';
import { CONTACT_ENDPOINT, EMAILS, path } from '@/lib/site';
import { useT } from '@/lib/i18n';

const ENDPOINT: string = CONTACT_ENDPOINT;

const field =
  'mt-2 w-full rounded-control border border-line bg-white px-4 py-3 text-[16px] text-ink outline-none transition-[border-color,box-shadow] placeholder:text-muted/60 hover:border-ink/25 focus:border-blue focus:ring-4 focus:ring-blue/12';

/** Small UI labels of the message form (the approved copy has no keys for them). */
const L = {
  en: {
    name: 'Your name',
    clinic: 'Clinic',
    email: 'Email',
    topic: 'Topic',
    topics: ['A question about Bondx', 'Book a demo', 'Support (subscribed clinics)', 'Privacy', 'Something else'],
    message: 'Message',
    send: 'Send message',
    sending: 'Sending…',
    sent: 'Thank you. We will reply by email.',
    mailto: 'Your email app should open with the message ready. Press send there to reach us.',
    error: 'Could not send. Please write to',
    note: 'We use what you send only to reply to you. See the',
    optional: 'optional',
  },
  ar: {
    name: 'اسمك',
    clinic: 'العيادة',
    email: 'الإيميل',
    topic: 'الموضوع',
    topics: ['سؤال عن بوندكس', 'حجز ديمو', 'الدعم (للعيادات المشتركة)', 'الخصوصية', 'حاجة تانية'],
    message: 'الرسالة',
    send: 'ابعت الرسالة',
    sending: 'جاري الإرسال…',
    sent: 'شكراً. هنرد عليك بالإيميل.',
    mailto: 'تطبيق الإيميل المفروض يفتح والرسالة جاهزة. دوس إرسال من هناك عشان توصلنا.',
    error: 'الرسالة ما اتبعتتش. من فضلك راسلنا على',
    note: 'بنستخدم اللي بتبعته للرد عليك بس. راجع',
    optional: 'اختياري',
  },
} as const;

export function ContactForm() {
  const t = useT();
  const l = L[t.locale];
  const uid = useId();
  const [state, setState] = useState<'idle' | 'sending' | 'sent' | 'mailto' | 'error'>('idle');

  async function onSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const data = Object.fromEntries(new FormData(e.currentTarget).entries()) as Record<string, string>;
    if (ENDPOINT) {
      setState('sending');
      try {
        const r = await fetch(ENDPOINT, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) });
        setState(r.ok ? 'sent' : 'error');
      } catch {
        setState('error');
      }
      return;
    }
    // Fallback until a backend is attached: open a drafted email. Nothing is sent until the visitor presses send.
    const subject = encodeURIComponent(`${data.topic || 'Contact'}: ${data.clinic || data.name}`);
    const body = encodeURIComponent(`${data.message}\n\nName: ${data.name}\nClinic: ${data.clinic}\nEmail: ${data.email}`);
    window.location.href = `mailto:${EMAILS.general}?subject=${subject}&body=${body}`;
    setState('mailto');
  }

  return (
    <form onSubmit={onSubmit} className="grid gap-5" aria-describedby={`${uid}note`}>
      <div className="grid gap-5 sm:grid-cols-2">
        <label className="text-[14px] font-medium">
          {l.name}
          <input name="name" required autoComplete="name" className={field} />
        </label>
        <label className="text-[14px] font-medium">
          {l.clinic} <span className="font-normal text-muted">({l.optional})</span>
          <input name="clinic" autoComplete="organization" className={field} />
        </label>
      </div>
      <label className="text-[14px] font-medium">
        {l.email}
        <input name="email" type="email" required autoComplete="email" dir="ltr" className={`${field} text-start`} />
      </label>
      <label className="text-[14px] font-medium">
        {l.topic}
        <select name="topic" defaultValue={l.topics[0]} className={`${field} h-[50px] py-0`}>
          {l.topics.map((o) => (
            <option key={o}>{o}</option>
          ))}
        </select>
      </label>
      <label className="text-[14px] font-medium">
        {l.message}
        <textarea name="message" required rows={5} className={`${field} resize-y`} />
      </label>
      <div className="flex flex-wrap items-center gap-x-4 gap-y-3">
        <button
          type="submit"
          disabled={state === 'sending'}
          className="group inline-flex h-12 items-center gap-2 rounded-full bg-blue px-7 text-[15px] font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_12px_26px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0] disabled:opacity-60"
        >
          {state === 'sending' ? l.sending : l.send}
          {state === 'sending' ? (
            <Loader2 aria-hidden className="size-4 animate-spin" />
          ) : (
            <ArrowRight aria-hidden className="size-4 transition-transform group-hover:translate-x-0.5 rtl:-scale-x-100 rtl:group-hover:-translate-x-0.5" />
          )}
        </button>
        <p role="status" className="min-w-0 flex-1 basis-[220px] text-[14px] leading-relaxed text-muted">
          {state === 'sent' && l.sent}
          {state === 'mailto' && l.mailto}
          {state === 'error' && (
            <>
              {l.error}{' '}
              <a dir="ltr" className="font-medium text-ink underline underline-offset-4" href={`mailto:${EMAILS.general}`}>
                {EMAILS.general}
              </a>
              .
            </>
          )}
        </p>
      </div>
      <p id={`${uid}note`} className="text-[13px] leading-relaxed text-muted">
        {l.note}{' '}
        <Link className="underline underline-offset-4 hover:text-ink" href={path(t.locale, 'privacy')}>
          {t.footer.privacy}
        </Link>
        .
      </p>
    </form>
  );
}

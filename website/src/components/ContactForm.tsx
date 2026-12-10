'use client';

import { useState, type FormEvent } from 'react';
import { CONTACT_ENDPOINT, EMAILS } from '@/lib/site';

const field = 'mt-2 w-full rounded-control border border-line bg-white px-4 py-3 text-[16px] text-ink outline-none transition-colors placeholder:text-muted/60 focus:border-blue';

export function ContactForm() {
  const [state, setState] = useState<'idle' | 'sending' | 'sent' | 'error'>('idle');

  async function onSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const data = Object.fromEntries(new FormData(e.currentTarget).entries()) as Record<string, string>;
    if (CONTACT_ENDPOINT) {
      setState('sending');
      try {
        const r = await fetch(CONTACT_ENDPOINT, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) });
        setState(r.ok ? 'sent' : 'error');
      } catch {
        setState('error');
      }
      return;
    }
    // Fallback until a backend is attached: open a drafted email to support.
    const subject = encodeURIComponent(`${data.topic || 'Contact'} — ${data.clinic || data.name}`);
    const body = encodeURIComponent(`${data.message}\n\nName: ${data.name}\nClinic: ${data.clinic}\nEmail: ${data.email}`);
    window.location.href = `mailto:${EMAILS.general}?subject=${subject}&body=${body}`;
    setState('sent');
  }

  return (
    <form onSubmit={onSubmit} className="grid gap-5" aria-describedby="form-note">
      <div className="grid gap-5 sm:grid-cols-2">
        <label className="text-[14px] font-medium">Your name<input name="name" required autoComplete="name" className={field} /></label>
        <label className="text-[14px] font-medium">Clinic<input name="clinic" autoComplete="organization" className={field} /></label>
      </div>
      <label className="text-[14px] font-medium">Email<input name="email" type="email" required autoComplete="email" className={field} /></label>
      <label className="text-[14px] font-medium">
        Topic
        <select name="topic" defaultValue="Book a demo" className={field}>
          <option>Book a demo</option>
          <option>Support (subscribed clinics)</option>
          <option>Privacy</option>
          <option>Something else</option>
        </select>
      </label>
      <label className="text-[14px] font-medium">Message<textarea name="message" required rows={5} className={field} /></label>
      <div className="flex flex-wrap items-center gap-4">
        <button type="submit" disabled={state === 'sending'} className="inline-flex h-12 items-center rounded-full bg-blue px-8 text-[15px] font-medium text-white transition-colors hover:bg-[#1f62e0] disabled:opacity-60">
          {state === 'sending' ? 'Sending…' : 'Send message'}
        </button>
        <p role="status" className="text-[14px] text-muted">
          {state === 'sent' && (CONTACT_ENDPOINT ? 'Thank you. We will reply by email.' : 'Your email app should open with the message ready to send.')}
          {state === 'error' && `Could not send. Please write to ${EMAILS.general}.`}
        </p>
      </div>
      <p id="form-note" className="text-[13px] text-muted">We use what you send only to reply to you. See the <a className="underline underline-offset-4" href="/privacy/">Privacy Policy</a>.</p>
    </form>
  );
}

'use client';

import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ArrowLeft, ArrowUp, CalendarCheck, X } from 'lucide-react';
import { BoAvatar, type BoState } from './BoAvatar';
import { sendChat, fetchChatConfig } from '@/lib/chat-client';
import { OPEN_CHAT_EVENT, useHeroOrbVisible } from '@/lib/bo';
import { SIM_STRINGS } from '@/content/sim-strings';
import { useT } from '@/lib/i18n';
import { url } from '@/lib/site';

type Msg = { id: number; from: 'bo' | 'you'; text: string; at: number };

const HAS_ARABIC = /[\u0600-\u06FF]/;

function useMedia(query: string): boolean {
  const [m, setM] = useState(false);
  useEffect(() => {
    const mq = window.matchMedia(query);
    const on = () => setM(mq.matches);
    on();
    mq.addEventListener('change', on);
    return () => mq.removeEventListener('change', on);
  }, [query]);
  return m;
}

function fmt(at: number, locale: string) {
  if (!at) return '';
  try {
    return new Date(at).toLocaleTimeString(locale === 'ar' ? 'ar-EG-u-nu-latn' : [], { hour: 'numeric', minute: '2-digit' });
  } catch {
    return '';
  }
}

export function ChatLauncher({
  onSend,
  className,
}: {
  onSend?: (text: string) => Promise<string>;
  className?: string;
}) {
  const site = useT();
  const locale = site.locale;
  const rtl = locale === 'ar';
  const c = SIM_STRINGS[locale].chat;
  const GREETING = c.greeting;
  const [open, setOpen] = useState(false);
  const [bubble, setBubble] = useState(false);
  const [greeting, setGreeting] = useState(GREETING);
  const [enabled, setEnabled] = useState(true);
  const [msgs, setMsgs] = useState<Msg[]>([{ id: 0, from: 'bo', text: GREETING, at: 0 }]);
  const [draft, setDraft] = useState('');
  const [focused, setFocused] = useState(false);
  const [phase, setPhase] = useState<'idle' | 'waiting' | 'talking' | 'happy'>('idle');
  const [vv, setVv] = useState<{ top: number; bottom: number; kb: boolean } | null>(null);
  const listRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLTextAreaElement>(null);
  const idRef = useRef(1);
  const alive = useRef(true);
  const heroOrb = useHeroOrbVisible();
  const mobile = useMedia('(max-width: 640px)');
  const touch = useMedia('(hover: none) and (pointer: coarse)');

  useEffect(() => {
    alive.current = true;
    return () => {
      alive.current = false;
    };
  }, []);

  // The console decides whether Bo is on and what it says first; on any failure keep the built-in text.
  useEffect(() => {
    let live = true;
    fetchChatConfig().then((cfg) => {
      if (!live || !cfg) return;
      setEnabled(cfg.enabled);
      // The console greeting is one text for every page: on Arabic pages use it only if it is written in Arabic.
      if (cfg.greeting && (!rtl || HAS_ARABIC.test(cfg.greeting))) {
        setGreeting(cfg.greeting);
        // Replace the opening line only while the visitor has not written yet.
        setMsgs((m) => (m.length === 1 && m[0].id === 0 ? [{ ...m[0], text: cfg.greeting }] : m));
      }
    });
    return () => {
      live = false;
    };
  }, [rtl]);

  // The big hero orb (Bo) opens the same panel (not while Bo is switched off).
  useEffect(() => {
    if (!enabled) return;
    const on = () => {
      setBubble(false);
      setOpen(true);
    };
    window.addEventListener(OPEN_CHAT_EVENT, on);
    return () => window.removeEventListener(OPEN_CHAT_EVENT, on);
  }, [enabled]);

  // Greeting bubble: once, after a few seconds.
  useEffect(() => {
    if (!enabled) return;
    try {
      if (sessionStorage.getItem('bo-greeted')) return;
    } catch {}
    const t1 = setTimeout(() => {
      setBubble(true);
      try {
        sessionStorage.setItem('bo-greeted', '1');
      } catch {}
    }, 4500);
    const t2 = setTimeout(() => setBubble(false), 4500 + 9000);
    return () => {
      clearTimeout(t1);
      clearTimeout(t2);
    };
  }, [enabled]);

  const toBottom = useCallback((smooth = true) => {
    const el = listRef.current;
    if (el) el.scrollTo({ top: el.scrollHeight, behavior: smooth ? 'smooth' : 'auto' });
  }, []);

  useEffect(() => {
    toBottom(true);
  }, [msgs, phase, toBottom]);

  // Mobile: a full-screen messaging view that follows the visual viewport (keyboard-safe).
  useEffect(() => {
    if (!open || !mobile) {
      setVv(null);
      return;
    }
    const v = window.visualViewport;
    // Pin the panel to the visible area: top edge to the visual viewport top, bottom edge to the top of the
    // keyboard. Android (interactive-widget=resizes-content) shrinks the layout viewport, iOS only the visual one;
    // anchoring both edges works for both, and re-measuring after the keyboard/toolbar animation removes gaps.
    const upd = () => {
      const lh = document.documentElement.clientHeight || window.innerHeight;
      const top = v ? v.offsetTop : 0;
      const h = v ? v.height : lh;
      const bottom = Math.max(0, Math.round(lh - top - h));
      setVv({ top: Math.round(top), bottom, kb: h < lh * 0.82 || bottom > 80 || lh < window.screen.height * 0.6 });
      requestAnimationFrame(() => toBottom(false));
    };
    const timers: number[] = [];
    const settle = () => {
      upd();
      for (const ms of [80, 220, 420, 700]) timers.push(window.setTimeout(upd, ms));
    };
    upd();
    document.addEventListener('focusin', settle);
    document.addEventListener('focusout', settle);
    v?.addEventListener('resize', upd);
    v?.addEventListener('scroll', upd);
    window.addEventListener('resize', upd);
    // lock the page behind the panel and restore the scroll position on close
    const y = window.scrollY;
    const b = document.body.style;
    const prev = { position: b.position, top: b.top, left: b.left, right: b.right, width: b.width };
    b.position = 'fixed';
    b.top = `-${y}px`;
    b.left = '0';
    b.right = '0';
    b.width = '100%';
    return () => {
      timers.forEach(clearTimeout);
      document.removeEventListener('focusin', settle);
      document.removeEventListener('focusout', settle);
      v?.removeEventListener('resize', upd);
      v?.removeEventListener('scroll', upd);
      window.removeEventListener('resize', upd);
      b.position = prev.position;
      b.top = prev.top;
      b.left = prev.left;
      b.right = prev.right;
      b.width = prev.width;
      window.scrollTo({ top: y, behavior: 'instant' as ScrollBehavior });
    };
  }, [open, mobile, toBottom]);

  useEffect(() => {
    if (!open) return;
    if (!mobile) inputRef.current?.focus();
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && setOpen(false);
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, mobile]);

  // auto-growing composer: 1 to 5 lines
  useLayoutEffect(() => {
    const t = inputRef.current;
    if (!t) return;
    t.style.height = 'auto';
    t.style.height = `${Math.min(t.scrollHeight, 5 * 22 + 2)}px`;
  }, [draft, open]);

  const state: BoState =
    phase === 'waiting' ? 'thinking' : phase === 'talking' ? 'talking' : phase === 'happy' ? 'happy' : focused && draft ? 'listening' : 'idle';

  const busy = phase === 'waiting' || phase === 'talking';

  const send = useCallback(
    async (e?: React.SyntheticEvent, preset?: string) => {
      e?.preventDefault();
      const text = (preset ?? draft).trim();
      if (!text || busy) return;
      setDraft('');
      setMsgs((m) => [...m, { id: idRef.current++, from: 'you', text, at: Date.now() }]);
      setPhase('waiting');
      let reply: string;
      try {
        reply = await (onSend ? onSend(text) : sendChat(text, locale));
      } catch {
        reply = c.error;
      }
      if (!alive.current) return;
      const id = idRef.current++;
      setMsgs((m) => [...m, { id, from: 'bo', text: '', at: Date.now() }]);
      setPhase('talking');
      const words = reply.split(' ');
      for (let i = 1; i <= words.length; i++) {
        await new Promise((r) => setTimeout(r, 32));
        if (!alive.current) return;
        const part = words.slice(0, i).join(' ');
        setMsgs((m) => m.map((x) => (x.id === id ? { ...x, text: part } : x)));
      }
      setPhase('happy');
      setTimeout(() => alive.current && setPhase('idle'), 1700);
    },
    [draft, onSend, busy, locale, c.error],
  );

  const status = state === 'thinking' ? c.typing : state === 'talking' ? c.answering : c.online;

  const header = (
    <header className="flex shrink-0 items-center gap-2 border-b border-line bg-page px-2 py-2 sm:gap-3 sm:px-4 sm:py-3">
      {mobile && (
        <button type="button" onClick={() => setOpen(false)} aria-label={c.back} className="grid size-11 shrink-0 place-items-center rounded-full text-ink active:bg-tint">
          <ArrowLeft size={22} className="rtl:-scale-x-100" />
        </button>
      )}
      <BoAvatar state={state} size={mobile ? 40 : 40} />
      <div className="min-w-0 flex-1 leading-tight">
        <p className="text-[16px] font-semibold text-ink sm:text-[15px]">{c.name}</p>
        <p className="mt-0.5 truncate text-[12.5px] text-muted">{c.role} · {status}</p>
      </div>
      {!mobile && (
        <button type="button" onClick={() => setOpen(false)} aria-label={c.close} className="grid h-8 w-8 place-items-center rounded-full text-muted hover:bg-tint hover:text-ink">
          <X size={18} />
        </button>
      )}
    </header>
  );

  const list = (
    <div
      ref={listRef}
      role="log"
      aria-live="polite"
      className="min-h-0 flex-1 space-y-2 overflow-y-auto overscroll-contain bg-[#F3F5FC] px-3 py-3 sm:px-4 sm:py-4 [-webkit-overflow-scrolling:touch]"
    >
      <p className="mx-auto max-w-[32ch] rounded-full bg-white/70 px-3 py-1 text-center text-[11.5px] leading-snug text-muted">
        {c.disclaimer}{' '}
        <a href={url(locale, 'contact')} className="font-medium text-blue underline-offset-2 hover:underline">
          {c.person}
        </a>
      </p>
      {msgs.map((m) => (
        <div key={m.id} className={`flex ${m.from === 'you' ? 'justify-end' : 'justify-start'}`}>
          <div
            className={`max-w-[84%] rounded-2xl px-3 py-2 text-[15px] leading-snug sm:text-[14px] ${
              m.from === 'you' ? 'rounded-ee-md bg-blue text-white' : 'rounded-es-md border border-line bg-white text-ink'
            }`}
          >
            <p className="whitespace-pre-wrap [overflow-wrap:anywhere]">
              <BidiText text={m.text || '…'} />
            </p>
            {m.at > 0 && m.text && (
              <p className={`mt-0.5 text-end text-[10.5px] leading-none ${m.from === 'you' ? 'text-white/70' : 'text-muted'}`}><bdi dir="ltr">{fmt(m.at, locale)}</bdi></p>
            )}
          </div>
        </div>
      ))}
      {msgs.length === 1 && phase === 'idle' && (
        <div className="flex flex-col items-end gap-1.5 pt-1.5">
          <div role="group" aria-label={c.suggestionsLabel} className="contents">
            {c.suggestions.map((q) => (
              <button
                key={q}
                type="button"
                onClick={() => send(undefined, q)}
                className="min-h-9 max-w-[88%] rounded-2xl border border-blue/30 bg-white px-3 py-1.5 text-start text-[13.5px] leading-snug text-blue transition-colors hover:border-blue hover:bg-tint focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue"
              >
                {q}
              </button>
            ))}
          </div>
          <a
            href={url(locale, 'demo')}
            className="mt-0.5 inline-flex min-h-9 items-center gap-1.5 rounded-2xl bg-blue px-3.5 py-1.5 text-[13.5px] font-semibold leading-snug text-white transition-opacity hover:opacity-90 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue"
          >
            <CalendarCheck size={15} strokeWidth={2} aria-hidden />
            {site.cta}
          </a>
        </div>
      )}
      {phase === 'waiting' && (
        <div className="flex justify-start" aria-label={c.isTyping}>
          <div className="flex items-center gap-1 rounded-2xl rounded-es-md border border-line bg-white px-3.5 py-3">
            {[0, 1, 2].map((i) => (
              <span key={i} className="bo-dot size-1.5 rounded-full bg-muted/70" style={{ animationDelay: `${i * 0.16}s` }} />
            ))}
          </div>
        </div>
      )}
    </div>
  );

  const composer = (
    <form onSubmit={send} className={`shrink-0 border-t border-line bg-white px-2.5 pt-2 ${vv?.kb ? 'pb-2' : 'pb-[max(0.5rem,env(safe-area-inset-bottom))]'} sm:p-3`}>
      <div className="flex items-end gap-2">
        <div className="flex min-h-11 min-w-0 flex-1 items-center rounded-3xl border border-line bg-white px-4 py-[9px] focus-within:border-blue sm:min-h-10 sm:rounded-2xl sm:py-2">
          <textarea
            dir={draft ? 'auto' : undefined}
            ref={inputRef}
            rows={1}
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            onFocus={() => {
              setFocused(true);
              setTimeout(() => toBottom(false), 250);
            }}
            onBlur={() => setFocused(false)}
            onKeyDown={(e) => {
              if (e.key === 'Enter' && !e.shiftKey && !touch && !e.nativeEvent.isComposing) send(e);
            }}
            placeholder={c.placeholder}
            aria-label={c.inputLabel}
            enterKeyHint={touch ? 'enter' : 'send'}
            className="max-h-[112px] min-w-0 flex-1 resize-none bg-transparent font-sans text-[16px] leading-[22px] text-ink outline-none placeholder:text-muted/70 sm:text-[14px]"
          />
        </div>
        <button
          type="button"
          aria-label={c.send}
          disabled={!draft.trim() || busy}
          onPointerDown={(e) => e.preventDefault()}
          onMouseDown={(e) => e.preventDefault()}
          onClick={() => send()}
          className="grid size-11 shrink-0 place-items-center rounded-full bg-blue text-white transition-opacity disabled:opacity-35 sm:size-10"
        >
          <ArrowUp size={20} />
        </button>
      </div>
    </form>
  );

  if (!enabled) return null;

  return (
    <div className={`bo-launcher fixed bottom-4 z-50 flex flex-col items-end gap-3 end-4 sm:bottom-5 sm:end-5 ${className ?? ''}`}>
      <style>{`@keyframes bo-dot { 0%,60%,100% { transform: translateY(0); opacity: .45 } 30% { transform: translateY(-3px); opacity: 1 } } .bo-dot { animation: bo-dot 1.1s ease-in-out infinite } @media (prefers-reduced-motion: reduce) { .bo-dot { animation: none } }`}</style>
      <AnimatePresence>
        {open && mobile && (
          <motion.section
            key="panel-m"
            role="dialog"
            aria-modal="true"
            aria-label={c.dialog}
            initial={{ opacity: 0, y: 24 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 24 }}
            transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
            style={{ top: vv ? vv.top : 0, bottom: vv ? vv.bottom : 0 }}
            className="fixed inset-x-0 z-[70] flex w-full flex-col overflow-hidden bg-white"
          >
            {header}
            {list}
            {composer}
          </motion.section>
        )}
        {open && !mobile && (
          <motion.section
            key="panel"
            role="dialog"
            aria-label={c.dialog}
            initial={{ opacity: 0, y: 16, scale: 0.97, filter: 'blur(6px)' }}
            animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
            exit={{ opacity: 0, y: 12, scale: 0.97 }}
            transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            style={{ transformOrigin: rtl ? 'bottom left' : 'bottom right' }}
            className="flex h-[min(560px,calc(100dvh-110px))] w-[380px] flex-col overflow-hidden rounded-3xl border border-line bg-white shadow-[0_30px_80px_-24px_rgb(10_16_48/0.45)]"
          >
            {header}
            {list}
            {composer}
          </motion.section>
        )}
      </AnimatePresence>

      <div className={`relative ${open && mobile ? 'hidden' : ''}`}>
        <AnimatePresence>
          {bubble && !open && !heroOrb && (
            <motion.div
              initial={{ opacity: 0, y: 8, filter: 'blur(4px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              exit={{ opacity: 0, y: 6 }}
              transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}
              className="absolute bottom-[calc(100%+12px)] end-0 hidden w-[260px] rounded-2xl rounded-ee-md border border-line bg-white p-3.5 pe-9 font-sans text-[13.5px] leading-snug text-ink shadow-[0_16px_40px_-16px_rgb(10_16_48/0.35)] sm:block"
            >
              <button
                type="button"
                aria-label={c.dismiss}
                onClick={() => setBubble(false)}
                className="absolute end-2 top-2 grid h-6 w-6 place-items-center rounded-full text-muted hover:bg-tint"
              >
                <X size={14} />
              </button>
              <button type="button" onClick={() => { setBubble(false); setOpen(true); }} className="text-start">
                {greeting}
              </button>
            </motion.div>
          )}
        </AnimatePresence>
        <button
          type="button"
          onClick={() => {
            setOpen((o) => !o);
            setBubble(false);
          }}
          aria-label={open ? c.closeLauncher : c.open}
          aria-expanded={open}
          className={`${heroOrb && !open ? 'max-sm:hidden' : ''} grid size-12 place-items-center rounded-full bg-white shadow-[0_14px_36px_-10px_rgb(10_16_48/0.5)] ring-1 ring-line transition-transform hover:scale-105 active:scale-95 sm:size-16`}
        >
          <BoAvatar state={open ? state : bubble ? 'happy' : 'idle'} size={44} />
        </button>
      </div>
    </div>
  );
}


/**
 * Mixed Arabic/English safe text: every line takes its direction from its own first strong character,
 * and emails, links and numbers with units are isolated so punctuation and order never flip.
 */
function BidiText({ text }: { text: string }) {
  const token = /([\w.+-]+@[\w-]+(?:\.[\w-]+)+|https?:\/\/\S+|[A-Za-z][A-Za-z0-9&'’.-]*(?:\s+[A-Za-z][A-Za-z0-9&'’.-]*)*)/g;
  return (
    <>
      {text.split('\n').map((line, i) => (
        <span key={i} dir="auto" className="block min-h-[1em] text-start" style={{ unicodeBidi: 'plaintext' }}>
          {line.split(token).map((part, j) =>
            j % 2 === 1 ? (
              <bdi key={j} dir="ltr">
                {part}
              </bdi>
            ) : (
              part
            ),
          )}
        </span>
      ))}
    </>
  );
}

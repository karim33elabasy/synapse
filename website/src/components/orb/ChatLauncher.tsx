'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ArrowUp, X } from 'lucide-react';
import { BoAvatar, type BoState } from './BoAvatar';
import { sendChat } from '@/lib/chat-client';
import { OPEN_CHAT_EVENT, useHeroOrbVisible } from '@/lib/bo';

type Msg = { id: number; from: 'bo' | 'you'; text: string };

const GREETING = 'Hi, I am Bo, BondX’s assistant. Ask me anything about the platform.';

export function ChatLauncher({
  onSend = sendChat,
  className,
}: {
  onSend?: (text: string) => Promise<string>;
  className?: string;
}) {
  const [open, setOpen] = useState(false);
  const [bubble, setBubble] = useState(false);
  const [msgs, setMsgs] = useState<Msg[]>([{ id: 0, from: 'bo', text: GREETING }]);
  const [draft, setDraft] = useState('');
  const [focused, setFocused] = useState(false);
  const [phase, setPhase] = useState<'idle' | 'waiting' | 'talking' | 'happy'>('idle');
  const listRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const idRef = useRef(1);
  const alive = useRef(true);
  const heroOrb = useHeroOrbVisible();

  useEffect(() => {
    alive.current = true;
    return () => {
      alive.current = false;
    };
  }, []);

  // The big hero orb (Bo) opens the same panel.
  useEffect(() => {
    const on = () => {
      setBubble(false);
      setOpen(true);
    };
    window.addEventListener(OPEN_CHAT_EVENT, on);
    return () => window.removeEventListener(OPEN_CHAT_EVENT, on);
  }, []);

  // Greeting bubble: once, after a few seconds.
  useEffect(() => {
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
  }, []);

  useEffect(() => {
    listRef.current?.scrollTo({ top: listRef.current.scrollHeight, behavior: 'smooth' });
  }, [msgs]);

  useEffect(() => {
    if (!open) return;
    inputRef.current?.focus();
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && setOpen(false);
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open]);

  const state: BoState =
    phase === 'waiting' ? 'thinking' : phase === 'talking' ? 'talking' : phase === 'happy' ? 'happy' : focused && draft ? 'listening' : 'idle';

  const send = useCallback(
    async (e?: React.FormEvent) => {
      e?.preventDefault();
      const text = draft.trim();
      if (!text || phase === 'waiting' || phase === 'talking') return;
      setDraft('');
      setMsgs((m) => [...m, { id: idRef.current++, from: 'you', text }]);
      setPhase('waiting');
      let reply: string;
      try {
        reply = await onSend(text);
      } catch {
        reply = 'Sorry, I could not answer that right now. You can talk to a person instead.';
      }
      if (!alive.current) return;
      const id = idRef.current++;
      setMsgs((m) => [...m, { id, from: 'bo', text: '' }]);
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
    [draft, onSend, phase],
  );

  return (
    <div className={`bo-launcher fixed bottom-4 z-50 flex flex-col items-end gap-3 end-4 sm:bottom-5 sm:end-5 ${className ?? ''}`}>
      <AnimatePresence>
        {open && (
          <motion.section
            key="panel"
            role="dialog"
            aria-label="Chat with Bo, BondX automated assistant"
            initial={{ opacity: 0, y: 16, scale: 0.97, filter: 'blur(6px)' }}
            animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
            exit={{ opacity: 0, y: 12, scale: 0.97 }}
            transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            style={{ transformOrigin: 'bottom right' }}
            className="flex h-[min(560px,calc(100dvh-110px))] w-[min(380px,calc(100vw-2.5rem))] flex-col overflow-hidden rounded-3xl border border-line bg-white shadow-[0_30px_80px_-24px_rgb(10_16_48/0.45)]"
          >
            <header className="flex items-center gap-3 border-b border-line bg-page px-4 py-3">
              <BoAvatar state={state} size={40} />
              <div className="min-w-0 flex-1 leading-tight">
                <p className="text-[15px] font-semibold text-ink">
                  Bo <span className="font-normal text-muted">· automated assistant</span>
                </p>
                <p className="mt-0.5 text-xs text-muted">
                  {state === 'thinking' ? 'Thinking' : state === 'talking' ? 'Answering' : 'Online'}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setOpen(false)}
                aria-label="Close chat"
                className="grid h-8 w-8 place-items-center rounded-full text-muted hover:bg-tint hover:text-ink"
              >
                <X size={18} />
              </button>
            </header>

            <div ref={listRef} role="log" aria-live="polite" className="flex-1 space-y-3 overflow-y-auto px-4 py-4">
              {msgs.map((m) => (
                <div key={m.id} className={`flex ${m.from === 'you' ? 'justify-end' : 'justify-start'}`}>
                  <p
                    className={`max-w-[85%] whitespace-pre-wrap rounded-2xl px-3.5 py-2.5 text-[14px] leading-relaxed ${
                      m.from === 'you'
                        ? 'rounded-ee-md bg-navy text-white'
                        : 'rounded-es-md bg-tint text-ink'
                    }`}
                  >
                    <BidiText text={m.text || '…'} />
                  </p>
                </div>
              ))}
              {phase === 'waiting' && (
                <p className="px-1 text-xs text-muted" aria-live="polite">
                  Bo is typing…
                </p>
              )}
            </div>

            <form onSubmit={send} className="border-t border-line p-3">
              <div className="flex items-center gap-2 rounded-xl border border-line bg-white py-1.5 ps-3.5 pe-1.5 focus-within:border-blue">
                <input
                  dir="auto"
                  ref={inputRef}
                  value={draft}
                  onChange={(e) => setDraft(e.target.value)}
                  onFocus={() => setFocused(true)}
                  onBlur={() => setFocused(false)}
                  placeholder="Ask about BondX"
                  aria-label="Message to Bo"
                  className="min-w-0 flex-1 bg-transparent font-sans text-[14px] text-ink outline-none placeholder:text-muted/70"
                />
                <button
                  type="submit"
                  aria-label="Send"
                  disabled={!draft.trim() || phase === 'waiting' || phase === 'talking'}
                  className="grid h-8 w-8 place-items-center rounded-lg bg-blue text-white transition-opacity disabled:opacity-35"
                >
                  <ArrowUp size={16} />
                </button>
              </div>
              <p className="mt-2.5 flex flex-wrap items-center justify-between gap-x-3 gap-y-1 text-[11.5px] leading-snug text-muted">
                <span>Bo is an automated assistant and can make mistakes.</span>
                <a href="/contact" className="font-medium text-blue hover:underline">
                  Talk to a person
                </a>
              </p>
            </form>
          </motion.section>
        )}
      </AnimatePresence>

      <div className="relative">
        <AnimatePresence>
          {bubble && !open && !heroOrb && (
            <motion.div
              initial={{ opacity: 0, y: 8, filter: 'blur(4px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              exit={{ opacity: 0, y: 6 }}
              transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}
              className="absolute bottom-[calc(100%+12px)] end-0 hidden w-[260px] rounded-2xl sm:block rounded-ee-md border border-line bg-white p-3.5 pe-9 font-sans text-[13.5px] leading-snug text-ink shadow-[0_16px_40px_-16px_rgb(10_16_48/0.35)]"
            >
              <button
                type="button"
                aria-label="Dismiss"
                onClick={() => setBubble(false)}
                className="absolute end-2 top-2 grid h-6 w-6 place-items-center rounded-full text-muted hover:bg-tint"
              >
                <X size={14} />
              </button>
              <button type="button" onClick={() => { setBubble(false); setOpen(true); }} className="text-start">
                {GREETING}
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
          aria-label={open ? 'Close chat with Bo' : 'Chat with Bo, automated assistant'}
          aria-expanded={open}
          className={`${heroOrb && !open ? 'max-sm:hidden' : ''} grid h-12 w-12 place-items-center rounded-full bg-white sm:h-16 sm:w-16 shadow-[0_14px_36px_-10px_rgb(10_16_48/0.5)] ring-1 ring-line transition-transform hover:scale-105 active:scale-95`}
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

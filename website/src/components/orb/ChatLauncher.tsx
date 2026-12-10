'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ArrowUp, X } from 'lucide-react';
import { BoAvatar, type BoState } from './BoAvatar';

type Msg = { id: number; from: 'bo' | 'you'; text: string };

const GREETING = 'Hi, I am Bo, BondX’s assistant. Ask me anything about the platform.';

/** Visual-shell default: a canned reply. The backend is wired later through `onSend`. */
export async function mockSend(text: string): Promise<string> {
  await new Promise((r) => setTimeout(r, 1100));
  const q = text.toLowerCase();
  if (q.includes('price') || q.includes('cost') || q.includes('plan'))
    return 'There is no upfront fee. The subscription becomes due only once BondX has recovered its cost in collected revenue within 90 days. WhatsApp message costs are separate. A person can walk you through the details.';
  if (q.includes('whatsapp') || q.includes('instagram') || q.includes('inbox'))
    return 'WhatsApp, Messenger and Instagram messages arrive in one inbox. I can answer common questions and book appointments, and I hand the conversation to your team whenever it needs a person.';
  return 'BondX is a clinic growth platform for dental clinics: one inbox, one record per patient, automatic follow-up and revenue tracking. I am an automated assistant, so for anything specific to your clinic it is best to talk to a person.';
}

export function ChatLauncher({
  onSend = mockSend,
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

  useEffect(() => {
    alive.current = true;
    return () => {
      alive.current = false;
    };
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
    <div className={`fixed bottom-5 z-50 flex flex-col items-end gap-3 end-5 ${className ?? ''}`}>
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
            className="flex h-[min(560px,calc(100dvh-110px))] w-[min(380px,calc(100vw-2.5rem))] flex-col overflow-hidden rounded-3xl border border-[#DFE3EE] bg-white shadow-[0_30px_80px_-24px_rgba(10,16,48,0.45)]"
          >
            <header className="flex items-center gap-3 border-b border-[#DFE3EE] bg-[#FBFCFE] px-4 py-3">
              <BoAvatar state={state} size={40} />
              <div className="min-w-0 flex-1 leading-tight">
                <p className="text-[15px] font-semibold text-[#0B1235]">
                  Bo <span className="font-normal text-[#5E6B8C]">· automated assistant</span>
                </p>
                <p className="mt-0.5 text-xs text-[#5E6B8C]">
                  {state === 'thinking' ? 'Thinking' : state === 'talking' ? 'Answering' : 'Online'}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setOpen(false)}
                aria-label="Close chat"
                className="grid h-8 w-8 place-items-center rounded-full text-[#5E6B8C] hover:bg-[#EEF1FD] hover:text-[#0B1235]"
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
                        ? 'rounded-ee-md bg-[#14275A] text-white'
                        : 'rounded-es-md bg-[#EEF1FD] text-[#0B1235]'
                    }`}
                  >
                    {m.text || '…'}
                  </p>
                </div>
              ))}
              {phase === 'waiting' && (
                <p className="px-1 text-xs text-[#5E6B8C]" aria-live="polite">
                  Bo is typing…
                </p>
              )}
            </div>

            <form onSubmit={send} className="border-t border-[#DFE3EE] p-3">
              <div className="flex items-center gap-2 rounded-xl border border-[#DFE3EE] bg-white py-1.5 ps-3.5 pe-1.5 focus-within:border-[#2D74F5]">
                <input
                  ref={inputRef}
                  value={draft}
                  onChange={(e) => setDraft(e.target.value)}
                  onFocus={() => setFocused(true)}
                  onBlur={() => setFocused(false)}
                  placeholder="Ask about BondX"
                  aria-label="Message to Bo"
                  className="min-w-0 flex-1 bg-transparent text-[14px] text-[#0B1235] outline-none placeholder:text-[#5E6B8C]/70"
                />
                <button
                  type="submit"
                  aria-label="Send"
                  disabled={!draft.trim() || phase === 'waiting' || phase === 'talking'}
                  className="grid h-8 w-8 place-items-center rounded-lg bg-[#2D74F5] text-white transition-opacity disabled:opacity-35"
                >
                  <ArrowUp size={16} />
                </button>
              </div>
              <p className="mt-2.5 flex flex-wrap items-center justify-between gap-x-3 gap-y-1 text-[11.5px] leading-snug text-[#5E6B8C]">
                <span>Bo is an automated assistant and can make mistakes.</span>
                <a href="/contact" className="font-medium text-[#2D74F5] hover:underline">
                  Talk to a person
                </a>
              </p>
            </form>
          </motion.section>
        )}
      </AnimatePresence>

      <div className="relative">
        <AnimatePresence>
          {bubble && !open && (
            <motion.div
              initial={{ opacity: 0, y: 8, filter: 'blur(4px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              exit={{ opacity: 0, y: 6 }}
              transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}
              className="absolute bottom-[calc(100%+12px)] end-0 w-[min(260px,calc(100vw-2.5rem))] rounded-2xl rounded-ee-md border border-[#DFE3EE] bg-white p-3.5 pe-9 text-[13.5px] leading-snug text-[#0B1235] shadow-[0_16px_40px_-16px_rgba(10,16,48,0.35)]"
            >
              <button
                type="button"
                aria-label="Dismiss"
                onClick={() => setBubble(false)}
                className="absolute end-2 top-2 grid h-6 w-6 place-items-center rounded-full text-[#5E6B8C] hover:bg-[#EEF1FD]"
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
          className="grid h-16 w-16 place-items-center rounded-full bg-white shadow-[0_14px_36px_-10px_rgba(10,16,48,0.5)] ring-1 ring-[#DFE3EE] transition-transform hover:scale-105 active:scale-95"
        >
          <BoAvatar state={open ? state : bubble ? 'happy' : 'idle'} size={50} />
        </button>
      </div>
    </div>
  );
}

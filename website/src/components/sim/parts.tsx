'use client';

import { animate, AnimatePresence, motion } from 'framer-motion';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { Bot, MousePointer2 } from 'lucide-react';
import { usePrefersReducedMotion, useSimStrings } from './engine';
import { useRtl } from '@/lib/i18n';

export const EASE = [0.22, 1, 0.36, 1] as const;

/** 1 in English, -1 in Arabic: multiply horizontal motion offsets so they follow the reading direction. */
export function useDir(): 1 | -1 {
  return useRtl() ? -1 : 1;
}

const LTR_RUN = /(\$?\d[\d,.:]*%?|[A-Za-z][A-Za-z0-9.'’&-]*(?:\s+[A-Za-z][A-Za-z0-9.'’&-]*)*)/g;

/**
 * Text that may mix Arabic with figures, prices, times or Latin names: each of those runs is isolated
 * left to right so "$120" or "10:00" never reorders. English text passes through untouched.
 */
export function Mixed({ children }: { children: ReactNode }) {
  const rtl = useRtl();
  if (!rtl || typeof children !== 'string') return <>{children}</>;
  return (
    <>
      {children.split(LTR_RUN).map((part, i) =>
        i % 2 === 1 ? (
          <bdi key={i} dir="ltr">
            {part}
          </bdi>
        ) : (
          part
        ),
      )}
    </>
  );
}

export function Avatar({ name, tone = 'tint', size = 28 }: { name: string; tone?: 'tint' | 'navy' | 'grad'; size?: number }) {
  const initials = name
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => w[0])
    .join('')
    .toUpperCase();
  return (
    <span className={`bxs-avatar is-${tone}`} style={{ width: size, height: size, fontSize: Math.round(size * 0.4) }}>
      {initials}
    </span>
  );
}

export type Channel = 'WhatsApp' | 'Messenger' | 'Instagram' | 'Website';

export function ChannelTag({ ch }: { ch: Channel }) {
  const f = useSimStrings().frame;
  return (
    <span className="bxs-chan">
      <i className={`bxs-chan-dot is-${ch.toLowerCase()}`} />
      {ch === 'Website' ? f.website : <bdi dir="ltr">{ch}</bdi>}
    </span>
  );
}

/** A chat bubble that slides in. `side` is relative to the clinic: "in" = patient, "out" = clinic / assistant. */
export function Bubble({
  side,
  children,
  meta,
  badge,
  signed,
}: {
  side: 'in' | 'out';
  children: ReactNode;
  meta?: string;
  badge?: boolean;
  signed?: string;
}) {
  const reduced = usePrefersReducedMotion();
  const f = useSimStrings().frame;
  return (
    <motion.div
      className={`bxs-msg is-${side}`}
      initial={reduced ? false : { opacity: 0, y: 12, scale: 0.985 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      transition={{ duration: 0.45, ease: EASE }}
      layout="position"
    >
      {badge && (
        <span className="bxs-badge">
          <Bot size={12} strokeWidth={2} /> {f.autoReply}
        </span>
      )}
      <div className="bxs-bubble">
        <Mixed>{children}</Mixed>
        {signed && <span className="bxs-signed">{signed}</span>}
      </div>
      {meta && <span className="bxs-meta">{meta}</span>}
    </motion.div>
  );
}

export function Typing({ side = 'out' }: { side?: 'in' | 'out' }) {
  return (
    <motion.div
      className={`bxs-msg is-${side}`}
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, height: 0, marginTop: 0 }}
      transition={{ duration: 0.25, ease: EASE }}
    >
      <div className="bxs-bubble bxs-typing">
        <i />
        <i />
        <i />
      </div>
    </motion.div>
  );
}

/** Shows `typing` as an indicator that is replaced by its children. */
export function Presence({ children }: { children: ReactNode }) {
  return <AnimatePresence initial={false}>{children}</AnimatePresence>;
}

/** Number that ticks from 0 to `to` when `active` becomes true. */
export function CountUp({
  to,
  active,
  prefix = '',
  suffix = '',
  duration = 0.9,
}: {
  to: number;
  active: boolean;
  prefix?: string;
  suffix?: string;
  duration?: number;
}) {
  const reduced = usePrefersReducedMotion();
  const [v, setV] = useState(active ? to : 0);
  const first = useRef(true);
  useEffect(() => {
    if (reduced) {
      setV(active ? to : 0);
      return;
    }
    if (!active) {
      setV(0);
      return;
    }
    const c = animate(first.current ? 0 : 0, to, { duration, ease: EASE, onUpdate: (x) => setV(Math.round(x)) });
    first.current = false;
    return () => c.stop();
  }, [active, to, duration, reduced]);
  return (
    <bdi dir="ltr">
      {prefix}
      {v.toLocaleString('en-US')}
      {suffix}
    </bdi>
  );
}

/** A small pointer that moves in and taps; place inside a `position: relative` element. */
export function Cursor({ show, tap }: { show: boolean; tap?: boolean }) {
  const d = useDir();
  return (
    <AnimatePresence>
      {show && (
        <motion.span
          className="bxs-cursor"
          initial={{ opacity: 0, x: 44 * d, y: 34 }}
          animate={{ opacity: 1, x: 10 * d, y: 8, scale: tap ? 0.88 : 1 }}
          exit={{ opacity: 0, y: 18 }}
          transition={{ duration: 0.5, ease: EASE }}
        >
          <MousePointer2 size={18} strokeWidth={1.5} fill="#0B1235" color="#fff" />
        </motion.span>
      )}
    </AnimatePresence>
  );
}

export function Check({ size = 14 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 16 16" fill="none" aria-hidden="true">
      <path d="M3.5 8.5l3 3 6-7" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}

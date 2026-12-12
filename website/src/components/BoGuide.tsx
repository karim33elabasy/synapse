'use client';

import { motion, useInView, useReducedMotion } from 'motion/react';
import { useEffect, useRef, useState } from 'react';
import { BoAvatar, type BoState } from './orb/BoAvatar';
import { openBoChat } from '@/lib/bo';
import { useT } from '@/lib/i18n';

const EASE = [0.22, 1, 0.36, 1] as const;

/**
 * Bo as the site's guide: the character with a speech bubble that types its line when scrolled into view.
 * Clicking Bo opens the chat. Use one per section at most, with a short line (one or two sentences).
 *
 *   <BoGuide text={{ en: 'This is where most clinics lose patients.', ar: 'هنا أغلب العيادات بتخسر مرضى.' }} />
 */
export function BoGuide({
  text,
  size = 64,
  tone = 'light',
  align = 'start',
  className = '',
}: {
  /** The line Bo says. A string, or one per locale. */
  text: string | { en: string; ar: string };
  /** Avatar size in px (40 to 72 stays crisp). */
  size?: number;
  /** 'dark' for sections with a dark background. */
  tone?: 'light' | 'dark';
  /** Which side Bo stands on (logical: start = left in English, right in Arabic). */
  align?: 'start' | 'end';
  className?: string;
}) {
  const t = useT();
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const seen = useInView(ref, { once: true, margin: '0px 0px -15% 0px' });
  const line = typeof text === 'string' ? text : text[t.locale];
  const [n, setN] = useState(0);
  const done = n >= line.length;

  useEffect(() => {
    if (!seen) return;
    if (reduce) {
      setN(line.length);
      return;
    }
    setN(0);
    let i = 0;
    const id = window.setInterval(() => {
      i += 2;
      setN(Math.min(i, line.length));
      if (i >= line.length) window.clearInterval(id);
    }, 28);
    return () => window.clearInterval(id);
  }, [seen, line, reduce]);

  const state: BoState = !seen ? 'idle' : done ? 'happy' : 'talking';
  const dark = tone === 'dark';
  const ask = t.locale === 'ar' ? 'اسأل Bo' : 'Ask Bo';

  return (
    <motion.div
      ref={ref}
      initial={reduce ? false : { opacity: 0, y: 14 }}
      animate={seen ? { opacity: 1, y: 0 } : undefined}
      transition={{ duration: 0.6, ease: EASE }}
      className={`flex items-end gap-3 ${align === 'end' ? 'flex-row-reverse' : ''} ${className}`}
    >
      <button
        type="button"
        onClick={openBoChat}
        aria-label={ask}
        title={ask}
        className="group relative shrink-0 rounded-full transition-transform duration-300 hover:-translate-y-0.5 hover:scale-105"
        style={{ width: size, height: size }}
      >
        <span aria-hidden className={`absolute inset-[-18%] rounded-full blur-xl transition-opacity group-hover:opacity-100 ${dark ? 'bg-blue/40 opacity-70' : 'bg-blue/25 opacity-60'}`} />
        <BoAvatar state={state} size={size} className="relative" />
      </button>
      <p
        className={`relative max-w-[46ch] rounded-[20px] px-4 py-3 text-[15px] leading-relaxed shadow-[0_12px_30px_-18px_rgb(10_16_48/0.45)] ${
          align === 'end' ? 'rounded-ee-[6px]' : 'rounded-es-[6px]'
        } ${dark ? 'border border-white/12 bg-white/[0.07] text-white/90 backdrop-blur' : 'border border-line bg-white text-ink'}`}
      >
        {/* Full line for screen readers and layout; the visible part types in over it. */}
        <span className="sr-only">{line}</span>
        <span aria-hidden className="invisible">{line}</span>
        <span aria-hidden className="absolute inset-0 px-4 py-3">
          {line.slice(0, n)}
          {!done && seen && <span className="ms-0.5 inline-block h-[1em] w-[2px] translate-y-[2px] animate-[bx-pulse_0.9s_ease-in-out_infinite] bg-blue" />}
        </span>
      </p>
    </motion.div>
  );
}

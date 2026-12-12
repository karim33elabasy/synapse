'use client';

import './sim.css';
import { useEffect, useId, useRef, useState, type ReactNode } from 'react';
import { MessageSquare, Users, CalendarDays, Receipt, Megaphone } from 'lucide-react';
import { SIM_STRINGS, type SimStrings } from '@/content/sim-strings';
import { useLocale } from '@/lib/i18n';

/** Simulation copy for the page locale. */
export function useSimStrings(): SimStrings {
  return SIM_STRINGS[useLocale()];
}

/* ------------------------------------------------------------------ */
/* Motion preference                                                    */
/* ------------------------------------------------------------------ */

export function usePrefersReducedMotion(): boolean {
  const [reduced, setReduced] = useState(false);
  useEffect(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return;
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    const on = () => setReduced(mq.matches);
    on();
    mq.addEventListener?.('change', on);
    return () => mq.removeEventListener?.('change', on);
  }, []);
  return reduced;
}

/* ------------------------------------------------------------------ */
/* Timeline player                                                      */
/* ------------------------------------------------------------------ */

export interface TimelineOptions {
  /** Start again from step 0 after the last step has been held. Default true. */
  loop?: boolean;
  /** External pause switch. Default true. */
  playing?: boolean;
  /** Step shown statically under prefers-reduced-motion. Default: the last step. */
  reducedStep?: number;
}

/**
 * Plays scripted steps. `durations[i]` is how long step i stays on screen
 * before the next one starts (the last value is the hold before looping).
 * Runs only while the element behind `ref` is in view and the tab is visible.
 * Under prefers-reduced-motion it returns the final state and never advances.
 */
export function useSimTimeline(durations: readonly number[], opts: TimelineOptions = {}) {
  const { loop = true, playing = true, reducedStep } = opts;
  const ref = useRef<HTMLDivElement>(null);
  const reduced = usePrefersReducedMotion();
  const [inView, setInView] = useState(false);
  const [tabVisible, setTabVisible] = useState(true);
  const [step, setStep] = useState(0);
  const last = durations.length - 1;
  const key = durations.join(',');

  useEffect(() => {
    const el = ref.current;
    if (!el || typeof IntersectionObserver === 'undefined') {
      setInView(true);
      return;
    }
    const io = new IntersectionObserver(([e]) => setInView(e.isIntersecting), { threshold: 0.25 });
    io.observe(el);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    const on = () => setTabVisible(document.visibilityState !== 'hidden');
    on();
    document.addEventListener('visibilitychange', on);
    return () => document.removeEventListener('visibilitychange', on);
  }, []);

  const run = playing && inView && tabVisible && !reduced;

  useEffect(() => {
    if (!run) return;
    if (step >= last && !loop) return;
    const t = window.setTimeout(() => setStep((s) => (s >= last ? 0 : s + 1)), durations[Math.min(step, last)]);
    return () => window.clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [run, step, loop, last, key]);

  const shown = reduced ? reducedStep ?? last : Math.min(step, last);
  return { ref, step: shown, reduced, running: run };
}

/* ------------------------------------------------------------------ */
/* BondX mark                                                           */
/* ------------------------------------------------------------------ */

export function BondMark({ size = 20 }: { size?: number }) {
  const id = useId().replace(/:/g, '');
  return (
    <svg width={size} height={size} viewBox="152 292 720 440" fill="none" aria-hidden="true" style={{ display: 'block' }}>
      <defs>
        <linearGradient id={`g${id}`} x1="644" y1="280" x2="644" y2="744" gradientUnits="userSpaceOnUse" gradientTransform="rotate(-45 644 512)">
          <stop offset="0" stopColor="#5B45E8" />
          <stop offset=".55" stopColor="#7557F2" />
          <stop offset="1" stopColor="#2377F8" />
        </linearGradient>
      </defs>
      <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="#14275A" strokeWidth="68" />
      <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" stroke={`url(#g${id})`} strokeWidth="68" />
    </svg>
  );
}

/* ------------------------------------------------------------------ */
/* App window                                                           */
/* ------------------------------------------------------------------ */

export type SideKey = 'inbox' | 'people' | 'calendar' | 'billing' | 'ads';

const SIDE: { key: SideKey; Icon: typeof Users }[] = [
  { key: 'inbox', Icon: MessageSquare },
  { key: 'people', Icon: Users },
  { key: 'calendar', Icon: CalendarDays },
  { key: 'billing', Icon: Receipt },
  { key: 'ads', Icon: Megaphone },
];

export interface SimFrameProps {
  /** Breadcrumb shown in the title bar, e.g. "Inbox". */
  title?: string;
  /** Highlighted item in the sidebar. */
  active?: SideKey;
  children: ReactNode;
  className?: string;
  /** Hide the sidebar (kept hidden automatically on narrow widths). */
  noSide?: boolean;
  /** Label for the corner tag. Default "Illustrative data" in the page language. */
  tag?: string;
  /** Accessible description of what the simulation shows. */
  label?: string;
}

export function SimFrame({ title, active = 'inbox', children, className = '', noSide, tag: tagProp, label }: SimFrameProps) {
  const locale = useLocale();
  const f = SIM_STRINGS[locale].frame;
  const tag = tagProp ?? f.tag;
  return (
    <div className={`bx-sim ${className}`} dir={locale === 'ar' ? 'rtl' : 'ltr'} role="img" aria-label={label ?? `${f.simLabel} ${title ?? ''} ${tag}.`}>
      <div className="bxs-window" aria-hidden="true">
        <header className="bxs-bar">
          <span className="bxs-brand">
            <BondMark size={20} />
            <span className="bxs-word" dir="ltr">
              Bond<span>X</span>
            </span>
          </span>
          <span className="bxs-crumb">
            <span className="bxs-clinic">{f.clinic}</span>
            {title && (
              <>
                <span className="bxs-sep">/</span>
                <span className="bxs-title">{title}</span>
              </>
            )}
          </span>
          <span className="bxs-tag">{tag}</span>
        </header>
        <div className="bxs-body">
          {!noSide && (
            <nav className="bxs-side">
              {SIDE.map(({ key, Icon }) => (
                <span key={key} className={`bxs-side-item${key === active ? ' is-on' : ''}`} title={f.side[key]}>
                  <Icon size={16} strokeWidth={1.75} />
                  <span className="bxs-side-label">{f.side[key]}</span>
                </span>
              ))}
            </nav>
          )}
          <div className="bxs-main">{children}</div>
        </div>
      </div>
    </div>
  );
}

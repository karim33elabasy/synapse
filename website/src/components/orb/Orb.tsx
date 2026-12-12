'use client';

import { useEffect, useRef, useState } from 'react';
import { MessageCircle, AtSign, Megaphone, Globe, BellRing } from 'lucide-react';
import { OrbPoster } from './OrbPoster';
import { openBoChat, setHeroOrbVisible } from '@/lib/bo';
import type { OrbScene } from './orbScene';

export type OrbChannel = 'whatsapp' | 'instagram' | 'ads' | 'website' | 'followup';

type OrbProps = {
  channel?: OrbChannel;
  className?: string;
  onSelect?: (channel: OrbChannel) => void;
};

const SATS: {
  id: OrbChannel;
  label: string;
  Icon: typeof Globe;
  angle: number; // degrees, 0 = right, y down
  ca: number; // compact (phone) angle: evenly around Bo, lower-right kept free for the hi bubble
  r: number; // radius factor (of width)
  phase: number;
}[] = [
  { id: 'whatsapp', label: 'WhatsApp', Icon: MessageCircle, angle: -148, ca: 185, r: 0.45, phase: 0.4 },
  { id: 'instagram', label: 'Instagram', Icon: AtSign, angle: -100, ca: 245, r: 0.45, phase: 2.1 },
  { id: 'ads', label: 'Ads', Icon: Megaphone, angle: -58, ca: 300, r: 0.45, phase: 3.7 },
  { id: 'website', label: 'Website', Icon: Globe, angle: -12, ca: 0, r: 0.45, phase: 5.2 },
  { id: 'followup', label: 'Follow-ups', Icon: BellRing, angle: 28, ca: 125, r: 0.45, phase: 1.3 },
];

/** Illustrative events only. */
const EVENTS: Record<OrbChannel, string[]> = {
  whatsapp: ['New message', 'Booked 4:30 PM', 'Question answered'],
  instagram: ['New message', 'Reply sent', 'Lead saved'],
  ads: ['New lead from ad', '$1,150 collected', 'Lead matched to visit'],
  website: ['Booking request', 'Form received', 'Booked 11:00 AM'],
  followup: ['Reminder sent', 'Crown follow-up queued', 'Recall due in 6 months'],
};

const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));
const DEG = Math.PI / 180;
/** The face (both links) must always stay readable: never turn further than this. */
const MAX_YAW = 20 * DEG;
const MAX_PITCH = 14 * DEG;

export function Orb({ channel = 'whatsapp', className, onSelect }: OrbProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const chipRefs = useRef<(HTMLButtonElement | null)[]>([]);
  const lineRefs = useRef<(SVGLineElement | null)[]>([]);
  const gradRefs = useRef<(SVGLinearGradientElement | null)[]>([]);
  const dotRef = useRef<SVGCircleElement>(null);
  const pillRef = useRef<HTMLDivElement>(null);
  const channelRef = useRef<OrbChannel>(channel);
  const retick = useRef<(() => void) | null>(null);
  const eventPulse = useRef(0);
  const hoverRef = useRef(0);
  const waveReq = useRef(0);
  const sayHi = useRef<(() => void) | null>(null);
  const interacted = useRef(false);
  const [hi, setHi] = useState<{ lines: 0 | 1 | 2; touch: boolean } | null>(null);
  const [ready, setReady] = useState(false);
  const [compact, setCompact] = useState(false);
  const [pill, setPill] = useState<{ text: string; key: number } | null>(null);

  channelRef.current = channel;

  // Event pills next to the active satellite.
  useEffect(() => {
    setPill(null);
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    let n = 0;
    let hide: ReturnType<typeof setTimeout>;
    const show = () => {
      const list = EVENTS[channel];
      setPill({ text: list[n % list.length], key: Date.now() });
      eventPulse.current = 1;
      n++;
      hide = setTimeout(() => setPill(null), 2600);
    };
    const first = setTimeout(show, 1500);
    const every = setInterval(show, 5200);
    return () => {
      clearTimeout(first);
      clearTimeout(hide);
      clearInterval(every);
    };
  }, [channel]);

  useEffect(() => {
    retick.current?.();
  }, [channel]);

  // Bo says hi: a speech bubble with a small wave, then "tap me". Quiet after the first interaction.
  const hiTimers = useRef<ReturnType<typeof setTimeout>[]>([]);
  const lastHi = useRef(0);
  const clearHi = () => {
    hiTimers.current.forEach(clearTimeout);
    hiTimers.current = [];
  };
  const dismiss = () => {
    interacted.current = true;
    clearHi();
    setHi(null);
  };
  useEffect(() => {
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const touch = window.matchMedia('(hover: none)').matches;
    const later = (fn: () => void, ms: number) => hiTimers.current.push(setTimeout(fn, ms));
    const first = () => {
      if (interacted.current) return;
      lastHi.current = Date.now();
      if (reduced) {
        setHi({ lines: 2, touch });
        later(() => setHi(null), 12000);
        return;
      }
      setHi({ lines: 1, touch });
      waveReq.current++;
      later(() => setHi((h) => (h ? { ...h, lines: 2 } : h)), 2300);
      later(() => setHi(null), 8500);
    };
    later(first, 1200);
    sayHi.current = () => {
      if (interacted.current || Date.now() - lastHi.current < 30000) return;
      lastHi.current = Date.now();
      clearHi();
      setHi({ lines: 2, touch });
      if (!reduced) waveReq.current++;
      later(() => setHi(null), 4500);
    };
    // tell the launcher while the orb is on screen
    const el = rootRef.current;
    let wasOut = false;
    const io = el
      ? new IntersectionObserver(
          ([en]) => {
            setHeroOrbVisible(en.isIntersecting);
            if (en.isIntersecting && wasOut) sayHi.current?.();
            if (!en.isIntersecting) wasOut = true;
          },
          { threshold: 0.4 },
        )
      : null;
    if (el && io) io.observe(el);
    return () => {
      clearHi();
      io?.disconnect();
      setHeroOrbVisible(false);
      sayHi.current = null;
    };
  }, []);

  useEffect(() => {
    const root = rootRef.current!;
    const canvas = canvasRef.current!;
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let scene: OrbScene | null = null;
    let disposed = false;
    let visible = true;
    let running = false;
    let raf = 0;
    let last = 0;
    let time = 0;

    // simulation state
    const yaw = { x: 0, v: 0 };
    const pitch = { x: 0, v: 0 };
    let hv = 0; // smoothed hover
    let waveT = -1;
    let seenWave = 0;
    const act = SATS.map(() => 0);
    let pointer: { x: number; y: number; t: number } | null = null;
    let nextBlink = 2.2;
    let blinkT = -1;
    let doubleBlink = false;
    let nextGesture = 7;
    let gestureT = -1;
    let W = root.clientWidth || 400;
    let wiggle = 0;

    const coarse = window.matchMedia('(hover: none)').matches;
    const onMove = (e: PointerEvent) => {
      if (coarse || e.pointerType !== 'mouse') return;
      pointer = { x: e.clientX, y: e.clientY, t: performance.now() };
    };
    const onLeave = () => {
      pointer = null;
    };
    window.addEventListener('pointermove', onMove, { passive: true });
    window.addEventListener('pointerdown', onMove, { passive: true });
    document.documentElement.addEventListener('pointerleave', onLeave);

    const lowEnd =
      (navigator.hardwareConcurrency && navigator.hardwareConcurrency <= 2) ||
      ((navigator as unknown as { deviceMemory?: number }).deviceMemory ?? 8) <= 2;

    const tick = (dt: number, tNow: number) => {
      const rect = root.getBoundingClientRect();
      W = root.clientWidth || W;
      const H = root.clientHeight || W;
      const cx = rect.left + W / 2;
      const cy = rect.top + H / 2;
      const ch = channelRef.current;
      const activeIdx = Math.max(0, SATS.findIndex((s) => s.id === ch));
      const t = reduced ? 0 : tNow;
      const k = reduced ? 1 : 1 - Math.exp(-dt * 5);

      // No scroll-driven motion: Bo never turns away from the visitor.
      const scrollPitch = 0;

      // ---- satellites layout
      const compactNow = W < 520;
      const pos: { x: number; y: number }[] = [];
      for (let i = 0; i < SATS.length; i++) {
        const s = SATS[i];
        act[i] += ((i === activeIdx ? 1 : 0) - act[i]) * k;
        const z = Math.sin(t * 0.21 + s.phase);
        let zn = (z + 1) / 2;
        zn = zn + (1 - zn) * act[i];
        const wob = reduced ? 0 : Math.sin(t * 0.17 + s.phase) * (compactNow ? 4 : 10);
        const a = ((compactNow ? s.ca : s.angle) + wob) * DEG;
        // phones: a ring just outside the sphere (R = 0.31 W), chips spread all around Bo
        const rad = compactNow
          ? (0.31 * W + 30) * (1 - 0.05 * act[i])
          : s.r * W * (0.8 + 0.2 * zn) * (1 - 0.06 * act[i]);
        const bob = reduced ? 0 : Math.sin(t * 0.9 + s.phase) * (compactNow ? 0.006 : 0.012) * W;
        let x = Math.cos(a) * rad;
        const y = Math.sin(a) * rad * (compactNow ? 1 : 0.8) + bob;
        if (compactNow) {
          // keep chips (and the active label) inside the visible width
          const hw = 18 + 22;
          x = clamp(x, hw - W / 2, W / 2 - hw);
        }
        pos.push({ x, y });
        const el = chipRefs.current[i];
        if (el) {
          const sc = (0.86 + 0.14 * zn) * (1 + 0.07 * act[i]);
          el.style.transform = `translate3d(${(W / 2 + x).toFixed(1)}px, ${(H / 2 + y).toFixed(1)}px, 0) translate(-50%, -50%) scale(${sc.toFixed(3)})`;
          el.style.opacity = String((0.66 + 0.34 * zn).toFixed(2));
          el.style.zIndex = act[i] > 0.5 ? '4' : '3';
        }
        // bond line
        const line = lineRefs.current[i];
        const grad = gradRefs.current[i];
        if (line && grad) {
          const d = Math.hypot(x, y) || 1;
          const ux = x / d;
          const uy = y / d;
          const R = 0.31 * W;
          const x1 = W / 2 + ux * R * 0.96;
          const y1 = H / 2 + uy * R * 0.96;
          const x2 = W / 2 + x - ux * 26;
          const y2 = H / 2 + y - uy * 18;
          line.setAttribute('x1', String(x1));
          line.setAttribute('y1', String(y1));
          line.setAttribute('x2', String(x2));
          line.setAttribute('y2', String(y2));
          grad.setAttribute('x1', String(x1));
          grad.setAttribute('y1', String(y1));
          grad.setAttribute('x2', String(x2));
          grad.setAttribute('y2', String(y2));
          line.style.opacity = String(Math.max(0, act[i] - 0.05).toFixed(2));
          if (i === activeIdx && dotRef.current) {
            const p = reduced ? 0.5 : (t * 0.45) % 1;
            dotRef.current.setAttribute('cx', String(x1 + (x2 - x1) * p));
            dotRef.current.setAttribute('cy', String(y1 + (y2 - y1) * p));
            dotRef.current.style.opacity = String(act[i] * Math.sin(Math.PI * p));
          }
        }
      }

      // pill follows the active chip
      const pe = pillRef.current;
      if (pe) {
        const p = pos[activeIdx];
        const w = pe.offsetWidth;
        const py = H / 2 + p.y + (H / 2 + p.y < 64 ? 40 : -40);
        const edge = compactNow ? 26 : 4;
        const cxp = clamp(W / 2 + p.x, w / 2 + edge, W - w / 2 - edge);
        pe.style.transform = `translate3d(${cxp.toFixed(1)}px, ${py.toFixed(1)}px, 0) translate(-50%, -50%)`;
      }

      if (!scene) return;

      // ---- look target
      let ty = 0;
      let tp = 0;
      const near =
        pointer &&
        performance.now() - pointer.t < 4000 &&
        Math.hypot(pointer.x - cx, pointer.y - cy) < 1.15 * W;
      const nrm = 0.42 * W;
      if (!reduced) {
        if (near && pointer) {
          ty = clamp((pointer.x - cx) / nrm, -1, 1) * MAX_YAW;
          tp = clamp((pointer.y - cy) / nrm, -1, 1) * MAX_PITCH;
        } else {
          const p = pos[activeIdx];
          ty = clamp(p.x / nrm, -1, 1) * MAX_YAW * 0.72;
          tp = clamp(p.y / nrm, -1, 1) * MAX_PITCH * 0.72;
        }
        ty += Math.sin(t * 0.37) * 0.035;
        tp += Math.sin(t * 0.53 + 1) * 0.025;
        // damped spring with a little overshoot
        const step = Math.min(dt, 0.033);
        for (const ax of [yaw, pitch]) {
          const tgt = ax === yaw ? ty : tp;
          ax.v += (58 * (tgt - ax.x) - 9.5 * ax.v) * step;
          ax.x += ax.v * step;
        }
      }

      // ---- blink + gesture
      let blink = 0;
      let slide = 0;
      let glow = 0;
      if (!reduced) {
        if (blinkT < 0 && t > nextBlink) {
          blinkT = 0;
          doubleBlink = Math.random() < 0.25;
        }
        if (blinkT >= 0) {
          blinkT += dt;
          const d = 0.2;
          blink = Math.pow(Math.sin(clamp(blinkT / d, 0, 1) * Math.PI), 1.2);
          if (blinkT > d) {
            if (doubleBlink) {
              doubleBlink = false;
              blinkT = 0;
            } else {
              blinkT = -1;
              nextBlink = t + 2.4 + Math.random() * 3.8;
            }
          }
        }
        if (gestureT < 0 && t > nextGesture) gestureT = 0;
        if (gestureT >= 0) {
          gestureT += dt;
          const p = gestureT / 2.1;
          if (p >= 1) {
            gestureT = -1;
            nextGesture = t + 14 + Math.random() * 10;
          } else if (p < 0.34) {
            slide = 1 - Math.pow(1 - p / 0.34, 3);
          } else if (p < 0.5) {
            slide = 1;
          } else if (p < 0.72) {
            const q = (p - 0.5) / 0.22;
            slide = 1 - q * q * (3 - 2 * q) * 1.04;
          } else {
            const q = (p - 0.72) / 0.28;
            slide = -0.04 * Math.sin(q * Math.PI) * (1 - q);
          }
          glow = Math.max(glow, p > 0.62 ? Math.exp(-(p - 0.62) * 6) : 0);
        }
        eventPulse.current = Math.max(0, eventPulse.current - dt * 1.8);
        glow = Math.max(glow, eventPulse.current * 0.6);
        wiggle = 0;
      }

      // hover: Bo perks up
      hv += (hoverRef.current - hv) * (1 - Math.exp(-dt * 8));
      // hello wave: a quick tilt left and right plus a small hop, inside the clamps
      let waveYaw = 0;
      let hop = 0;
      if (!reduced) {
        if (waveReq.current !== seenWave) {
          seenWave = waveReq.current;
          waveT = 0;
        }
        if (waveT >= 0) {
          waveT += dt;
          const p = waveT / 1.3;
          if (p >= 1) waveT = -1;
          else {
            const env = Math.sin(Math.PI * Math.min(1, p * 1.15)) * (1 - p * 0.3);
            waveYaw = Math.sin(p * Math.PI * 4) * env * 11 * DEG;
            hop = Math.abs(Math.sin(p * Math.PI * 2)) * env * 0.035;
          }
        }
        blink = Math.max(blink, hv * 0.3);
        glow = Math.max(glow, hv * 0.5);
      }

      scene.render({
        time: t,
        dt,
        yaw: clamp(yaw.x + waveYaw, -MAX_YAW, MAX_YAW),
        pitch: clamp(pitch.x, -MAX_PITCH, MAX_PITCH),
        scrollPitch,
        blink,
        slide,
        glow,
        breath: reduced ? 1 : 1 + 0.012 * Math.sin(t * 1.25) + 0.05 * hv,
        driftX: reduced ? 0 : Math.sin(t * 0.43) * 0.018,
        driftY: reduced ? 0 : Math.sin(t * 0.61 + 1.3) * 0.022 + wiggle + hop,
      });
    };

    const loop = (now: number) => {
      if (!running) return;
      const dt = Math.min(0.05, (now - last) / 1000 || 0.016);
      last = now;
      time += dt;
      tick(dt, time);
      raf = requestAnimationFrame(loop);
    };
    const start = () => {
      if (reduced || running || disposed || !visible || document.hidden) return;
      running = true;
      last = performance.now();
      raf = requestAnimationFrame(loop);
    };
    const stop = () => {
      running = false;
      cancelAnimationFrame(raf);
    };

    retick.current = () => {
      if (reduced) tick(1, 0);
    };

    // Satellites also move without WebGL, so layout runs before the scene exists.
    tick(1, 0);
    start();

    const io = new IntersectionObserver(
      ([en]) => {
        visible = en.isIntersecting;
        visible ? start() : stop();
      },
      { rootMargin: '120px' },
    );
    io.observe(root);
    const onVis = () => (document.hidden ? stop() : start());
    document.addEventListener('visibilitychange', onVis);

    const ro = new ResizeObserver(() => {
      setCompact(root.clientWidth < 520);
      if (scene) {
        const w = canvas.clientWidth;
        const h = canvas.clientHeight;
        scene.resize(w, h, window.devicePixelRatio || 1);
      }
      if (reduced || !running) tick(1, time);
    });
    ro.observe(root);

    if (!lowEnd) {
      import('./orbScene')
        .then(({ createOrbScene }) => {
          if (disposed) return;
          const s = createOrbScene(canvas);
          if (!s) return;
          scene = s;
          s.resize(canvas.clientWidth, canvas.clientHeight, window.devicePixelRatio || 1);
          canvas.addEventListener('webglcontextlost', (e) => {
            e.preventDefault();
            scene = null;
            setReady(false);
          });
          tick(1, time);
          setReady(true);
        })
        .catch(() => {});
    }

    return () => {
      disposed = true;
      stop();
      io.disconnect();
      ro.disconnect();
      document.removeEventListener('visibilitychange', onVis);
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerdown', onMove);
      document.documentElement.removeEventListener('pointerleave', onLeave);
      retick.current = null;
      scene?.dispose();
      scene = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div
      ref={rootRef}
      className={`pointer-events-none relative aspect-square w-full select-none ${className ?? ''}`}
    >
      {/* ambient glow + contact shadow (light page) */}
      <div
        aria-hidden
        className="absolute left-1/2 top-1/2 h-[104%] w-[104%] -translate-x-1/2 -translate-y-1/2 rounded-full"
        style={{
          background:
            'radial-gradient(closest-side, rgba(45,116,245,0.20), rgba(34,184,216,0.07) 58%, rgba(45,116,245,0) 100%)',
        }}
      />
      <div
        aria-hidden
        className="absolute left-1/2 top-[86%] h-[7%] w-[50%] -translate-x-1/2 rounded-full"
        style={{
          background: 'radial-gradient(closest-side, rgba(10,16,48,0.30), rgba(10,16,48,0.10) 60%, rgba(10,16,48,0))',
          filter: 'blur(3px)',
        }}
      />
      <div aria-hidden className="absolute inset-0 transition-opacity duration-500" style={{ opacity: ready ? 0 : 1 }}>
        <OrbPoster className="h-full w-full" />
      </div>
      <canvas ref={canvasRef} aria-hidden className="absolute inset-0 z-[1] h-full w-full" />

      <svg aria-hidden className="absolute inset-0 z-[2] h-full w-full overflow-visible">
        <defs>
          {SATS.map((s, i) => (
            <linearGradient
              key={s.id}
              id={`bond-${s.id}`}
              gradientUnits="userSpaceOnUse"
              ref={(el) => {
                gradRefs.current[i] = el;
              }}
            >
              <stop offset="0" style={{ stopColor: 'var(--color-cyan)' }} />
              <stop offset="1" style={{ stopColor: 'var(--color-blue)' }} stopOpacity="0.9" />
            </linearGradient>
          ))}
        </defs>
        {SATS.map((s, i) => (
          <line
            key={s.id}
            ref={(el) => {
              lineRefs.current[i] = el;
            }}
            stroke={`url(#bond-${s.id})`}
            strokeWidth="1.5"
            strokeLinecap="round"
            strokeDasharray="1 5"
            opacity="0"
          />
        ))}
        <circle ref={dotRef} r="3" fill="var(--color-cyan)" opacity="0" />
      </svg>

      {/* The sphere itself is the button that opens the chat. */}
      <button
        type="button"
        aria-label="Chat with Bo"
        onClick={() => {
          dismiss();
          openBoChat();
        }}
        onPointerEnter={(e) => {
          if (e.pointerType === 'mouse') {
            hoverRef.current = 1;
            dismiss();
          }
        }}
        onPointerLeave={() => {
          hoverRef.current = 0;
        }}
        onFocus={() => {
          hoverRef.current = 1;
        }}
        onBlur={() => {
          hoverRef.current = 0;
        }}
        className="pointer-events-auto absolute left-1/2 top-1/2 z-[2] h-[58%] w-[58%] -translate-x-1/2 -translate-y-1/2 cursor-pointer touch-manipulation rounded-full outline-none [-webkit-tap-highlight-color:transparent] focus-visible:ring-4 focus-visible:ring-blue/60 focus-visible:ring-offset-2"
      />

      {hi && (
        <button
          type="button"
          role="status"
          aria-live="polite"
          onClick={() => {
            dismiss();
            openBoChat();
          }}
          className={`orb-hi pointer-events-auto absolute z-[5] cursor-pointer text-start font-sans ${
            compact ? 'left-[64%] top-[73%]' : 'right-[81%] top-[44%]'
          }`}
        >
          <span className="relative block rounded-2xl border border-line bg-white px-3.5 py-2.5 shadow-[0_12px_30px_-12px_rgb(10_16_48/0.4)]">
            <span className="block whitespace-nowrap text-[14px] font-semibold leading-tight text-ink">Hi, I’m Bo 👋</span>
            {hi.lines === 2 && (
              <span className="orb-hi-2 mt-1 block whitespace-nowrap text-[12.5px] leading-tight text-muted">
                {hi.touch ? 'Tap me to chat' : 'Click me to chat'}
              </span>
            )}
            <span
              aria-hidden
              className={`absolute size-3 rotate-45 border-line bg-white ${
                compact ? '-top-1.5 left-5 border-s border-t' : '-end-1.5 top-1/2 -translate-y-1/2 border-e border-t'
              }`}
            />
          </span>
        </button>
      )}

      {SATS.map((s, i) => {
        const active = s.id === channel;
        return (
          <button
            key={s.id}
            ref={(el) => {
              chipRefs.current[i] = el;
            }}
            type="button"
            aria-pressed={active}
            aria-label={s.label}
            onClick={() => {
              dismiss();
              onSelect?.(s.id);
            }}
            onPointerEnter={(e) => {
              if (e.pointerType === 'mouse') onSelect?.(s.id);
            }}
            className={`pointer-events-auto absolute left-0 top-0 inline-flex items-center gap-2 whitespace-nowrap rounded-full border font-sans text-[13px] font-medium leading-none outline-offset-2 transition-[background-color,color,box-shadow,border-color,padding] duration-300 ${
              compact ? 'h-9 w-9 justify-center after:absolute after:-inset-[5px] after:content-[""]' : 'h-9 px-3.5'
            } ${
              active
                ? 'border-blue/40 bg-white text-ink shadow-[0_8px_28px_-8px_rgb(45_116_245/0.55),0_0_0_4px_rgb(45_116_245/0.10)]'
                : 'border-line bg-white/85 text-muted shadow-[0_4px_14px_-6px_rgb(10_16_48/0.25)] backdrop-blur hover:text-ink'
            }`}
            style={{ transform: `translate3d(${200}px, ${200}px, 0) translate(-50%, -50%)` }}
          >
            <s.Icon size={15} strokeWidth={2} className={active ? 'text-blue' : ''} />
            {!compact && <span>{s.label}</span>}
          </button>
        );
      })}

      <div
        ref={pillRef}
        aria-live="polite"
        className="pointer-events-none absolute left-0 top-0 z-[5]"
        style={{ transform: 'translate3d(200px,200px,0) translate(-50%,-50%)' }}
      >
        {pill && !compact && (
          <span
            key={pill.key}
            className="orb-pill inline-flex items-center gap-1.5 whitespace-nowrap rounded-full bg-deep px-3 py-1.5 font-sans text-[12px] font-medium text-white shadow-[0_8px_22px_-8px_rgb(10_16_48/0.6)]"
          >
            <span className="h-1.5 w-1.5 rounded-full bg-cyan" />
            {pill.text}
            <span className="ms-1 font-mono text-[10px] font-normal uppercase tracking-wider text-white/55">Illustrative</span>
          </span>
        )}
      </div>

      <style>{`
        @keyframes orb-pill-in { from { opacity: 0; transform: translateY(6px) scale(.92); filter: blur(3px);} to { opacity: 1; transform: none; filter: none; } }
        .orb-pill { animation: orb-pill-in .45s cubic-bezier(.22,1,.36,1) both; }
        @keyframes orb-hi-in { from { opacity: 0; transform: scale(.7) translateY(6px); } 60% { transform: scale(1.05); } to { opacity: 1; transform: none; } }
        .orb-hi { transform-origin: right center; animation: orb-hi-in .5s cubic-bezier(.22,1,.36,1) both; }
        .orb-hi-2 { animation: orb-pill-in .4s cubic-bezier(.22,1,.36,1) both; }
        @media (prefers-reduced-motion: reduce) { .orb-hi, .orb-hi-2 { animation: none; } }
        @media (prefers-reduced-motion: reduce) { .orb-pill { animation: none; } }
      `}</style>
    </div>
  );
}

export { OrbPoster };

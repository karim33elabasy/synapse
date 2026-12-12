'use client';

import { useEffect, useId, useRef, useState } from 'react';
import { useInView, useReducedMotion } from 'motion/react';
import { Section, SectionHead } from './shared';
import { Reveal } from '../Reveal';

const STAGES = [
  { n: '01', t: 'Asked, never booked', d: 'The first message waits, or never gets a reply.' },
  { n: '02', t: 'Booked, never came', d: 'No reminder, no confirmation, an empty chair.' },
  { n: '03', t: 'Consulted, never started', d: 'The plan was explained once and never followed up.' },
  { n: '04', t: 'Started, never finished', d: 'Treatment stops halfway and nobody notices.' },
  { n: '05', t: 'Finished, never returned', d: 'No recall, so the next visit never happens.' },
];

/*
 * One loop, about 22 s:
 *   0 - 8 s    patients flow along one line; at each of the five gaps a few drop out and fade ("lost here")
 *   8 - 14 s   the gaps are sealed one by one with the BondX link
 *   14 - 22 s  every patient now passes through and arrives; then the loop starts again
 * Positions are written straight to the SVG from one animation frame loop, so nothing re-renders per frame.
 */
const SEAL_AT = 8;
const SEAL_STEP = 1.3;
const SPAWN_UNTIL = 13;
const LOOP = 22.5;
const SPEED = 112; // user units per second along the line
const SPAWN_EVERY = 0.7;
const POOL = 20;
const DROP_P = [0.36, 0.34, 0.32, 0.3, 0.28];

type Geo = { vertical: boolean; len: number; cross: number; line: number; centres: number[]; half: number; fall: number };

const H_GEO: Geo = { vertical: false, len: 1000, cross: 112, line: 26, centres: [100, 300, 500, 700, 900], half: 32, fall: 46 };
const V_GEO: Geo = { vertical: true, len: 720, cross: 116, line: 30, centres: [72, 216, 360, 504, 648], half: 26, fall: 34 };

const pt = (g: Geo, a: number, c = 0): [number, number] => (g.vertical ? [g.line + c, a] : [a, g.line + c]);

type Dot = { on: boolean; a: number; passed: number; fall: number; fk: number; sway: number };

function Pipe({ vertical, running, reduce }: { vertical: boolean; running: boolean; reduce: boolean }) {
  const g = vertical ? V_GEO : H_GEO;
  const uid = useId().replace(/:/g, '');
  const dotRefs = useRef<(SVGCircleElement | null)[]>([]);
  const [sealed, setSealed] = useState(reduce ? 5 : 0);
  const [lost, setLost] = useState<boolean[]>([false, false, false, false, false]);
  const sealedRef = useRef(0);

  useEffect(() => {
    if (reduce) {
      setSealed(5);
      return;
    }
    if (!running) return;
    const dots: Dot[] = Array.from({ length: POOL }, () => ({ on: false, a: 0, passed: 0, fall: -1, fk: 0, sway: 0 }));
    let lt = 0;
    let spawn = SPAWN_EVERY;
    let last = performance.now();
    let raf = 0;
    const lostSeen = [false, false, false, false, false];

    const reset = () => {
      lt = 0;
      spawn = 0.2;
      dots.forEach((d) => {
        d.on = false;
        d.fall = -1;
      });
      sealedRef.current = 0;
      setSealed(0);
      lostSeen.fill(false);
      setLost([false, false, false, false, false]);
    };

    const frame = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      lt += dt;
      if (lt >= LOOP) reset();

      const count = lt < SEAL_AT ? 0 : Math.min(5, Math.floor((lt - SEAL_AT) / SEAL_STEP) + 1);
      if (count !== sealedRef.current) {
        sealedRef.current = count;
        setSealed(count);
      }

      spawn -= dt;
      if (spawn <= 0 && lt < SPAWN_UNTIL) {
        spawn = SPAWN_EVERY;
        const d = dots.find((x) => !x.on);
        if (d) Object.assign(d, { on: true, a: 0, passed: 0, fall: -1, fk: 0, sway: (Math.random() - 0.5) * 18 });
      }

      for (let i = 0; i < dots.length; i++) {
        const d = dots[i];
        const el = dotRefs.current[i];
        if (!el) continue;
        if (!d.on) {
          el.setAttribute('opacity', '0');
          continue;
        }
        let c = 0;
        let o = 1;
        let fill = 'var(--color-ink)';
        if (d.fall >= 0) {
          d.fall += dt / 1.5;
          if (d.fall >= 1) {
            d.on = false;
            el.setAttribute('opacity', '0');
            continue;
          }
          const e = d.fall * d.fall;
          c = e * g.fall;
          o = 1 - d.fall;
          fill = 'var(--color-muted)';
        } else {
          d.a += SPEED * dt;
          for (let k = 0; k < 5; k++) {
            if (d.passed & (1 << k)) continue;
            if (d.a >= g.centres[k] - g.half) {
              d.passed |= 1 << k;
              const open = lt < SEAL_AT + k * SEAL_STEP + 0.5;
              if (open && Math.random() < DROP_P[k]) {
                d.fall = 0;
                d.fk = k;
                d.a = g.centres[k] - g.half;
                if (!lostSeen[k]) {
                  lostSeen[k] = true;
                  setLost((l) => l.map((v, j) => (j === k ? true : v)));
                }
              }
            }
          }
          if (d.a >= g.len) {
            d.on = false;
            el.setAttribute('opacity', '0');
            continue;
          }
          o = Math.min(1, d.a / 40, (g.len - d.a) / 40);
        }
        const sway = d.fall >= 0 ? d.sway * d.fall : 0;
        const [x, y] = d.fall >= 0 ? pt(g, d.a + sway, c) : pt(g, d.a, 0);
        el.setAttribute('cx', x.toFixed(1));
        el.setAttribute('cy', y.toFixed(1));
        el.setAttribute('opacity', o.toFixed(2));
        el.setAttribute('fill', fill);
      }
      raf = requestAnimationFrame(frame);
    };
    raf = requestAnimationFrame(frame);
    return () => cancelAnimationFrame(raf);
  }, [running, reduce, g]);

  const segs: [number, number][] = [];
  let from = 0;
  g.centres.forEach((c) => {
    segs.push([from, c - g.half]);
    from = c + g.half;
  });
  segs.push([from, g.len]);

  const grad = `lf-${uid}`;
  const [gx1, gy1] = pt(g, 0);
  const [gx2, gy2] = pt(g, g.len);

  return (
    <svg
      viewBox={`0 0 ${g.vertical ? g.cross : g.len} ${g.vertical ? g.len : g.cross}`}
      className={g.vertical ? 'block h-[720px] w-[116px]' : 'block h-auto w-full'}
      role="img"
      aria-label="Patients flow along one line. At five places some are lost, and each gap is then closed by a follow-up step so every patient arrives."
    >
      <defs>
        <linearGradient id={grad} gradientUnits="userSpaceOnUse" x1={gx1} y1={gy1} x2={gx2} y2={gy2}>
          <stop offset="0" stopColor="#5B45E8" />
          <stop offset="0.55" stopColor="#7557F2" />
          <stop offset="1" stopColor="#2377F8" />
        </linearGradient>
      </defs>

      {segs.map(([a, b], i) => (
        <line key={i} x1={pt(g, a)[0]} y1={pt(g, a)[1]} x2={pt(g, b)[0]} y2={pt(g, b)[1]} stroke="var(--color-line)" strokeWidth="3" strokeLinecap="round" />
      ))}

      {g.centres.map((c, k) => {
        const [x1, y1] = pt(g, c - g.half);
        const [x2, y2] = pt(g, c + g.half);
        const [mx, my] = pt(g, c);
        const closed = sealed > k;
        const [lx, ly] = g.vertical ? [g.line + 24, c + 4] : [c, g.line + g.fall + 16];
        return (
          <g key={k}>
            {/* broken ends */}
            {[
              [x1, y1],
              [x2, y2],
            ].map(([tx, ty], i) => (
              <line key={i} x1={tx - (g.vertical ? 6 : 0)} y1={ty - (g.vertical ? 0 : 6)} x2={tx + (g.vertical ? 6 : 0)} y2={ty + (g.vertical ? 0 : 6)} stroke="var(--color-muted)" strokeWidth="2" strokeLinecap="round" opacity={closed ? 0 : 0.8} style={{ transition: 'opacity .5s' }} />
            ))}
            {/* the seal: gradient bridge plus the BondX link */}
            <line x1={x1} y1={y1} x2={x2} y2={y2} stroke={`url(#${grad})`} strokeWidth="4" strokeLinecap="round" pathLength={1} style={{ strokeDasharray: 1, strokeDashoffset: closed ? 0 : 1, transition: 'stroke-dashoffset .8s cubic-bezier(.22,1,.36,1)' }} />
            <g style={{ transform: `translate(${mx}px, ${my}px) scale(${closed ? 1 : 0.4}) rotate(${g.vertical ? 90 : 0}deg)`, opacity: closed ? 1 : 0, transition: 'transform .6s cubic-bezier(.22,1,.36,1), opacity .4s' }}>
              <svg x={-22} y={-13.5} width={44} height={27} viewBox="152 292 720 440" overflow="visible">
                <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" fill="var(--color-page)" stroke="var(--color-navy)" strokeWidth="78" />
                <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" fill="none" stroke={`url(#${grad})`} strokeWidth="78" />
              </svg>
            </g>
            {/* where patients are lost */}
            <text x={lx} y={ly} textAnchor={g.vertical ? 'start' : 'middle'} fontSize="12" fill="var(--color-muted)" style={{ fontFamily: 'var(--font-mono)', letterSpacing: '0.04em', opacity: !reduce && lost[k] && !closed ? 1 : 0, transition: 'opacity .5s' }}>
              lost here
            </text>
          </g>
        );
      })}

      {/* patients */}
      {!reduce && Array.from({ length: POOL }, (_, i) => <circle key={i} ref={(el) => { dotRefs.current[i] = el; }} r="5" cx="0" cy="0" fill="var(--color-ink)" opacity="0" />)}
      {reduce &&
        [0.1, 0.27, 0.45, 0.63, 0.8, 0.94].map((f, i) => {
          const [x, y] = pt(g, g.len * f);
          return <circle key={i} cx={x} cy={y} r="5" fill="var(--color-ink)" />;
        })}
    </svg>
  );
}

export function LeakFunnel() {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { margin: '0px 0px -10% 0px' });
  const reduceHook = useReducedMotion() ?? false;
  const [mounted, setMounted] = useState(false);
  const reduce = mounted && reduceHook;
  const [vertical, setVertical] = useState(false);
  const [visible, setVisible] = useState(true);

  useEffect(() => {
    setMounted(true);
    const mq = window.matchMedia('(max-width: 1023px)');
    const on = () => setVertical(mq.matches);
    on();
    mq.addEventListener('change', on);
    const vis = () => setVisible(document.visibilityState !== 'hidden');
    document.addEventListener('visibilitychange', vis);
    return () => {
      mq.removeEventListener('change', on);
      document.removeEventListener('visibilitychange', vis);
    };
  }, []);

  const running = inView && visible;

  return (
    <Section id="problem" className="border-t border-line bg-white">
      <SectionHead
        index="01"
        eyebrow="The problem"
        title="A patient is not lost once. They are lost in five places."
        lead="Most clinics watch the first one. The other four are quiet, and each has a fix that can run on its own."
      />
      <div ref={ref} className="mt-14 lg:mt-20">
        {/* desktop: horizontal line over five cards */}
        <div className="hidden lg:block">
          {!vertical && <Pipe vertical={false} running={running} reduce={reduce} />}
          <ol className="grid grid-cols-5 gap-4">
            {STAGES.map((s) => (
              <li key={s.n} className="rounded-card border border-line bg-page p-5">
                <p className="font-mono text-[12px] text-blue">{s.n}</p>
                <h3 className="mt-2 text-balance font-display text-[19px] font-semibold leading-tight tracking-[-0.01em]">{s.t}</h3>
                <p className="mt-2 text-[14.5px] leading-relaxed text-muted">{s.d}</p>
              </li>
            ))}
          </ol>
        </div>
        {/* mobile and tablet: vertical line beside five stacked cards */}
        <div className="flex items-start gap-1 lg:hidden">
          <div className="shrink-0">{vertical && <Pipe vertical running={running} reduce={reduce} />}</div>
          <ol className="min-w-0 flex-1">
            {STAGES.map((s) => (
              <li key={s.n} className="h-[144px] py-1.5">
                <div className="flex h-full flex-col justify-center rounded-card border border-line bg-page px-3.5">
                  <p className="font-mono text-[12px] text-blue">{s.n}</p>
                  <h3 className="mt-0.5 font-display text-[16.5px] font-semibold leading-tight tracking-[-0.01em]">{s.t}</h3>
                  <p className="mt-1 text-[13.5px] leading-snug text-muted">{s.d}</p>
                </div>
              </li>
            ))}
          </ol>
        </div>
        <Reveal className="mt-12 flex items-center gap-3 border-t border-line pt-6">
          <span aria-hidden className="h-[3px] w-8 shrink-0 rounded-full bg-blue" />
          <p className="text-[15px] text-muted">BondX closes each gap with a follow-up.</p>
        </Reveal>
      </div>
    </Section>
  );
}

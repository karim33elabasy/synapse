'use client';

import { useEffect, useRef, useState } from 'react';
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

const KEEP = [4, 3, 3, 2, 2, 1]; // dots that survive each pipe segment while the gaps are open
const GAP = 34;

type Geo = { along: number; cross: number; step: number; pipe: number; first: number };

function pt(vertical: boolean, a: number, b: number): [number, number] {
  return vertical ? [b, a] : [a, b];
}

function Pipe({ vertical, phase, reduce }: { vertical: boolean; phase: 'idle' | 'leak' | 'closed'; reduce: boolean }) {
  const g: Geo = vertical ? { along: 600, cross: 72, step: 120, pipe: 18, first: 60 } : { along: 1000, cross: 150, step: 200, pipe: 40, first: 100 };
  const centres = STAGES.map((_, k) => g.first + k * g.step);
  const segs = [0, ...centres.map((c) => c + GAP)].map((s, k) => [s, k < centres.length ? centres[k] - GAP : g.along] as const);
  const closed = phase === 'closed';
  const leaking = phase === 'leak';
  const [vw, vh] = vertical ? [g.cross, g.along] : [g.along, g.cross];
  const full = `M ${pt(vertical, 0, g.pipe).join(' ')} L ${pt(vertical, g.along, g.pipe).join(' ')}`;
  const flow = vertical ? 'bx-flow-y' : 'bx-flow-x';
  const fall = vertical ? 'bx-fall-x' : 'bx-fall-y';

  return (
    <svg viewBox={`0 0 ${vw} ${vh}`} className={vertical ? "block w-[72px] overflow-visible" : "block w-full overflow-visible"} role="img" aria-label="Five places where a patient is lost, each closed by a follow-up step">
      {/* pipe segments */}
      {segs.map(([a, b], k) => (
        <line key={k} x1={pt(vertical, a, g.pipe)[0]} y1={pt(vertical, a, g.pipe)[1]} x2={pt(vertical, b, g.pipe)[0]} y2={pt(vertical, b, g.pipe)[1]} stroke="#DFE3EE" strokeWidth="2" strokeLinecap="round" />
      ))}
      {/* broken ends + bridges */}
      {centres.map((c, k) => {
        const [x1, y1] = pt(vertical, c - GAP, g.pipe);
        const [x2, y2] = pt(vertical, c + GAP, g.pipe);
        return (
          <g key={k}>
            <line x1={x1} y1={y1} x2={x2} y2={y2} stroke="#2D74F5" strokeWidth="3.5" strokeLinecap="round" pathLength={1}
              style={{ strokeDasharray: 1, strokeDashoffset: closed || reduce ? 0 : 1, transition: `stroke-dashoffset 0.7s cubic-bezier(0.22,1,0.36,1) ${k * 0.35}s` }} />
            {[ [c - GAP], [c + GAP] ].map(([p], i) => {
              const [tx, ty] = pt(vertical, p, g.pipe);
              const [ax, ay] = vertical ? [6, 0] : [0, 6];
              return <line key={i} x1={tx - ax} y1={ty - ay} x2={tx + ax} y2={ty + ay} stroke="#B5BDD2" strokeWidth="2" strokeLinecap="round" opacity={closed ? 0 : 1} style={{ transition: 'opacity 0.4s' }} />;
            })}
          </g>
        );
      })}
      {/* dots travelling each segment while the gaps are open */}
      {!reduce && phase !== 'idle' && segs.map(([a, b], k) =>
        [0, 1, 2, 3].map((j) => {
          const [cx, cy] = pt(vertical, a, g.pipe);
          const keep = j < KEEP[k];
          return (
            <circle key={`${k}-${j}`} cx={cx} cy={cy} r="4.5" fill="#0B1235" className={flow}
              style={{ ['--len' as string]: `${b - a}px`, animationDuration: '3.2s', animationDelay: `${-j * 0.8}s`, opacity: closed ? 0 : keep ? 1 : 0, transition: 'opacity 0.6s' }} />
          );
        })
      )}
      {/* dots falling out at each gap */}
      {!reduce && leaking && centres.map((c, k) =>
        [0, 1, 2].map((j) => {
          const [cx, cy] = pt(vertical, c - GAP + 4, g.pipe);
          return <circle key={`f${k}-${j}`} cx={cx} cy={cy} r="4.5" fill="#9AA3BC" className={fall}
            style={{ ['--drop' as string]: `${vertical ? 44 : 90}px`, ['--sway' as string]: `${(j - 1) * (vertical ? 8 : 14)}px`, animationDuration: '2.4s', animationDelay: `${-(j * 0.8) - k * 0.3}s` }} />;
        })
      )}
      {/* after the fix, dots pass through the whole line */}
      {!reduce && closed && [0, 1, 2, 3, 4].map((j) => (
        <circle key={`c${j}`} r="4.5" fill="#0B1235">
          <animateMotion dur="9s" begin={`${-j * 1.8}s`} repeatCount="indefinite" path={full} />
        </circle>
      ))}
      {reduce && [0.08, 0.28, 0.5, 0.72, 0.92].map((f, j) => {
        const [cx, cy] = pt(vertical, g.along * f, g.pipe);
        return <circle key={j} cx={cx} cy={cy} r="4.5" fill="#0B1235" />;
      })}
    </svg>
  );
}

export function LeakFunnel() {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, margin: '0px 0px -15% 0px' });
  const reduce = useReducedMotion() ?? false;
  const [phase, setPhase] = useState<'idle' | 'leak' | 'closed'>('idle');

  useEffect(() => {
    if (!inView) return;
    if (reduce) { setPhase('closed'); return; }
    setPhase('leak');
    const t = window.setTimeout(() => setPhase('closed'), 6500);
    return () => window.clearTimeout(t);
  }, [inView, reduce]);

  return (
    <Section id="problem" className="border-t border-line bg-white">
      <style>{`
        @keyframes bx-flow-x { from { transform: translateX(0); } to { transform: translateX(var(--len)); } }
        @keyframes bx-flow-y { from { transform: translateY(0); } to { transform: translateY(var(--len)); } }
        @keyframes bx-fall-y { 0% { transform: translate(0,0); opacity: 0.9; } 100% { transform: translate(var(--sway), var(--drop)); opacity: 0; } }
        @keyframes bx-fall-x { 0% { transform: translate(0,0); opacity: 0.9; } 100% { transform: translate(var(--drop), var(--sway)); opacity: 0; } }
        .bx-flow-x { animation: bx-flow-x linear infinite; } .bx-flow-y { animation: bx-flow-y linear infinite; }
        .bx-fall-y { animation: bx-fall-y ease-in infinite; } .bx-fall-x { animation: bx-fall-x ease-in infinite; }
      `}</style>
      <SectionHead
        index="01"
        eyebrow="The problem"
        title="A patient is not lost once. They are lost in five places."
        lead="Most clinics watch the first one. The other four are quiet, and each has a fix that can run on its own."
      />
      <div ref={ref} className="mt-16 lg:mt-20">
        {/* desktop: horizontal */}
        <div className="hidden lg:block">
          <Pipe vertical={false} phase={phase} reduce={reduce} />
          <ol className="mt-2 grid grid-cols-5">
            {STAGES.map((s) => (
              <li key={s.n} className="px-3 text-center">
                <p className="font-mono text-[12px] text-blue">{s.n}</p>
                <h3 className="mt-2 font-display text-[19px] font-semibold leading-tight tracking-[-0.01em]">{s.t}</h3>
                <p className="mx-auto mt-2 max-w-[24ch] text-[14.5px] leading-relaxed text-muted">{s.d}</p>
              </li>
            ))}
          </ol>
        </div>
        {/* mobile: vertical */}
        <div className="grid grid-cols-[72px_1fr] gap-x-4 items-start lg:hidden">
          <Pipe vertical phase={phase} reduce={reduce} />
          <ol className="grid">
            {STAGES.map((s) => (
              <li key={s.n} className="flex h-[120px] flex-col justify-center">
                <p className="font-mono text-[12px] text-blue">{s.n}</p>
                <h3 className="mt-1 font-display text-[19px] font-semibold leading-tight tracking-[-0.01em]">{s.t}</h3>
                <p className="mt-1 text-[14.5px] leading-snug text-muted">{s.d}</p>
              </li>
            ))}
          </ol>
        </div>
        <Reveal className="mt-14 flex items-center gap-3 border-t border-line pt-6">
          <span aria-hidden className="h-[3px] w-8 rounded-full bg-blue" />
          <p className="text-[15px] text-muted">The blue line is the follow-up that closes each gap. BondX runs all five.</p>
        </Reveal>
      </div>
    </Section>
  );
}

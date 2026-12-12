'use client';

import { useEffect, useId, useRef } from 'react';
import { SIM_STRINGS } from '@/content/sim-strings';
import { useLocale } from '@/lib/i18n';

export type BoState = 'idle' | 'listening' | 'thinking' | 'talking' | 'happy';

/**
 * Bo, the BondX assistant: the orb as a small pure SVG/CSS character.
 * Eyes are the two BondX links. Crisp from 24 to 72 px.
 */
export function BoAvatar({
  state = 'idle',
  size = 40,
  className,
  follow = true,
}: {
  state?: BoState;
  size?: number;
  className?: string;
  /** Eyes follow the pointer when it is near. */
  follow?: boolean;
}) {
  const id = useId().replace(/:/g, '');
  const label = SIM_STRINGS[useLocale()].orb.avatar;
  const faceRef = useRef<SVGGElement>(null);

  useEffect(() => {
    if (!follow) return;
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    if (mq.matches) return;
    const svg = faceRef.current?.ownerSVGElement;
    if (!svg) return;
    const onMove = (e: PointerEvent) => {
      const r = svg.getBoundingClientRect();
      const cx = r.left + r.width / 2;
      const cy = r.top + r.height / 2;
      const dx = e.clientX - cx;
      const dy = e.clientY - cy;
      const near = Math.hypot(dx, dy) < 320 + r.width;
      const k = 140;
      const x = near ? Math.max(-1, Math.min(1, dx / k)) * 4.5 : 0;
      const y = near ? Math.max(-1, Math.min(1, dy / k)) * 3.5 : 0;
      faceRef.current?.style.setProperty('--bx', `${x.toFixed(2)}px`);
      faceRef.current?.style.setProperty('--by', `${y.toFixed(2)}px`);
    };
    window.addEventListener('pointermove', onMove, { passive: true });
    return () => window.removeEventListener('pointermove', onMove);
  }, [follow]);

  const k = 0.094;
  const link = (cx: number) => (
    <rect x={cx - 168} y={344} width={336} height={336} rx={106} transform={`rotate(45 ${cx} 512)`} />
  );

  return (
    <svg
      viewBox="0 0 100 100"
      width={size}
      height={size}
      className={`bo bo-${state} ${className ?? ''}`}
      role="img"
      aria-label={label}
      style={{ overflow: 'visible', display: 'block', flex: 'none' }}
    >
      <defs>
        <radialGradient id={`${id}b`} cx="0.34" cy="0.26" r="0.95">
          <stop offset="0" stopColor="#2a4a98" />
          <stop offset="0.45" stopColor="var(--color-navy)" />
          <stop offset="1" stopColor="var(--color-deep)" />
        </radialGradient>
        <radialGradient id={`${id}r`} cx="0.5" cy="0.5" r="0.5">
          <stop offset="0.8" stopColor="var(--color-blue)" stopOpacity="0" />
          <stop offset="1" stopColor="#4aa8ff" stopOpacity="0.75" />
        </radialGradient>
        <radialGradient id={`${id}c`} cx="0.72" cy="0.9" r="0.5">
          <stop offset="0" stopColor="var(--color-cyan)" stopOpacity="0.5" />
          <stop offset="1" stopColor="var(--color-cyan)" stopOpacity="0" />
        </radialGradient>
        <linearGradient id={`${id}g`} gradientUnits="userSpaceOnUse" x1="0" y1="270" x2="0" y2="760">
          <stop offset="0" stopColor="#3b82ff" />
          <stop offset="0.5" stopColor="#2a8ef0" />
          <stop offset="1" stopColor="#22c3dc" />
        </linearGradient>
        <clipPath id={`${id}o`}>
          <rect x="440" y="520" width="150" height="400" />
        </clipPath>
      </defs>

      <circle className="bo-ring" cx="50" cy="50" r="44" fill="none" stroke="var(--color-blue)" strokeWidth="1.5" />

      <g className="bo-body">
        <circle cx="50" cy="50" r="44" fill={`url(#${id}b)`} />
        <circle cx="50" cy="50" r="44" fill={`url(#${id}c)`} />
        <circle cx="50" cy="50" r="44" fill={`url(#${id}r)`} />
        {/* hairline light rim: keeps the sphere's edge readable on dark sections, invisible on light ones */}
        <circle cx="50" cy="50" r="43.6" fill="none" stroke="#9cc7ff" strokeOpacity="0.35" strokeWidth="0.8" />
        <ellipse cx="34" cy="27" rx="12" ry="7" transform="rotate(-30 34 27)" fill="#fff" opacity="0.16" />

        <g ref={faceRef} className="bo-follow">
          <g className="bo-look">
            <g className="bo-eyes" transform={`translate(50 50) scale(${k}) translate(-512 -512)`} fill="none" strokeWidth="70" strokeLinejoin="round">
              <g className="bo-links">
                <g className="bo-slide-l">
                  <g className="bo-blink" stroke="#F4F8FF">
                    {link(380)}
                  </g>
                </g>
                <g className="bo-slide-r">
                  <g className="bo-blink" stroke={`url(#${id}g)`}>
                    {link(644)}
                  </g>
                </g>
                <g className="bo-blink bo-over" clipPath={`url(#${id}o)`} stroke="#F4F8FF">
                  {link(380)}
                </g>
              </g>
              <g className="bo-smile" strokeLinecap="round" strokeWidth="64">
                <path d="M250 580 Q380 350 510 580" stroke="#F4F8FF" />
                <path d="M514 580 Q644 350 774 580" stroke={`url(#${id}g)`} />
              </g>
            </g>
          </g>
        </g>
      </g>

      <style>{`
        .bo-blink,.bo-slide-l,.bo-slide-r,.bo-look{transform-box:fill-box;transform-origin:center}
        .bo-body,.bo-ring,.bo-follow{transform-box:view-box;transform-origin:50px 50px}
        .bo-body{transition:transform .4s cubic-bezier(.22,1,.36,1)}
        .bo-follow{transform:translate(var(--bx,0px),var(--by,0px));transition:transform .25s ease-out}
        .bo-smile{opacity:0;transition:opacity .2s}
        .bo-links{transition:opacity .15s}
        .bo-ring{opacity:0}
        .bo-slide-l,.bo-slide-r{transition:transform .4s cubic-bezier(.22,1,.36,1)}
        
        .bo-idle .bo-blink,.bo-listening .bo-blink,.bo-talking .bo-blink{animation:bo-blink 4.8s infinite}
        .bo-idle .bo-look{animation:bo-look 9s ease-in-out infinite}
        @keyframes bo-blink{0%,93%,100%{transform:scaleY(1)}96.5%{transform:scaleY(.08)}}
        @keyframes bo-look{0%,18%{transform:translate(0,0)}26%,44%{transform:translate(3px,-1.5px)}52%,70%{transform:translate(-3px,1px)}80%,100%{transform:translate(0,0)}}

        .bo-listening .bo-body{transform:translateY(2px) rotate(-6deg)}
        .bo-listening .bo-follow{transform:translate(var(--bx,0px),var(--by,0px)) scale(1.1)}

        .bo-thinking .bo-slide-l{animation:bo-sl 1.7s ease-in-out infinite}
        .bo-thinking .bo-slide-r{animation:bo-sr 1.7s ease-in-out infinite}
        @keyframes bo-sl{0%,100%{transform:translateX(0)}45%,60%{transform:translateX(-62px)}}
        @keyframes bo-sr{0%,100%{transform:translateX(0)}45%,60%{transform:translateX(62px)}}
        .bo-thinking .bo-over{opacity:0}
        .bo-thinking .bo-look{animation:bo-look 4s ease-in-out infinite}

        .bo-talking .bo-body{animation:bo-bounce .62s ease-in-out infinite}
        @keyframes bo-bounce{0%,100%{transform:translateY(0)}50%{transform:translateY(-2.5px)}}
        .bo-talking .bo-ring{animation:bo-pulse 1.3s ease-out infinite}
        @keyframes bo-pulse{0%{opacity:.55;transform:scale(1)}100%{opacity:0;transform:scale(1.28)}}

        .bo-happy .bo-links{opacity:0}
        .bo-happy .bo-smile{opacity:1}
        .bo-happy .bo-body{animation:bo-hop .5s cubic-bezier(.22,1,.36,1),bo-sway 5.5s ease-in-out .6s infinite}
        .bo-happy .bo-look{animation:bo-look 9s ease-in-out 1s infinite}
        @keyframes bo-sway{0%,100%{transform:translateY(0) rotate(0)}30%{transform:translateY(-1.6px) rotate(-2.5deg)}70%{transform:translateY(.6px) rotate(2.5deg)}}
        @keyframes bo-hop{0%{transform:translateY(0)}35%{transform:translateY(-4px)}100%{transform:translateY(0)}}

        @media (prefers-reduced-motion: reduce){
          .bo *{animation:none!important;transition:none!important}
          .bo-follow{transform:none}
        }
      `}</style>
    </svg>
  );
}

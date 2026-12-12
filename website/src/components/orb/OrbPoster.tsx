'use client';

import { useId } from 'react';
import { useLocale } from '@/lib/i18n';

/**
 * Static poster of the BondX orb: same sphere and face as the WebGL orb, as pure SVG.
 * Used as SSR / first-paint placeholder and as the no-WebGL fallback.
 * Square, scales to its container. The sphere fills 62% of the width (same as the 3D camera).
 */
export function OrbPoster({ className }: { className?: string }) {
  const ar = useLocale() === 'ar';
  const id = useId().replace(/:/g, '');
  const k = 0.194; // mark scale: texture spans 2.25 radii of the sphere
  return (
    <svg
      viewBox="0 0 400 400"
      className={className}
      role="img"
      aria-label={ar ? 'كرة بوندكس' : 'BondX orb'}
      xmlns="http://www.w3.org/2000/svg"
    >
      <defs>
        <radialGradient id={`${id}b`} cx="0.36" cy="0.28" r="0.95">
          <stop offset="0" stopColor="#233f86" />
          <stop offset="0.42" stopColor="var(--color-navy)" />
          <stop offset="1" stopColor="var(--color-deep)" />
        </radialGradient>
        <radialGradient id={`${id}r`} cx="0.5" cy="0.5" r="0.5">
          <stop offset="0.72" stopColor="var(--color-blue)" stopOpacity="0" />
          <stop offset="0.93" stopColor="var(--color-blue)" stopOpacity="0.38" />
          <stop offset="1" stopColor="#4aa8ff" stopOpacity="0.8" />
        </radialGradient>
        <radialGradient id={`${id}c`} cx="0.74" cy="0.86" r="0.5">
          <stop offset="0" stopColor="var(--color-cyan)" stopOpacity="0.55" />
          <stop offset="1" stopColor="var(--color-cyan)" stopOpacity="0" />
        </radialGradient>
        <radialGradient id={`${id}h`} cx="0.5" cy="0.5" r="0.5">
          <stop offset="0" stopColor="#fff" stopOpacity="0.34" />
          <stop offset="1" stopColor="#fff" stopOpacity="0" />
        </radialGradient>
        <linearGradient id={`${id}g`} gradientUnits="userSpaceOnUse" x1="0" y1="270" x2="0" y2="760">
          <stop offset="0" stopColor="#3b82ff" />
          <stop offset="0.5" stopColor="#2a8ef0" />
          <stop offset="1" stopColor="#22c3dc" />
        </linearGradient>
        <clipPath id={`${id}o`}>
          <rect x="440" y="520" width="150" height="400" />
        </clipPath>
        <clipPath id={`${id}s`}>
          <circle cx="200" cy="200" r="124" />
        </clipPath>
        <filter id={`${id}glow`} x="-30%" y="-30%" width="160%" height="160%">
          <feGaussianBlur stdDeviation="6" />
        </filter>
      </defs>
      <g clipPath={`url(#${id}s)`}>
        <circle cx="200" cy="200" r="124" fill={`url(#${id}b)`} />
        <circle cx="200" cy="200" r="124" fill={`url(#${id}c)`} />
        <circle cx="200" cy="200" r="124" fill={`url(#${id}r)`} />
        <ellipse cx="160" cy="130" rx="46" ry="30" transform="rotate(-28 160 130)" fill={`url(#${id}h)`} />
      </g>
      <g transform={`translate(200 200) scale(${k}) translate(-512 -512)`} fill="none" strokeWidth="68" strokeLinejoin="round">
        <g filter={`url(#${id}glow)`} opacity="0.35">
          <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="#6aa8ff" />
          <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" stroke="#3b82ff" />
        </g>
        <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="#F4F8FF" />
        <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" stroke={`url(#${id}g)`} />
        <g clipPath={`url(#${id}o)`}>
          <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="#F4F8FF" />
        </g>
      </g>
    </svg>
  );
}

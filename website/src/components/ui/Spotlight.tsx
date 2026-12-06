'use client';

import clsx from 'clsx';
import { motion, useMotionTemplate, useMotionValue } from 'framer-motion';
import type { MouseEvent, ReactNode } from 'react';
import { fadeUp } from './motion';

export function SpotlightCard({ children, className }: { children: ReactNode; className?: string }) {
  const x = useMotionValue(-400);
  const y = useMotionValue(-400);
  const bg = useMotionTemplate`radial-gradient(420px circle at ${x}px ${y}px, rgba(115,147,255,.10), transparent 70%)`;
  function move(e: MouseEvent<HTMLDivElement>) {
    const r = e.currentTarget.getBoundingClientRect();
    x.set(e.clientX - r.left);
    y.set(e.clientY - r.top);
  }
  return (
    <motion.div
      variants={fadeUp}
      onMouseMove={move}
      onMouseLeave={() => { x.set(-400); y.set(-400); }}
      className={clsx('group relative overflow-hidden rounded-3xl border border-line bg-ink-900/80 shadow-inner-hl transition-colors duration-300 hover:border-line-strong', className)}
    >
      <motion.div className="pointer-events-none absolute inset-0 rounded-3xl" style={{ background: bg }} />
      <div className="relative h-full">{children}</div>
    </motion.div>
  );
}

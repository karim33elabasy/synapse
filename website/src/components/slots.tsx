'use client';
import { Orb } from '@/components/orb/Orb';
import type { Channel } from '@/lib/channel';
import { AdsSim, HeroSim, InboxSim, LifecycleSim, RecallSim } from '@/components/sim';

/**
 * Placeholder slots. The supervisor swaps each export for the real component in one line.
 * Signatures:
 *   OrbSlot({ channel, className })        square, fills its parent
 *   HeroSimSlot({ channel, className })    aspect 5/4
 *   InboxSimSlot({ className })            aspect 16/10
 *   LifecycleSimSlot({ className })        aspect 16/10
 *   AdsSimSlot({ className })              aspect 16/10
 *   RecallSimSlot({ className })           aspect 16/7
 */
type Base = { className?: string };

function Skeleton({ ratio, label, className = '', round = false }: { ratio: string; label: string; className?: string; round?: boolean }) {
  return (
    <div
      role="img"
      aria-label={label}
      style={{ aspectRatio: ratio }}
      className={`w-full border border-line bg-gradient-to-br from-white to-tint ${round ? 'rounded-full' : 'rounded-card'} ${className}`}
    >
      <div className="flex h-full w-full items-center justify-center font-mono text-[11px] uppercase tracking-widest text-muted/70">{label}</div>
    </div>
  );
}

export function OrbSlot({ channel, className, onSelect }: Base & { channel: Channel; onSelect?: (c: Channel) => void }) {
  return <Orb channel={channel} className={className} onSelect={onSelect} />;
}
export function HeroSimSlot({ channel, className }: Base & { channel: Channel }) {
  return <HeroSim channel={channel} className={className} />;
}
export function InboxSimSlot({ className }: Base) {
  return <InboxSim className={className} />;
}
export function LifecycleSimSlot({ className }: Base) {
  return <LifecycleSim className={className} />;
}
export function AdsSimSlot({ className }: Base) {
  return <AdsSim className={className} />;
}
export function RecallSimSlot({ className }: Base) {
  return <RecallSim className={className} />;
}

import type { Channel } from '@/lib/channel';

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

export function OrbSlot({ channel, className }: Base & { channel: Channel }) {
  return <Skeleton ratio="1 / 1" round label={`orb · ${channel}`} className={className} />;
}
export function HeroSimSlot({ channel, className }: Base & { channel: Channel }) {
  return <Skeleton ratio="5 / 4" label={`hero sim · ${channel}`} className={className} />;
}
export function InboxSimSlot({ className }: Base) {
  return <Skeleton ratio="16 / 10" label="inbox sim" className={className} />;
}
export function LifecycleSimSlot({ className }: Base) {
  return <Skeleton ratio="16 / 10" label="lifecycle sim" className={className} />;
}
export function AdsSimSlot({ className }: Base) {
  return <Skeleton ratio="16 / 10" label="ads sim" className={className} />;
}
export function RecallSimSlot({ className }: Base) {
  return <Skeleton ratio="16 / 7" label="recall sim" className={className} />;
}

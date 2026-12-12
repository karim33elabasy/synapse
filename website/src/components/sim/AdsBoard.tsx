'use client';

import { motion } from 'framer-motion';
import { useSimStrings } from './engine';
import { CountUp, EASE } from './parts';

/** Illustrative data only. Names are kept for reference; the visible names come from content/sim-strings.ts. */
export const ADS = [
  { name: 'Whitening offer', kind: 'Instagram ad', spend: 480, convs: 74, bookings: 9, collected: 1150 },
  { name: 'Free check-up', kind: 'Facebook ad', spend: 390, convs: 58, bookings: 7, collected: 820 },
  { name: 'Implant consultation', kind: 'Instagram ad', spend: 520, convs: 21, bookings: 8, collected: 6400 },
] as const;

const COLS = [
  { key: 'spend', prefix: '$', tone: 'muted' },
  { key: 'convs', prefix: '', tone: 'blue' },
  { key: 'bookings', prefix: '', tone: 'blue' },
  { key: 'collected', prefix: '$', tone: 'ok' },
] as const;

const MAX = {
  spend: Math.max(...ADS.map((a) => a.spend)),
  convs: Math.max(...ADS.map((a) => a.convs)),
  bookings: Math.max(...ADS.map((a) => a.bookings)),
  collected: Math.max(...ADS.map((a) => a.collected)),
};

/** step 0..4: 0 spend, 1 conversations, 2 bookings, 3 collected, 4 the point. */
export function AdsBoard({ step, compact }: { step: number; compact?: boolean }) {
  const t = useSimStrings().ads;
  return (
    <div className={`bxs-ads${compact ? ' is-compact' : ''}`}>
      <div className="bxs-ads-head">
        <span className="bxs-ads-name">{t.adCol}</span>
        {COLS.map((c) => (
          <span key={c.key} className={c.key === 'collected' ? 'is-key' : ''}>
            {t.cols[c.key]}
          </span>
        ))}
      </div>
      {ADS.map((ad, i) => {
        const win = i === 2;
        const hi = win && step >= 4;
        return (
          <div key={ad.name} className={`bxs-ad${hi ? ' is-win' : ''}${step >= 4 && !win ? ' is-dim' : ''}`}>
            <div className="bxs-ad-id">
              <b>{t.items[i].name}</b>
              <span>{t.items[i].kind}</span>
            </div>
            {COLS.map((c, ci) => {
              const on = step >= ci;
              const v = ad[c.key];
              return (
                <div key={c.key} className={`bxs-cell is-${c.key}`}>
                  <span className="bxs-cell-label">{t.cols[c.key]}</span>
                  <b className={`bxs-num${c.key === 'collected' ? ' is-money' : ''}`}>
                    {on ? <CountUp to={v} active={on} prefix={c.prefix} duration={0.8} /> : <span className="bxs-dash">{'–'}</span>}
                  </b>
                  <i className="bxs-meter">
                    <motion.u
                      className={`is-${c.tone}`}
                      initial={false}
                      animate={{ scaleX: on ? v / MAX[c.key] : 0 }}
                      transition={{ duration: 0.8, ease: EASE }}
                    />
                  </i>
                </div>
              );
            })}
            {hi && (
              <motion.span
                className="bxs-ad-flag"
                initial={{ opacity: 0, y: 6 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.5, ease: EASE }}
              >
                {t.flag}
              </motion.span>
            )}
          </div>
        );
      })}
    </div>
  );
}

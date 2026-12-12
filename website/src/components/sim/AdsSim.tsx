'use client';

import { SimFrame, useSimStrings, useSimTimeline } from './engine';
import { Mixed } from './parts';
import { AdsBoard } from './AdsBoard';

const T = [1000, 1200, 1200, 1400, 4800] as const;

export function AdsSim({ className }: { className?: string }) {
  const { ref, step } = useSimTimeline(T);
  const s = useSimStrings();
  const t = s.ads;
  return (
    <SimFrame title={s.frame.titles.ads} active="ads" className={className} label={t.label}>
      <div className="bxs-adsim" ref={ref}>
        <div className="bxs-adsim-head">
          <b>{t.title}</b>
          <span>
            <Mixed>{t.range}</Mixed>
          </span>
        </div>
        <AdsBoard step={step} />
        <p className="bxs-foot">{t.foot}</p>
      </div>
    </SimFrame>
  );
}

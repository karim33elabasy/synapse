'use client';

import { SimFrame, useSimTimeline } from './engine';
import { AdsBoard } from './AdsBoard';

const T = [1000, 1200, 1200, 1400, 4800] as const;

export function AdsSim({ className }: { className?: string }) {
  const { ref, step } = useSimTimeline(T);
  return (
    <SimFrame title="Ads" active="ads" className={className} label="Simulation of ad to collected revenue: three ads compared by spend, conversations, bookings and collected revenue. The ad with the fewest conversations collected the most. Illustrative data.">
      <div className="bxs-adsim" ref={ref}>
        <div className="bxs-adsim-head">
          <b>From ad to collected revenue</b>
          <span>Last 30 days · 3 ads</span>
        </div>
        <AdsBoard step={step} />
        <p className="bxs-foot">Collected is the money received from the people each ad brought in, followed from first message to paid invoice.</p>
      </div>
    </SimFrame>
  );
}

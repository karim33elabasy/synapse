'use client';

import { motion } from 'framer-motion';
import { SimFrame, useSimStrings, useSimTimeline } from './engine';
import { Bubble, Check, EASE, Mixed } from './parts';

/* steps: 0 visit, 1 week, 2 two weeks sent, 3 two weeks booked, 4 month, 5 three months, 6 six months */
const T = [1300, 1300, 1600, 1900, 1300, 1300, 4600] as const;

/** The six timeline points and their messages are sample copy in content/sim-strings.ts (recall.points). */

/** Which point is current for a given step. */
const POINT_OF_STEP = [0, 1, 2, 2, 3, 4, 5] as const;

export function RecallSim({ className }: { className?: string }) {
  const { ref, step, reduced } = useSimTimeline(T);
  const cur = reduced ? 2 : POINT_OF_STEP[step];
  const shown = reduced ? 5 : cur;
  const booked = reduced || step >= 3;
  const s = useSimStrings();
  const t = s.recall;
  const POINTS = t.points;
  return (
    <SimFrame title={s.frame.titles.followup} active="people" className={className} label={t.label}>
      <div className="bxs-recall" ref={ref}>
        <div className="bxs-recall-head">
          <div>
            <b>{t.name}</b>
            <span>{t.plan}</span>
          </div>
          <em>{t.sentBy}</em>
        </div>

        <div className="bxs-tl" aria-hidden="true">
          <div className="bxs-tl-line">
            <motion.i initial={false} animate={{ scaleX: shown / (POINTS.length - 1) }} transition={{ duration: 0.7, ease: EASE }} />
          </div>
          {POINTS.map((p, i) => (
            <div key={i} className={`bxs-tl-pt${i <= shown ? ' is-done' : ''}${i === cur ? ' is-cur' : ''}${i === 2 ? ' is-key' : ''}`}>
              <i>{i < shown || (i === 2 && booked && i <= shown) ? <Check size={11} /> : null}</i>
              <span className="bxs-tl-long">
                <Mixed>{p.long}</Mixed>
              </span>
              <span className="bxs-tl-short">
                <Mixed>{p.short}</Mixed>
              </span>
              {i === 2 && i <= shown && (
                <u>
                  <Mixed>{t.chip}</Mixed>
                </u>
              )}
            </div>
          ))}
        </div>

        <div className="bxs-msg-grid">
          {POINTS.map((p, i) => {
            const on = i <= shown;
            const isKey = i === 2;
            return (
              <motion.div
                key={i}
                className={`bxs-recall-card${isKey ? ' is-key' : ''}${i === cur ? ' is-cur' : ''}${on ? '' : ' is-off'}`}
                initial={false}
                animate={{ opacity: on ? 1 : 0, y: on ? 0 : 14 }}
                transition={{ duration: 0.55, ease: EASE }}
              >
                <div className="bxs-recall-when">
                  <span>
                    <Mixed>{p.long}</Mixed>
                  </span>
                  <em>{t.sent}</em>
                </div>
                {on && (
                  <Bubble side="out" signed={s.frame.signature}>
                    {p.msg}
                  </Bubble>
                )}
                {isKey && (
                  <div className="bxs-recall-result">
                    {booked ? (
                      <motion.span className="bxs-booked" initial={reduced ? false : { opacity: 0, scale: 0.9 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 0.5, ease: EASE }}>
                        <Check size={13} /> {t.booked}
                      </motion.span>
                    ) : (
                      <span className="bxs-wait">{t.waiting}</span>
                    )}
                  </div>
                )}
              </motion.div>
            );
          })}
        </div>
      </div>
    </SimFrame>
  );
}

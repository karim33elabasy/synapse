'use client';

import { motion } from 'framer-motion';
import { SimFrame, useSimTimeline } from './engine';
import { Bubble, Check, EASE } from './parts';

/* steps: 0 visit, 1 week, 2 two weeks sent, 3 two weeks booked, 4 month, 5 three months, 6 six months */
const T = [1300, 1300, 1600, 1900, 1300, 1300, 4600] as const;

const POINTS = [
  { long: 'Visit day', short: 'Visit', msg: 'Thank you for visiting Smile Studio today. Your notes are in your file. Reply here if you have any question.' },
  { long: '1 week', short: '1 wk', msg: 'How are you doing since your visit? Reply here and our team will get back to you.' },
  { long: '2 weeks', short: '2 wk', msg: 'Hi Sara, it is time to plan your crown after the root canal. Would Thursday 5:00 PM suit you?' },
  { long: '1 month', short: '1 mo', msg: 'It has been a month since your visit. If you would like a check, tell us a day that suits you.' },
  { long: '3 months', short: '3 mo', msg: 'Your cleaning is due. Two times are open this week: Tuesday 10:00 AM or Wednesday 4:30 PM.' },
  { long: '6 months', short: '6 mo', msg: 'It has been six months. Shall we book your next check-up?' },
] as const;

/** Which point is current for a given step. */
const POINT_OF_STEP = [0, 1, 2, 2, 3, 4, 5] as const;

export function RecallSim({ className }: { className?: string }) {
  const { ref, step, reduced } = useSimTimeline(T);
  const cur = reduced ? 2 : POINT_OF_STEP[step];
  const shown = reduced ? 5 : cur;
  const booked = reduced || step >= 3;
  return (
    <SimFrame title="Follow-up" active="people" className={className} label="Simulation of automatic follow-up by treatment: a timeline from visit day to six months, each point sends a message signed by the clinic. After a root canal the two-week point sends the crown reminder and ends in Booked. Illustrative data.">
      <div className="bxs-recall" ref={ref}>
        <div className="bxs-recall-head">
          <div>
            <b>Sara</b>
            <span>Root canal · follow-up plan</span>
          </div>
          <em>Sent by the clinic, not by BondX</em>
        </div>

        <div className="bxs-tl" aria-hidden="true">
          <div className="bxs-tl-line">
            <motion.i initial={false} animate={{ scaleX: shown / (POINTS.length - 1) }} transition={{ duration: 0.7, ease: EASE }} />
          </div>
          {POINTS.map((p, i) => (
            <div key={p.long} className={`bxs-tl-pt${i <= shown ? ' is-done' : ''}${i === cur ? ' is-cur' : ''}${i === 2 ? ' is-key' : ''}`}>
              <i>{i < shown || (i === 2 && booked && i <= shown) ? <Check size={11} /> : null}</i>
              <span className="bxs-tl-long">{p.long}</span>
              <span className="bxs-tl-short">{p.short}</span>
              {i === 2 && i <= shown && <u>Root canal · day 14</u>}
            </div>
          ))}
        </div>

        <div className="bxs-msg-grid">
          {POINTS.map((p, i) => {
            const on = i <= shown;
            const isKey = i === 2;
            return (
              <motion.div
                key={p.long}
                className={`bxs-recall-card${isKey ? ' is-key' : ''}${i === cur ? ' is-cur' : ''}${on ? '' : ' is-off'}`}
                initial={false}
                animate={{ opacity: on ? 1 : 0, y: on ? 0 : 14 }}
                transition={{ duration: 0.55, ease: EASE }}
              >
                <div className="bxs-recall-when">
                  <span>{p.long}</span>
                  <em>Message sent</em>
                </div>
                {on && (
                  <Bubble side="out" signed="Smile Studio">
                    {p.msg}
                  </Bubble>
                )}
                {isKey && (
                  <div className="bxs-recall-result">
                    {booked ? (
                      <motion.span className="bxs-booked" initial={reduced ? false : { opacity: 0, scale: 0.9 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 0.5, ease: EASE }}>
                        <Check size={13} /> Booked
                      </motion.span>
                    ) : (
                      <span className="bxs-wait">Waiting for a reply</span>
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

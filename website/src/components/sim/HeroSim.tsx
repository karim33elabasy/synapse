'use client';

import { AnimatePresence, motion } from 'framer-motion';
import { BellRing, CalendarCheck, Globe, Send } from 'lucide-react';
import { SimFrame, useSimTimeline, type SideKey } from './engine';
import { AdsBoard } from './AdsBoard';
import { Avatar, Bubble, ChannelTag, Check, Cursor, EASE, Typing } from './parts';

export type HeroChannel = 'whatsapp' | 'instagram' | 'ads' | 'website' | 'followup';

const META: Record<HeroChannel, { title: string; active: SideKey; label: string }> = {
  whatsapp: { title: 'Inbox', active: 'inbox', label: 'A patient asks for a cleaning on WhatsApp, the assistant offers two times, the patient picks one and the appointment appears in the day schedule.' },
  instagram: { title: 'Inbox', active: 'inbox', label: 'A comment on a clinic Instagram post becomes a private conversation in the same inbox, tagged Instagram.' },
  ads: { title: 'Ads', active: 'ads', label: 'Three ads compared by spend, conversations, bookings and collected revenue. The ad with fewer conversations collected the most.' },
  website: { title: 'Appointments', active: 'calendar', label: 'A booking request arrives from the clinic website, reception confirms it and a WhatsApp confirmation is ready to send.' },
  followup: { title: 'Follow-up', active: 'people', label: 'A root canal timeline reaches day 14, the crown reminder is sent and the patient is booked.' },
};

/* ---------------------------- WhatsApp ----------------------------- */
const T_WA = [450, 600, 700, 650, 0] as const;

function SceneWhatsApp() {
  const { ref, step } = useSimTimeline(T_WA, { loop: false });
  return (
    <div className="bxs-scene bxs-s-wa" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <Avatar name="Mona" tone="grad" />
          <b>Mona</b>
          <ChannelTag ch="WhatsApp" />
        </div>
        <div className="bxs-msgs">
          <Bubble side="in" meta="Tue 9:12 AM">Hi, can I book a cleaning this week?</Bubble>
          <AnimatePresence initial={false}>{step === 1 && <Typing key="t" />}</AnimatePresence>
          {step >= 2 && (
            <Bubble side="out" badge meta="Tue 9:12 AM">
              Yes. I have Tuesday 4:30 PM or Wednesday 11:00 AM.
            </Bubble>
          )}
          {step >= 3 && <Bubble side="in" meta="Tue 9:13 AM">Tuesday works.</Bubble>}
        </div>
      </div>
      <div className="bxs-panel bxs-sched-mini">
        <div className="bxs-panel-head">
          <b>Tuesday</b>
          <span className="bxs-muted">Dr. Lina</span>
        </div>
        {[
          { t: '3:00 PM', who: 'Hana', what: 'Check-up' },
          { t: '4:30 PM', who: '', what: '' },
          { t: '5:30 PM', who: 'Rami', what: 'Filling' },
        ].map((s) => (
          <div className="bxs-slot" key={s.t}>
            <time>{s.t}</time>
            <div className="bxs-slot-cell">
              {s.who && (
                <span className="bxs-appt">
                  <b>{s.who}</b> {s.what}
                </span>
              )}
              {s.t === '4:30 PM' && (
                <AnimatePresence>
                  {step >= 4 && (
                    <motion.span className="bxs-appt is-new" initial={{ opacity: 0, scale: 0.92, x: -12 }} animate={{ opacity: 1, scale: 1, x: 0 }} transition={{ duration: 0.5, ease: EASE }}>
                      <b>Mona</b> Cleaning
                    </motion.span>
                  )}
                </AnimatePresence>
              )}
            </div>
          </div>
        ))}
        <div className="bxs-note">
          <CalendarCheck size={14} strokeWidth={1.75} /> {step >= 4 ? 'Added by the assistant' : 'Waiting for the patient'}
        </div>
      </div>
    </div>
  );
}

/* ---------------------------- Instagram ---------------------------- */
const T_IG = [500, 650, 650, 0] as const;
const ROWS = [
  { name: 'Youssef', ch: 'Messenger' as const, text: 'Is the clinic open on Friday?', time: '10:41 PM' },
  { name: 'Hala', ch: 'Instagram' as const, text: 'Thank you, see you on Sunday', time: '9:12 PM' },
  { name: 'Omar', ch: 'WhatsApp' as const, text: 'Booked: check-up, Thursday 5:00 PM', time: '6:30 PM' },
];

function SceneInstagram() {
  const { ref, step } = useSimTimeline(T_IG, { loop: false });
  return (
    <div className="bxs-scene bxs-s-ig" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <b>Post</b>
          <span className="bxs-muted">Smile Studio (sample)</span>
        </div>
        <div className="bxs-post">
          <div className="bxs-post-img" aria-hidden="true">
            <span>Teeth whitening</span>
            <small>This month</small>
          </div>
          <div className="bxs-comment">
            <Avatar name="Nour" size={24} />
            <div>
              <b>nour.sample</b>
              <span>How much is whitening?</span>
            </div>
          </div>
          <AnimatePresence>
            {step >= 1 && (
              <motion.div className="bxs-tx" initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.45, ease: EASE }}>
                <Send size={13} strokeWidth={1.75} /> Private reply sent
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <b>Conversations</b>
          <span className="bxs-muted">One inbox</span>
        </div>
        <div className="bxs-list is-plain">
          <AnimatePresence initial={false}>
            {step >= 2 && (
              <motion.div key="new" className="bxs-row is-on is-new" initial={{ opacity: 0, height: 0, y: -10 }} animate={{ opacity: 1, height: 'auto', y: 0 }} transition={{ duration: 0.55, ease: EASE }}>
                <Avatar name="Nour" tone="grad" />
                <div className="bxs-row-main">
                  <div className="bxs-row-top">
                    <b>Nour</b>
                    <span>Now</span>
                  </div>
                  <div className="bxs-row-text">Thanks for asking about whitening. Here is how it works.</div>
                  <ChannelTag ch="Instagram" />
                </div>
              </motion.div>
            )}
          </AnimatePresence>
          {ROWS.map((c) => (
            <div key={c.name} className="bxs-row">
              <Avatar name={c.name} />
              <div className="bxs-row-main">
                <div className="bxs-row-top">
                  <b>{c.name}</b>
                  <span>{c.time}</span>
                </div>
                <div className="bxs-row-text">{c.text}</div>
                <ChannelTag ch={c.ch} />
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

/* ------------------------------- Ads -------------------------------- */
const T_ADS = [350, 450, 450, 550, 0] as const;
function SceneAds() {
  const { ref, step } = useSimTimeline(T_ADS, { loop: false });
  return (
    <div className="bxs-scene bxs-s-ads" ref={ref}>
      <div className="bxs-adsim-head">
        <b>From ad to collected revenue</b>
        <span>Last 30 days</span>
      </div>
      <AdsBoard step={step} compact />
    </div>
  );
}

/* ------------------------------ Website ----------------------------- */
const T_WEB = [500, 700, 700, 0] as const;
function SceneWebsite() {
  const { ref, step } = useSimTimeline(T_WEB, { loop: false });
  const confirmed = step >= 2;
  return (
    <div className="bxs-scene bxs-s-web" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <Globe size={14} strokeWidth={1.75} />
          <b>Request from the website</b>
          <ChannelTag ch="Website" />
        </div>
        <div className="bxs-req">
          <div className="bxs-req-row">
            <Avatar name="Omar" tone="grad" size={32} />
            <div>
              <b>Omar</b>
              <span>Check-up · Thursday 5:00 PM</span>
            </div>
            <em className={`bxs-status${confirmed ? ' is-done' : ''}`}>{confirmed ? 'Confirmed' : 'New request'}</em>
          </div>
          <span className="bxs-btn-wrap">
            <span className={`bxs-btn is-primary${confirmed ? ' is-done' : ''}`}>
              {confirmed ? (
                <>
                  <Check size={13} /> Confirmed by reception
                </>
              ) : (
                'Confirm appointment'
              )}
            </span>
            <Cursor show={step === 1} tap />
          </span>
        </div>
      </div>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <BellRing size={14} strokeWidth={1.75} />
          <b>WhatsApp confirmation</b>
          <ChannelTag ch="WhatsApp" />
        </div>
        <div className="bxs-msgs">
          <AnimatePresence>
            {confirmed ? (
              <Bubble side="out" signed="Smile Studio">
                Hi Omar, your check-up is confirmed for Thursday at 5:00 PM. Reply here if you need to change it.
              </Bubble>
            ) : (
              <motion.div key="idle" className="bxs-idle" exit={{ opacity: 0 }}>
                Confirmation will be prepared here.
              </motion.div>
            )}
          </AnimatePresence>
          {confirmed && (
            <motion.div className="bxs-ready" initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.45, ease: EASE, delay: 0.25 }}>
              <span>Ready to send</span>
              <span className="bxs-btn is-primary">
                <Send size={13} strokeWidth={1.75} /> Send
              </span>
            </motion.div>
          )}
        </div>
      </div>
    </div>
  );
}

/* ----------------------------- Follow-up ---------------------------- */
const T_FU = [450, 550, 650, 700, 0] as const;
const FU_POINTS = ['Visit', '1 week', '2 weeks', '1 month', '3 months', '6 months'];
function SceneFollowup() {
  const { ref, step } = useSimTimeline(T_FU, { loop: false });
  return (
    <div className="bxs-scene bxs-s-fu" ref={ref}>
      <div className="bxs-panel bxs-fu-tl">
        <div className="bxs-panel-head">
          <b>Sara</b>
          <span className="bxs-muted">Root canal · follow-up plan</span>
        </div>
        <div className="bxs-tl is-mini" aria-hidden="true">
          <div className="bxs-tl-line">
            <motion.i initial={false} animate={{ scaleX: step >= 1 ? 0.4 : 0.2 }} transition={{ duration: 0.6, ease: EASE }} />
          </div>
          {FU_POINTS.map((p, i) => (
            <div key={p} className={`bxs-tl-pt${i <= (step >= 1 ? 2 : 1) ? ' is-done' : ''}${i === 2 && step >= 1 ? ' is-cur is-key' : ''}`}>
              <i>{i < 2 || (i === 2 && step >= 4) ? <Check size={11} /> : null}</i>
              <span className="bxs-tl-long">{p}</span>
              <span className="bxs-tl-short">{p.replace('week', 'wk').replace('month', 'mo')}</span>
            </div>
          ))}
        </div>
        <AnimatePresence>
          {step >= 1 && (
            <motion.div className="bxs-chip-key" initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.4, ease: EASE }}>
              Root canal · day 14
            </motion.div>
          )}
        </AnimatePresence>
      </div>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <Avatar name="Sara" tone="grad" />
          <b>Sara</b>
          <ChannelTag ch="WhatsApp" />
        </div>
        <div className="bxs-msgs">
          {step >= 2 && (
            <Bubble side="out" signed="Smile Studio">
              Hi Sara, it is time to plan your crown after the root canal. Would Thursday 5:00 PM suit you?
            </Bubble>
          )}
          {step >= 3 && <Bubble side="in">Yes, Thursday works.</Bubble>}
          {step >= 4 && (
            <motion.span className="bxs-booked" initial={{ opacity: 0, scale: 0.9 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 0.45, ease: EASE }}>
              <Check size={13} /> Booked · Thursday 5:00 PM
            </motion.span>
          )}
        </div>
      </div>
    </div>
  );
}

const SCENES: Record<HeroChannel, () => JSX.Element> = {
  whatsapp: SceneWhatsApp,
  instagram: SceneInstagram,
  ads: SceneAds,
  website: SceneWebsite,
  followup: SceneFollowup,
};

export function HeroSim({ channel, className }: { channel: HeroChannel; className?: string }) {
  const m = META[channel];
  const Scene = SCENES[channel];
  return (
    <SimFrame title={m.title} active={m.active} className={`is-hero ${className ?? ''}`} label={`BondX product simulation. ${m.label} Illustrative data.`}>
      <AnimatePresence mode="wait" initial={false}>
        <motion.div
          key={channel}
          className="bxs-scene-wrap"
          initial={{ opacity: 0, y: 10, filter: 'blur(4px)' }}
          animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
          exit={{ opacity: 0, y: -6, filter: 'blur(3px)' }}
          transition={{ duration: 0.32, ease: EASE }}
        >
          <Scene />
        </motion.div>
      </AnimatePresence>
    </SimFrame>
  );
}

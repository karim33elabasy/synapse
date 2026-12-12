'use client';

import { AnimatePresence, motion } from 'framer-motion';
import { BellRing, CalendarCheck, Globe, Send } from 'lucide-react';
import { SimFrame, useSimStrings, useSimTimeline, type SideKey } from './engine';
import { AdsBoard } from './AdsBoard';
import { Avatar, Bubble, ChannelTag, Check, Cursor, EASE, Mixed, Typing, useDir } from './parts';

export type HeroChannel = 'whatsapp' | 'instagram' | 'ads' | 'website' | 'followup';

/** Title key and sidebar item per channel; titles and descriptions are in content/sim-strings.ts. */
const META: Record<HeroChannel, { title: 'inbox' | 'ads' | 'appointments' | 'followup'; active: SideKey }> = {
  whatsapp: { title: 'inbox', active: 'inbox' },
  instagram: { title: 'inbox', active: 'inbox' },
  ads: { title: 'ads', active: 'ads' },
  website: { title: 'appointments', active: 'calendar' },
  followup: { title: 'followup', active: 'people' },
};

/* Every hero scene is one compact panel so the window keeps one fixed size for all channels. */

/* ---------------------------- WhatsApp ----------------------------- */
const T_WA = [450, 600, 700, 650, 0] as const;

function SceneWhatsApp() {
  const { ref, step } = useSimTimeline(T_WA, { loop: false });
  const t = useSimStrings().hero.wa;
  return (
    <div className="bxs-scene" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <Avatar name={t.name} tone="grad" />
          <b>{t.name}</b>
          <ChannelTag ch="WhatsApp" />
        </div>
        <div className="bxs-msgs">
          <Bubble side="in">{t.ask}</Bubble>
          <AnimatePresence initial={false}>{step === 1 && <Typing key="t" />}</AnimatePresence>
          {step >= 2 && (
            <Bubble side="out" badge>
              {t.offer}
            </Bubble>
          )}
          {step >= 3 && <Bubble side="in">{t.pick}</Bubble>}
          {step >= 4 && (
            <motion.span className="bxs-booked" initial={{ opacity: 0, scale: 0.9 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 0.45, ease: EASE }}>
              <CalendarCheck size={13} strokeWidth={1.75} /> <Mixed>{t.booked}</Mixed>
            </motion.span>
          )}
        </div>
      </div>
    </div>
  );
}

/* ---------------------------- Instagram ---------------------------- */
const T_IG = [500, 650, 650, 0] as const;

function SceneInstagram() {
  const { ref, step } = useSimTimeline(T_IG, { loop: false });
  const t = useSimStrings().hero.ig;
  const d = useDir();
  return (
    <div className="bxs-scene" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <b>{t.title}</b>
          <span className="bxs-muted">{t.sub}</span>
        </div>
        <div className="bxs-list is-plain">
          <div className="bxs-comment">
            <Avatar name={t.commenter} size={24} />
            <div>
              <b>
                <bdi dir="ltr">{t.handle}</bdi>
              </b>
              <span>{t.comment}</span>
            </div>
            <AnimatePresence>
              {step >= 1 && (
                <motion.span className="bxs-tx" initial={{ opacity: 0, x: 6 * d }} animate={{ opacity: 1, x: 0 }} transition={{ duration: 0.45, ease: EASE }}>
                  <Send size={12} strokeWidth={1.75} className="bxs-flip" /> {t.privateReply}
                </motion.span>
              )}
            </AnimatePresence>
          </div>
          <AnimatePresence initial={false}>
            {step >= 2 && (
              <motion.div key="new" className="bxs-row is-on is-new" initial={{ opacity: 0, height: 0, y: -10 }} animate={{ opacity: 1, height: 'auto', y: 0 }} transition={{ duration: 0.55, ease: EASE }}>
                <Avatar name={t.commenter} tone="grad" />
                <div className="bxs-row-main">
                  <div className="bxs-row-top">
                    <b>{t.commenter}</b>
                    <span>{t.now}</span>
                  </div>
                  <div className="bxs-row-text">{t.reply}</div>
                  <ChannelTag ch="Instagram" />
                </div>
              </motion.div>
            )}
          </AnimatePresence>
          <div className="bxs-row">
            <Avatar name={t.other.name} />
            <div className="bxs-row-main">
              <div className="bxs-row-top">
                <b>{t.other.name}</b>
                <span>{t.other.time}</span>
              </div>
              <div className="bxs-row-text">{t.other.text}</div>
              <ChannelTag ch="Messenger" />
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

/* ------------------------------- Ads -------------------------------- */
const T_ADS = [350, 450, 450, 550, 0] as const;
function SceneAds() {
  const { ref, step } = useSimTimeline(T_ADS, { loop: false });
  const s = useSimStrings();
  return (
    <div className="bxs-scene bxs-s-ads" ref={ref}>
      <div className="bxs-adsim-head">
        <b>{s.hero.ads.title}</b>
        <span>
          <Mixed>{step >= 4 ? s.ads.flag : s.hero.ads.range}</Mixed>
        </span>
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
  const s = useSimStrings();
  const t = s.hero.web;
  return (
    <div className="bxs-scene" ref={ref}>
      <div className="bxs-panel">
        <div className="bxs-panel-head">
          <Globe size={14} strokeWidth={1.75} />
          <b>{t.title}</b>
          <ChannelTag ch="Website" />
        </div>
        <div className="bxs-req">
          <div className="bxs-req-row">
            <Avatar name={t.name} tone="grad" size={32} />
            <div>
              <b>{t.name}</b>
              <span>
                <Mixed>{t.what}</Mixed>
              </span>
            </div>
            <span className="bxs-btn-wrap">
              <span className={`bxs-btn is-primary${confirmed ? ' is-done' : ''}`}>
                {confirmed ? (
                  <>
                    <Check size={13} /> {t.confirmed}
                  </>
                ) : (
                  t.confirm
                )}
              </span>
              <Cursor show={step === 1} tap />
            </span>
          </div>
          <div className="bxs-req-wa">
            <div className="bxs-req-wa-head">
              <BellRing size={13} strokeWidth={1.75} />
              <b>{t.waTitle}</b>
            </div>
            <AnimatePresence>
              {confirmed ? (
                <motion.div key="msg" initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.45, ease: EASE }}>
                  <Bubble side="out" signed={s.frame.signature}>
                    {t.msg}
                  </Bubble>
                </motion.div>
              ) : (
                <motion.div key="idle" className="bxs-idle" exit={{ opacity: 0 }}>
                  {t.idle}
                </motion.div>
              )}
            </AnimatePresence>
          </div>
        </div>
      </div>
    </div>
  );
}

/* ----------------------------- Follow-up ---------------------------- */
const T_FU = [450, 550, 650, 700, 0] as const;
function SceneFollowup() {
  const { ref, step } = useSimTimeline(T_FU, { loop: false });
  const s = useSimStrings();
  const t = s.hero.fu;
  return (
    <div className="bxs-scene" ref={ref}>
      <div className="bxs-panel bxs-fu-tl">
        <div className="bxs-panel-head">
          <b>{t.name}</b>
          <span className="bxs-muted">{t.plan}</span>
        </div>
        <div className="bxs-tl is-mini" aria-hidden="true">
          <div className="bxs-tl-line">
            <motion.i initial={false} animate={{ scaleX: step >= 1 ? 0.4 : 0.2 }} transition={{ duration: 0.6, ease: EASE }} />
          </div>
          {t.points.map((p, i) => (
            <div key={i} className={`bxs-tl-pt${i <= (step >= 1 ? 2 : 1) ? ' is-done' : ''}${i === 2 && step >= 1 ? ' is-cur is-key' : ''}`}>
              <i>{i < 2 || (i === 2 && step >= 4) ? <Check size={11} /> : null}</i>
              <span className="bxs-tl-long">
                <Mixed>{p.long}</Mixed>
              </span>
              <span className="bxs-tl-short">
                <Mixed>{p.short}</Mixed>
              </span>
            </div>
          ))}
        </div>
        <div className="bxs-fu-msgs">
          {step >= 2 && (
            <Bubble side="out" signed={s.frame.signature}>
              {t.msg}
            </Bubble>
          )}
          {step >= 3 && <Bubble side="in">{t.reply}</Bubble>}
          <AnimatePresence>
            {step >= 1 && (
              <motion.span key={step >= 4 ? 'b' : 'k'} className={step >= 4 ? 'bxs-booked' : 'bxs-chip-key'} initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.4, ease: EASE }}>
                {step >= 4 ? (
                  <>
                    <Check size={13} /> <Mixed>{t.booked}</Mixed>
                  </>
                ) : (
                  <Mixed>{t.chip}</Mixed>
                )}
              </motion.span>
            )}
          </AnimatePresence>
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
  const s = useSimStrings();
  return (
    <SimFrame title={s.frame.titles[m.title]} active={m.active} className={`is-hero ${className ?? ''}`} label={`${s.frame.simLabel} ${s.hero.labels[channel]} ${s.frame.tag}.`}>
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

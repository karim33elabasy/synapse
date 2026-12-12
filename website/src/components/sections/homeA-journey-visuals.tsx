'use client';

import { useEffect, useState } from 'react';
import { motion } from 'motion/react';
import { Check, CheckCheck, Clock3, Heart, MessageSquareText, Star, UserPlus } from 'lucide-react';
import { useT } from '@/lib/i18n';

const EASE = [0.22, 1, 0.36, 1] as const;

function Tag({ children }: { children: React.ReactNode }) {
  return <span className="rounded-full border border-line bg-white px-2.5 py-1 text-[11px] font-medium text-muted">{children}</span>;
}

/** Counts 0..n, one step every `ms`, restarting on mount. With reduced motion it starts complete. */
function useSteps(n: number, ms: number, reduce: boolean, loop = 0) {
  const [k, setK] = useState(reduce ? n : 0);
  useEffect(() => {
    if (reduce) return;
    const id = window.setInterval(() => setK((v) => (v >= n ? (loop ? 0 : v) : v + 1)), ms);
    return () => window.clearInterval(id);
  }, [n, ms, reduce, loop]);
  return k;
}

/** Treatment stage: the record (root canal done, crown pending) and the illustrative reminder the clinic sends. */
export function TreatmentVisual({ reduce }: { reduce: boolean }) {
  const t = useT();
  const s = t.journey.stages[4];
  const msg = 'message' in s ? (s.message as string) : '';
  const k = useSteps(3, 900, reduce);
  return (
    <div className="flex h-full flex-col justify-center gap-3 p-4 sm:p-7">
      <div className="flex items-center justify-between gap-3">
        <p className="font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[13px] rtl:tracking-normal">{t.journey.messageLabel}</p>
        <Tag>{t.illustrative}</Tag>
      </div>
      <ul className="grid gap-2 sm:grid-cols-2">
        {[s.chain[0], s.chain[1]].map((row, i) => (
          <motion.li
            key={row}
            initial={false}
            animate={{ opacity: k > i ? 1 : 0, y: k > i ? 0 : 8 }}
            transition={{ duration: 0.5, ease: EASE }}
            className="flex items-center gap-2.5 rounded-xl border border-line bg-white px-3 py-2.5 text-[13.5px] font-medium text-ink"
          >
            <span className={`grid size-6 shrink-0 place-items-center rounded-full ${i === 0 ? 'bg-success/12 text-success' : 'bg-warn/12 text-warn'}`}>
              {i === 0 ? <Check className="size-3.5" strokeWidth={2.2} aria-hidden /> : <Clock3 className="size-3.5" strokeWidth={2} aria-hidden />}
            </span>
            <span dir="auto">{row}</span>
          </motion.li>
        ))}
      </ul>
      <motion.div
        initial={false}
        animate={{ opacity: k > 2 ? 1 : 0, y: k > 2 ? 0 : 12, scale: k > 2 ? 1 : 0.97 }}
        transition={{ duration: 0.6, ease: EASE }}
        className="ms-auto w-[92%] origin-bottom rounded-2xl rounded-ee-md bg-gradient-to-br from-blue to-violet p-4 text-white shadow-[0_22px_40px_-22px_rgb(45_116_245/0.8)] sm:w-[84%]"
      >
        <p className="text-[14px] leading-relaxed sm:text-[15px]">{msg}</p>
        <p className="mt-2 flex items-center justify-end gap-1 text-[11px] text-white/75">
          <CheckCheck className="size-3.5" strokeWidth={2} aria-hidden />
        </p>
      </motion.div>
    </div>
  );
}

/** Loyalty stage: satisfaction check, review request, referral. Symbolic, no figures. */
export function LoyaltyVisual({ reduce }: { reduce: boolean }) {
  const t = useT();
  const s = t.journey.stages[6];
  const k = useSteps(8, 520, reduce);
  const rows = [
    { icon: Heart, text: s.chain[1], at: 1 },
    { icon: MessageSquareText, text: s.chain[2], at: 6 },
    { icon: UserPlus, text: s.chain[3], at: 7 },
  ];
  return (
    <div className="flex h-full flex-col justify-center gap-3 p-4 sm:p-7">
      <div className="flex items-center justify-between gap-3">
        <p dir="ltr" className="font-display text-[15px] font-semibold text-ink">{s.product}</p>
        <Tag>{t.illustrative}</Tag>
      </div>
      <div className="grid gap-2.5">
        {rows.map(({ icon: Icon, text, at }, i) => (
          <motion.div
            key={text}
            initial={false}
            animate={{ opacity: k >= at ? 1 : 0.25, x: 0 }}
            transition={{ duration: 0.5, ease: EASE }}
            className="flex items-center gap-3 rounded-xl border border-line bg-white px-3.5 py-3"
          >
            <span className={`grid size-9 shrink-0 place-items-center rounded-full transition-colors duration-500 ${k >= at ? 'bg-gradient-to-br from-blue to-violet text-white' : 'bg-tint text-muted'}`}>
              <Icon className="size-4" strokeWidth={1.8} aria-hidden />
            </span>
            <span dir="auto" className="min-w-0 flex-1 text-[14.5px] font-medium text-ink">{text}</span>
            {i === 0 && (
              <span className="flex shrink-0 gap-0.5" aria-hidden dir="ltr">
                {[0, 1, 2, 3, 4].map((n) => (
                  <Star key={n} className={`size-4 transition-all duration-300 ${k >= n + 1 ? 'scale-100 fill-[#f5b301] text-[#f5b301]' : 'scale-75 text-line'}`} strokeWidth={1.6} />
                ))}
              </span>
            )}
            {i > 0 && <Check className={`size-4 shrink-0 text-success transition-opacity duration-500 ${k > at ? 'opacity-100' : 'opacity-0'}`} strokeWidth={2.2} aria-hidden />}
          </motion.div>
        ))}
      </div>
    </div>
  );
}

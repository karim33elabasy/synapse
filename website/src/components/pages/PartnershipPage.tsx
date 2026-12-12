'use client';

import { CalendarClock, Wallet } from 'lucide-react';
import { FinalCta } from '@/components/sections/FinalCta';
import { useT } from '@/lib/i18n';
import { PageHero } from './pages-shared';
import { HowPartnership, NinetyDial, Transparency } from './pages-partnership';

/** Our Partnership Model: hero, how it works (timeline + symbolic meter), revenue transparency, final CTA. */
export function PartnershipPage() {
  const site = useT();
  const t = site.partnershipPage;
  const facts = site.hero.facts.slice(0, 2);
  const icons = [Wallet, CalendarClock];
  return (
    <main>
      <PageHero eyebrow={site.nav.partnership} title={t.title} body={t.body} tagline={t.tagline} aside={<NinetyDial />}>
        <ul className="mt-9 flex flex-wrap gap-3">
          {facts.map((f, i) => {
            const Icon = icons[i];
            return (
              <li key={f.value} className="flex items-center gap-3 rounded-card border border-line bg-white py-2.5 pe-5 ps-3">
                <span aria-hidden className="grid size-9 shrink-0 place-items-center rounded-control bg-tint text-blue">
                  <Icon className="size-[18px]" strokeWidth={1.75} />
                </span>
                <span className="leading-tight">
                  <span className="block text-[15px] font-semibold text-ink">{f.value}</span>
                  <span className="block text-[13px] text-muted">{f.label}</span>
                </span>
              </li>
            );
          })}
        </ul>
      </PageHero>
      <HowPartnership />
      <Transparency />
      <FinalCta minimal />
    </main>
  );
}

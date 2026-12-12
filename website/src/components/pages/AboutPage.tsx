'use client';

import { Eye, Target } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '@/components/Reveal';
import { FinalCta } from '@/components/sections/FinalCta';
import { Section } from '@/components/sections/shared';
import { useT } from '@/lib/i18n';
import { PageHero } from './pages-shared';
import { BrandOrbit, CompanyDetails, Converge } from './pages-about';

/** About Us: hero, why Bondx exists (convergence), vision & mission, company details, final CTA. */
export function AboutPage() {
  const site = useT();
  const t = site.aboutPage;
  const cards = [
    { title: t.visionTitle, body: t.vision, Icon: Eye, tone: 'from-blue to-violet' },
    { title: t.missionTitle, body: t.mission, Icon: Target, tone: 'from-violet to-cyan' },
  ];
  return (
    <main>
      <PageHero eyebrow={site.nav.about} title={t.title} body={t.body} tagline={t.tagline} aside={<BrandOrbit />} />

      <Section id="why" className="border-t border-line bg-white">
        <div className="grid items-center gap-14 lg:grid-cols-12 lg:gap-10">
          <div className="lg:col-span-6">
            <Reveal>
              <h2 className="max-w-[18ch] text-balance font-display text-[clamp(32px,4.2vw,52px)] font-semibold leading-[1.05] tracking-[-0.018em] rtl:leading-[1.3] rtl:tracking-normal">{t.whyTitle}</h2>
            </Reveal>
            <div className="mt-8 grid gap-5">
              {t.why.map((p, i) => (
                <Reveal key={i} delay={0.06 * i}>
                  <p className={i === t.why.length - 1 ? 'border-s-2 border-blue ps-5 text-[18px] font-medium leading-relaxed text-ink' : 'text-[17px] leading-relaxed text-muted'}>{p}</p>
                </Reveal>
              ))}
            </div>
            <BoGuide className="mt-9" size={56} text={{ en: 'Three kinds of experience, one system. That is the idea behind Bondx.', ar: 'تلات خبرات في منظومة واحدة. دي فكرة بوندكس.' }} />
          </div>
          <div className="lg:col-span-6 lg:ps-6">
            <Converge />
          </div>
        </div>
      </Section>

      <Section id="vision">
        <div className="grid gap-5 md:grid-cols-2">
          {cards.map(({ title, body, Icon, tone }, i) => (
            <Reveal key={title} delay={i * 0.1} className="h-full">
              <article className="relative h-full overflow-hidden rounded-panel border border-line bg-white p-7 shadow-[0_30px_60px_-50px_rgb(20_39_90/0.5)] sm:p-10">
                <span aria-hidden className={`absolute inset-x-0 top-0 h-1 bg-gradient-to-r ${tone} rtl:bg-gradient-to-l`} />
                <span aria-hidden className="grid size-12 place-items-center rounded-control bg-tint text-blue">
                  <Icon className="size-6" strokeWidth={1.6} />
                </span>
                <h2 className="mt-7 font-display text-[clamp(26px,2.6vw,32px)] font-semibold tracking-[-0.014em]">{title}</h2>
                <p className="mt-4 text-[17px] leading-[1.75] text-muted">{body}</p>
              </article>
            </Reveal>
          ))}
        </div>
      </Section>

      <CompanyDetails />
      <FinalCta minimal />
    </main>
  );
}

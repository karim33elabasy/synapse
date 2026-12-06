import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { Item, Reveal, Stagger } from '../ui/motion';

export function Founders({ t }: { t: Dict['founders'] }) {
  return (
    <section id="founders" className="section scroll-mt-20">
      <div className="container">
        <SectionHeader eyebrow={t.eyebrow} title={t.title} lead={t.lead} />
        <Stagger className="mt-14 grid gap-4 md:grid-cols-2">
          {t.people.map((p, i) => (
            <Item key={p.name} className="card overflow-hidden p-7 md:p-9">
              <div className={`pointer-events-none absolute -top-24 h-56 w-56 rounded-full blur-[80px] ${i === 0 ? '-end-20 bg-navy-600/30' : '-end-20 bg-brand-600/25'}`} aria-hidden />
              <div className="relative flex items-center gap-4">
                <span className={`grid h-14 w-14 place-items-center rounded-full font-display text-xl font-semibold ${i === 0 ? 'bg-navy-900 text-navy-300 ring-1 ring-navy-500/40' : 'bg-brand-500 text-white'}`}>
                  {p.initials}
                </span>
                <div>
                  <h3 className="text-xl font-semibold text-fg">{p.name}</h3>
                  <p className="mt-0.5 text-[13px] text-fg-3">{p.role}</p>
                </div>
              </div>
              <p className="relative mt-6 text-[15px] leading-relaxed text-fg-2">{p.bio}</p>
            </Item>
          ))}
        </Stagger>
        <Reveal className="mt-10">
          <blockquote className="mx-auto max-w-3xl text-center font-display text-2xl font-medium leading-snug tracking-[-0.015em] text-fg md:text-[28px]">
            <span className="text-brand-400">“</span>{t.quote}<span className="text-brand-400">”</span>
          </blockquote>
        </Reveal>
      </div>
    </section>
  );
}

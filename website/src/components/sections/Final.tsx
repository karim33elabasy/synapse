import { Mail } from 'lucide-react';
import type { Dict } from '@/content';
import { Button, Eyebrow } from '../ui/Button';
import { LogoMark } from '../ui/Logo';
import { Reveal } from '../ui/motion';

export function Final({ t, demo }: { t: Dict['final']; demo: string }) {
  return (
    <section className="section pt-8">
      <div className="container">
        <Reveal className="grain relative overflow-hidden rounded-[32px] border border-line-strong bg-ink-900 px-6 py-20 text-center md:px-16 md:py-28">
          <div className="pointer-events-none absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 opacity-[0.035]" aria-hidden>
            <LogoMark className="h-[520px] w-auto" />
          </div>
          <div className="pointer-events-none absolute -bottom-40 left-[15%] h-80 w-80 rounded-full bg-navy-600/40 blur-[100px]" aria-hidden />
          <div className="pointer-events-none absolute -bottom-40 right-[15%] h-80 w-80 rounded-full bg-brand-600/35 blur-[100px]" aria-hidden />
          <div className="relative">
            <Eyebrow>{t.eyebrow}</Eyebrow>
            <h2 className="mx-auto mt-6 max-w-3xl font-display text-[34px] font-semibold leading-[1.08] tracking-[-0.03em] text-fg md:text-6xl">{t.title}</h2>
            <p className="mx-auto mt-6 max-w-xl text-[17px] leading-relaxed text-fg-2">{t.lead}</p>
            <div className="mt-10 flex flex-col items-center justify-center gap-3 sm:flex-row">
              <Button href={demo} size="lg" arrow>{t.primary}</Button>
              <Button href={`mailto:${t.email}`} size="lg" variant="secondary">
                <Mail className="h-4 w-4" />
                {t.email}
              </Button>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}

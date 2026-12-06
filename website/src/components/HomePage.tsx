import { demoHref, dicts, type Locale } from '@/content';
import { MotionProvider } from './ui/MotionProvider';
import { Facts } from './sections/Facts';
import { Faq } from './sections/Faq';
import { Final } from './sections/Final';
import { Footer } from './sections/Footer';
import { Founders } from './sections/Founders';
import { Hero } from './sections/Hero';
import { Leak } from './sections/Leak';
import { Nav } from './sections/Nav';
import { Offer } from './sections/Offer';
import { Platform } from './sections/Platform';
import { Signature } from './sections/Signature';

export function HomePage({ locale }: { locale: Locale }) {
  const t = dicts[locale];
  const demo = demoHref[locale];
  const home = locale === 'en' ? '/' : '/ar/';
  return (
    <MotionProvider>
      <Nav t={t.nav} demo={demo} home={home} />
      <main>
        <Hero t={t.hero} c={t.console} demo={demo} />
        <Facts items={t.facts} />
        <Leak t={t.leak} />
        <Platform t={t.platform} />
        <Signature t={t.signature} />
        <Offer t={t.offer} />
        <Founders t={t.founders} />
        <Faq t={t.faq} />
        <Final t={t.final} demo={demo} />
      </main>
      <Footer t={t.footer} home={home} />
    </MotionProvider>
  );
}

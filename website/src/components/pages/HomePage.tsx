import { Hero } from '@/components/sections/Hero';
import { HiddenRevenue } from '@/components/sections/HiddenRevenue';
import { Ecosystem } from '@/components/sections/Ecosystem';
import { Journey } from '@/components/sections/Journey';
import { Beyond } from '@/components/sections/Beyond';
import { Showcase } from '@/components/sections/Showcase';
import { Signature } from '@/components/sections/Signature';
import { GettingStarted } from '@/components/sections/GettingStarted';
import { Security } from '@/components/sections/Security';
import { Faq } from '@/components/sections/Faq';
import { FinalCta } from '@/components/sections/FinalCta';

/** Home: the 11 sections of the approved brief, in order. */
export function HomePage() {
  return (
    <main>
      <Hero />
      <HiddenRevenue />
      <Ecosystem />
      <Journey />
      <Beyond />
      <Showcase />
      <Signature />
      <GettingStarted />
      <Security />
      <Faq />
      <FinalCta />
    </main>
  );
}

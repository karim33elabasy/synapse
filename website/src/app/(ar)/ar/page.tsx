import BondXHero from '@/components/ui/bondx-hero';
import { heroAr } from '@/content/hero';
import { featuresAr } from '@/content/features';
import MarketingFeatureBento from '@/components/ui/marketing-feature-bento';
import { homeMetadata } from '@/lib/meta';

export const metadata = homeMetadata('ar');

export default function Page() {
  return (
    <main>
      <BondXHero copy={heroAr} />
      <MarketingFeatureBento {...featuresAr} />
    </main>
  );
}

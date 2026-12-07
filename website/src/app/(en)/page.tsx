import BondXHero from '@/components/ui/bondx-hero';
import { heroEn } from '@/content/hero';
import { homeMetadata } from '@/lib/meta';

export const metadata = homeMetadata('en');

export default function Page() {
  return (
    <main>
      <BondXHero copy={heroEn} />
    </main>
  );
}

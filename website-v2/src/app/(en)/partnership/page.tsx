import { Shell } from '@/components/v2/shell';
import { PartnershipPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'partnership');

export default function Page() {
  return (
    <Shell locale="en" page="partnership">
      <PartnershipPage />
    </Shell>
  );
}

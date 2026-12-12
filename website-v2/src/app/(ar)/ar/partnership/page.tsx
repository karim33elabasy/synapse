import { Shell } from '@/components/v2/shell';
import { PartnershipPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'partnership');

export default function Page() {
  return (
    <Shell locale="ar" page="partnership">
      <PartnershipPage />
    </Shell>
  );
}

import { Shell } from '@/components/v2/shell';
import { DeletionPage } from '@/components/v2/legal';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'deletion');

export default function Page() {
  return (
    <Shell locale="ar" page="deletion">
      <DeletionPage />
    </Shell>
  );
}

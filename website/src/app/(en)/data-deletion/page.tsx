import { Shell } from '@/components/v2/shell';
import { DeletionPage } from '@/components/v2/legal';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'deletion');

export default function Page() {
  return (
    <Shell locale="en" page="deletion">
      <DeletionPage />
    </Shell>
  );
}

import { Shell } from '@/components/v2/shell';
import { FeaturesPage } from '@/components/v2/features-page';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'features');

export default function Page() {
  return (
    <Shell locale="en" page="features">
      <FeaturesPage />
    </Shell>
  );
}

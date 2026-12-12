import { Shell } from '@/components/v2/shell';
import { FeaturesPage } from '@/components/v2/features-page';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'features');

export default function Page() {
  return (
    <Shell locale="ar" page="features">
      <FeaturesPage />
    </Shell>
  );
}

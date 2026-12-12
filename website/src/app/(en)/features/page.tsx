import { FeaturesPage } from '@/components/pages/FeaturesPage';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'features');

export default function Page() {
  return <FeaturesPage />;
}

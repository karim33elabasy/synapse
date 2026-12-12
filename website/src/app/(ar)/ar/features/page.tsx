import { FeaturesPage } from '@/components/pages/FeaturesPage';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'features');

export default function Page() {
  return <FeaturesPage />;
}

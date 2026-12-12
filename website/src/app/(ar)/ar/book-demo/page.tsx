import { DemoPage } from '@/components/pages/DemoPage';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'demo');

export default function Page() {
  return <DemoPage />;
}

import { Shell } from '@/components/v2/shell';
import { DemoPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'demo');

export default function Page() {
  return (
    <Shell locale="en" page="demo">
      <DemoPage />
    </Shell>
  );
}

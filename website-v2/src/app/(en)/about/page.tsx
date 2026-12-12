import { Shell } from '@/components/v2/shell';
import { AboutPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'about');

export default function Page() {
  return (
    <Shell locale="en" page="about">
      <AboutPage />
    </Shell>
  );
}

import { Shell } from '@/components/v2/shell';
import { AboutPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'about');

export default function Page() {
  return (
    <Shell locale="ar" page="about">
      <AboutPage />
    </Shell>
  );
}

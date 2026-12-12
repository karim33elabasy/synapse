import { AboutPage } from '@/components/pages/AboutPage';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'about');

export default function Page() {
  return <AboutPage />;
}

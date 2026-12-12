import { Shell } from '@/components/v2/shell';
import { HomePage } from '@/components/v2/home';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'home');

export default function Page() {
  return (
    <Shell locale="ar" page="home">
      <HomePage />
    </Shell>
  );
}

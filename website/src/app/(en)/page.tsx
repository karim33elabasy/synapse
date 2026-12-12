import { Shell } from '@/components/v2/shell';
import { HomePage } from '@/components/v2/home';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'home');

export default function Page() {
  return (
    <Shell locale="en" page="home">
      <HomePage />
    </Shell>
  );
}

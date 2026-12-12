import { Shell } from '@/components/v2/shell';
import { PrivacyPage } from '@/components/v2/legal';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'privacy');

export default function Page() {
  return (
    <Shell locale="en" page="privacy">
      <PrivacyPage />
    </Shell>
  );
}

import { Shell } from '@/components/v2/shell';
import { PrivacyPage } from '@/components/v2/legal';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('ar', 'privacy');

export default function Page() {
  return (
    <Shell locale="ar" page="privacy">
      <PrivacyPage />
    </Shell>
  );
}

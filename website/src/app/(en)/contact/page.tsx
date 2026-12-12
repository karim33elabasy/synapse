import { Shell } from '@/components/v2/shell';
import { ContactPage } from '@/components/v2/pages';
import { pageMeta } from '@/lib/meta';

export const metadata = pageMeta('en', 'contact');

export default function Page() {
  return (
    <Shell locale="en" page="contact">
      <ContactPage />
    </Shell>
  );
}

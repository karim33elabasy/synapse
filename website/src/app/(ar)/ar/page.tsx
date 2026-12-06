import { HomePage } from '@/components/HomePage';
import { homeMetadata } from '@/lib/meta';

export const metadata = homeMetadata('ar');
export default function Page() {
  return <HomePage locale="ar" />;
}

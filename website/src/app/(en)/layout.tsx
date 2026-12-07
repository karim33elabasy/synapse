import '../globals.css';
import { fontVars } from '@/lib/fonts';

export const viewport = { themeColor: '#F5F7FB' };

export default function EnLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" dir="ltr" className={fontVars}>
      <body>{children}</body>
    </html>
  );
}

import '../globals.css';
import { fontVars } from '@/lib/fonts';

export const viewport = { themeColor: '#F5F7FB' };

export default function ArLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ar" dir="rtl" className={fontVars}>
      <body>{children}</body>
    </html>
  );
}

import '../globals.css';
import { fontVars } from '@/lib/fonts';

export const viewport = { themeColor: '#04060E' };

export default function ArLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ar" dir="rtl" className={fontVars}>
      <body className="[--font-latin:var(--font-arabic)]">{children}</body>
    </html>
  );
}

import Link from 'next/link';
import './globals.css';
import { fontVars } from '@/lib/fonts';
import { Header } from '@/components/Header';
import { Footer } from '@/components/Footer';

export const metadata = { title: 'Page not found' };

export default function NotFound() {
  return (
    <html lang="en" className={fontVars}>
      <body>
        <Header />
        <main className="flex min-h-[70vh] items-center pb-20 pt-[120px]">
          <div className="container-x">
            <p className="eyebrow">404</p>
            <h1 className="mt-5 max-w-[14ch] text-balance font-display text-[clamp(44px,7vw,96px)] font-semibold leading-[1] tracking-[-0.045em]">This page is not here.</h1>
            <p className="mt-6 max-w-[44ch] text-[17px] text-muted">The link may be old or mistyped. The home page has everything.</p>
            <Link href="/" className="mt-9 inline-flex h-12 items-center rounded-full bg-blue px-7 text-[15px] font-medium text-white hover:bg-[#1f62e0]">Back to BondX</Link>
          </div>
        </main>
        <Footer />
      </body>
    </html>
  );
}

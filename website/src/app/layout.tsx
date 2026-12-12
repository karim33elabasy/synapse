import type { Metadata } from 'next';
import './globals.css';
import { fontVars } from '@/lib/fonts';
import { Header } from '@/components/Header';
import { Footer } from '@/components/Footer';
import { ChatLauncher } from '@/components/orb/ChatLauncher';
import { SITE_URL } from '@/lib/site';

export const viewport = { themeColor: '#FBFCFE', interactiveWidget: 'resizes-content' as const };

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: 'BondX — Clinic growth platform for dental clinics', template: '%s | BondX' },
  description: 'BondX holds every patient from the first message to the last visit: one inbox, one record, ad spend to collected revenue, and automatic follow-up. Built for dental clinics.',
  applicationName: 'BondX',
  icons: { icon: [{ url: '/favicon.svg', type: 'image/svg+xml' }, { url: '/icon.png', sizes: '512x512', type: 'image/png' }], apple: '/apple-touch-icon.png' },
  // The value comes from the owner (Meta business verification). Uncomment and fill in:
  // other: { 'facebook-domain-verification': 'PASTE_VALUE_HERE' },
};

export default function EnLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" dir="ltr" className={fontVars}>
      <body>
        <Header />
        {children}
        <Footer />
        <ChatLauncher />
      </body>
    </html>
  );
}

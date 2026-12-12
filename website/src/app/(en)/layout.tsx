import type { Metadata } from 'next';
import '../globals.css';
import { fontVars } from '@/lib/fonts';
import { SiteShell } from '@/components/SiteShell';
import { BASE, SITE_URL, asset } from '@/lib/site';

export const viewport = { themeColor: '#FBFCFE', interactiveWidget: 'resizes-content' as const };

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: 'BondX | Clinic Growth Technology', template: '%s | BondX' },
  description: 'More patients. Higher revenue. A growing clinic. BondX brings marketing, clinic management and AI into one system for dental clinics.',
  applicationName: 'BondX',
  icons: { icon: [{ url: asset('/favicon.svg'), type: 'image/svg+xml' }, { url: asset('/icon.png'), sizes: '512x512', type: 'image/png' }], apple: asset('/apple-touch-icon.png') },
  robots: BASE ? { index: false, follow: false } : undefined,
  // The value comes from the owner (Meta business verification). Uncomment and fill in:
  // other: { 'facebook-domain-verification': 'PASTE_VALUE_HERE' },
};

export default function EnLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" dir="ltr" className={fontVars}>
      <body>
        <SiteShell locale="en">{children}</SiteShell>
      </body>
    </html>
  );
}

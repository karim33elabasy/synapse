import { Hero } from '@/components/sections/Hero';
import { TrustLine } from '@/components/sections/TrustLine';
import { LeakFunnel } from '@/components/sections/LeakFunnel';
import { AdsSection, InboxSection, LifecycleSection, RecallSection } from '@/components/sections/Features';
import { PlatformSection } from '@/components/sections/Platform';
import { HowItStarts } from '@/components/sections/HowItStarts';
import { Offer } from '@/components/sections/Offer';
import { DataSection } from '@/components/sections/DataSection';
import { Faq, FAQS } from '@/components/sections/Faq';
import { FinalCta } from '@/components/sections/FinalCta';
import { COMPANY, EMAILS, SITE_URL, pageMetadata } from '@/lib/site';

export const metadata = pageMetadata({
  title: 'BondX — Clinic growth platform for dental clinics',
  description: 'One system from the first message to the last visit: unified inbox, AI assistant, lead-to-patient record, ad spend to collected revenue, and automatic follow-up. Built by dentists.',
  path: '/',
});

const jsonLd = [
  {
    '@context': 'https://schema.org',
    '@type': 'Organization',
    name: 'BondX',
    legalName: COMPANY.legal,
    url: SITE_URL,
    email: EMAILS.general,
    address: { '@type': 'PostalAddress', streetAddress: '30 N Gould St, Ste R', addressLocality: 'Sheridan', addressRegion: 'WY', postalCode: '82801', addressCountry: 'US' },
  },
  {
    '@context': 'https://schema.org',
    '@type': 'FAQPage',
    mainEntity: FAQS.map((f) => ({ '@type': 'Question', name: f.q, acceptedAnswer: { '@type': 'Answer', text: f.a } })),
  },
];

export default function Page() {
  return (
    <main>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
      <Hero />
      <TrustLine />
      <LeakFunnel />
      <InboxSection />
      <LifecycleSection />
      <AdsSection />
      <RecallSection />
      <PlatformSection />
      <HowItStarts />
      <Offer />
      <DataSection />
      <Faq />
      <FinalCta />
    </main>
  );
}

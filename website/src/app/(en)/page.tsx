import { HomePage } from '@/components/pages/HomePage';
import { siteEn } from '@/content/site-en';
import { pageMeta } from '@/lib/meta';
import { COMPANY, EMAILS, SITE_URL } from '@/lib/site';

export const metadata = pageMeta('en', 'home');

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
    mainEntity: siteEn.faq.items.map(([q, a]) => ({ '@type': 'Question', name: q, acceptedAnswer: { '@type': 'Answer', text: a } })),
  },
];

export default function Page() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
      <HomePage />
    </>
  );
}

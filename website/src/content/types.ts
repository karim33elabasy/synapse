export type Locale = 'ar' | 'en';

export type Dict = {
  meta: { title: string; description: string };
  nav: {
    links: { href: string; label: string }[];
    cta: string;
    switchLabel: string;
    switchHref: string;
    menu: string;
    close: string;
  };
  hero: {
    eyebrow: string;
    titleA: string;
    titleB: string;
    lead: string;
    primary: string;
    secondary: string;
    assurances: string[];
  };
  console: {
    title: string;
    live: string;
    illustrative: string;
    recovered: string;
    recoveredSub: string;
    currency: string;
    stages: { label: string; count: number }[];
    events: { who: string; what: string; amount?: string }[];
    flowsTitle: string;
    flows: string[];
  };
  facts: string[];
  leak: {
    eyebrow: string;
    title: string;
    lead: string;
    stages: { stage: string; leak: string }[];
    note: string;
    outcome: string;
  };
  platform: {
    eyebrow: string;
    title: string;
    lead: string;
    cards: {
      lifecycle: { title: string; body: string; steps: string[] };
      attribution: { title: string; body: string; rows: { label: string; value: string }[] };
      inbox: { title: string; body: string; messages: { ch: string; text: string }[] };
      clinic: { title: string; body: string; chips: string[] };
      offline: { title: string; body: string; status: string };
      intel: { title: string; body: string; insight: string };
    };
  };
  signature: {
    eyebrow: string;
    title: string;
    lead: string;
    diyLabel: string;
    diy: string[];
    bondxLabel: string;
    steps: { title: string; body: string }[];
  };
  offer: {
    eyebrow: string;
    title: string;
    lead: string;
    zero: string;
    zeroCaption: string;
    timeline: { day: string; title: string; body: string }[];
    yes: string;
    no: string;
    fine: string[];
  };
  founders: {
    eyebrow: string;
    title: string;
    lead: string;
    people: { name: string; initials: string; role: string; bio: string }[];
    quote: string;
  };
  faq: { eyebrow: string; title: string; items: { q: string; a: string }[] };
  final: { eyebrow: string; title: string; lead: string; primary: string; secondary: string; email: string };
  footer: {
    tagline: string;
    cols: { title: string; links: { href: string; label: string }[] }[];
    legal: string;
    entity: string;
  };
};

'use client';

import { Ecosystem, HiddenRevenue, Journey } from './home-a';
import { Beyond, Faq, FinalCta, GettingStarted, Security, Showcase, Signature } from './home-b';

/** Home: the hero (in the shell), then the brief's sections 02–11 in order. */
export function HomePage() {
  return (
    <>
      <HiddenRevenue />
      <Ecosystem />
      <Journey />
      <Beyond />
      <Showcase />
      <Signature />
      <GettingStarted />
      <Security />
      <Faq />
      <FinalCta />
    </>
  );
}

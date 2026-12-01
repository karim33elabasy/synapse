// Meta Pixel for a clinic site (spec 024 US6, FR-043–FR-047, SEC-017, SEC-018), designed for Meta's health-and-wellness
// restrictions: only a numeric pixel id, loaded by our own allow-listed loader (`assets/px.js`, no pasted script),
// only `PageView` and ONE generic event (the platform setting `sites.meta_event`, `Contact` to start) with no
// parameters at all (no content_name, category, value or custom field), `autoConfig` off (no button texts or page
// data collected by Meta), never on a preview, a 404 page or a page whose address holds a health word. The page's
// Content-Security-Policy allows Meta's two hosts only on sites that have a pixel in force.

import { healthWord } from "../../supabase/functions/_shared/health_terms.ts";

export const META_PIXEL_ID = /^[0-9]{5,20}$/;
export const META_EVENT = /^[A-Za-z]{2,40}$/;
/** The allow-list of vendors (FR-047: others later, each by id only). */
export const PIXEL_HOSTS = { script: "https://connect.facebook.net", img: "https://www.facebook.com" } as const;

export interface PixelOption {
  /** The clinic's Meta Pixel id (digits). */
  meta: string;
  /** Meta's name of the generic event (platform setting), default `Contact`. */
  event?: string;
}

/** The pixel to use, or null when the id or the event name is not acceptable. */
export function pixelOf(p: PixelOption | null | undefined): { id: string; event: string } | null {
  if (!p || typeof p.meta !== "string" || !META_PIXEL_ID.test(p.meta)) return null;
  const event = typeof p.event === "string" && META_EVENT.test(p.event) && !healthWord(p.event) ? p.event : "Contact";
  return { id: p.meta, event };
}

/** May this page of this site load the pixel? (No health word in the subdomain or the page slug.) */
export function pixelAllowed(subdomain: string, slug: string): boolean {
  return !healthWord(subdomain.replace(/-/g, " ")) && !healthWord(slug.replace(/-/g, " "));
}

/** Content-Security-Policy of a page: the base policy, plus Meta's hosts when the site has a pixel in force. */
export function cspFor(base: string, pixel: boolean): string {
  if (!pixel) return base;
  return base
    .replace("script-src 'self'", `script-src 'self' ${PIXEL_HOSTS.script}`)
    .replace("img-src 'self'", `img-src 'self' ${PIXEL_HOSTS.img}`)
    .replace("connect-src 'self'", `connect-src 'self' ${PIXEL_HOSTS.img} ${PIXEL_HOSTS.script}`);
}

/**
 * `assets/px.js`: Meta's documented loader without the inline snippet. `window.synapsePx(eventId)` sends the generic
 * event with the id the form also sends to our server (Conversions API de-duplication); nothing else is sent.
 */
export function pixelLoader(p: { id: string; event: string }): string {
  const id = JSON.stringify(p.id), ev = JSON.stringify(p.event);
  return `(function(){var id=${id},ev=${ev};if(!/^[0-9]{5,20}$/.test(id)||window.fbq)return;` +
    `var n=window.fbq=function(){n.callMethod?n.callMethod.apply(n,arguments):n.queue.push(arguments)};` +
    `window._fbq=n;n.push=n;n.loaded=!0;n.version="2.0";n.queue=[];n.disablePushState=!0;` +
    `var s=document.createElement("script");s.async=!0;s.src="${PIXEL_HOSTS.script}/en_US/fbevents.js";` +
    `document.head.appendChild(s);n("set","autoConfig",!1,id);n("init",id);n("track","PageView");` +
    `window.synapsePx=function(e){try{if(/^[0-9a-f-]{36}$/.test(e))n("track",ev,{},{eventID:e})}catch(_){}};})();\n`;
}

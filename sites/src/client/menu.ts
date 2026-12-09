// The header's phone menu (`<details class="menu">`): closes on a link inside it, a tap outside it, Esc, the close
// mark and a hash change, and gives the focus back to the ☰ button. Shared by `assets/ui.js` and `assets/form.js`
// (bundled into both); whichever loads first wires it, the other sees the flag and does nothing. Without a script the
// menu still opens and closes with ☰ (and its links still work).
export function wireMenu(): void {
  const root = document.documentElement;
  if (root.dataset.menuJs) return;
  root.dataset.menuJs = "1";
  // Spec 030: a tap on the call or the WhatsApp button is counted per page (no personal data; the Worker derives the
  // page from the referrer). Only the first script that loads wires it.
  document.addEventListener("click", (ev) => {
    const a = (ev.target as Element | null)?.closest?.("a[href]");
    const h = a?.getAttribute("href") ?? "";
    const k = h.startsWith("tel:") ? "call" : h.startsWith("https://wa.me/") ? "wa" : "";
    if (k && navigator.sendBeacon) {
      try {
        navigator.sendBeacon("/_api/click?k=" + k);
      } catch (_) { /* counting is best effort */ }
    }
  });
  const menus = () => [...document.querySelectorAll<HTMLDetailsElement>("details.menu[open]")];
  const close = (d: HTMLDetailsElement, focus: boolean) => {
    if (!d.open) return;
    d.open = false;
    if (focus) d.querySelector<HTMLElement>("summary")?.focus({ preventScroll: true });
  };
  document.addEventListener("click", (ev) => {
    const t = ev.target as Element | null;
    for (const d of menus()) {
      if (!t || !d.contains(t)) {
        close(d, false);
        continue;
      }
      if (t.closest("summary")) continue;
      // A link in the sheet (a page, an anchor, call, WhatsApp, language) or the close mark: shut the sheet first, so
      // the page underneath can scroll to an anchor (the open sheet locks the page's scroll).
      if (t.closest("a[href], .close")) close(d, true);
    }
  }, true);
  document.addEventListener("keydown", (ev) => {
    if (ev.key !== "Escape") return;
    for (const d of menus()) close(d, true);
  });
  // Fix round 3 (CRITIQUE3 P2-22): opening the sheet moves the focus into it (the current page's link, else the first).
  document.addEventListener("toggle", (ev) => {
    const d = ev.target as HTMLDetailsElement | null;
    if (!d || !d.matches?.("details.menu") || !d.open) return;
    const to = d.querySelector<HTMLElement>(".sheet nav a[aria-current]") ?? d.querySelector<HTMLElement>(".sheet nav a, .sheet a[href]");
    to?.focus({ preventScroll: true });
  }, true);
  addEventListener("hashchange", () => {
    for (const d of menus()) close(d, false);
  });
  addEventListener("pageshow", () => {
    for (const d of menus()) close(d, false);
  });
  // Fix round 6 (CRITIQUE6 P2): the header never crowds. When the links do not fit beside the clinic name (a long name,
  // a narrow desktop) or the name breaks onto a second line, the links fold into the ☰ sheet (`.nav-fold`), which
  // carries every link, call, WhatsApp and the language switch; the name keeps its size and is never cut.
  const fold = () => {
    for (const top of document.querySelectorAll<HTMLElement>("header.top.has-nav")) {
      top.classList.remove("nav-fold");
      const nav = top.querySelector<HTMLElement>(".nav");
      const row = top.querySelector<HTMLElement>(".top-in");
      if (!nav || !row || getComputedStyle(nav).display === "none") continue;
      const name = top.querySelector<HTMLElement>(".brand-name");
      const lh = name ? parseFloat(getComputedStyle(name).lineHeight) || 0 : 0;
      const wraps = !!name && lh > 0 && name.getBoundingClientRect().height > lh * 1.5;
      if (nav.scrollWidth > nav.clientWidth + 1 || row.scrollWidth > row.clientWidth + 1 || wraps) top.classList.add("nav-fold");
    }
  };
  fold();
  addEventListener("resize", fold);
  document.fonts?.ready.then(fold);
  // The menu exists only under 960 px: a window widened past it leaves no locked page behind.
  const wide = matchMedia("(min-width: 960px)");
  wide.addEventListener?.("change", () => {
    if (wide.matches) for (const d of menus()) close(d, false);
  });
}

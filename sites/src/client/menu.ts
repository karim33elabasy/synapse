// The header's phone menu (`<details class="menu">`): closes on a link inside it, a tap outside it, Esc, the close
// mark and a hash change, and gives the focus back to the ☰ button. Shared by `assets/ui.js` and `assets/form.js`
// (bundled into both); whichever loads first wires it, the other sees the flag and does nothing. Without a script the
// menu still opens and closes with ☰ (and its links still work).
export function wireMenu(): void {
  const root = document.documentElement;
  if (root.dataset.menuJs) return;
  root.dataset.menuJs = "1";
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
  // The menu exists only under 960 px: a window widened past it leaves no locked page behind.
  const wide = matchMedia("(min-width: 960px)");
  wide.addEventListener?.("change", () => {
    if (wide.matches) for (const d of menus()) close(d, false);
  });
}

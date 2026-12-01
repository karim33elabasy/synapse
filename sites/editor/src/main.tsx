// Entry of the editor web app (spec 024 US5). Served by the Worker at /_editor/ to a valid editor session only.

import "@measured/puck/no-external.css";
import "./styles.css";
import { createRoot } from "react-dom/client";
import { App } from "./App.tsx";
import { load } from "./api.ts";
import { toHost } from "./bridge.ts";
import { setState } from "./store.ts";

const root = createRoot(document.getElementById("root")!);
root.render(<App />);

load().then((b) => {
  // `?page=<slug>` (kept from the one-time link): open that page; an unknown slug opens the first page.
  const want = new URLSearchParams(location.search).get("page");
  const start = (want && /^[a-z0-9-]{1,40}$/.test(want) ? b.pages.find((p) => p.slug === want) : undefined) ?? b.pages[0];
  setState({ bundle: b, pageId: start?.id ?? null, lang: b.site.default_lang });
  toHost({ type: "ready", site: b.site.subdomain });
}).catch((e) => {
  setState({ ended: true, notice: (e as { status?: number }).status === 401 ? null : String((e as Error).message) });
});

// Entry of the editor web app (spec 024 US5, spec 025 Phase B). Served by the Worker at /_editor/ to a valid editor
// session only. `?page=<slug>` (kept from the one-time link) opens that page; an unknown slug opens the first page.

import "./styles.css";
import { createRoot } from "react-dom/client";
import { App } from "./App.tsx";
import { load } from "./api.ts";
import { toHost } from "./bridge.ts";
import "./save.ts";
import { getState, loadBundle, setState } from "./state.ts";

// For the browser tests and support: read-only view of the editor state (no secrets in it).
(window as unknown as { __synapseEditor: unknown }).__synapseEditor = { state: getState, setState, engine: () => import("./engine.ts").then((m) => m.engine) };

const root = createRoot(document.getElementById("root")!);
root.render(<App />);

load().then((b) => {
  const want = new URLSearchParams(location.search).get("page");
  const start = (want && /^[a-z0-9-]{1,40}$/.test(want) ? b.pages.find((p) => p.slug === want) : undefined) ?? b.pages[0];
  loadBundle(b, start?.id ?? null);
  toHost({ type: "ready", site: b.site.subdomain });
}).catch((e) => {
  setState({ ended: true, notice: (e as { status?: number }).status === 401 ? null : String((e as Error).message) });
});

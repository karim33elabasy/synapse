// Entry of the editor web app (spec 024 US5, spec 025 Phase B). Served by the Worker at /_editor/ to a valid editor
// session only. `?page=<slug>` (kept from the one-time link) opens that page; an unknown slug opens the first page.

import "./styles.css";
import { createRoot } from "react-dom/client";
import { App } from "./App.tsx";
import { load } from "./api.ts";
import { toHost } from "./bridge.ts";
import { fill } from "./i18n.ts";
import { TC } from "./i18n_c.ts";
import { installDropGuard, setPickNotifier } from "./pick.ts";
import "./save.ts";
import { getState, loadBundle, setState, toast } from "./state.ts";

// Problems of a file pick (pick.ts: the app's picker or the browser's) as toasts.
setPickNotifier((p) => {
  const tc = TC();
  if (p.kind === "skipped") toast(fill(tc.pickSkipped, { n: p.n }), "warn");
  else if (p.kind === "update_app") toast(tc.pickUpdateApp, "warn");
  else if (p.code === "too_large") toast(tc.pickTooLarge, "warn");
  else if (p.code === "not_allowed") toast(fill(tc.pickSkipped, { n: 1 }), "warn");
  else toast(fill(tc.pickFailed, { code: p.code }), "warn");
});
// A file dropped where no zone takes it must not replace the editor in the web view.
installDropGuard(window);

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

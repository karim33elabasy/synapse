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
  setState({ bundle: b, pageId: b.pages[0]?.id ?? null, lang: b.site.default_lang });
  toHost({ type: "ready", site: b.site.subdomain });
}).catch((e) => {
  setState({ ended: true, notice: (e as { status?: number }).status === 401 ? null : String((e as Error).message) });
});

// Tablet pass (owner rule: phone, tablet AND desktop). The core stacks every two-column row below 820 px, so a 768 px
// tablet got one stretched phone column. Here every two-column row of this theme keeps its two columns on tablet
// (`stack: false`, a tighter gap) and stacks again on phone (`stack: true`). Idempotent; a row that already sets its
// own tablet/phone `stack` is left alone.
const TWO = new Set(["7-5", "5-7", "8-4", "4-8", "2-1", "1-2", "1-1"]);
type N = { type?: string; props?: Record<string, unknown>; style?: Record<string, Record<string, unknown> | unknown>; children?: N[] };

export function tablet2<T>(node: T): T {
  const n = node as unknown as N;
  if (n && n.type === "row" && TWO.has(String(n.props?.layout))) {
    const st = (n.style ??= {}) as Record<string, Record<string, unknown>>;
    const t = (st.tablet ??= {}), ph = (st.phone ??= {});
    if (t.stack === undefined) t.stack = false;
    if (ph.stack === undefined) ph.stack = true;
    const g = Number((st.desktop ?? {}).gap ?? 0);
    if (t.gap === undefined && g > 7) t.gap = 7;
  }
  for (const c of n?.children ?? []) tablet2(c);
  return node;
}

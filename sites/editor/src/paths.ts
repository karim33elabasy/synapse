// Prop paths of the in-place editing of card / list / FAQ / tabs texts (spec 025 Phase B leftovers). Pure.

/** `items.2.title` of a props object. */
export function getPath(o: unknown, path: string): unknown {
  return path.split(".").reduce<unknown>((x, k) => (x && typeof x === "object" ? (x as Record<string, unknown>)[k] : undefined), o);
}
/** A copy of `o` (an array or object) with `keys` set to `v` (undefined removes the key); intermediate copies only. */
export function setPath(o: unknown, keys: string[], v: unknown): unknown {
  if (!keys.length) return v;
  const [k, ...rest] = keys;
  const copy: Record<string, unknown> | unknown[] = Array.isArray(o) ? [...o] : { ...((o ?? {}) as Record<string, unknown>) };
  const cur = (copy as Record<string, unknown>)[k];
  const val = setPath(cur, rest, v);
  if (val === undefined && !Array.isArray(copy)) delete (copy as Record<string, unknown>)[k];
  else (copy as Record<string, unknown>)[k] = val;
  return copy;
}

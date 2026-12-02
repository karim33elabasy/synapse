// The picture library (spec 025 US8, T302; lazy): grid with search, upload (several at once, drag and drop; resized
// and converted to WebP in the browser), description (alt) per language, focal point, where each picture is used,
// "replace everywhere" across the site's pages, the storage meter and a clear message when the clinic's 100 MB are full.

import { useMemo, useRef, useState } from "react";
import type { I18n, PageDraftV2 } from "../../src/index.ts";
import { uploadFile } from "./actions.ts";
import { updateMedia } from "./api.ts";
import type { MediaRow } from "./api.ts";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { StorageMeter } from "./SettingsPanel.tsx";
import { editDraft, getState, patchMedia, setState, toast, useStore, useT } from "./state.ts";
import { clamp, fmtBytes } from "./util.ts";

function usageOf(url: string, working: Record<string, PageDraftV2>): string[] {
  return Object.entries(working).filter(([, d]) => JSON.stringify(d).includes(url)).map(([id]) => id);
}

export default function MediaDialog() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const media = useStore((s) => s.bundle?.media ?? []);
  const working = useStore((s) => s.working);
  const pick = useStore((s) => s.mediaPick);
  const [q, setQ] = useState("");
  const [sel, setSel] = useState<string | null>(null);
  const [busy, setBusy] = useState(0);
  const [over, setOver] = useState(false);
  const [replacing, setReplacing] = useState<string | null>(null);
  const input = useRef<HTMLInputElement>(null);
  const lang = useStore((s) => s.lang);
  const list = useMemo(() => {
    const n = q.trim().toLowerCase();
    return media.filter((m) => !n || m.file.includes(n) || Object.values(m.alt ?? {}).some((a) => a.toLowerCase().includes(n)));
  }, [media, q]);
  const close = () => setState({ dialog: null, mediaPick: null });
  const upload = async (files: File[]) => {
    const imgs = files.filter((f) => /^image\/(jpeg|png|webp)$/.test(f.type)).slice(0, 12);
    if (!imgs.length) return toast(t.imageHint, "warn");
    setBusy((b) => b + imgs.length);
    let last: MediaRow | null = null;
    for (const f of imgs) {
      const m = await uploadFile(f);
      setBusy((b) => b - 1);
      if (m) last = m;
      else break;
    }
    setState({ storage: null });
    if (last) setSel(last.file);
  };
  const choose = (m: MediaRow) => {
    if (replacing) {
      replaceEverywhere(replacing, m.url);
      setReplacing(null);
      return;
    }
    if (pick) {
      pick(m);
      close();
    } else setSel(m.file);
  };
  const cur = media.find((m) => m.file === sel) ?? null;
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.media} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className={"ed-dialog-card media" + (over ? " drop" : "")}
        onDragOver={(e) => { if (e.dataTransfer.types.includes("Files")) { e.preventDefault(); setOver(true); } }}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => { e.preventDefault(); setOver(false); void upload([...e.dataTransfer.files]); }}>
        <div className="ed-dialog-head">
          <h2><Icon n="image" />{replacing ? t.replaceEverywhere : t.media}</h2>
          <label className="ed-search light"><Icon n="search" size={16} /><input type="search" value={q} placeholder={t.mediaSearch} aria-label={t.mediaSearch} onChange={(e) => setQ(e.target.value)} /></label>
          <button type="button" className="ed-btn primary" onClick={() => input.current?.click()}><Icon n="upload" size={16} />{busy ? `${t.uploading} (${busy})` : t.upload}</button>
          <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" multiple hidden onChange={(e) => { void upload([...(e.target.files ?? [])]); e.target.value = ""; }} />
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button>
        </div>
        <div className="ed-media-body">
          <div className="ed-media-grid">
            {!list.length ? <div className="ed-media-empty"><Icon n="upload" size={32} /><p>{t.dropFiles}</p><p className="ed-hint small">{t.imageHint}</p></div> : null}
            {list.map((m) => {
              const used = usageOf(m.url, working).length;
              const noAlt = !Object.values(m.alt ?? {}).some((a) => a.trim());
              return (
                <button type="button" key={m.file} className={"ed-media-item" + (sel === m.file ? " on" : "")} onClick={() => choose(m)} onDoubleClick={() => pick && choose(m)}
                  title={`${m.width}×${m.height} · ${fmtBytes(m.bytes, ui)}`}>
                  <img src={m.url} alt={(m.alt ?? {})[lang] ?? ""} loading="lazy" />
                  <span className={"ed-badge" + (used ? "" : " muted")}>{used ? fill(t.used, { n: used }) : t.unused}</span>
                  {noAlt ? <span className="ed-badge warn" title={t.altMissing}>alt</span> : null}
                </button>
              );
            })}
          </div>
          <aside className="ed-media-side">
            {cur ? <MediaDetails m={cur} onReplace={() => setReplacing(cur.url)} onSelect={pick ? () => choose(cur) : undefined} /> : <p className="ed-hint">{t.dropFiles}</p>}
            <StorageMeter compact />
          </aside>
        </div>
      </div>
    </div>
  );
}

function MediaDetails({ m, onReplace, onSelect }: { m: MediaRow; onReplace: () => void; onSelect?: () => void }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const working = useStore((s) => s.working);
  const [alt, setAlt] = useState<I18n>(m.alt ?? {});
  const [focal, setFocal] = useState({ x: m.fx ?? 50, y: m.fy ?? 50 });
  const box = useRef<HTMLDivElement>(null);
  const used = usageOf(m.url, working);
  const save = async (patch: { alt?: I18n; fx?: number; fy?: number }) => {
    try {
      await updateMedia(m.file, patch);
      patchMedia(m.file, patch);
      toast(t.ok, "ok");
    } catch {
      patchMedia(m.file, patch);
    }
  };
  return (
    <div className="ed-media-det" key={m.file}>
      <div className="ed-imgpick-view" ref={box} title={t.focalHint} onClick={(e) => {
        const r = box.current!.getBoundingClientRect();
        const f = { x: Math.round(clamp((e.clientX - r.left) / r.width, 0, 1) * 100), y: Math.round(clamp((e.clientY - r.top) / r.height, 0, 1) * 100) };
        setFocal(f);
        void save({ fx: f.x, fy: f.y });
      }}>
        <img src={m.url} alt="" />
        <span className="ed-focal" style={{ left: `${focal.x}%`, top: `${focal.y}%` }} />
      </div>
      <p className="ed-hint small" dir="ltr">{m.width}×{m.height} · {fmtBytes(m.bytes, ui)} · {m.type}</p>
      {[b.site.default_lang, ...b.site.extra_langs].map((l) => (
        <label key={l} className="ed-f"><span className="ed-f-l">{t.alt} · {b.languages.find((x) => x.code === l)?.name ?? l}</span>
          <input className="ed-input" dir={b.languages.find((x) => x.code === l)?.dir} value={alt[l] ?? ""} maxLength={160}
            onChange={(e) => setAlt({ ...alt, [l]: e.target.value })} onBlur={() => void save({ alt })} /></label>
      ))}
      <p className="ed-hint small">{used.length ? fill(t.used, { n: used.length }) + ": " + used.map((id) => b.pages.find((p) => p.id === id)?.slug || t.home).join("، ") : t.unused}</p>
      <div className="ed-row wrap">
        {onSelect ? <button type="button" className="ed-btn primary sm" onClick={onSelect}><Icon n="check" size={14} />{t.select}</button> : null}
        <button type="button" className="ed-btn sm" disabled={!used.length} onClick={onReplace}><Icon n="copy" size={14} />{t.replaceEverywhere}</button>
        <button type="button" className="ed-btn sm ghost" disabled title={used.length ? "" : t.unused}><Icon n="trash" size={14} />{t.deleteImage}</button>
      </div>
    </div>
  );
}

/** Replaces a picture in every page draft of the site (autosave stores each page; undo brings it back). */
function replaceEverywhere(from: string, to: string): void {
  const s = getState();
  let n = 0;
  for (const [id, d] of Object.entries(s.working)) {
    const raw = JSON.stringify(d);
    if (!raw.includes(from)) continue;
    n++;
    editDraft(id, () => JSON.parse(raw.split(from).join(to)) as PageDraftV2, "replace:" + from);
  }
  toast(fill(getState().ui === "ar" ? "اتستبدلت في {n} صفحة" : "Replaced on {n} pages", { n }), "ok");
}

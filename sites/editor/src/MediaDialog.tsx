// The picture library (spec 025 US8, T302 / T303; lazy): folders (create / rename / remove / move), search, sort and
// filter, bulk select, upload (several at once, drag and drop; resized to WebP in the browser, plus 480 / 960 / 1600 px
// sizes for phones), description (alt) per language, focal point, every use of a picture (page drafts, published
// versions that can still be rolled back to, the theme, saved blocks), "replace everywhere", crop and rotate (saved as
// a new picture), delete of unused pictures (the server refuses a used one and says where), the storage meter by kind.

import { useEffect, useMemo, useRef, useState } from "react";
import type { I18n, PageDraftV2 } from "../../src/index.ts";
import { uploadCrop, uploadFile } from "./actions.ts";
import { ApiError, deleteMedia, folderOp, listFolders, moveMedia, updateMedia } from "./api.ts";
import type { FolderRow, MediaRef, MediaRow } from "./api.ts";
import { fill } from "./i18n.ts";
import { TC, useTC } from "./i18n_c.ts";
import { Icon } from "./icons.tsx";
import { aspectCrop, clampCrop, renderCrop, rotatedSize } from "./media.ts";
import type { Crop } from "./media.ts";
import { dropHasNoFiles, IMAGE_TYPES, pickFiles } from "./pick.ts";
import { flush } from "./save.ts";
import { StorageMeter } from "./SettingsPanel.tsx";
import { StockSearch } from "./StockSearch.tsx";
import { editDraft, getState, patchMedia, setState, toast, useStore, useT } from "./state.ts";
import { clamp, fmtBytes } from "./util.ts";
import { draftUses, NO_FOLDER, usesOf, viewOf } from "./medialib.ts";
import type { Filter, Sort } from "./medialib.ts";

function useRefLabel() {
  const tc = useTC();
  const pages = useStore((s) => s.bundle?.pages ?? []);
  const t = useT();
  return (r: MediaRef) => {
    if (r.src === "draft") {
      const p = pages.find((x) => x.id === r.ref);
      return fill(tc.useDraft, { x: p ? (p.slug || t.home) : r.label });
    }
    if (r.src === "version") return fill(tc.useVersion, { x: r.label });
    if (r.src === "theme") return tc.useTheme;
    return fill(tc.useBlock, { x: r.label });
  };
}

export default function MediaDialog() {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const media = useStore((s) => s.bundle?.media ?? []);
  const theme = useStore((s) => s.bundle?.site.theme);
  const working = useStore((s) => s.working);
  const pick = useStore((s) => s.mediaPick);
  const stockPick = useStore((s) => s.stockPick);
  // Spec 026 gaps: «صور جاهزة» (starter photos from Unsplash) next to the clinic's library, when the slot takes one.
  const [source, setSource] = useState<"lib" | "stock">("lib");
  const lang = useStore((s) => s.lang);
  const [q, setQ] = useState("");
  const [sel, setSel] = useState<string | null>(null);
  const [checked, setChecked] = useState<Set<string>>(new Set());
  const [busy, setBusy] = useState(0);
  const [over, setOver] = useState(false);
  const [replacing, setReplacing] = useState<string | null>(null);
  const [cropping, setCropping] = useState<MediaRow | null>(null);
  const [folder, setFolder] = useState<string | null>(null);
  const [folders, setFolders] = useState<FolderRow[] | null>(null);
  const [sort, setSort] = useState<Sort>("new");
  const [filter, setFilter] = useState<Filter>("all");
  const [refused, setRefused] = useState<{ file: string; refs: MediaRef[] }[]>([]);
  const [confirm, setConfirm] = useState<string[] | null>(null);
  const refLabel = useRefLabel();

  useEffect(() => {
    listFolders().then(setFolders).catch(() => setFolders([]));
  }, []);
  const allFolders = useMemo(() => {
    const names = new Map<string, string>();
    for (const f of folders ?? []) names.set(f.name.toLowerCase(), f.name);
    for (const m of media) if (m.folder) names.set(m.folder.toLowerCase(), names.get(m.folder.toLowerCase()) ?? m.folder);
    return [...names.values()].sort((a, b) => a.localeCompare(b));
  }, [folders, media]);
  const used = (m: MediaRow) => usesOf(m, working, theme).length > 0;
  const list = useMemo(() => viewOf(media, { q, folder, filter, sort, used }), [media, q, folder, filter, sort, working, theme]);

  const close = () => setState({ dialog: null, mediaPick: null, stockPick: null });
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
    if (last && folder && folder !== NO_FOLDER) {
      await moveMedia([last.file], folder).then(() => patchMedia(last!.file, { folder })).catch(() => null);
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
  const toggle = (file: string) => setChecked((c) => {
    const n = new Set(c);
    if (n.has(file)) n.delete(file);
    else n.add(file);
    return n;
  });
  const runDelete = async (files: string[]) => {
    setConfirm(null);
    // Saved drafts are what the server checks: save first so a picture just removed from a page counts as unused.
    await flush().catch(() => null);
    try {
      const r = await deleteMedia(files);
      const gone = new Set(r.deleted.map((d) => d.file));
      setState((s) => (s.bundle ? { bundle: { ...s.bundle, media: s.bundle.media.filter((m) => !gone.has(m.file)) }, storage: r.storage } : {}));
      setChecked((c) => new Set([...c].filter((f) => !gone.has(f))));
      if (sel && gone.has(sel)) setSel(null);
      setRefused(r.refused);
      if (r.deleted.length) toast(fill(tc.deletedN, { n: r.deleted.length, size: fmtBytes(r.deleted.reduce((a, d) => a + d.bytes, 0), ui) }), "ok");
    } catch (e) {
      toast(`${t.failed} (${e instanceof ApiError ? t.errCodes[e.code] ?? e.code : "error"})`, "warn");
    }
  };
  const moveTo = async (to: string) => {
    const files = [...checked];
    if (!files.length) return;
    try {
      await moveMedia(files, to);
      for (const f of files) patchMedia(f, { folder: to });
      toast(fill(tc.moved, { n: files.length }), "ok");
      listFolders().then(setFolders).catch(() => null);
    } catch {
      toast(t.failed, "warn");
    }
  };
  const folderAction = async (op: "create" | "rename" | "remove", name: string, to = "") => {
    try {
      setFolders(await folderOp(op, name, to));
      if (op === "rename") {
        for (const m of getState().bundle?.media ?? []) if ((m.folder ?? "").toLowerCase() === name.toLowerCase()) patchMedia(m.file, { folder: to });
        if (folder === name) setFolder(to);
      }
      if (op === "remove") {
        for (const m of getState().bundle?.media ?? []) if ((m.folder ?? "").toLowerCase() === name.toLowerCase()) patchMedia(m.file, { folder: "" });
        if (folder === name) setFolder(null);
      }
      if (op === "create") setFolder(name);
    } catch (e) {
      toast(`${t.failed} (${e instanceof ApiError ? t.errCodes[e.code] ?? e.code : "error"})`, "warn");
    }
  };

  const cur = media.find((m) => m.file === sel) ?? null;
  if (cropping) return <CropDialog m={cropping} onDone={(m) => { setCropping(null); if (m) setSel(m.file); }} />;
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.media} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className={"ed-dialog-card media" + (over ? " drop" : "") + (source === "stock" && stockPick ? " src-stock" : "")}
        onDragOver={(e) => { if (e.dataTransfer.types.includes("Files")) { e.preventDefault(); setOver(true); } }}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => {
          e.preventDefault();
          setOver(false);
          // Some web views announce dropped files without handing them over: say to use the button instead.
          if (dropHasNoFiles(e.dataTransfer)) return toast(tc.dropNoFiles, "warn");
          void upload([...e.dataTransfer.files]);
        }}>
        <div className="ed-dialog-head">
          <h2><Icon n="image" />{replacing ? t.replaceEverywhere : t.media}</h2>
          {stockPick && !replacing ? (
            <div className="ed-seg ed-media-src" role="tablist">
              <button type="button" role="tab" aria-selected={source === "lib"} className={source === "lib" ? "on" : ""} onClick={() => setSource("lib")}>{ui === "ar" ? "صور العيادة" : "Clinic photos"}</button>
              <button type="button" role="tab" aria-selected={source === "stock"} className={source === "stock" ? "on" : ""} onClick={() => setSource("stock")}>{ui === "ar" ? "صور جاهزة" : "Stock photos"}</button>
            </div>
          ) : null}
          <label className="ed-search light"><Icon n="search" size={16} /><input type="search" value={q} placeholder={t.mediaSearch} aria-label={t.mediaSearch} onChange={(e) => setQ(e.target.value)} /></label>
          <label className="ed-mini-sel"><Icon n="sort" size={15} /><select aria-label={tc.sort} value={sort} onChange={(e) => setSort(e.target.value as Sort)}>
            {(["new", "old", "big", "small"] as const).map((k) => <option key={k} value={k}>{tc[`sort_${k}`]}</option>)}
          </select></label>
          <label className="ed-mini-sel"><Icon n="eye" size={15} /><select aria-label={tc.filter} value={filter} onChange={(e) => setFilter(e.target.value as Filter)}>
            {(["all", "used", "unused", "noalt"] as const).map((k) => <option key={k} value={k}>{tc[`filter_${k}`]}</option>)}
          </select></label>
          <button type="button" className="ed-btn primary ed-upload" onClick={() => void pickFiles({ accept: IMAGE_TYPES, multiple: true }).then((f) => f.length && upload(f))}>
            <Icon n="upload" size={16} />{busy ? `${t.uploading} (${busy})` : t.upload}</button>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button>
        </div>
        {replacing ? <p className="ed-note"><Icon n="info" size={14} />{tc.replaceHint}</p> : null}
        {source === "stock" && stockPick ? <StockSearch onPick={(st) => { stockPick(st); close(); }} /> : (
        <div className="ed-media-body three">
          <Folders names={allFolders} counts={folders} media={media} cur={folder} onPick={setFolder} onAction={folderAction} />
          <div className="ed-media-main">
            {checked.size ? (
              <div className="ed-bulk" role="toolbar" aria-label={fill(tc.selected, { n: checked.size })}>
                <strong>{fill(tc.selected, { n: checked.size })}</strong>
                <button type="button" className="ed-btn sm ghost" onClick={() => setChecked(new Set(list.map((m) => m.file)))}>{tc.selectAll}</button>
                <button type="button" className="ed-btn sm ghost" onClick={() => setChecked(new Set())}>{tc.clearSel}</button>
                <label className="ed-mini-sel"><Icon n="folder" size={15} /><select aria-label={tc.moveTo} value="" onChange={(e) => { const v = e.target.value; if (v) void moveTo(v === NO_FOLDER ? "" : v); }}>
                  <option value="">{tc.moveTo}…</option>
                  <option value={NO_FOLDER}>{tc.noFolder}</option>
                  {allFolders.map((f) => <option key={f} value={f}>{f}</option>)}
                </select></label>
                <button type="button" className="ed-btn sm danger" onClick={() => setConfirm([...checked])}><Icon n="trash" size={14} />{fill(tc.deleteN, { n: checked.size })}</button>
              </div>
            ) : null}
            {confirm ? (
              <div className="ed-confirm" role="alertdialog" aria-label={fill(tc.confirmDel, { n: confirm.length })}>
                <p>{fill(tc.confirmDel, { n: confirm.length })}</p>
                <button type="button" className="ed-btn sm danger" autoFocus onClick={() => void runDelete(confirm)}><Icon n="trash" size={14} />{fill(tc.deleteN, { n: confirm.length })}</button>
                <button type="button" className="ed-btn sm" onClick={() => setConfirm(null)}>{t.cancel}</button>
              </div>
            ) : null}
            {refused.length ? (
              <div className="ed-refused" role="alert">
                <strong><Icon n="warn" size={15} />{tc.refusedTitle}</strong>
                <ul>{refused.map((r) => {
                  const m = media.find((x) => x.file === r.file);
                  return <li key={r.file}>{m ? <img src={m.url} alt="" /> : null}<span>{r.refs.map(refLabel).join(" · ")}</span></li>;
                })}</ul>
                <p className="ed-hint small">{tc.refusedHint}</p>
                <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={() => setRefused([])}><Icon n="close" size={14} /></button>
              </div>
            ) : null}
            <div className="ed-media-grid" role="listbox" aria-multiselectable="true" aria-label={t.media}>
              {!list.length ? <div className="ed-media-empty"><Icon n="upload" size={32} /><p>{t.dropFiles}</p><p className="ed-hint small">{t.imageHint}</p></div> : null}
              {list.map((m) => {
                const n = usesOf(m, working, theme).length;
                const noAlt = !Object.values(m.alt ?? {}).some((a) => a.trim());
                const on = checked.has(m.file);
                return (
                  <div key={m.file} role="option" aria-selected={sel === m.file || on} className={"ed-media-item" + (sel === m.file ? " on" : "") + (on ? " checked" : "")}>
                    <button type="button" className="ed-media-pick" onClick={(e) => (e.shiftKey || e.ctrlKey || e.metaKey ? toggle(m.file) : choose(m))}
                      onDoubleClick={() => pick && choose(m)} title={`${m.width}×${m.height} · ${fmtBytes(m.bytes + (m.variant_bytes ?? 0), ui)}`}>
                      <img src={m.url} alt={(m.alt ?? {})[lang] ?? ""} loading="lazy" />
                    </button>
                    <label className="ed-media-check" title={tc.selectAll}><input type="checkbox" checked={on} onChange={() => toggle(m.file)} aria-label={`${m.file}`} /></label>
                    <span className={"ed-badge" + (n ? "" : " muted")}>{n ? fill(t.used, { n }) : t.unused}</span>
                    {noAlt ? <span className="ed-badge warn" title={t.altMissing}>alt</span> : null}
                  </div>
                );
              })}
            </div>
          </div>
          <aside className="ed-media-side">
            {cur ? <MediaDetails m={cur} onReplace={() => setReplacing(cur.url)} onSelect={pick ? () => choose(cur) : undefined}
              onCrop={() => setCropping(cur)} onDelete={() => setConfirm([cur.file])} /> : <p className="ed-hint">{t.dropFiles}</p>}
            <h3 className="ed-side-h">{tc.storageKinds}</h3>
            <StorageMeter />
          </aside>
        </div>
        )}
      </div>
    </div>
  );
}

function Folders({ names, counts, media, cur, onPick, onAction }: {
  names: string[]; counts: FolderRow[] | null; media: MediaRow[]; cur: string | null; onPick: (f: string | null) => void;
  onAction: (op: "create" | "rename" | "remove", name: string, to?: string) => void;
}) {
  const tc = useTC();
  const [adding, setAdding] = useState(false);
  const [renaming, setRenaming] = useState<string | null>(null);
  const [val, setVal] = useState("");
  const count = (f: string) => counts?.find((c) => c.name.toLowerCase() === f.toLowerCase())?.count ?? media.filter((m) => (m.folder ?? "").toLowerCase() === f.toLowerCase()).length;
  const ok = (v: string) => /^[\p{L}\p{N}_ \-]{1,40}$/u.test(v.trim());
  const submit = () => {
    const v = val.trim();
    if (!ok(v)) return;
    if (renaming) onAction("rename", renaming, v);
    else onAction("create", v);
    setAdding(false);
    setRenaming(null);
    setVal("");
  };
  return (
    <nav className="ed-folders" aria-label={tc.folders}>
      <h3 className="ed-side-h">{tc.folders}</h3>
      <button type="button" className={"ed-folder" + (cur === null ? " on" : "")} onClick={() => onPick(null)}><Icon n="image" size={15} />{tc.allPictures}<em>{media.length}</em></button>
      <button type="button" className={"ed-folder" + (cur === NO_FOLDER ? " on" : "")} onClick={() => onPick(NO_FOLDER)}><Icon n="folder" size={15} />{tc.noFolder}<em>{media.filter((m) => !m.folder).length}</em></button>
      {names.map((f) => renaming === f ? null : (
        <div key={f} className={"ed-folder-row" + (cur === f ? " on" : "")}>
          <button type="button" className={"ed-folder" + (cur === f ? " on" : "")} onClick={() => onPick(f)}><Icon n="folder" size={15} />{f}<em>{count(f)}</em></button>
          <button type="button" className="ed-iconbtn xs" aria-label={`${tc.rename} ${f}`} title={tc.rename} onClick={() => { setRenaming(f); setVal(f); setAdding(true); }}><Icon n="rename" size={13} /></button>
          <button type="button" className="ed-iconbtn xs" aria-label={`${tc.removeFolder} ${f}`} title={tc.removeFolder} onClick={() => onAction("remove", f)}><Icon n="close" size={13} /></button>
        </div>
      ))}
      {adding ? (
        <form className="ed-folder-new" onSubmit={(e) => { e.preventDefault(); submit(); }}>
          <input className="ed-input" autoFocus value={val} maxLength={40} aria-label={tc.folderName} placeholder={tc.folderName}
            onChange={(e) => setVal(e.target.value)} onKeyDown={(e) => { if (e.key === "Escape") { e.stopPropagation(); setAdding(false); setRenaming(null); } }} />
          <button type="submit" className="ed-iconbtn xs" aria-label={tc.rename} disabled={!ok(val)}><Icon n="check" size={13} /></button>
        </form>
      ) : <button type="button" className="ed-btn sm ghost" onClick={() => { setAdding(true); setVal(""); }}><Icon n="plus" size={14} />{tc.newFolder}</button>}
    </nav>
  );
}

function MediaDetails({ m, onReplace, onSelect, onCrop, onDelete }: { m: MediaRow; onReplace: () => void; onSelect?: () => void; onCrop: () => void; onDelete: () => void }) {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const working = useStore((s) => s.working);
  const [alt, setAlt] = useState<I18n>(m.alt ?? {});
  const [focal, setFocal] = useState({ x: m.fx ?? 50, y: m.fy ?? 50 });
  const box = useRef<HTMLDivElement>(null);
  const uses = usesOf(m, working, b.site.theme);
  const refLabel = useRefLabel();
  const save = async (patch: { alt?: I18n; fx?: number; fy?: number }) => {
    try {
      await updateMedia(m.file, { alt: m.alt, fx: m.fx, fy: m.fy, folder: m.folder, ...patch });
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
      <p className="ed-hint small" dir="ltr">{m.width}×{m.height} · {fmtBytes(m.bytes + (m.variant_bytes ?? 0), ui)} · {m.type}</p>
      <p className="ed-hint small">{m.variants?.length ? fill(tc.sizes, { w: m.variants.map((v) => v.w).join(" / ") }) : tc.noSizes}</p>
      {m.derived_from ? <p className="ed-hint small"><Icon n="crop" size={12} /> {tc.derived}</p> : null}
      {m.by ? <p className="ed-hint small">{fill(tc.addedBy, { x: m.by })}</p> : null}
      {[b.site.default_lang, ...b.site.extra_langs].map((l) => (
        <label key={l} className="ed-f"><span className="ed-f-l">{t.alt} · {b.languages.find((x) => x.code === l)?.name ?? l}</span>
          <input className="ed-input" dir={b.languages.find((x) => x.code === l)?.dir} value={alt[l] ?? ""} maxLength={160}
            onChange={(e) => setAlt({ ...alt, [l]: e.target.value })} onBlur={() => void save({ alt })} /></label>
      ))}
      {uses.length ? (
        <div className="ed-uses"><span className="ed-f-l">{tc.inUse}</span><ul>{uses.map((u, i) => <li key={i}>{refLabel(u)}</li>)}</ul></div>
      ) : <p className="ed-hint small">{t.unused}</p>}
      <div className="ed-row wrap">
        {onSelect ? <button type="button" className="ed-btn primary sm" onClick={onSelect}><Icon n="check" size={14} />{t.select}</button> : null}
        <button type="button" className="ed-btn sm" onClick={onCrop}><Icon n="crop" size={14} />{tc.crop}</button>
        <button type="button" className="ed-btn sm" disabled={!draftUses(m.url, working).length} onClick={onReplace}><Icon n="copy" size={14} />{t.replaceEverywhere}</button>
        <button type="button" className="ed-btn sm danger" onClick={onDelete} title={uses.length ? tc.delBlocked : ""} aria-describedby={uses.length ? "ed-del-why" : undefined}>
          <Icon n="trash" size={14} />{t.deleteImage}</button>
      </div>
      {uses.length ? <p className="ed-hint small" id="ed-del-why">{tc.delBlocked}</p> : null}
    </div>
  );
}

const RATIOS: [string, number | null][] = [["free", null], ["1:1", 1], ["4:3", 4 / 3], ["16:9", 16 / 9], ["3:4", 3 / 4]];

/** Free crop and quarter-turn rotation in the browser; saved as a new picture (WebP, with its phone sizes). */
function CropDialog({ m, onDone }: { m: MediaRow; onDone: (m: MediaRow | null) => void }) {
  const t = useT();
  const tc = useTC();
  const img = useRef<HTMLImageElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const [crop, setCrop] = useState<Crop>({ x: 0, y: 0, w: m.width, h: m.height, rot: 0 });
  const [ratio, setRatio] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  const [box, setBox] = useState({ w: 1, h: 1 });
  const drag = useRef<{ mode: string; sx: number; sy: number; c: Crop } | null>(null);
  const size = rotatedSize(m.width, m.height, crop.rot);
  useEffect(() => {
    const fit = () => {
      const el = stage.current;
      if (!el) return;
      const k = Math.min((el.clientWidth - 32) / size.w, (el.clientHeight - 32) / size.h);
      setBox({ w: size.w * k, h: size.h * k });
    };
    fit();
    addEventListener("resize", fit);
    return () => removeEventListener("resize", fit);
  }, [size.w, size.h]);
  const k = box.w / size.w;
  const rotate = (d: 1 | -1) => {
    const rot = (crop.rot + d + 4) % 4;
    const s = rotatedSize(m.width, m.height, rot);
    setCrop(ratio ? aspectCrop(ratio, m.width, m.height, rot) : { x: 0, y: 0, w: s.w, h: s.h, rot });
  };
  const setAspect = (r: number | null) => {
    setRatio(r);
    setCrop(r ? aspectCrop(r, m.width, m.height, crop.rot) : { x: 0, y: 0, w: size.w, h: size.h, rot: crop.rot });
  };
  const down = (mode: string) => (e: React.PointerEvent) => {
    e.preventDefault();
    e.stopPropagation();
    (e.target as Element).setPointerCapture(e.pointerId);
    drag.current = { mode, sx: e.clientX, sy: e.clientY, c: crop };
  };
  const move = (e: React.PointerEvent) => {
    const d = drag.current;
    if (!d) return;
    const dx = (e.clientX - d.sx) / k, dy = (e.clientY - d.sy) / k;
    const c = { ...d.c };
    if (d.mode === "move") {
      c.x += dx;
      c.y += dy;
    } else {
      if (d.mode.includes("e")) c.w += dx;
      if (d.mode.includes("s")) c.h += dy;
      if (d.mode.includes("w")) { c.x += dx; c.w -= dx; }
      if (d.mode.includes("n")) { c.y += dy; c.h -= dy; }
      if (ratio) c.h = c.w / ratio;
    }
    setCrop(clampCrop(c, m.width, m.height));
  };
  const keyNudge = (e: React.KeyboardEvent) => {
    const step = e.shiftKey ? 20 : 4;
    const map: Record<string, [number, number]> = { ArrowLeft: [-step, 0], ArrowRight: [step, 0], ArrowUp: [0, -step], ArrowDown: [0, step] };
    const v = map[e.key];
    if (!v) return;
    e.preventDefault();
    setCrop(clampCrop({ ...crop, x: crop.x + v[0], y: crop.y + v[1] }, m.width, m.height));
  };
  const save = async () => {
    if (!img.current) return;
    setBusy(true);
    try {
      const blob = await renderCrop(img.current, crop);
      const out = await uploadCrop(blob, m.file);
      if (out) toast(tc.cropSaved, "ok");
      onDone(out);
    } catch {
      toast(t.failed, "warn");
      setBusy(false);
    }
  };
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={tc.cropTitle} onKeyDown={(e) => e.key === "Escape" && onDone(null)}>
      <div className="ed-dialog-card media crop">
        <div className="ed-dialog-head">
          <h2><Icon n="crop" />{tc.cropTitle}</h2>
          <div className="ed-seg" role="radiogroup" aria-label={tc.crop}>
            {RATIOS.map(([l, r]) => <button key={l} type="button" role="radio" aria-checked={ratio === r} className={ratio === r ? "on" : ""} onClick={() => setAspect(r)}>{l === "free" ? tc.free : l}</button>)}
          </div>
          <button type="button" className="ed-iconbtn" aria-label={tc.rotL} title={tc.rotL} onClick={() => rotate(-1)}><Icon n="rotl" /></button>
          <button type="button" className="ed-iconbtn" aria-label={tc.rotR} title={tc.rotR} onClick={() => rotate(1)}><Icon n="rotr" /></button>
          <span className="ed-hint small" dir="ltr">{crop.w}×{crop.h}</span>
          <button type="button" className="ed-btn primary" disabled={busy} onClick={() => void save()}><Icon n="save" size={16} />{busy ? t.uploading : tc.saveCopy}</button>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={() => onDone(null)}><Icon n="close" /></button>
        </div>
        <p className="ed-note"><Icon n="info" size={14} />{tc.cropNote}</p>
        <div className="ed-crop-stage" ref={stage} onPointerMove={move} onPointerUp={() => { drag.current = null; }}>
          <div className="ed-crop-box" style={{ width: box.w, height: box.h }}>
            <img ref={img} src={m.url} alt="" crossOrigin="anonymous" draggable={false}
              style={{ width: crop.rot % 2 ? box.h : box.w, height: crop.rot % 2 ? box.w : box.h, transform: `translate(-50%,-50%) rotate(${crop.rot * 90}deg)` }} />
            <div className="ed-crop-rect" tabIndex={0} role="slider" aria-label={tc.crop} aria-valuetext={`${crop.x},${crop.y} ${crop.w}×${crop.h}`}
              onKeyDown={keyNudge} onPointerDown={down("move")}
              style={{ left: crop.x * k, top: crop.y * k, width: crop.w * k, height: crop.h * k }}>
              {["nw", "ne", "sw", "se", "n", "s", "e", "w"].map((h) => <span key={h} className={"ed-crop-h h-" + h} onPointerDown={down(h)} />)}
            </div>
          </div>
        </div>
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
  toast(fill(TC() && getState().ui === "ar" ? "اتستبدلت في {n} صفحة" : "Replaced on {n} pages", { n }), "ok");
}

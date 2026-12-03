// «صور جاهزة» (spec 026 gaps): search Unsplash through the Worker (the key stays there), in Arabic or English, with a
// masonry grid of results and the photographer's credit on each. Choosing one hands the slot a hotlinked starter-photo
// reference (never copied, never counted in the 100 MB) and tells Unsplash it was used (download tracking). "No people"
// is on by default: a model must never pass for the clinic's doctor or patient. When the platform's hourly allowance
// is used up the grid says «جرّب بعد شوية» instead of failing.

import { useEffect, useRef, useState } from "react";
import type { Stock } from "../../src/index.ts";
import { ApiError, searchPhotos, usePhoto } from "./api.ts";
import type { PhotoHit } from "./api.ts";
import { Icon } from "./icons.tsx";
import { useStore } from "./state.ts";

const IDEAS: { ar: string; en: string }[] = [
  { ar: "عيادة أسنان", en: "dental clinic" }, { ar: "استقبال", en: "reception" }, { ar: "غرفة انتظار", en: "waiting room" },
  { ar: "أدوات أسنان", en: "dental instruments" }, { ar: "نباتات وضوء", en: "plants light" }, { ar: "تعقيم", en: "sterilization" },
  { ar: "ديكور هادي", en: "calm interior" }, { ar: "مبنى", en: "building" },
];

export function StockSearch({ onPick }: { onPick: (s: Stock) => void }) {
  const ui = useStore((s) => s.ui);
  const ar = ui === "ar";
  const [q, setQ] = useState("");
  const [asked, setAsked] = useState("");
  const [orientation, setOrientation] = useState("");
  const [people, setPeople] = useState(false);
  const [page, setPage] = useState(1);
  const [hits, setHits] = useState<PhotoHit[]>([]);
  const [pages, setPages] = useState(0);
  const [hidden, setHidden] = useState(0);
  const [state, setStateS] = useState<"idle" | "loading" | "done" | "later" | "off" | "error">("idle");
  const [busy, setBusy] = useState<string | null>(null);
  const input = useRef<HTMLInputElement>(null);
  useEffect(() => input.current?.focus(), []);

  const run = async (text: string, pg = 1) => {
    const v = text.trim();
    if (!v) return;
    setAsked(v);
    setPage(pg);
    setStateS("loading");
    try {
      const r = await searchPhotos(v, { orientation: orientation || undefined, page: pg, people });
      setHits(pg === 1 ? r.results : (h) => [...h, ...r.results.filter((x) => !h.some((y) => y.id === x.id))]);
      setPages(r.total_pages);
      setHidden(r.hidden);
      setStateS("done");
    } catch (e) {
      const code = e instanceof ApiError ? e.code : "error";
      setStateS(code === "try_later" ? "later" : code === "photos_off" ? "off" : "error");
    }
  };
  useEffect(() => {
    if (asked) void run(asked);
  }, [orientation, people]);

  const choose = async (h: PhotoHit) => {
    setBusy(h.id);
    usePhoto(h.id).catch(() => null); // Unsplash's download tracking; the choice does not wait for it
    const { thumb: _t, color: _c, alt: _a, ...st } = h;
    onPick(st);
  };

  return (
    <div className="ed-stock">
      <form className="ed-stock-bar" onSubmit={(e) => { e.preventDefault(); void run(q); }}>
        <label className="ed-search light"><Icon n="search" size={16} />
          <input ref={input} type="search" value={q} maxLength={80} placeholder={ar ? "دوّر بالعربي أو الإنجليزي: كرسي أسنان، استقبال…" : "Search: dental chair, reception…"}
            aria-label={ar ? "دوّر على صورة" : "Search photos"} onChange={(e) => setQ(e.target.value)} /></label>
        <label className="ed-mini-sel"><select aria-label={ar ? "الاتجاه" : "Orientation"} value={orientation} onChange={(e) => setOrientation(e.target.value)}>
          <option value="">{ar ? "أي اتجاه" : "Any orientation"}</option>
          <option value="landscape">{ar ? "عرضي" : "Landscape"}</option>
          <option value="portrait">{ar ? "طولي" : "Portrait"}</option>
          <option value="squarish">{ar ? "مربع" : "Square"}</option>
        </select></label>
        <label className="ed-stock-people"><input type="checkbox" checked={!people} onChange={(e) => setPeople(!e.target.checked)} />{ar ? "مفيهاش ناس" : "No people"}</label>
        <button type="submit" className="ed-btn primary" disabled={!q.trim() || state === "loading"}>{ar ? "دوّر" : "Search"}</button>
      </form>
      <p className="ed-hint small ed-stock-note">{ar
        ? "صور مجانية من Unsplash بتتعرض من عندهم (مش بتتحسب من الـ100 ميجا)، واسم المصوّر بيتكتب تحت الصفحة. صورة مبدئية لحد ما تحط صور العيادة الحقيقية."
        : "Free Unsplash photos, shown from Unsplash (not counted in your 100 MB), with the photographer credited at the foot of the page. A starter until the clinic's own photos are in."}</p>
      {state === "idle" ? (
        <div className="ed-stock-ideas">
          <span className="ed-hint small">{ar ? "جرّب:" : "Try:"}</span>
          {IDEAS.map((x) => <button type="button" key={x.en} className="ed-chip-btn" onClick={() => { setQ(x[ar ? "ar" : "en"]); void run(x[ar ? "ar" : "en"]); }}>{x[ar ? "ar" : "en"]}</button>)}
        </div>
      ) : null}
      {state === "later" ? <div className="ed-stock-msg"><Icon n="hours" size={26} /><p><b>{ar ? "جرّب بعد شوية" : "Try again in a little while"}</b></p>
        <p className="ed-hint">{ar ? "البحث في الصور الجاهزة واخد استراحة قصيرة. الصور اللي اتدوّر عليها قبل كده لسه شغالة." : "Photo search is taking a short break. Searches made before still work."}</p></div> : null}
      {state === "off" ? <div className="ed-stock-msg"><p>{ar ? "الصور الجاهزة مش متاحة دلوقتي." : "Stock photos are not available right now."}</p></div> : null}
      {state === "error" ? <div className="ed-stock-msg"><p>{ar ? "حصلت مشكلة في البحث. جرّب تاني." : "The search failed. Try again."}</p></div> : null}
      {state === "done" && !hits.length ? <div className="ed-stock-msg"><p>{ar ? `مفيش نتايج لـ «${asked}». جرّب كلمة أبسط.` : `Nothing for “${asked}”. Try a simpler word.`}</p></div> : null}
      {hits.length && state !== "later" ? (
        <>
          <div className="ed-stock-grid" role="listbox" aria-label={ar ? "نتايج الصور" : "Photo results"}>
            {hits.map((h) => (
              <figure key={h.id} className={"ed-stock-item" + (busy === h.id ? " busy" : "")} style={{ background: h.color ?? undefined, aspectRatio: h.w && h.h ? `${h.w}/${h.h}` : undefined }}>
                <button type="button" role="option" aria-selected={busy === h.id} onClick={() => void choose(h)} aria-label={`${h.alt || (ar ? "صورة" : "Photo")} — ${h.author}`}>
                  <img src={h.thumb} alt="" loading="lazy" />
                  <span className="ed-stock-use">{ar ? "استخدمها" : "Use"}</span>
                </button>
                <figcaption><a href={`${h.author_url}?utm_source=synapse&utm_medium=referral`} target="_blank" rel="noopener noreferrer">{h.author}</a>
                  {h.people ? <span className="ed-badge warn" title={ar ? "فيها ناس" : "Shows people"}>{ar ? "ناس" : "people"}</span> : null}</figcaption>
              </figure>
            ))}
          </div>
          <div className="ed-row ed-stock-foot">
            {hidden && !people ? <span className="ed-hint small">{ar ? `اتشالت ${hidden} صورة فيها ناس.` : `${hidden} photo(s) with people hidden.`}</span> : null}
            {page < pages ? <button type="button" className="ed-btn sm" disabled={state === "loading"} onClick={() => void run(asked, page + 1)}>{ar ? "صور أكتر" : "More photos"}</button> : null}
            <span className="ed-hint small">{ar ? "الصور من" : "Photos from"} <a href="https://unsplash.com/?utm_source=synapse&utm_medium=referral" target="_blank" rel="noopener noreferrer">Unsplash</a></span>
          </div>
        </>
      ) : null}
      {state === "loading" && !hits.length ? <div className="ed-stock-msg"><span className="ed-spin" /></div> : null}
    </div>
  );
}

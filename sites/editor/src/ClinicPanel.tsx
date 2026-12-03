// «الدكاترة والثقة» (spec 026 gaps): the doctors' website profiles — portrait from the library or a starter photo with
// its focal point, professional title, credentials, languages, short bio, featured, order, practising since — and the
// clinic's proof data — rating with its source, founding year, treated cases, accreditations, insurers, ways to pay,
// instalments, branch photos.
// Saved per doctor / once for the proof (SQL checks sites.edit and every value); the canvas shows the change at once.
// Nothing here is ever invented: an empty field is simply not shown on the site.

import { useEffect, useMemo, useState } from "react";
import type { Doctor, I18n, Proof, Stock } from "../../src/index.ts";
import { clinicVertical, PROMISES, promiseLabel } from "../../src/index.ts";
import { ApiError, getProof, listProfiles, saveProfile, saveProof } from "./api.ts";
import type { DoctorProfile, ProfileRow } from "./api.ts";
import { I18nInput, Row, Toggle } from "./controls.tsx";
import { PhotoSlot } from "./PhotoSlot.tsx";
import { Icon } from "./icons.tsx";
import { setState, toast, useStore, useT } from "./state.ts";
import { clamp } from "./util.ts";

type Lang = "ar" | "en";
const L = (ui: string, ar: string, en: string) => (ui === "ar" ? ar : en);
const txt = (m: I18n | null | undefined, lang: string, def: string) => (m ? m[lang] || m[def] || Object.values(m).find(Boolean) || "" : "");
const thumbOf = (src: string | null | undefined, stock: Stock | null | undefined) =>
  src || (stock ? `${stock.url.split("?")[0]}?w=240&h=300&fit=crop&auto=format&q=60` : null);

export default function ClinicPanel() {
  const ui = useStore((s) => s.ui) as Lang;
  const [view, setView] = useState<"doctors" | "trust">("doctors");
  return (
    <div className="ed-panel ed-clinic">
      <div className="ed-left-head"><h2>{L(ui, "الدكاترة والثقة", "Doctors & trust")}</h2></div>
      <div className="ed-seg ed-clinic-tabs" role="tablist">
        <button type="button" role="tab" aria-selected={view === "doctors"} className={view === "doctors" ? "on" : ""} onClick={() => setView("doctors")}>
          {L(ui, "الدكاترة على الموقع", "Doctors on the site")}</button>
        <button type="button" role="tab" aria-selected={view === "trust"} className={view === "trust" ? "on" : ""} onClick={() => setView("trust")}>
          {L(ui, "بيانات الثقة", "Trust data")}</button>
      </div>
      <LangSwitch />
      {view === "doctors" ? <Doctors /> : <Trust />}
    </div>
  );
}

/** The language being edited (also the canvas language). */
function LangSwitch() {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const ui = useStore((s) => s.ui);
  const langs = [b.site.default_lang, ...b.site.extra_langs];
  if (langs.length < 2) return null;
  return (
    <div className="ed-f ed-clinic-lang">
      <span className="ed-hint small">{L(ui, "الكلام بلغة:", "Editing text in:")}</span>
      <div className="ed-seg">{langs.map((l) => (
        <button type="button" key={l} className={lang === l ? "on" : ""} onClick={() => setState({ lang: l })}>{b.languages.find((x) => x.code === l)?.name ?? l}</button>
      ))}</div>
    </div>
  );
}

/** Folds a saved profile into the editor's data snapshot so the canvas renders it at once (as `_site_data` will). */
function applyProfile(id: string, p: DoctorProfile): void {
  setState((s) => {
    if (!s.bundle) return {};
    const doctors = s.bundle.data.doctors.map((d) => {
      if (d.id !== id) return d;
      const title = p.title && Object.values(p.title).some(Boolean) ? p.title : (d as Doctor & { title_app?: I18n }).title_app ?? d.title;
      const out: Doctor & Record<string, unknown> = { ...d, title, photo: p.photo ?? undefined, stock: p.stock ?? undefined, fx: p.fx, fy: p.fy,
        creds: p.creds?.length ? p.creds : undefined, langs: p.langs?.length ? p.langs : undefined, bio: p.bio && Object.keys(p.bio).length ? p.bio : undefined,
        featured: p.featured || undefined, since: p.since ?? undefined };
      for (const k of Object.keys(out)) if (out[k] === undefined) delete out[k];
      return out as Doctor;
    });
    const rank = (d: Doctor) => (d.featured ? 0 : 1);
    const sortOf = new Map(Object.entries(sorts));
    doctors.sort((a, b) => rank(a) - rank(b) || (sortOf.get(a.id) ?? 100) - (sortOf.get(b.id) ?? 100));
    return { bundle: { ...s.bundle, data: { ...s.bundle.data, doctors } } };
  });
}
const sorts: Record<string, number> = {};

function Doctors() {
  const ui = useStore((s) => s.ui) as Lang;
  const t = useT();
  const [rows, setRows] = useState<ProfileRow[] | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const [open, setOpen] = useState<string | null>(null);
  useEffect(() => {
    listProfiles().then((r) => {
      setRows(r.doctors);
      for (const d of r.doctors) sorts[d.id] = d.profile?.sort ?? 100;
    }).catch((e) => setErr(e instanceof ApiError ? e.code : "error"));
  }, []);
  if (err) return <p className="ed-note warn">{t.failed} ({err})</p>;
  if (!rows) return <p className="ed-hint"><span className="ed-spin sm" /> {t.loading}</p>;
  if (!rows.length) return <p className="ed-hint">{L(ui, "مفيش دكاترة في العيادة لسه. ضيفهم من التطبيق (الإعدادات ← الدكاترة).", "No doctors yet. Add them in the app (Settings → Doctors).")}</p>;
  const ordered = [...rows].sort((a, b) => Number(!!b.profile?.featured) - Number(!!a.profile?.featured) || (a.profile?.sort ?? 100) - (b.profile?.sort ?? 100));
  const move = async (id: string, dir: -1 | 1) => {
    const i = ordered.findIndex((r) => r.id === id);
    const j = i + dir;
    if (j < 0 || j >= ordered.length) return;
    const list = [...ordered];
    [list[i], list[j]] = [list[j], list[i]];
    const next = list.map((r, k) => ({ ...r, profile: { ...(r.profile ?? {}), sort: (k + 1) * 10 } }));
    setRows(next);
    for (const r of next) sorts[r.id] = r.profile!.sort!;
    // Only the two that changed place are saved.
    for (const r of [next[i], next[j]]) {
      await saveProfile(r.id, r.profile!).then((x) => applyProfile(r.id, { ...r.profile!, ...x.profile })).catch(() => toast(t.failed, "warn"));
    }
  };
  return (
    <>
      <p className="ed-hint small">{L(ui, "صورة كل دكتور ولقبه ومؤهلاته بتظهر في كل أشكال سكشن الدكاترة. اللي بتسيبه فاضي مش بيظهر.",
        "Each doctor's portrait, title and credentials appear in every doctors section design. Anything left empty is not shown.")}</p>
      <ul className="ed-docs">
        {ordered.map((r, i) => (
          <li key={r.id} className={open === r.id ? "open" : ""}>
            <DoctorRow r={r} first={i === 0} last={i === ordered.length - 1} open={open === r.id} onOpen={() => setOpen(open === r.id ? null : r.id)}
              onMove={(d) => move(r.id, d)} onSaved={(p) => setRows((rs) => rs!.map((x) => (x.id === r.id ? { ...x, profile: p } : x)))} />
          </li>
        ))}
      </ul>
    </>
  );
}

function DoctorRow({ r, first, last, open, onOpen, onMove, onSaved }: { r: ProfileRow; first: boolean; last: boolean; open: boolean; onOpen: () => void; onMove: (d: -1 | 1) => void; onSaved: (p: DoctorProfile) => void }) {
  const ui = useStore((s) => s.ui) as Lang;
  const lang = useStore((s) => s.lang);
  const def = useStore((s) => s.bundle!.site.default_lang);
  const p = r.profile ?? {};
  const th = thumbOf(p.photo, p.stock);
  const name = txt(r.name, lang, def);
  return (
    <>
      <div className="ed-doc-row">
        <button type="button" className="ed-doc-main" onClick={onOpen} aria-expanded={open}>
          <span className="ed-doc-ph">{th ? <img src={th} alt="" /> : <b aria-hidden="true">{name.replace(/^(د\.|دكتور|دكتورة|Dr\.?)\s*/i, "").slice(0, 1)}</b>}</span>
          <span className="ed-doc-t"><b>{name}</b><small>{txt(p.title ?? r.title_app ?? undefined, lang, def) || L(ui, "من غير لقب", "No title")}</small>
            <small className="ed-doc-state">{[th ? L(ui, "صورة ✓", "Photo ✓") : L(ui, "رسم بدل الصورة", "Art plate"), p.creds?.length ? L(ui, `${p.creds.length} مؤهل`, `${p.creds.length} credentials`) : "",
              r.shown_online === false ? L(ui, "مش بيحجز أونلاين", "Not booked online") : ""].filter(Boolean).join(" · ")}</small></span>
        </button>
        {p.featured ? <span className="ed-doc-star" title={L(ui, "مميّز: بيظهر الأول", "Featured: shown first")}>★</span> : null}
        <span className="ed-doc-move">
          <button type="button" className="ed-iconbtn" disabled={first} aria-label={L(ui, "لفوق", "Move up")} onClick={() => onMove(-1)}><Icon n="up" size={14} /></button>
          <button type="button" className="ed-iconbtn flip" disabled={last} aria-label={L(ui, "لتحت", "Move down")} onClick={() => onMove(1)}><Icon n="up" size={14} /></button>
        </span>
      </div>
      {open ? <DoctorForm r={r} onSaved={onSaved} /> : null}
    </>
  );
}

function DoctorForm({ r, onSaved }: { r: ProfileRow; onSaved: (p: DoctorProfile) => void }) {
  const ui = useStore((s) => s.ui) as Lang;
  const t = useT();
  const [p, setP] = useState<DoctorProfile>(() => ({ fx: 50, fy: 35, ...(r.profile ?? {}) }));
  const [busy, setBusy] = useState(false);
  const [dirty, setDirty] = useState(false);
  const set = (patch: Partial<DoctorProfile>) => {
    setP((x) => ({ ...x, ...patch }));
    setDirty(true);
  };
  const save = async () => {
    setBusy(true);
    try {
      const clean: DoctorProfile = { ...p, creds: (p.creds ?? []).filter((c) => Object.values(c).some((v) => v.trim())),
        langs: (p.langs ?? []).map((x) => x.trim()).filter(Boolean).slice(0, 6) };
      const x = await saveProfile(r.id, clean);
      const saved = { ...clean, ...(x.profile ?? x) } as DoctorProfile;
      onSaved(saved);
      applyProfile(r.id, saved);
      setDirty(false);
      toast(L(ui, "اتحفظ — الكارت على الصفحة اتحدّث", "Saved — the card on the page is updated"), "ok");
    } catch (e) {
      toast(`${t.failed} (${e instanceof ApiError ? t.errCodes[e.code] ?? e.code : "error"})`, "warn");
    } finally {
      setBusy(false);
    }
  };
  const year = new Date().getFullYear();
  return (
    <div className="ed-doc-form">
      <PhotoSlot label={L(ui, "صورة الدكتور", "Portrait")} src={p.photo ?? null} stock={p.stock ?? null} fx={p.fx ?? 50} fy={p.fy ?? 35} ratio="4/5" person
        onPick={(src, stock) => set({ photo: src, stock, fx: 50, fy: 35 })} onFocal={(fx, fy) => set({ fx, fy })} onClear={() => set({ photo: null, stock: null })} />
      <Row label={L(ui, "اللقب المهني", "Professional title")} hint={L(ui, "مثلا: استشاري تقويم الأسنان", "e.g. Consultant orthodontist")}>
        <I18nInput value={p.title} max={80} onChange={(v) => set({ title: v ?? {} })} label={L(ui, "اللقب", "Title")} />
      </Row>
      <Row label={L(ui, "المؤهلات (سطر لكل مؤهل)", "Credentials (one per line)")}>
        <div className="ed-creds">
          {(p.creds ?? []).map((c, i) => (
            <div key={i} className="ed-cred">
              <I18nInput value={c} max={120} onChange={(v) => set({ creds: (p.creds ?? []).map((x, j) => (j === i ? v ?? {} : x)) })} label={`${i + 1}`} />
              <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ creds: (p.creds ?? []).filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
            </div>
          ))}
          {(p.creds?.length ?? 0) < 8 ? <button type="button" className="ed-btn sm" onClick={() => set({ creds: [...(p.creds ?? []), {}] })}><Icon n="plus" size={14} />{L(ui, "مؤهل", "Credential")}</button> : null}
        </div>
      </Row>
      <Row label={L(ui, "نبذة قصيرة", "Short bio")}>
        <I18nInput value={p.bio} max={600} multiline onChange={(v) => set({ bio: v ?? {} })} label={L(ui, "نبذة", "Bio")} />
      </Row>
      <Row label={L(ui, "اللغات اللي بيتكلمها", "Languages spoken")} hint={L(ui, "افصل بفاصلة: العربية، English", "Comma separated: Arabic, English")}>
        <input type="text" className="ed-input" dir="auto" value={(p.langs ?? []).join("، ")} maxLength={160}
          onChange={(e) => set({ langs: e.target.value.split(/[,،]/).map((x) => x.trimStart()).slice(0, 6) })} />
      </Row>
      <Row label={L(ui, "بيمارس من سنة", "Practising since")} hint={p.since ? L(ui, `هيظهر: خبرة ${year - p.since} سنة`, `Shows: ${year - p.since} years of experience`) : null}>
        <input type="number" className="ed-input sm" dir="ltr" min={1950} max={year} value={p.since ?? ""} placeholder="2008"
          onChange={(e) => set({ since: e.target.value ? clamp(Number(e.target.value), 1950, year) : null })} />
      </Row>
      <Toggle label={L(ui, "مميّز (يظهر الأول ويتكبّر في شكل «دكتور واحد»)", "Featured (first, and the one in the spotlight design)")} value={p.featured === true} onChange={(v) => set({ featured: v })} />
      <div className="ed-row">
        <button type="button" className="ed-btn primary" disabled={busy || !dirty} onClick={save}>{busy ? t.saving : L(ui, "احفظ الدكتور", "Save doctor")}</button>
        {dirty ? <span className="ed-hint small">{L(ui, "فيه تعديلات مش محفوظة", "Unsaved changes")}</span> : null}
      </div>
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ trust data
function Trust() {
  const ui = useStore((s) => s.ui) as Lang;
  const t = useT();
  const lang = useStore((s) => s.lang);
  const def = useStore((s) => s.bundle!.site.default_lang);
  const [proof, setProof] = useState<Proof | null>(null);
  const vertical = useStore((s) => {
    const home = s.bundle!.pages.find((p) => p.slug === "");
    const d = (home ? s.working[home.id] ?? home.draft : null) as { page?: { vertical?: string } } | null;
    return clinicVertical(s.bundle!.data, d?.page?.vertical);
  });
  const [branches, setBranches] = useState<{ id: string; name: I18n }[]>([]);
  const [dirty, setDirty] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  useEffect(() => {
    getProof().then((r) => {
      setProof(r.proof ?? {});
      setBranches(r.branches ?? []);
    }).catch((e) => setErr(e instanceof ApiError ? e.code : "error"));
  }, []);
  const year = new Date().getFullYear();
  const set = (patch: Partial<Proof>) => {
    setProof((p) => ({ ...(p ?? {}), ...patch }));
    setDirty(true);
  };
  const shown = useMemo(() => {
    if (!proof) return [] as string[];
    const out: string[] = [];
    if (proof.rating?.value && proof.rating.source) out.push(L(ui, `تقييم ${proof.rating.value} على ${proof.rating.source}`, `${proof.rating.value} rating on ${proof.rating.source}`));
    if (proof.founded) out.push(L(ui, `${year - proof.founded} سنة خبرة`, `${year - proof.founded} years`));
    if (proof.cases?.value) out.push(L(ui, `${proof.cases.value} حالة`, `${proof.cases.value} cases`));
    if (proof.insurers?.length) out.push(L(ui, `${proof.insurers.length} شركة تأمين`, `${proof.insurers.length} insurers`));
    if (proof.accreditations?.length) out.push(L(ui, `${proof.accreditations.length} اعتماد`, `${proof.accreditations.length} accreditations`));
    if (proof.payments?.length) out.push(L(ui, `${proof.payments.length} طريقة دفع`, `${proof.payments.length} ways to pay`));
    if (proof.instalments) out.push(L(ui, "تقسيط", "instalments"));
    const np = (proof.promises?.length ?? 0) + (proof.promises_custom?.length ?? 0);
    if (np) out.push(L(ui, `${np} وعد`, `${np} promises`));
    return out;
  }, [proof, ui]);
  if (err) return <p className="ed-note warn">{t.failed} ({err})</p>;
  if (!proof) return <p className="ed-hint"><span className="ed-spin sm" /> {t.loading}</p>;
  const rating = proof.rating ?? null;
  const save = async () => {
    setBusy(true);
    try {
      const clean: Proof = { ...proof };
      if (rating && (!rating.value || !rating.source?.trim())) delete clean.rating;
      if (clean.cases && !clean.cases.value) delete clean.cases;
      clean.insurers = (clean.insurers ?? []).filter((x) => x.name?.trim());
      clean.accreditations = (clean.accreditations ?? []).filter((x) => x.name && Object.values(x.name).some((v) => v.trim()));
      const seen = new Set<string>();
      clean.payments = (clean.payments ?? []).map((x) => x.trim().slice(0, 30)).filter((x) => x && !/[<>]/.test(x) && !seen.has(x.toLowerCase()) && !!seen.add(x.toLowerCase()));
      if (!clean.instalments) delete clean.instalments;
      clean.promises = [...new Set((clean.promises ?? []).filter((k) => PROMISES.some((x) => x.key === k)))].slice(0, 16);
      if (!clean.promises.length) delete clean.promises;
      clean.promises_custom = (clean.promises_custom ?? []).map((x) => Object.fromEntries(Object.entries(x ?? {}).map(([k, v]) => [k, String(v).replace(/[<>]/g, "").trim().slice(0, 80)]).filter(([, v]) => v))).filter((x) => Object.keys(x).length).slice(0, 6);
      if (!clean.promises_custom.length) delete clean.promises_custom;
      const r = await saveProof(clean);
      setProof(r.proof ?? {});
      setState((s) => (s.bundle ? { bundle: { ...s.bundle, data: { ...s.bundle.data, proof: r.proof && Object.keys(r.proof).length ? r.proof : null } } } : {}));
      setDirty(false);
      toast(L(ui, "اتحفظت بيانات الثقة — الصفحة اتحدّثت", "Trust data saved — the page is updated"), "ok");
    } catch (e) {
      toast(`${t.failed} (${e instanceof ApiError ? t.errCodes[e.code] ?? e.code : "error"})`, "warn");
    } finally {
      setBusy(false);
    }
  };
  return (
    <div className="ed-trust">
      <p className="ed-hint small">{L(ui, "أرقام حقيقية بس، باسم مصدرها. اللي تسيبه فاضي بيختفي من الموقع — عمرنا ما بنكتب رقم من عندنا.",
        "Real numbers only, with their source. Anything left empty disappears from the site — we never write a number for you.")}</p>
      {shown.length ? <p className="ed-trust-now">{L(ui, "ظاهر دلوقتي: ", "Shown now: ")}{shown.join(" · ")}</p> : null}

      <h3>{L(ui, "التقييم", "Rating")}</h3>
      <div className="ed-grid2">
        <Row label={L(ui, "التقييم (من 5)", "Score (of 5)")}>
          <input type="number" className="ed-input sm" dir="ltr" min={1} max={5} step={0.1} value={rating?.value ?? ""} placeholder="4.9"
            onChange={(e) => set({ rating: { ...(rating ?? { source: "" }), value: e.target.value ? Math.round(clamp(Number(e.target.value), 1, 5) * 10) / 10 : (undefined as unknown as number) } })} />
        </Row>
        <Row label={L(ui, "عدد التقييمات", "Number of reviews")}>
          <input type="number" className="ed-input sm" dir="ltr" min={0} value={rating?.count ?? ""} placeholder="312"
            onChange={(e) => set({ rating: { ...(rating ?? { value: 0, source: "" }), count: e.target.value ? Math.max(0, Math.round(Number(e.target.value))) : undefined } })} />
        </Row>
      </div>
      <Row label={L(ui, "المصدر", "Source")} hint={L(ui, "اسم المكان اللي التقييم منه، مثلا Google", "Where the rating is from, e.g. Google")}>
        <input type="text" className="ed-input" maxLength={40} value={rating?.source ?? ""} placeholder="Google"
          onChange={(e) => set({ rating: { ...(rating ?? { value: 0 }), source: e.target.value } })} />
      </Row>
      <Row label={L(ui, "رابط التقييمات (اختياري)", "Link to the reviews (optional)")}>
        <input type="url" className="ed-input" dir="ltr" maxLength={300} value={rating?.url ?? ""} placeholder="https://g.page/…"
          onChange={(e) => set({ rating: { ...(rating ?? { value: 0, source: "" }), url: e.target.value || undefined } })} />
      </Row>

      <h3>{L(ui, "الخبرة", "Experience")}</h3>
      <div className="ed-grid2">
        <Row label={L(ui, "سنة الافتتاح", "Year founded")} hint={proof.founded ? L(ui, `هيظهر: ${year - proof.founded} سنة خبرة`, `Shows: ${year - proof.founded} years`) : null}>
          <input type="number" className="ed-input sm" dir="ltr" min={1900} max={year} value={proof.founded ?? ""} placeholder="2009"
            onChange={(e) => set({ founded: e.target.value ? clamp(Math.round(Number(e.target.value)), 1900, year) : undefined })} />
        </Row>
        <Row label={L(ui, "حالات اتعالجت", "Cases treated")}>
          <input type="number" className="ed-input sm" dir="ltr" min={1} value={proof.cases?.value ?? ""} placeholder="12000"
            onChange={(e) => set({ cases: e.target.value ? { ...(proof.cases ?? {}), value: Math.max(1, Math.round(Number(e.target.value))) } : undefined })} />
        </Row>
      </div>
      {proof.cases?.value ? (
        <Row label={L(ui, "وصف الرقم (اختياري)", "Label (optional)")} hint={L(ui, "مثلا: ابتسامة رجعت — وإلا هيظهر «حالة اتعالجت»", "e.g. smiles restored — else «cases treated»")}>
          <I18nInput value={proof.cases.label} max={60} onChange={(v) => set({ cases: { ...proof.cases!, label: v } })} />
        </Row>
      ) : null}

      <h3>{L(ui, "شركات التأمين", "Insurers")}</h3>
      <div className="ed-chiplist">
        {(proof.insurers ?? []).map((x, i) => (
          <span key={i} className="ed-chip-edit">
            <input type="text" className="ed-input sm" maxLength={40} value={x.name} aria-label={L(ui, "اسم الشركة", "Insurer name")}
              onChange={(e) => set({ insurers: (proof.insurers ?? []).map((y, j) => (j === i ? { ...y, name: e.target.value } : y)) })} />
            <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ insurers: (proof.insurers ?? []).filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
          </span>
        ))}
        {(proof.insurers?.length ?? 0) < 40 ? <button type="button" className="ed-btn sm" onClick={() => set({ insurers: [...(proof.insurers ?? []), { name: "" }] })}><Icon n="plus" size={14} />{L(ui, "شركة", "Insurer")}</button> : null}
      </div>

      <h3>{L(ui, "طرق الدفع والتقسيط", "Ways to pay & instalments")}</h3>
      <p className="ed-hint small">{L(ui, "اللي بتقبله فعلًا بس. شرائح «طرق الدفع» وسطور التقسيط في القوالب بتظهر من هنا وبس.",
        "Only what you really accept. The templates' payment chips and instalment lines come from here only.")}</p>
      <div className="ed-chiplist" data-k="payments">
        {(proof.payments ?? []).map((x, i) => (
          <span key={i} className="ed-chip-edit">
            <input type="text" className="ed-input sm" maxLength={30} value={x} aria-label={L(ui, "طريقة الدفع", "Way to pay")}
              onChange={(e) => set({ payments: (proof.payments ?? []).map((y, j) => (j === i ? e.target.value.replace(/[<>]/g, "") : y)) })} />
            <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ payments: (proof.payments ?? []).filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
          </span>
        ))}
        {(proof.payments?.length ?? 0) < 12 ? <button type="button" className="ed-btn sm" onClick={() => set({ payments: [...(proof.payments ?? []), ""] })}><Icon n="plus" size={14} />{L(ui, "طريقة دفع", "Way to pay")}</button> : null}
      </div>
      {(() => {
        const have = new Set((proof.payments ?? []).map((x) => x.trim().toLowerCase()));
        const sug = (ui === "en" ? ["Cash", "Visa", "Mastercard", "Meeza", "InstaPay", "Vodafone Cash", "valU"] : ["كاش", "فيزا", "ماستركارد", "ميزة", "InstaPay", "فودافون كاش", "valU"]).filter((x) => !have.has(x.toLowerCase()));
        return sug.length && (proof.payments?.length ?? 0) < 12 ? (
          <div className="ed-chiplist">
            {sug.map((x) => <button key={x} type="button" className="ed-btn sm ghost" onClick={() => set({ payments: [...(proof.payments ?? []).filter((y) => y.trim()), x].slice(0, 12) })}>+ {x}</button>)}
          </div>
        ) : null;
      })()}
      <Toggle label={L(ui, "العيادة بتقسّط فعلًا (بيظهر سطر «تقسيط» في القوالب)", "The clinic really offers instalments (shows the templates' instalment lines)")}
        value={proof.instalments === true} onChange={(v) => set({ instalments: v || undefined })} />


      <h3>{L(ui, "وعود العيادة", "The clinic's promises")}</h3>
      <p className="ed-hint small">{L(ui, "علّم بس على اللي العيادة بتعمله فعلًا كل يوم. القوالب بتكتب الوعد ده بس لما تعلّم عليه — أي وعد مش متعلّم عليه مش هيظهر في أي صفحة.",
        "Tick only what the clinic really does every day. Templates say a promise only once it is ticked — an unticked promise appears on no page.")}</p>
      <div className="ed-promises">
        {PROMISES.filter((x) => !x.v || x.v.includes(vertical) || (proof.promises ?? []).includes(x.key)).map((x) => {
          const on = (proof.promises ?? []).includes(x.key);
          const lab = promiseLabel(x.key, vertical) ?? x.label;
          return (
            <label key={x.key} className="ed-check">
              <input type="checkbox" checked={on} onChange={(e) => set({ promises: e.target.checked ? [...(proof.promises ?? []), x.key] : (proof.promises ?? []).filter((k) => k !== x.key) })} />
              <span>{txt(lab, ui, "ar")}</span>
            </label>
          );
        })}
      </div>
      {(proof.promises_custom ?? []).map((x, i) => (
        <div key={i} className="ed-cred">
          <I18nInput value={x} max={80} onChange={(v) => set({ promises_custom: (proof.promises_custom ?? []).map((y, j) => (j === i ? v ?? {} : y)) })} label={`${i + 1}`} />
          <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ promises_custom: (proof.promises_custom ?? []).filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
        </div>
      ))}
      {(proof.promises_custom?.length ?? 0) < 6 ? <button type="button" className="ed-btn sm" onClick={() => set({ promises_custom: [...(proof.promises_custom ?? []), {}] })}><Icon n="plus" size={14} />{L(ui, "وعد من عندك", "Your own promise")}</button> : null}

      <h3>{L(ui, "الاعتمادات والعضويات", "Accreditations & memberships")}</h3>
      {(proof.accreditations ?? []).map((x, i) => (
        <div key={i} className="ed-cred">
          <I18nInput value={x.name} max={80} onChange={(v) => set({ accreditations: (proof.accreditations ?? []).map((y, j) => (j === i ? { ...y, name: v ?? {} } : y)) })} label={`${i + 1}`} />
          <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ accreditations: (proof.accreditations ?? []).filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
        </div>
      ))}
      {(proof.accreditations?.length ?? 0) < 12 ? <button type="button" className="ed-btn sm" onClick={() => set({ accreditations: [...(proof.accreditations ?? []), { name: {} }] })}><Icon n="plus" size={14} />{L(ui, "اعتماد", "Accreditation")}</button> : null}

      {branches.length ? <h3>{L(ui, "صور الفروع", "Branch photos")}</h3> : null}
      {branches.map((br) => {
        const bp = proof.branch_photos?.[br.id];
        const setBp = (v: { src?: string | null; stock?: Stock | null; fx?: number; fy?: number } | null) => {
          const all = { ...(proof.branch_photos ?? {}) };
          if (v) all[br.id] = v;
          else delete all[br.id];
          set({ branch_photos: all });
        };
        return (
          <PhotoSlot key={br.id} label={txt(br.name, lang, def)} src={bp?.src ?? null} stock={bp?.stock ?? null} fx={bp?.fx ?? 50} fy={bp?.fy ?? 50} ratio="16/9"
            onPick={(src, stock) => setBp(src ? { src, fx: 50, fy: 50 } : stock ? { stock, fx: 50, fy: 50 } : null)}
            onFocal={(fx, fy) => bp && setBp({ ...bp, fx, fy })} onClear={() => setBp(null)} />
        );
      })}

      <div className="ed-row sticky-save">
        <button type="button" className="ed-btn primary" disabled={busy || !dirty} onClick={save}>{busy ? t.saving : L(ui, "احفظ بيانات الثقة", "Save trust data")}</button>
        {dirty ? <span className="ed-hint small">{L(ui, "فيه تعديلات مش محفوظة", "Unsaved changes")}</span> : null}
      </div>
    </div>
  );
}

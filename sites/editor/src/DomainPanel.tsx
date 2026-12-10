// Infra round: the site's own domain (e.g. www.drahmed-clinic.com instead of drahmed.bondxtech.com). The owner types
// the domain, gets the exact DNS records to add at their registrar (CNAME to the platform's fallback origin, the TXT
// records Cloudflare returns for ownership and the certificate), presses «اتأكد دلوقتي» or waits (the panel checks
// every minute while it is open and the platform checks every hour). The site is served on the domain only after
// Cloudflare verified it. Removing deletes the hostname at Cloudflare. While Cloudflare for SaaS is not enabled for the
// platform the panel says so plainly and creates nothing.

import { useEffect, useState } from "react";
import { ApiError, domainAdd, domainCheck, domainRemove, domainSettings, domainStatus } from "./api.ts";
import type { DomainRecord, DomainState } from "./api.ts";
import { askConfirm } from "./ask.tsx";
import { Icon } from "./icons.tsx";
import { useStore } from "./state.ts";

const ERR: Record<string, [string, string]> = {
  invalid_domain: ["اكتب دومين صحيح، زي www.clinic.com", "Type a valid domain, like www.clinic.com"],
  ip_address: ["اكتب اسم دومين مش رقم IP", "Type a domain name, not an IP address"],
  platform_domain: ["ده دومين المنصة نفسها — اكتب دومين عيادتك", "That is the platform's own domain — type your clinic's"],
  blocked_domain: ["الدومين ده مش مسموح", "This domain is not allowed"],
  too_long: ["الدومين طويل جدًا", "The domain is too long"],
  domain_taken: ["الدومين ده متوصل بموقع تاني", "This domain is connected to another site"],
  domain_exists: ["الموقع متوصل بدومين بالفعل — شيله الأول", "The site already has a domain — remove it first"],
  rate_limited: ["محاولات كتير — جرّب بعد شوية", "Too many tries — try again later"],
  not_allowed: ["محتاج صلاحية نشر الموقع", "You need the permission to publish the site"],
  cloudflare_error: ["حصلت مشكلة مع Cloudflare — جرّب تاني", "Cloudflare did not answer as expected — try again"],
  not_available: ["الخاصية دي لسه مش متاحة", "This is not available yet"],
};

const WHY: Record<DomainRecord["why"], [string, string]> = {
  route: ["يوجّه الدومين لموقعك", "points the domain at your site"],
  ownership: ["يثبت إن الدومين بتاعك", "proves the domain is yours"],
  certificate: ["لشهادة الأمان (https)", "for the security certificate (https)"],
};

export default function DomainPanel() {
  const ui = useStore((s) => s.ui);
  const ar = ui !== "en";
  const [st, setSt] = useState<DomainState | null>(null);
  const [host, setHost] = useState("");
  const [alt, setAlt] = useState(true);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const say = (e: unknown) => {
    const code = e instanceof ApiError ? e.code : "server_error";
    setErr((ERR[code] ?? [`حصل خطأ (${code})`, `Something went wrong (${code})`])[ar ? 0 : 1]);
  };
  const run = async (f: () => Promise<DomainState>) => {
    setBusy(true);
    setErr(null);
    try {
      setSt(await f());
    } catch (e) {
      say(e);
    } finally {
      setBusy(false);
    }
  };
  useEffect(() => { domainStatus().then(setSt).catch(say); }, []);
  // Automatic re-check while waiting for DNS (once a minute, only while this panel is open).
  const pending = st?.domain?.status === "pending";
  useEffect(() => {
    if (!pending) return;
    const t = setInterval(() => { domainCheck().then(setSt).catch(() => null); }, 60_000);
    return () => clearInterval(t);
  }, [pending]);

  const d = st?.domain ?? null;
  const apex = (h: string) => h.split(".").length === 2;
  return (
    <section className="ed-pages ed-pad ed-domain" data-k="domain">
      <h3>{ar ? "دومين خاص بالعيادة" : "Your own domain"}</h3>
      {!st ? <p className="ed-hint small">{ar ? "بنحمّل…" : "Loading…"}</p> : !st.available && !d ? (
        <p className="ed-note"><Icon n="lock" size={14} />{ar
          ? "ربط دومين خاص (زي www.clinic.com) لسه مش متاح على المنصة. موقعك شغال على " + `${st.subdomain}.bondxtech.com` + " — هنبلّغك أول ما الخاصية تشتغل."
          : `Connecting your own domain (like www.clinic.com) is not available on the platform yet. Your site works at ${st.subdomain}.bondxtech.com — we will tell you once it is.`}</p>
      ) : !d ? (
        <>
          <p className="ed-hint small">{ar ? "اكتب الدومين اللي اشتريته (من GoDaddy أو Namecheap أو غيره). هنديك سطور تضيفها عند الشركة دي." : "Type the domain you bought (GoDaddy, Namecheap…). You will get the lines to add there."}</p>
          <div className="ed-row">
            <input className="ed-input" dir="ltr" placeholder="www.your-clinic.com" value={host} maxLength={253} aria-label={ar ? "الدومين" : "Domain"}
              onChange={(e) => setHost(e.target.value)} />
          </div>
          <label className="ed-check"><input type="checkbox" checked={alt} onChange={(e) => setAlt(e.target.checked)} />
            {ar ? "وصّل كمان النسخة من غير www (أو بـ www) وحوّلها للدومين ده" : "Also connect the other form (with / without www) and send it here"}</label>
          <button type="button" className="ed-btn sm primary" disabled={busy || host.trim().length < 4} onClick={() => run(() => domainAdd(host.trim(), alt))}>
            {ar ? "وصّل الدومين" : "Connect the domain"}</button>
        </>
      ) : (
        <>
          <p>
            <b dir="ltr">{d.host}</b>{" · "}
            <span className={"st " + (d.status === "active" ? "ok" : "wait")}>{d.status === "active"
              ? (ar ? "شغّال ✓" : "Live ✓")
              : d.status === "failed" ? (ar ? "متوقف — راجع السطور" : "Stopped — check the records")
              : (ar ? "مستني إعدادات الدومين" : "Waiting for the DNS records")}</span>
          </p>
          {d.status !== "active" ? (
            <>
              <p className="ed-hint small">{ar ? "ضيف السطور دي عند الشركة اللي اشتريت منها الدومين (DNS)، وبعدين دوس «اتأكد دلوقتي». ممكن تاخد من دقايق لساعات." : "Add these lines where you bought the domain (DNS), then press «Check now». It can take minutes to hours."}</p>
              <dl>
                {d.records.map((r, i) => (
                  <div key={i} style={{ display: "contents" }}>
                    <dt><code>{r.type}</code></dt>
                    <dd><code>{r.name}</code> → <code>{r.value}</code><br /><small>{WHY[r.why][ar ? 0 : 1]}
                      {r.type === "CNAME" && apex(r.name) ? (ar ? " — لو الشركة مش بتسمح بـ CNAME على الدومين الأساسي استخدم ALIAS / ANAME" : " — if your registrar refuses a CNAME on the bare domain, use ALIAS / ANAME") : ""}</small></dd>
                  </div>
                ))}
              </dl>
              <button type="button" className="ed-btn sm" disabled={busy} onClick={() => run(domainCheck)}><Icon n="redo" size={14} />{ar ? "اتأكد دلوقتي" : "Check now"}</button>
              {d.checked_at ? <p className="ed-hint small">{ar ? "آخر فحص: " : "Last check: "}{new Date(d.checked_at).toLocaleString(ar ? "ar-EG-u-nu-latn" : "en")}</p> : null}
            </>
          ) : (
            <>
              <p className="ed-hint small">{ar ? "انشر الموقع تاني عشان جوجل والمشاركات يشوفوا العنوان الجديد." : "Publish again so Google and shared links use the new address."}</p>
              <label className="ed-check"><input type="checkbox" checked={d.redirect_subdomain} disabled={busy}
                onChange={(e) => run(() => domainSettings(e.target.checked))} />
                {ar ? `حوّل ${st.subdomain}.bondxtech.com للدومين الجديد (301)` : `Send ${st.subdomain}.bondxtech.com to the new domain (301)`}</label>
            </>
          )}
          {d.alt_host ? <p className="ed-hint small" dir="ltr">{d.alt_host} → {d.host} ({d.alt_status ?? "—"})</p> : null}
          {d.last_error && d.status !== "active" ? <p className="ed-hint small">{d.last_error}</p> : null}
          <button type="button" className="ed-btn sm ghost danger" disabled={busy} onClick={async () => {
            if (await askConfirm(ar ? `تشيل ${d.host}؟ الموقع هيرجع على ${st.subdomain}.bondxtech.com بس.` : `Remove ${d.host}? The site goes back to ${st.subdomain}.bondxtech.com only.`, { danger: true })) run(domainRemove);
          }}><Icon n="trash" size={14} />{ar ? "شيل الدومين" : "Remove the domain"}</button>
        </>
      )}
      {err ? <p className="ed-err small">{err}</p> : null}
    </section>
  );
}

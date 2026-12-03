// A picture slot (spec 026 gaps): the clinic's own picture or a starter photo from «صور جاهزة» («بدّل الصورة»), the
// focal point by click, the photographer's credit and the person-photo warning. Used by the doctors' portraits, the
// branch photos and image elements that hold a starter photo.

import { useRef } from "react";
import type { Stock } from "../../src/index.ts";
import { Icon } from "./icons.tsx";
import { openMedia, useStore } from "./state.ts";
import { clamp } from "./util.ts";

type Lang = "ar" | "en";
const L = (ui: string, ar: string, en: string) => (ui === "ar" ? ar : en);

/** A picture slot: the clinic's own picture or a starter photo («بدّل الصورة»), focal point by click, credit and the
 * person-photo warning. */
export function PhotoSlot({ label, src, stock, fx, fy, ratio, person, onPick, onFocal, onClear }: {
  label: string; src: string | null; stock: Stock | null; fx: number; fy: number; ratio: string; person?: boolean;
  onPick: (src: string | null, stock: Stock | null) => void; onFocal: (fx: number, fy: number) => void; onClear: () => void;
}) {
  const ui = useStore((s) => s.ui) as Lang;
  const box = useRef<HTMLDivElement>(null);
  const view = src || (stock ? `${stock.url.split("?")[0]}?w=600&fit=max&auto=format&q=70` : null);
  const pick = () => openMedia((m) => onPick(m.url, null), (s) => onPick(null, s));
  return (
    <div className="ed-f ed-photo-slot">
      <div className="ed-f-l"><span>{label}</span></div>
      {view ? (
        <div className="ed-ps-view" ref={box} style={{ aspectRatio: ratio }} title={L(ui, "دوس على أهم نقطة في الصورة", "Click the picture's focal point")}
          onClick={(e) => {
            const rc = box.current!.getBoundingClientRect();
            onFocal(Math.round(clamp((e.clientX - rc.left) / rc.width, 0, 1) * 100), Math.round(clamp((e.clientY - rc.top) / rc.height, 0, 1) * 100));
          }}>
          <img src={view} alt="" style={{ objectPosition: `${fx}% ${fy}%` }} />
          <span className="ed-focal" style={{ left: `${fx}%`, top: `${fy}%` }} />
          {stock ? <span className="ed-ps-badge">{L(ui, "صورة مبدئية", "Starter photo")}</span> : null}
        </div>
      ) : (
        <button type="button" className="ed-ps-empty" style={{ aspectRatio: ratio }} onClick={pick}>
          <Icon n="image" size={26} /><span>{L(ui, "مفيش صورة: هيظهر رسم بألوان الثيم", "No picture: a theme art plate shows")}</span>
        </button>
      )}
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm primary" onClick={pick}><Icon n="image" size={14} />{view ? L(ui, "بدّل الصورة", "Replace photo") : L(ui, "اختار صورة", "Choose photo")}</button>
        {view ? <button type="button" className="ed-btn sm ghost" onClick={onClear}>{L(ui, "شيلها", "Remove")}</button> : null}
      </div>
      {stock ? (
        <p className="ed-hint small ed-credit">{L(ui, "تصوير", "Photo by")} <a href={`${stock.author_url}?utm_source=synapse&utm_medium=referral`} target="_blank" rel="noopener noreferrer">{stock.author}</a> {L(ui, "على", "on")} <a href="https://unsplash.com/?utm_source=synapse&utm_medium=referral" target="_blank" rel="noopener noreferrer">Unsplash</a>
          {" — "}{L(ui, "بيتكتب اسمه تحت الصفحة. بدّلها بصورة العيادة لما تجهز.", "credited at the foot of the page. Replace it with the clinic's own when ready.")}</p>
      ) : null}
      {stock?.people || (person && stock) ? (
        <p className="ed-note warn small"><Icon n="eye" size={14} />{person
          ? L(ui, "دي صورة موديل مش الدكتور: الزوار هيفتكروه هو. حط صورة الدكتور الحقيقية، أو سيبها فاضية يظهر رسم.", "This is a model, not the doctor: visitors will think it is them. Use the doctor's real photo, or leave it empty for an art plate.")
          : L(ui, "الصورة فيها ناس: متخليهاش تبان إنها مريض أو دكتور عندك.", "This photo shows people: never let them pass for your patients or doctors.")}</p>
      ) : null}
    </div>
  );
}


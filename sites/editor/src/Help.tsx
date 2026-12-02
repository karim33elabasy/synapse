// "What's new / shortcuts" (spec 025 Phase B leftovers; lazy): what Phases C–D added and every keyboard shortcut.
// Opened from the top bar's help button or the "?" key.

import { useEffect, useRef } from "react";
import { useTC } from "./i18n_c.ts";
import { Icon } from "./icons.tsx";
import { setState, useT } from "./state.ts";

export default function HelpDialog() {
  const t = useT();
  const tc = useTC();
  const first = useRef<HTMLButtonElement>(null);
  const opener = useRef<Element | null>(document.activeElement);
  useEffect(() => {
    first.current?.focus();
    const back = opener.current;
    return () => (back as HTMLElement | null)?.focus?.();
  }, []);
  const close = () => setState({ dialog: null });
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-labelledby="ed-help-h" onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className="ed-dialog-card help">
        <div className="ed-dialog-head">
          <h2 id="ed-help-h"><Icon n="help" />{tc.help}</h2>
          <button type="button" ref={first} className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button>
        </div>
        <div className="ed-help-body">
          <section>
            <h3><Icon n="spark" size={16} />{tc.whatsNew}</h3>
            <ul className="ed-new">{[tc.new1, tc.new2, tc.new3, tc.new4, tc.new5].map((x, i) => <li key={i}>{x}</li>)}</ul>
          </section>
          <section>
            <h3><Icon n="text" size={16} />{tc.shortcutsTitle}</h3>
            <table className="ed-kb"><tbody>
              {tc.kb.map(([k, v]) => <tr key={k}><td><kbd dir="ltr">{k}</kbd></td><td>{v}</td></tr>)}
            </tbody></table>
          </section>
        </div>
      </div>
    </div>
  );
}

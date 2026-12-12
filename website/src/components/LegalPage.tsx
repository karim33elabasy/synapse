import type { ReactNode } from 'react';
import { COMPANY } from '@/lib/site';

export function LegalPage({ title, updated, intro, children }: { title: string; updated: string; intro?: ReactNode; children: ReactNode }) {
  return (
    <main className="pb-24 pt-[120px] lg:pt-[152px]">
      <div className="container-x">
        <div className="grid gap-10 lg:grid-cols-12">
          <header className="min-w-0 lg:col-span-4">
            <p className="eyebrow">Legal</p>
            <h1 className="mt-5 text-balance font-display text-[clamp(36px,4.4vw,56px)] font-semibold leading-[1.03] tracking-[-0.014em]">{title}</h1>
            <p className="mt-5 font-mono text-[12.5px] text-muted">{updated}</p>
            <p className="mt-8 hidden border-t border-line pt-6 text-[14px] leading-relaxed text-muted lg:block">
              BondX is operated by {COMPANY.legal}, {COMPANY.entity}.
              <br />
              {COMPANY.addressLine}
            </p>
          </header>
          <div className="min-w-0 lg:col-span-8 lg:max-w-[760px]">
            {intro && <p className="text-[19px] leading-relaxed text-ink">{intro}</p>}
            <div className={intro ? "legal" : "legal legal-first"}>{children}</div>
            <p className="mt-14 border-t border-line pt-6 text-[14px] leading-relaxed text-muted lg:hidden">
              BondX is operated by {COMPANY.legal}, {COMPANY.entity}. {COMPANY.addressLine}
            </p>
          </div>
        </div>
      </div>
    </main>
  );
}

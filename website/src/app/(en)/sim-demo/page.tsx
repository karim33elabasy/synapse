'use client';

import { useState } from 'react';
import { AdsSim, HeroSim, InboxSim, LifecycleSim, RecallSim, type HeroChannel } from '@/components/sim';

const CHANNELS: { key: HeroChannel; label: string }[] = [
  { key: 'whatsapp', label: 'WhatsApp' },
  { key: 'instagram', label: 'Instagram' },
  { key: 'ads', label: 'your ads' },
  { key: 'website', label: 'your website' },
  { key: 'followup', label: 'follow-ups' },
];

export default function SimDemo() {
  const [ch, setCh] = useState<HeroChannel>('whatsapp');
  return (
    <main style={{ background: '#FBFCFE', minHeight: '100vh', padding: '32px 16px 96px', color: '#0B1235' }}>
      <div style={{ maxWidth: 1120, margin: '0 auto', display: 'grid', gap: 72 }}>
        <section style={{ display: 'grid', gap: 16 }}>
          <h2 style={{ margin: 0, fontSize: 22 }}>HeroSim</h2>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {CHANNELS.map((c) => (
              <button
                key={c.key}
                onClick={() => setCh(c.key)}
                data-ch={c.key}
                style={{ padding: '8px 14px', borderRadius: 999, border: '1px solid #DFE3EE', background: ch === c.key ? '#0B1235' : '#fff', color: ch === c.key ? '#fff' : '#0B1235', cursor: 'pointer' }}
              >
                {c.label}
              </button>
            ))}
          </div>
          <HeroSim channel={ch} />
        </section>
        <section style={{ display: 'grid', gap: 16 }} id="inbox">
          <h2 style={{ margin: 0, fontSize: 22 }}>InboxSim</h2>
          <InboxSim />
        </section>
        <section style={{ display: 'grid', gap: 16 }} id="life">
          <h2 style={{ margin: 0, fontSize: 22 }}>LifecycleSim</h2>
          <LifecycleSim />
        </section>
        <section style={{ display: 'grid', gap: 16 }} id="ads">
          <h2 style={{ margin: 0, fontSize: 22 }}>AdsSim</h2>
          <AdsSim />
        </section>
        <section style={{ display: 'grid', gap: 16 }} id="recall">
          <h2 style={{ margin: 0, fontSize: 22 }}>RecallSim</h2>
          <RecallSim />
        </section>
      </div>
    </main>
  );
}

'use client';

import { useRef, useState } from 'react';
import { Orb, type OrbChannel } from '@/components/orb/Orb';
import { BoAvatar, type BoState } from '@/components/orb/BoAvatar';
import { ChatLauncher } from '@/components/orb/ChatLauncher';

const STATES: BoState[] = ['idle', 'listening', 'thinking', 'talking', 'happy'];

const CH: OrbChannel[] = ['whatsapp', 'instagram', 'ads', 'website', 'followup'];

export default function OrbDemo() {
  const [ch, setCh] = useState<OrbChannel>('whatsapp');
  const heroRef = useRef<HTMLElement>(null);
  return (
    <main className="bg-[#FBFCFE]">
      <section ref={heroRef} className="relative mx-auto flex min-h-[900px] max-md:flex-col max-w-[1280px] items-start px-6 pb-40 pt-16">
        <div className="relative z-10 w-1/2 max-md:w-full">
          <h1 className="text-5xl font-bold text-[#0B1235]">Orb demo</h1>
          <div className="mt-6 flex flex-wrap gap-2">
            {CH.map((c) => (
              <button key={c} onClick={() => setCh(c)} className="rounded-full border border-[#DFE3EE] bg-white px-3 py-1.5 text-sm">
                {c}
              </button>
            ))}
          </div>
        </div>
        <div className="absolute right-0 top-8 z-0 w-[min(720px,100%)] max-md:static max-md:mt-10 max-md:w-full">
          <Orb channel={ch} onSelect={setCh} scrollTargetRef={heroRef} />
        </div>
      </section>
      <div className="relative z-10 mx-auto -mt-52 max-w-[1100px] rounded-3xl border border-[#DFE3EE] bg-white p-10 shadow-xl">
        <p className="text-[#5E6B8C]">Simulation panel placeholder (sits above the orb).</p>
        <div className="mt-8 grid gap-6">
          {[72, 32, 24].map((sz) => (
            <div key={sz} className="flex items-end gap-8">
              {STATES.map((st) => (
                <figure key={st} className="flex flex-col items-center gap-2 text-xs text-[#5E6B8C]">
                  <BoAvatar state={st} size={sz} />
                  {st} {sz}
                </figure>
              ))}
            </div>
          ))}
        </div>
        <div className="h-[1200px]" />
      </div>
      <ChatLauncher />
    </main>
  );
}

import { CalendarDays, FileText, Globe, Receipt, Stethoscope, WifiOff } from 'lucide-react';
import { Reveal } from '../Reveal';
import PlatformDevice from '../ui/platform-device';
import { Section, SectionHead } from './shared';

const CARDS = [
  { icon: CalendarDays, t: 'Appointments', d: 'A calendar per doctor and chair, with confirmations that go out by themselves.' },
  { icon: FileText, t: 'Patient file and x-rays', d: 'History, treatment plan, notes and images in one file, opened in one click.' },
  { icon: Receipt, t: 'Invoices and instalments', d: 'Invoices, payment plans and what is still due, per patient.' },
  { icon: Stethoscope, t: 'Doctor earnings', d: 'What each doctor produced and what is owed, without a spreadsheet.' },
  { icon: Globe, t: 'Clinic website', d: 'A clinic site built in the platform, with booking wired to the same calendar.' },
  { icon: WifiOff, t: 'Works offline', d: 'Keep working when the connection drops. Everything syncs when it returns.' },
];

export function PlatformSection() {
  return (
    <Section className="overflow-x-clip">
      <div className="grid items-center gap-10 lg:grid-cols-12 lg:gap-8">
        <div className="lg:col-span-6">
          <SectionHead
            index="06"
            eyebrow="Underneath it all"
            title="The clinic system the rest runs on."
            lead="Growth only works if the clinic side is solid. The management tools sit on the same record as the inbox and the ads."
          />
          <Reveal delay={0.1}>
            <ul className="mt-10 grid border-l border-t border-line sm:grid-cols-2">
              {CARDS.map(({ icon: Icon, t, d }) => (
                <li key={t} className="flex gap-4 border-b border-r border-line bg-white p-5 sm:block sm:p-6">
                  <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-control bg-tint text-navy">
                    <Icon className="size-5" strokeWidth={1.6} aria-hidden />
                  </span>
                  <div className="min-w-0">
                  <h3 className="font-display text-[18px] font-semibold tracking-[-0.01em] sm:mt-5">{t}</h3>
                  <p className="mt-1.5 text-[14.5px] leading-relaxed text-muted sm:mt-2">{d}</p>
                  </div>
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
        <div className="lg:col-span-6">
          <div className="mx-auto -mb-8 max-w-[560px] lg:-me-16 lg:max-w-none">
            <PlatformDevice />
          </div>
        </div>
      </div>
    </Section>
  );
}

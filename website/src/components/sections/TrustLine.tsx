import { CalendarCheck, WifiOff, Wallet } from 'lucide-react';

const items = [
  { icon: Wallet, t: 'No upfront fee' },
  { icon: CalendarCheck, t: '90 days to prove its value' },
  { icon: WifiOff, t: 'Works offline' },
];

export function TrustLine() {
  return (
    <section aria-label="Terms in short" className="border-y border-line bg-white">
      <div className="container-x">
        <ul className="grid divide-y divide-line sm:grid-cols-3 sm:divide-x sm:divide-y-0 rtl:sm:divide-x-reverse">
          {items.map(({ icon: Icon, t }) => (
            <li key={t} className="flex items-center gap-3 py-5 sm:justify-center">
              <Icon className="size-[18px] text-blue" strokeWidth={1.6} aria-hidden />
              <span className="text-[15px] font-medium text-ink">{t}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}

import { Reveal } from '../Reveal';
import { AdsSimSlot, InboxSimSlot, LifecycleSimSlot, RecallSimSlot } from '../slots';
import { Proof, Section, SectionHead, SimFrame } from './shared';

export function InboxSection() {
  return (
    <Section id="platform">
      <div className="grid items-center gap-14 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-5">
          <SectionHead
            index="02"
            eyebrow="Inbox and assistant"
            title="WhatsApp, Messenger and Instagram in one screen. Answered in seconds."
            lead="Every conversation lands in one inbox, tied to the patient. The assistant answers common questions and books the visit, and says plainly that it is automated."
          />
          <Reveal delay={0.1}>
            <Proof
              items={[
                { k: 'One inbox', v: 'Three channels, one thread per person, shared by the whole front desk.' },
                { k: 'Books for you', v: 'Offers free slots from your calendar and confirms the visit.' },
                { k: 'Knows its limits', v: 'No medical advice. It hands over to a human when it should.' },
              ]}
            />
          </Reveal>
        </div>
        <Reveal className="lg:col-span-7" delay={0.1}>
          <SimFrame caption="Illustrative data">
            <InboxSimSlot />
          </SimFrame>
        </Reveal>
      </div>
    </Section>
  );
}

export function LifecycleSection() {
  return (
    <Section className="border-t border-line bg-white">
      <div className="grid items-center gap-14 lg:grid-cols-12 lg:gap-16">
        <Reveal className="order-2 lg:order-1 lg:col-span-7" delay={0.1}>
          <SimFrame caption="Illustrative data">
            <LifecycleSimSlot />
          </SimFrame>
        </Reveal>
        <div className="order-1 lg:order-2 lg:col-span-5">
          <SectionHead
            index="03"
            eyebrow="Lead to patient"
            title="The same person from the first message to the last visit. One record."
            lead="A lead is not a different thing from a patient. The record that starts with a message carries the booking, the plan, the invoice and the recall."
          />
          <Reveal delay={0.1}>
            <Proof
              items={[
                { k: 'No re-typing', v: 'The name and number from the chat become the patient file.' },
                { k: 'Every stage', v: 'Lead, booked, consulted, in treatment, finished, due for recall.' },
                { k: 'Nobody drops', v: 'Anyone stuck at a stage shows up on the list for that day.' },
              ]}
            />
          </Reveal>
        </div>
      </div>
    </Section>
  );
}

export function AdsSection() {
  return (
    <Section>
      <div className="grid items-center gap-14 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-5">
          <SectionHead
            index="04"
            eyebrow="Ads to revenue"
            title="Not how many messages. How much was collected."
            lead="Each patient keeps the ad they came from. When the invoice is paid, the money is credited back to that campaign, so you see spend against collected revenue."
          />
          <Reveal delay={0.1}>
            <Proof
              items={[
                { k: 'Source kept', v: 'The ad reference from Meta stays on the record for good.' },
                { k: 'Cash, not clicks', v: 'Revenue counts when it is collected, not when it is booked.' },
                { k: 'Per campaign', v: 'Spend, patients and collected revenue side by side.' },
              ]}
            />
          </Reveal>
        </div>
        <Reveal className="lg:col-span-7" delay={0.1}>
          <SimFrame caption="Illustrative data">
            <AdsSimSlot />
          </SimFrame>
        </Reveal>
      </div>
    </Section>
  );
}

export function RecallSection() {
  return (
    <Section className="border-t border-line bg-white">
      <div className="grid gap-10 lg:grid-cols-12 lg:items-end">
        <div className="lg:col-span-7">
          <SectionHead
            index="05"
            eyebrow="Follow-up by treatment"
            title="Root canal done? The crown reminder goes out two weeks later. On its own."
          />
        </div>
        <Reveal className="lg:col-span-5" delay={0.1}>
          <p className="max-w-[48ch] text-[17px] leading-relaxed text-muted">
            Each treatment has its own next step. BondX schedules it when the treatment is marked done and sends it only to patients who agreed to receive messages.
          </p>
        </Reveal>
      </div>
      <Reveal className="mt-14" delay={0.1}>
        <SimFrame caption="Illustrative data">
          <RecallSimSlot />
        </SimFrame>
      </Reveal>
    </Section>
  );
}

'use client';

import type { ReactNode } from 'react';
import { href } from '@/lib/site';
import { Reveal, useT } from './kit';

const MAIL = 'support@bondxtech.com';
const DEL = `mailto:${MAIL}?subject=Delete%20my%20data`;

/** Legal text as published on bondxtech.com; the page shows the visitor's language first. */
function Legal({ title, arTitle, en, ar }: { title: string; arTitle: string; en: ReactNode; ar: ReactNode }) {
  const t = useT();
  const rtl = t.locale === 'ar';
  const enBlock = (
    <section dir="ltr" lang="en" className="legal">
      {rtl && <h2 className="!mt-0 text-[28px]">{title}</h2>}
      {en}
    </section>
  );
  const arBlock = (
    <section dir="rtl" lang="ar" className="legal">
      {!rtl && <h2 className="!mt-0 text-[28px]">{arTitle}</h2>}
      {ar}
    </section>
  );
  return (
    <div className="mx-auto max-w-3xl px-5 pt-14 pb-28 sm:px-8 md:pt-20">
      <Reveal>
        <p className="text-[14px] text-grey">{rtl ? 'آخر تحديث: 6 ديسمبر 2026' : 'Last updated: 6 December 2026'}</p>
        <h1 className="bx-h1 mt-3 font-normal text-ink">{rtl ? arTitle : title}</h1>
      </Reveal>
      <div className="mt-10">{rtl ? arBlock : enBlock}</div>
      <hr className="my-16 border-line" />
      {rtl ? enBlock : arBlock}
    </div>
  );
}

export function PrivacyPage() {
  const l = useT().locale;
  const del = href(l, 'deletion');
  return (
    <Legal
      title="Privacy Policy"
      arTitle="سياسة الخصوصية"
      ar={
        <>
          <p>BondX برنامج لإدارة ونمو العيادات: الحجز وملفات المرضى والفواتير والرسايل على واتساب وماسنجر وإنستجرام. البيانات ملك العيادة، وإحنا بنستخدمها بس عشان نقدّم الخدمة للعيادة.</p>
          <p>بنستقبل رقم أو معرّف الشخص واسمه (لو المنصة بعتته)، والرسايل اللي بعتها للعيادة وحالتها، ولو جه من إعلان بنستقبل مرجع الإعلان. بنستخدمها عشان العيادة ترد وتربط المحادثة بالحجز وتعرف أنهي إعلان جاب مرضى. مابنبيعش أي بيانات.</p>
          <p>
            تقدر تطلب نسخة من بياناتك أو مسحها في أي وقت: <a href={del}>مسح البيانات</a> أو راسلنا على <a href={`mailto:${MAIL}`}>{MAIL}</a>.
          </p>
        </>
      }
      en={
        <>
          <p>BondX is clinic management and growth software used by medical clinics for bookings, patient records, billing and patient messaging on WhatsApp, Facebook Messenger and Instagram. BondX is operated by Bondx LLC. This policy explains what BondX does with personal data received through Meta platforms.</p>
          <h2>Who is responsible</h2>
          <p>Each clinic that uses BondX controls its patients&apos; data. BondX processes that data on the clinic&apos;s behalf, only to provide the service to that clinic.</p>
          <h2>What we receive</h2>
          <ul>
            <li>The person&apos;s platform ID (phone number, Page-scoped ID or Instagram-scoped ID) and, where the platform provides it, their profile name.</li>
            <li>Messages and attachments sent to the clinic, and their delivery and read status.</li>
            <li>If the conversation started from an ad, the ad reference Meta provides.</li>
          </ul>
          <h2>How we use it</h2>
          <p>Only to let the clinic&apos;s staff read and reply to messages, link a conversation to the person&apos;s booking or patient record, send reminders the person agreed to, and measure which ads brought patients to the clinic. We do not sell personal data or use it for any other purpose.</p>
          <h2>Sharing</h2>
          <p>Data is stored with our infrastructure provider (Supabase) and is visible only to the clinic&apos;s authorised staff. Events sent back to Meta contain hashed identifiers only, and a clinic can switch them off for any person.</p>
          <h2>Retention</h2>
          <p>Messages are kept while the clinic uses BondX, or until the person or the clinic asks for deletion.</p>
          <h2>Your rights</h2>
          <p>
            You can ask for a copy of your data or for its deletion at any time. See <a href={del}>Data deletion</a>, or contact the clinic you messaged.
          </p>
          <h2>Contact</h2>
          <p>
            <a href={`mailto:${MAIL}`}>{MAIL}</a> · Bondx LLC, 30 N Gould St, Ste R, Sheridan, WY 82801, USA
          </p>
        </>
      }
    />
  );
}

export function DeletionPage() {
  return (
    <Legal
      title="Data Deletion Instructions"
      arTitle="مسح البيانات"
      ar={
        <ol>
          <li>
            ابعت إيميل على <a href={DEL}>{MAIL}</a> بعنوان «Delete my data».
          </li>
          <li>اكتب اسم العيادة والرقم أو اسم الحساب اللي كلّمتها منه.</li>
          <li>هنرد عليك خلال ٧ أيام ونمسح رسايلك وبياناتك خلال ٣٠ يوم، ما عدا السجلات اللي العيادة لازم تحتفظ بيها بالقانون (زي الملفات الطبية والفواتير).</li>
        </ol>
      }
      en={
        <>
          <p>If you messaged a clinic that uses BondX on WhatsApp, Facebook Messenger or Instagram and want your data deleted:</p>
          <ol>
            <li>
              Email <a href={DEL}>{MAIL}</a> with the subject “Delete my data”.
            </li>
            <li>Include the clinic&apos;s name and the phone number, Facebook name or Instagram username you used.</li>
            <li>We confirm within 7 days and delete your messages, contact details and any linked lead record within 30 days. Records a clinic must keep by law, such as medical or invoice records, are kept only as long as the law requires.</li>
          </ol>
          <p>You can also ask the clinic you contacted; they can delete your conversation from BondX.</p>
        </>
      }
    />
  );
}

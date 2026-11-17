# UI contract: Full patient profile (slice 009)

Built from `docs/DESIGN_SYSTEM.md` components only (`AppCard`, `AppChip`, `AppAlertStrip`, `AppDialog`, `AppSheet`,
`AppPageHeader`, `AppTextField`, `AppSearchField`, `AppEmptyState`). No ad-hoc colours. Every string lives in
`lib/core/strings/patients_strings.dart` (profile, family, alerts, merge, timeline) or
`lib/core/strings/settings_strings.dart` (country and patient rules, payers, flags), in English, Arabic (Egypt),
Arabic (Saudi Arabia) and generic Arabic. Digits are always Western (0–9). Layout uses `EdgeInsetsDirectional`;
phones, IDs, amounts and patient numbers are `Directionality(ltr)` islands. Targets are ≥ 48 dp, contrast AA,
focus order = reading order.

The receptionist rule (R14): **registration does not change**. Name + phone, Enter saves. Everything in this slice
is filled later, on the profile, with one click from where it is needed.

## 1. Profile layout (`/patients/:id`)

Desktop ≥ 1200 px: three zones. 800–1199 px: right column moves under the left one. < 800 px: one column in the
same order. Opening a merged id shows the survivor with a banner "P-00231 was merged into this record on 12 Nov".

```
┌──────────────────────────────────────────────────────────────────────────────────────┐
│ ← Patients    Mona Ahmed Ali   P-00412   ♀ 34 y   📞 0100 123 4567   Registered at Nasr City │
│ ┌──────────────────────────────────────────────────────────────────────────────────┐ │
│ │ ⚠ ALERTS (3)  Allergy: Penicillin · Diabetes · Pregnant (since Mar)          [+] │ │
│ └──────────────────────────────────────────────────────────────────────────────────┘ │
│ [VIP] [Often late]  [+ flag]                                                         │
│ [ Book  Ctrl+B ] [ Check in  Ctrl+I ] [ Collect  Ctrl+P ] [ Edit  F2 ]   [ ⋯ ]       │
├──────────────────────────────────────────┬───────────────────────────────────────────┤
│ DETAILS                          [Edit]  │ FAMILY · 4                     [+ Add]    │
│ National ID  29001011234567 ✓            │ Ahmed Ali (husband)  P-00398   owes 450   │
│ Birth date   1 Jan 1990  · 34 y          │ Omar (son, 9 y)      P-00413   —          │
│ Phone 2      —              [+ Add]      │ Lina (daughter, 6 y) P-00414   owes 120   │
│ Email        —              [+ Add]      │ ─────────────────────────────────────────  │
│ Heard from   Website                     │ Family owes 570 EGP · credit 0             │
│ Notes        Prefers mornings            │                                           │
│                                          │ PAYER                                     │
│                                          │ Misr Insurance · card 77-1029    [Change] │
│                                          │                                           │
│                                          │ CONTACT CONSENT                           │
│                                          │ WhatsApp ✓ agreed   SMS ?   Call ✓   Email │
├──────────────────────────────────────────┴───────────────────────────────────────────┤
│ TIMELINE   [All] [Visits] [Money] [Appointments] [Changes]    Branch: [All ▾]         │
│ Today 10:42  Payment 300 EGP · cash · Nasr City · Sara                                │
│ Today 10:15  Visit with Dr Hany · Scaling                                             │
│ 3 Nov        Appointment booked for 17 Nov · Heliopolis                               │
│ …  (loads older as you scroll)                                                        │
└──────────────────────────────────────────────────────────────────────────────────────┘
```

- **Header line.** Name, patient number, gender symbol **with** word in the tooltip, age (or "≈ 34 y" when estimated),
  primary phone (local form, tap to copy), "Registered at {branch}" (FR-032). With Hijri on: the age line adds the
  Hijri birth date under the Gregorian one.
- **Quick actions.** Always visible, never in a menu. The overflow `⋯` holds Merge with…, Print card, Leave family.
  Each shows its shortcut in the tooltip. Hidden (not greyed) without permission or when the licence is read-only.
- **"Add more" chips.** Empty optional fields show a `[+ Add]` chip in place; click opens the inline field.
  Esc cancels, Enter saves. Nothing on the profile needs a separate edit screen.
- **Edit (F2).** Opens the existing `edit_patient_sheet` with new sections: Identity (national ID, birth date,
  gender), Contact (phone 2, email), Guardian (only under adult age or when set), Payer.

## 2. Alert strip

`PatientAlertStrip` wraps `AppAlertStrip` (danger tone). Shown on the profile header, the booking sheet, the
check-in dialog, the queue card (icon + count only), the visit screen header and the printed visit slip.

| Situation | Shows | Arabic |
|---|---|---|
| With `patients.alerts.view`, alerts exist | ⚠ ALERTS (n) + texts by priority: allergy → medication → chronic → pregnancy → other, joined with " · ", "+2 more" after 2 lines | ⚠ تنبيهات (n) حساسية: بنسلين · سكري |
| Without the permission | ⚠ ALERTS + kind words only: "Allergy · Chronic condition" | ⚠ تنبيهات: حساسية · مرض مزمن |
| No alerts | Nothing (no empty strip). Members who can add see a quiet `[+ Alert]` chip | — |
| Pregnancy due for recheck | Yellow line inside the strip: "Is she still pregnant? [Yes, keep] [No, remove]" (FR-013) | هل ما زالت حاملاً؟ [نعم] [لا، احذف] |

- Never colour alone: icon ⚠, the word ALERTS and the kind words are always present.
- `[+]` opens `AlertSheet`: kind as 5 large chips (pregnancy hidden for male), text field with suggestions
  (Penicillin, Latex, Diabetes, Hypertension, Asthma, Anticoagulants, Heart disease, Hepatitis B/C), Save.
- Printed slip: a black-bordered box "⚠ ALERTS" at the top, readable on a mono thermal printer.

## 3. Family panel

- List of members: name, role, age for children, patient number, balance ("owes 450" / "credit 50" / "—"). Click
  opens their profile. Footer: family totals per currency (FR-006).
- `[+ Add]` opens `AddFamilyMemberSheet`: one search field (name, phone, patient number). Results show
  "Same phone" first. Pick → role chips (mother, father, son, daughter, husband, wife, brother, sister,
  grandparent, grandchild, other) → Save. "New patient" at the bottom registers name + phone (pre-filled with this
  patient's phone) and links in one step.
- **Phone match on registration** (existing `phone_matches_panel`): the "Family member" button now asks only the
  role (one row of chips), then links. Target: under 20 seconds end to end (SC-001).
- Two families: a dialog "Omar is already in another family (3 people). Move Omar to this family?" [Move] [Cancel].
- Leave family: from the overflow, with a one-line reason.

**Guardian chip** (in Details, only under adult age or when set):
- Set: "Guardian: Ahmed Ali (father) · 0100 …" — tap opens the guardian's profile or calls.
- Missing: yellow chip "No guardian · Add" (FR-005). Never blocks booking, check-in or payment.
- Add: pick a family member (one tap), search another patient, or type name + phone + relation.

## 4. Payer, flags, consent

- **Payer.** A combo box: type to filter, "Add «Misr Insurance» as a new payer" as the last row (inline add with
  `patients.edit`). Kind chips appear only when adding (labels per country from `PatientRules.payerKinds`, e.g. EG:
  Insurance, Company, Syndicate; SA: Insurance, Company, Government). Member number field next to it. "Cash" clears.
- **Flags.** Coloured `AppChip`s with the name (colour + word). `[+ flag]` shows the clinic list as toggles.
- **Consent.** Four rows (WhatsApp, SMS, Call, Email): icon, ✓ Agreed / ✕ Refused / ? Unknown as a 3-way
  segmented control, and the address it applies to. "Shared with 2 family members" under a shared phone (SC-007).
  History link opens who/when/how. A refusal shows a small red ✕ next to the phone in the header.

## 5. National ID field

- Label from `PatientRules.nationalIdLabel` (EG "National ID / الرقم القومي"; SA "National ID / Iqama · الهوية /
  الإقامة"; AE "Emirates ID / الهوية الإماراتية"; KW "Civil ID / الرقم المدني"; JO "National number / الرقم الوطني").
- Accepts Arabic-Indic digits, spaces and dashes; shows them normalised, grouped for reading
  (EG `2 900101 12 3456 7`).
- Check on blur: ✓ green tick, or the reason in one line ("ID should be 14 digits", "Check digit does not match").
  Strict blocks Save; loose shows a yellow warning and saves.
- **EG auto-fill.** A valid ID with empty birth date/gender fills both and shows "Filled from the ID · Undo".
  When they disagree with what is typed, show "The ID says 1 Jan 1990, male" with [Use ID] [Keep mine].
- **Duplicate.** "This ID belongs to Mona A. (P-00231). [Open] [Merge…] [Keep both]" (FR-024).

## 6. Timeline

- Groups as `AppChip` filters: All, Visits, Money, Appointments, Changes. Branch dropdown when the clinic has > 1
  branch. Filters persist per user in `device_settings`.
- Each row: time (today → "10:42", this year → "3 Nov", older → "3 Nov 2025"), icon, one-line text, branch chip
  (only for multi-branch), actor. Click opens the source (visit, invoice, appointment).
- Pages of 40, a skeleton row while loading, "Start of record · registered 12 Jan 2024 at Nasr City" at the end.
- Merged records' entries carry a small "from P-00231" tag.

## 7. Merge in three steps (`MergePatientsDialog`, `patients.merge`)

```
Step 1  Pick the other record           Step 2  Compare                              Step 3  Confirm
┌────────────────────────────┐          ┌─────────────────────────────────────────┐   ┌──────────────────────────────┐
│ Merge Mona Ahmed with…     │          │            KEEP (older)     MERGE IN    │   │ ⚠ This cannot be undone.      │
│ [ search name/phone/ID  ]  │   ──►    │            P-00231          P-00412     │──►│ P-00412 will open P-00231.    │
│ Mona A.  P-00231 same ID   │          │ Name     ◉ Mona Ahmed  ○ Mona Ahmed Ali │   │ Reason [ duplicate at desk ]  │
│ Mona Ali P-00519 same phone│          │ Birth    ◉ 1 Jan 1990  ○ —              │   │ Type MERGE to confirm         │
└────────────────────────────┘          │ Phone 2  ○ —           ◉ 0111 222 3333  │   │ [ MERGE            ]          │
                                        │ Visits 4 · Invoices 3 · Payments 5 | 1·1·1  │ [Back]          [Merge]       │
                                        │ Alerts, flags and refusals: all kept     │   └──────────────────────────────┘
                                        └─────────────────────────────────────────┘
```

- Suggestions in step 1 come first from same national ID, then same phone, then similar name.
- Step 2 shows **only differing fields**; the survivor's value is pre-selected. Counts per side so staff see what
  moves. Blockers replace Next with the reason (open queue ticket, already merged).
- Step 3: type MERGE (English) or «دمج» (Arabic); Merge is disabled until it matches. The confirm word follows the
  app language. Done → toast "Merged. P-00412 now opens P-00231." and the survivor's profile opens.

## 8. Settings

### 8.1 Settings → Clinic → Country & patient rules

```
┌──────────────────────────────────────────────────────────────────────┐
│ Country        [ 🇪🇬 Egypt                                   ▾ ]     │
│                Phones +20 · National ID 14 digits · Currency EGP     │
│                Example: 2 900101 12 3456 7 → 1 Jan 1990, male, Cairo │
│ ID check       ( Strict ) ( Warn only ) ( Off )                      │
│ ID label       [ الرقم القومي ]  [ National ID ]                       │
│ Adult age      [ 18 ]  (15–21)                                       │
│ Hijri dates    [ off ]  Show the Hijri date under every date         │
│ Payer kinds    [✓] Insurance [✓] Company [✓] Syndicate [ ] Government│
│ Pregnancy check after [ 10 ] months (6–12)                           │
│ "Heard from" list  Walk-in · Referral · Ad · Website · Other       │
│                                                     [ Save ]         │
└──────────────────────────────────────────────────────────────────────┘
```

- Changing the country fills every other field with that country's defaults and shows "Changed: ID check, Hijri,
  payer kinds. [Undo]". Owner and `settings.clinic` only. Saved through `set_clinic_rules`.
- The example line is live: it runs `NationalIdCheck` on the profile's sample ID, so staff see exactly what will
  happen.

### 8.2 Settings → Payers, Settings → Patient flags

- Table: name (Arabic and English), kind, on/off switch, patients using it. Add inline; no delete (switch off).
- Flags: name, colour from the 8 design-system tag colours, order by drag, on/off.

## 9. Keyboard

| Key | Where | Does |
|---|---|---|
| Ctrl+B / Ctrl+I / Ctrl+P | Profile | Book / Check in / Collect |
| F2 | Profile | Edit |
| Ctrl+Shift+A | Profile | Add alert |
| Ctrl+Shift+F | Profile | Add family member |
| Alt+1…5 | Timeline | Filter group |
| Enter / Esc | Any inline field or sheet | Save / Cancel |

## 10. Read-only licence and permissions

- Every write control above uses `LicenceWriteScope.canWrite(context)` and the permission check; hidden, not
  greyed, as in slice 008. Views, timeline and printing stay.
- Without `patients.alerts.view`: kind words only, no `[+]`, no recheck prompt.
- Without `patients.merge`: no Merge item in the overflow; the duplicate warning shows [Open] and [Keep both] only.

## 11. Strings (excerpt, `patients_strings.dart`)

| Key | en | ar (EG/generic) | ar_SA where different |
|---|---|---|---|
| `alertsTitle` | Alerts | تنبيهات | — |
| `noGuardian` | No guardian · Add | لا يوجد ولي أمر · إضافة | — |
| `familyOwes` | Family owes {amount} | على الأسرة {amount} | — |
| `mergeWarning` | This cannot be undone. | لا يمكن التراجع عن الدمج. | — |
| `mergeConfirmWord` | MERGE | دمج | — |
| `stillPregnant` | Is she still pregnant? | هل ما زالت حاملاً؟ | — |
| `registeredAt` | Registered at {branch} | سُجّل في {branch} | — |
| `nationalIdLabelSA` | National ID / Iqama | — | الهوية / الإقامة |
| `payerSyndicate` | Syndicate | نقابة | — |
| `heardFrom` | Heard about us from | عرفنا عن طريق | عرف عنا من |

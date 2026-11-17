# Tasks: All booking policies and conflicts (slice 010)

**Input**: `specs/010-booking-policies-conflicts/`. The sources are:

- `data-model.md` (DM)
- `contracts/server-contract.md` (SC)
- `contracts/domain-contract.md` (DC)
- `contracts/ui-contract.md` (UI)
- `quickstart.md` (Q1–Q14)
- four case files in `contracts/*.json`
- `supabase-steps.md`
- `notes.md` (already exists; T002 checks and extends it)

The contracts have no § numbers. Each task names the **exact `##` heading** to open.

**Who implements**: Claude Sonnet 5.5, one phase at a time.

- Every task names the file to write and where its contract is.
- **(Opus review)** means: stop and ask the owner to switch to Opus before going on.
- Do not start a phase until the previous **Checkpoint** passes.
- If a task fails twice, write it in `notes.md` under "Left for Opus" and move on.

**Owner's requests**:

1. The reception desk is the first screen. It is one screen, and it is very easy for the receptionist: the app does the thinking, so she needs few taps and no hunting.
2. Doctors can sign in, but only to the room screen.
3. Existing clinics are demo data. Write no compatibility or migration code for old rows.
4. Supabase performance matters:
   - statement-level triggers
   - partial indexes
   - the `EXPLAIN` checks in Polish
5. Save quota: run targeted tests while working, and the full gate once per checkpoint.

## Save context (read this first)

- **Do not read** `spec.md`, `research.md` or `plan.md`. Everything you need is in this file and the four contracts.
- **Do not read a contract whole.** First run `grep -n '^## ' <file>` to get the line numbers, then `sed -n 'A,Bp' <file>` for the one section the task names.
- Never open `*.g.dart` or a whole strings file. Use `grep -n`.
- Record the real paths you find in `notes.md` once, then reuse them instead of searching again. `notes.md` already lists `schema.dart`, `tables.dart`, `upload_classifier.dart` and `app_router.dart`.
- Start each phase in a fresh session. `notes.md` carries the state.
- **Case files** are read directly in tests. There is no helper:
  ```dart
  final cases = jsonDecode(File('specs/010-booking-policies-conflicts/contracts/<name>.json').readAsStringSync());
  ```
  Then loop with one `test(...)` per case, named from the case's `name` (or `id`) field.

## Rules for the implementer

- **Branch**: `010-booking-policies-conflicts`. Never work on `main`. Commit only when the owner asks, with the trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- **Gate**: run it in the background, then wait with `until grep -q EXIT /tmp/gate.log; do sleep 3; done`.
  ```
  rm -f /tmp/gate.log; (dart format --set-exit-if-changed . && flutter analyze && dart run tool/check_ui_rules.dart && bash tool/check_no_stubs.sh && flutter test) > /tmp/gate.log 2>&1; echo EXIT $? >> /tmp/gate.log
  ```
  - Flutter is `/Users/karimelabasy/src/flutter/bin/flutter` if `flutter` is not on PATH.
  - While working, run only `flutter analyze <paths>` and `flutter test <one file>`.
- **Strings**:
  - Never write a literal string in UI.
  - Add keys with `python3 tool/add_strings.py lib/core/strings/<file>.dart ClassName rows.json`.
  - A row is `["ConstName","dotted.key","English",{"ar-EG":"…","ar-SA":"…","ar":"…"}]`.
  - The Arabic in this file uses a feminine voice and is written to work in all three Arabic locales. Use the same text for `ar-EG`, `ar-SA` and `ar` unless a task says otherwise.
  - Put `{}` placeholders in exactly as written.
- **UI checker bans**: `tool/check_ui_rules.dart` rejects the following. Fix the code, never the checker.
  - raw `Colors.*`
  - `EdgeInsets` numbers outside the spacing tokens
  - literal strings in widgets
  - `DateTime.now()`
- **Screens**:
  - Every screen has five data states: loading skeleton, empty, error with retry, offline banner (never blocking), and data.
  - Copy the structure of `lib/features/settings/presentation/money_settings_screen.dart`.
- **Dates and time**:
  - Use `ClinicTime` (`lib/core/utils/clinic_time.dart`) for "now", "today" and the org time zone. Never use `DateTime.now()`.
  - Use Western digits everywhere, including in Arabic.
- **Tables**: use the constants in `lib/core/db/tables.dart` and `lib/core/db/cols/*_cols.dart`. Never write a raw table or column string in Dart outside these files and `*_sql.dart`.
- **get_it**: register everything under the marker `// slice 010 booking` in two files:
  - `lib/core/utils/services_locator.dart`
  - `test/core/utils/services_locator_test.dart`

  Add the marker once, in Phase 2d.
- **Cubits**:
  - `close()` uses `unawaited(sub.cancel())`.
  - Expose state classes with `copyWith`.
  - Never call a repository from a widget.
- **Writes**: hide write buttons with `LicenceWriteScope.canWrite(context)`, and check the permission with `member.can(Permission.x)`.
- **Widget tests**:
  - Feed streams with `Stream.value` or `Stream.multi`. Never use `async*`.
  - Set the window with `tester.view.physicalSize`, and reset it in `addTearDown`.
  - A side sheet needs about 6 × `pump(const Duration(milliseconds: 250))`.
- **Shell files** (`lib/features/shell`): run `git status --short lib/features/shell` first, and give each file its own task.
- **SQL**:
  - Functions are SECURITY DEFINER with `set search_path = ''` and fully qualified names.
  - Raise errors with `raise exception using errcode = 'P0001', message = '<key>'`.
  - Use `array_append`.
  - Never put a `declare` inside an `if`.
  - Revoke helpers from `public, anon, authenticated` unless SC says otherwise.
  - The audit row goes in the same transaction.
  - Policies use `(select auth.uid())` and `(select public.my_org_ids())`.
  - Index every FK column.
- **Migration flow**:
  1. Write the file as `supabase/migrations/20261121<suffix>.sql`.
  2. Apply it with MCP `apply_migration`, project `cusbnavrvygblecvqlcj`. The `name` is the file name without the version and without `.sql`.
  3. Run `get_advisors` for security, then for performance. There must be no new ERROR. Copy the WARNs into `notes.md` under "Advisors".
  4. Add the file name under "Applied migrations" in `notes.md`.

  If the MCP hangs, follow `supabase-steps.md`.
- **pgTAP flow**:
  1. Run `python3 tool/pgtap_wrap.py supabase/tests/<file> > /tmp/run.sql`.
  2. Run it with `execute_sql`. The output arrives as an "error". Every line must be `ok`.
  3. Read the ids you need **before** `set local role authenticated`.
  4. Log the result under "pgTAP" in `notes.md`.
- **Error keys** that the server raises and the app must map, in T009 and T037:
  - `overbook_forbidden`
  - `overbook_off`
  - `immutable_field`
  - `stale_transition`
  - `not_your_room`
  - `forbidden`
  - `bad_key`
  - `bad_value`
  - `bad_scope`

## Format

`- [ ] T000 [P] [USn] what to do, file path, contract section`.

`[P]` means a different file with no open dependency, so the task can run in parallel.

---

## Phase 1: Setup

- [X] T001 Run `git checkout -b 010-booking-policies-conflicts`, or `git checkout 010-booking-policies-conflicts` if the branch exists. Confirm with `git branch --show-current`.
- [X] T002 Check `specs/010-booking-policies-conflicts/notes.md`. It already exists, so do not recreate it.
  - Keep all existing headings.
  - Under "Real paths", add each path below after confirming it with `ls`:
    - `lib/core/region/booking_settings.dart`
    - `lib/core/auth/domain/entities/permission.dart`
    - `lib/core/auth/domain/entities/member_entity.dart`
    - `lib/core/auth/data/member_model.dart`
    - `lib/core/db/cols/` (booking_cols, members_cols, contacts_cols, approvals_cols, visits_cols)
    - `lib/core/approvals/domain/entities/approval.dart`
    - `lib/features/queue/domain/rules/queue_rules.dart`
    - `lib/core/sync/data/synapse_connector.dart`
    - `lib/core/utils/services_locator.dart`
    - `powersync/sync-config.yaml`
    - `supabase/tests/fixtures/permission_keys.txt`
  - Add these two headings if they are missing: "Desk decisions" and "Strings added".
- [X] T003 [P] Create `lib/core/strings/desk_strings.dart` with class `DeskStrings` using add_strings. Rows, as const → key → English → Arabic:
  | Const | Key | English | Arabic |
  |---|---|---|---|
  | deskTitle | desk.title | Reception | الاستقبال |
  | deskWalkIn | desk.walk_in | Walk-in (F2) | حضور مباشر (F2) |
  | deskPhoneBooking | desk.phone_booking | Phone booking (F3) | حجز بالتليفون (F3) |
  | deskSearch | desk.search | Search patients (Ctrl+F) | ابحثي عن مريض (Ctrl+F) |
  | deskNextIn | desk.next_in | Next in | دخّلي اللي بعده |
  | deskOut | desk.out | Out | خرج |
  | deskInRoom | desk.in_room | In room | في الكشف |
  | deskNext | desk.next | Next: {} | التالي: {} |
  | deskWaiting | desk.waiting | waiting {} | منتظر {} |
  | deskReady | desk.ready | Ready | جاهز |
  | deskPeriodLoad | desk.period_load | {}/{} | {}/{} |
  | deskArrivingNow | desk.arriving_now | Arriving now | جايين دلوقتي |
  | deskArrived | desk.arrived | Arrived | وصل |
  | deskDoNow | desk.do_now | Do now | اعملي دلوقتي |
  | deskShowAll | desk.show_all | Show all | اعرضي الكل |
  | deskDayStrip | desk.day_strip | Today | اليوم |
  | deskEmpty | desk.empty | No doctors working now — open schedules | مفيش دكاترة شغالين دلوقتي — افتحي المواعيد |
  | deskAlreadyChanged | desk.already_changed | Already changed — refreshed | اتغيرت قبل كده — اتحدّثت |
  | deskUndo | desk.undo | Undo | تراجع |
  | deskQueueEmpty | desk.queue_empty | No one is waiting | مفيش حد منتظر |
  | deskToPay | desk.to_pay | To pay | للدفع |
  | deskWaitingDoctorServices | desk.waiting_doctor_services | Waiting for doctor's services | في انتظار خدمات الدكتور |
  | deskDoNowDoctorReady | desk.do_now.doctor_ready | Dr {} is ready — send the next patient | د. {} جاهز — دخّلي اللي بعده |
  | deskDoNowRoomEmpty | desk.do_now.room_empty | Dr {}'s room is empty | أوضة د. {} فاضية |
  | deskDoNowToPay | desk.do_now.to_pay | {} has to pay {} | {} عليه {} |
  | deskDoNowLongWait | desk.do_now.long_wait | {} has waited {} min | {} منتظر بقاله {} دقيقة |
  | deskDoNowLateArrival | desk.do_now.late_arrival | {} arrived late | {} وصل متأخر |
  | deskDoNowComplete | desk.do_now.complete_on_arrival | Complete {}'s file | كمّلي ملف {} |
  | deskDoNowConflict | desk.do_now.conflict_open | Booking conflict: {} | تعارض حجز: {} |
  | deskDoNowApproval | desk.do_now.approval_pending | Approval waiting: {} | موافقة منتظرة: {} |
  | deskDoNowConfirmTomorrow | desk.do_now.confirm_tomorrow | Confirm tomorrow's {} bookings | أكّدي حجوزات بكرة ({}) |
  | deskDoNowSyncIssue | desk.do_now.sync_issue | {} items did not sync | {} عناصر ماتزامنتش |
  | deskDoNowCashNotOpened | desk.do_now.cash_not_opened | Open the cash drawer | افتحي الخزنة |
  | deskWalkInFee | desk.walk_in.fee | Fee | الرسوم |
  | deskWalkInDoctor | desk.walk_in.doctor | Doctor | الدكتور |
  | deskWalkInCreate | desk.walk_in.create | Add to queue | ضيفيه للدور |
  | deskPhoneName | desk.phone.name | Name | الاسم |
  | deskPhonePhone | desk.phone.phone | Phone | التليفون |
  | deskPhoneDay | desk.phone.day | Day | اليوم |
  | deskPhoneNextNo | desk.phone.next_no | Next number #{} | الرقم الجاي #{} |
  | deskCompleteTitle | desk.complete.title | Complete patient file | كمّلي ملف المريض |
  | deskOfflinePolicy | desk.offline_policy | Policies can be changed only online | تغيير السياسات محتاج إنترنت |

  Log "desk_strings: N rows" under "Strings added" in `notes.md`.
- [X] T004 [P] Create `lib/core/strings/room_strings.dart` with class `RoomStrings`:
  | Const | Key | English | Arabic |
  |---|---|---|---|
  | roomTitle | room.title | Room | أوضة الكشف |
  | roomCurrent | room.current | Now | دلوقتي |
  | roomNextThree | room.next | Next | اللي بعده |
  | roomReadyForNext | room.ready_for_next | Ready for next | جاهز للي بعده |
  | roomReadySent | room.ready_sent | Reception was told | الاستقبال اتبلغ |
  | roomNoPatient | room.no_patient | No patient in the room | مفيش مريض في الأوضة |
  | roomAge | room.age | {} years | {} سنة |
  | roomAlerts | room.alerts | Alerts | تنبيهات |
  | roomRecordServices | room.record_services | Record services | سجّل الخدمات |
  | roomNotLinked | room.not_linked | Your account is not linked to a doctor. Ask the owner. | حسابك مش مربوط بدكتور. اسأل المالك. |
- [X] T005 [P] Create `lib/core/strings/booking_policy_strings.dart` with class `BookingPolicyStrings`. Do **not** use `policy_strings.dart`, which is the approval policy.
  | Const | Key | English | Arabic |
  |---|---|---|---|
  | bpTitle | booking_policy.title | Booking policies | سياسات الحجز |
  | bpInstitution | booking_policy.level.institution | Institution | المؤسسة |
  | bpBranch | booking_policy.level.branch | Branch | الفرع |
  | bpDepartment | booking_policy.level.department | Department | القسم |
  | bpDoctor | booking_policy.level.doctor | Doctor | الدكتور |
  | bpFrom | booking_policy.from | from {} | من {} |
  | bpDefault | booking_policy.from_default | default | الافتراضي |
  | bpApplyDownTitle | booking_policy.apply_down.title | Apply to lower levels? | تطبّقيها على المستويات الأقل؟ |
  | bpKeepTheirs | booking_policy.apply_down.none | Keep theirs | سيبي إعداداتهم |
  | bpApplyAll | booking_policy.apply_down.all | Apply to all | طبّقي على الكل |
  | bpChoose | booking_policy.apply_down.choose | Choose… | اختاري… |
  | bpFollow | booking_policy.follow | Go back to following | ارجعي للمتابعة |
  | bpSaved | booking_policy.saved | Saved | اتحفظت |
  | bpKeyPolicy | booking_policy.key.policy | How patients book | طريقة الحجز |
  | bpPolicyFixed | booking_policy.policy.fixed_time | Patients get a time | المريض ياخد ميعاد |
  | bpPolicyMixed | booking_policy.policy.mixed | Times and walk-ins | مواعيد وحضور مباشر |
  | bpPolicyPeriod | booking_policy.policy.period | Patients come in a period, first come first served | المريض ييجي في فترة، الأسبق أولاً |
  | bpPolicyOrder | booking_policy.policy.booking_order | Patients come by number | المريض ييجي بالرقم |
  | bpPolicyWalkIn | booking_policy.policy.walk_in | Walk-in only | حضور مباشر بس |
  | bpKeySlot | booking_policy.key.slot_minutes | Minutes per patient | دقايق لكل مريض |
  | bpKeyPeriodMax | booking_policy.key.period_max | Most patients in a period | أقصى عدد في الفترة |
  | bpNoLimit | booking_policy.no_limit | No limit | من غير حد |
  | bpKeyAllowOver | booking_policy.key.allow_over | Allow extra patients | السماح بحالات زيادة |
  | bpKeyOverMax | booking_policy.key.over_max | Most extra patients | أقصى عدد حالات زيادة |
  | bpKeyLate | booking_policy.key.late_after_min | Late after (minutes) | متأخر بعد (دقيقة) |
  | bpKeyFollowUp | booking_policy.key.follow_up_days | Follow-up days | أيام المتابعة |
  | bpKeyQueueRule | booking_policy.key.queue_rule | Queue order | ترتيب الدور |
  | bpQueueFirstDue | booking_policy.queue_rule.first_due | First due goes first | الأقرب ميعاده يدخل الأول |
  | bpQueueBookedWhenDue | booking_policy.queue_rule.booked_when_due | Booked patients first when due | المحجوز يدخل الأول لما ييجي ميعاده |
  | bpQueueBookedAlways | booking_policy.queue_rule.booked_always | Booked patients always first | المحجوز دايماً الأول |
  | bpKeyWalkInsBetween | booking_policy.key.walk_ins_between | Walk-ins between bookings | حضور مباشر بين الحجوزات |
  | bpKeyWorkMode | booking_policy.key.work_mode | Who records services | مين يسجّل الخدمات |
  | bpWorkReception | booking_policy.work_mode.reception_all | Reception records everything | الاستقبال يسجّل كل حاجة |
  | bpWorkDoctor | booking_policy.work_mode.doctor_records | The doctor records services | الدكتور يسجّل الخدمات |
  | bpKeyWaitLimit | booking_policy.key.wait_limit_min | Long wait after (minutes) | انتظار طويل بعد (دقيقة) |
- [X] T006 [P] Append to the existing `lib/core/strings/booking_strings.dart` (class `BookingStrings`, add_strings appends):
  | Const | Key | English | Arabic |
  |---|---|---|---|
  | bookingPeriod | booking.period | Period | الفترة |
  | bookingPeriodLoad | booking.period_load | {}/{} booked | {}/{} محجوز |
  | bookingNo | booking.no | #{} | #{} |
  | bookingFullAddExtra | booking.full_add_extra | Full — Add extra | مكتمل — ضيفي زيادة |
  | bookingFullAskApproval | booking.full_ask_approval | Full — Ask approval | مكتمل — اطلبي موافقة |
  | bookingFullOff | booking.full_off | Full — extras are off | مكتمل — الزيادة مقفولة |
  | bookingOverMaxReached | booking.over_max_reached | Most extras reached | وصل لأقصى زيادة |
  | bookingExtra | booking.extra | Extra | زيادة |
  | bookingExtraReason | booking.extra_reason | Why extra? | ليه زيادة؟ |
  | bookingExtraVip | booking.extra_reason.vip | VIP | شخصية مهمة |
  | bookingExtraEmergency | booking.extra_reason.emergency | Emergency | طوارئ |
  | bookingExtraDoctorAsked | booking.extra_reason.doctor_asked | Doctor asked | الدكتور طلب |
  | bookingExtraFollowUp | booking.extra_reason.follow_up | Follow-up | متابعة |
  | bookingExtraOther | booking.extra_reason.other | Other | سبب تاني |
  | bookingExtraOtherText | booking.extra_reason.other_text | Write the reason | اكتبي السبب |
  | bookingArrivedLate | booking.arrived_late | Arrived late | وصل متأخر |
  | bookingTellPatient | booking.tell_patient | Tell the patient: {} | بلّغي المريض: {} |
  | conflictTitle | conflict.title | Conflicts | التعارضات |
  | conflictTimeClash | conflict.kind.time_clash | Same time | نفس الميعاد |
  | conflictSameNumber | conflict.kind.same_number | Same number #{} | نفس الرقم #{} |
  | conflictOverLimit | conflict.kind.over_limit | Period over limit {}/{} | الفترة زادت {}/{} |
  | conflictPatientTwice | conflict.kind.patient_twice | Patient booked twice | المريض محجوز مرتين |
  | conflictPeriodGone | conflict.kind.period_gone | Period no longer exists | الفترة اتلغت |
  | conflictMove | conflict.move | Move | انقلي |
  | conflictNextNumber | conflict.next_number | Give next number | اديه الرقم الجاي |
  | conflictCancel | conflict.cancel | Cancel | الغي |
  | conflictKeepBoth | conflict.keep_both | Keep both | سيبي الاتنين |
  | conflictSuggested | conflict.suggested | Suggested | مقترح |
  | conflictBookedBy | conflict.booked_by | Booked by {} on {} at {} | حجزه {} من {} الساعة {} |
- [X] T007 [P] Append to `lib/core/strings/error_strings.dart` (class `ErrorStrings`) one row per error key in "Rules for the implementer". Use the key `error.<key>`:
  | Error | English | Arabic |
  |---|---|---|
  | overbook_forbidden | You need "Overbook" or an approval to add an extra patient. | محتاجة صلاحية "حالات زيادة" أو موافقة عشان تضيفي زيادة. |
  | overbook_off | Extra patients are off for this doctor. | الزيادة مقفولة للدكتور ده. |
  | immutable_field | This booking's type can't be changed. Move it instead. | نوع الحجز ده مايتغيرش. انقليه بدل كده. |
  | stale_transition | Already changed — refreshed | اتغيرت قبل كده — اتحدّثت |
  | not_your_room | This is not your room. | دي مش أوضتك. |
  | forbidden | You don't have permission for this. | معندكيش صلاحية للحاجة دي. |
  | bad_key | This setting can't be set at this level. | الإعداد ده مايتعملش على المستوى ده. |
  | bad_value | This value is not allowed. | القيمة دي مش مسموحة. |
  | bad_scope | This branch, department or doctor is not in your clinic. | الفرع أو القسم أو الدكتور ده مش في عيادتك. |

  First, run `grep -n "'error\." lib/core/strings/error_strings.dart` and skip any key that already exists (`forbidden` may).
- [X] T008 [P] Append to `lib/core/strings/approval_strings.dart`:
  - `approvalKindOverbook` | `approval.kind.overbook` | Extra patient | حالة زيادة
  - `approvalOverbookSubject` | `approval.overbook.subject` | Extra for Dr {} on {} | زيادة لـ د. {} يوم {}
- [X] T009 [P] Append the following.
  - To `lib/core/strings/roles_strings.dart`:
    - `roleDoctor` | `roles.preset.doctor` | Doctor | دكتور
    - `roleLinkDoctor` | `roles.link_doctor` | Linked doctor | الدكتور المربوط
  - To `lib/core/strings/permission_strings.dart`, one row per new permission. Follow the existing key shape; run `grep -n "settings.clinic" lib/core/strings/permission_strings.dart` to see it.
    - `appointments.overbook` → Add extra patients | إضافة حالات زيادة
    - `booking.settings` → Change booking policies | تغيير سياسات الحجز
    - `room.use` → Use the room screen | استخدام شاشة الأوضة

  Run `flutter analyze lib/core/strings` after T003–T009.

**Checkpoint**: the gate is green. Log it under "Gate runs" in `notes.md`.

---

## Phase 2: Foundational (blocks every story)

### 2a. Pure domain (no I/O, case-file tests)

- [X] T010 [P] Write `lib/core/region/booking_policy.dart`. Open DC `## \`core/region/booking_policy.dart\``.
  - `enum PolicyLevel { institution, branch, department, doctor }`.
  - `enum PolicyKey` with the 11 keys. Each key has a wire name, a default and `allowedAt(PolicyLevel)`. The DM constraint for `key` is, word for word: "one of the 11 keys in research R1; `work_mode` not at `department`; `wait_limit_min` only institution/branch".
  - `bool validate(Object? value)` checks each key:
    | Key | Allowed values | Default |
    |---|---|---|
    | `policy` | fixed_time\|mixed\|period\|booking_order\|walk_in | fixed_time |
    | `slot_minutes` | 5–480, step 5 | 30 |
    | `period_max` | 1–500 or null | null |
    | `allow_over` | bool | false |
    | `over_max` | 1–50 | 3 |
    | `late_after_min` | 0–240 | 15 |
    | `follow_up_days` | 0–365 | 14 |
    | `queue_rule` | first_due\|booked_when_due\|booked_always | first_due |
    | `walk_ins_between` | bool | true |
    | `work_mode` | reception_all\|doctor_records | reception_all |
    | `wait_limit_min` | 5–180 | 30 |
  - Values are wrapped as `{"v": <value>}`. Add `Object? unwrap(Map<String, dynamic> value)` and `Map<String, dynamic> wrap(Object? v)`.

  Test `test/core/region/booking_policy_test.dart`: every key at every level (`allowedAt`), plus edges for each range (min, max, max+1, a step-5 miss, wrong type).
- [X] T011 Merge the two BookingSettings classes into `lib/core/region/booking_settings.dart`.
  - Make it a plain value class with one field per policy key, plus `Map<PolicyKey, String> from`. The value of `from` is one of `doctor|department|branch|institution|default`.
  - Delete `lib/features/booking/domain/entities/booking_settings.dart` and fix every import (`grep -rln "domain/entities/booking_settings.dart" lib test`).
  - Remove every `doctor_booking_settings` reference from this file.
  - Run `flutter analyze lib/core/region lib/features/booking`.

  Do this before T012, T014 and T016, which use the merged class.
- [X] T012 [P] Write `lib/core/region/policy_resolver.dart`. Open DC `## \`core/region/policy_resolver.dart\``.
  - Signature: `BookingSettings resolve({required List<PolicyRow> rows, required String? branchId, required String doctorId, required String? departmentId})`.
  - `PolicyRow` lives in the same file and has `level, branchId, departmentId, doctorId, key, value, deletedAt`.
  - The order is doctor → department → branch → institution → default.
  - A row with `deletedAt != null` is ignored, because DM says, word for word: "A soft-deleted row = "follow the level above"".
  - A key that is not allowed at a level is skipped at that level.

  Test `test/core/region/policy_resolver_test.dart`:
  - one test per case in `policy-resolver-cases.json`
  - a timing test: 2,000 rows resolve in ≤ 5 ms (median of 20 runs, `Stopwatch`)
- [X] T013 [P] Write `lib/features/booking/domain/rules/booking_numbers.dart`. Open DC `## \`features/booking/domain/rules/booking_numbers.dart\``.
  - Define `class ApptLite` here. Include the fields the case files use: `id, doctorId, branchId, date, periodId, bookingMode, bookingNo, status, contactId, startAt, endAt, isExtra, deletedAt`. Check them with `grep -o '"[a-z_]*":' contracts/numbering-cases.json | sort -u`.
  - `int nextBookingNo(Iterable<ApptLite> appts)` = 1 + max over **all statuses, deleted rows included**. It returns 1 when there are none.

  Test `test/features/booking/domain/rules/booking_numbers_test.dart`: one test per case in `numbering-cases.json`.
- [X] T014 [P] Write `lib/features/booking/domain/rules/period_capacity.dart`. Open DC `## \`features/booking/domain/rules/period_capacity.dart\``.
  - `PeriodLoad load(Iterable<ApptLite> appts, String periodId, int? periodMax)`. Active means not `cancelled`/`no_show` and not deleted. Extras are counted separately (`active`, `extras`, `max`).
  - `enum BookDecision { ok, full_can_overbook, full_needs_approval, full_overbook_off, over_max_reached }`. Write the values in lowerCamelCase in Dart (`fullCanOverbook` …), with the snake_case wire name in a getter.
  - `BookDecision decide(PeriodLoad l, BookingSettings s, {required bool hasOverbook})`:
    - `periodMax == null` or `active < max` → `ok`
    - `!allowOver` → `fullOverbookOff`
    - `extras >= overMax` → `overMaxReached`
    - `hasOverbook` → `fullCanOverbook`
    - otherwise → `fullNeedsApproval`

  Test `test/features/booking/domain/rules/period_capacity_test.dart`: each branch of `decide`, and cancelled, no-show and deleted rows not counted. DM says, word for word: "cancelled and no-show bookings do not count toward `period_max` and are not in any conflict".
- [X] T015 [P] Extend `lib/features/queue/domain/rules/queue_rules.dart`. The real path has `rules/`. Open DC `## \`features/queue/domain/queue_rules.dart\` (extended)`.
  - `double dueKeyFor(QueueInput t, QueueContext ctx)` gains two cases:
    - `period`: the key is the period start, then arrival time
    - `booking_order`: the key is the period start + `booking_no`, and a late arrival goes after the on-time numbers
  - Add `bool isArrivedLate(...)`: arrival > due time + `late_after_min` from the appointment's `policy_snapshot`.
  - Urgent, pinned and manual move are unchanged. Run the existing queue tests to prove it.

  Tests in `test/features/queue/domain/rules/queue_rules_test.dart` (extend; create it if missing): one test per case in `queue-order-cases.json`.
- [X] T016 [P] Write `lib/features/conflicts/domain/conflict_detector.dart` and `lib/features/conflicts/domain/booking_conflict.dart`. Open DC `## \`features/conflicts/domain/conflict_detector.dart\``.
  - `enum ConflictKind { timeClash, sameNumber, overLimit, patientTwice, periodGone }`, with the wire names from DM: "`time_clash` \| `same_number` \| `over_limit` \| `patient_twice` \| `period_gone`".
  - `BookingConflict` has `id, kind, doctorId, branchId, date, periodId, appointmentIds (sorted), detail (Map)`.
  - `PeriodLite` has `id, doctorId, branchId, weekday/date, start, end, deletedAt`. Take its fields from `conflict-cases.json`.
  - `List<BookingConflict> detect({required String orgId, required List<ApptLite> appts, required List<PeriodLite> periods, required BookingSettings settings})`. Cancelled, no-show and deleted bookings are excluded.
  - `String conflictId(orgId, ConflictKind kind, doctorId, branchId, date, List<String> apptIds)` uses the existing `DeterministicId` v5 helper (`grep -rn "class DeterministicId" lib`). The ids are sorted, and the string is built exactly as DM says: "`_uuid_v5(org || kind || doctor || branch || date || array_to_string(sorted ids, ','))`". Copy the separator and order from the existing server helper `_uuid_v5` callers (`grep -rn "_uuid_v5(" supabase/migrations | head`) and from the `expected_id` values in `conflict-cases.json`.

  Test `test/features/conflicts/domain/conflict_detector_test.dart`:
  - one test per case, including the expected ids
  - a timing test: 500 bookings in ≤ 20 ms

### 2b. Server (Opus review)

Each migration follows the migration flow. Open only the SC section named, and use `grep -n` on older migrations to find patterns. Start with `20261120100900_merge_row_profile.sql` for the `do $mig$` exact-anchor shape: each old text must match exactly once, else `raise`.

- [X] T017 `supabase/migrations/20261121100000_booking_policy_settings.sql` (SC `## Migrations (prefix \`20261121\`)`, DM `## 1.`).
  - Create the table with the common pattern, word for word: "`id uuid primary key`, `org_id`, `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `deleted_at`, `server_received_at`, `field_times jsonb`, the `stamp_server_received_at` trigger, `unique (id, org_id)`, composite FKs `(x_id, org_id)`, RLS enabled with one select policy `org_id in (select public.my_org_ids())`, and no write policies".
  - Columns and checks, word for word:
    - `level` text "`institution` \| `branch` \| `department` \| `doctor`"
    - `branch_id` "required for `branch`; null otherwise", composite FK to `branches`
    - `department_id` "required for `department`; null otherwise", composite FK to `departments`
    - `doctor_id` "required for `doctor`; null otherwise", composite FK to `doctors`
    - `key` "one of the 11 keys in research R1; `work_mode` not at `department`; `wait_limit_min` only institution/branch"
    - `value` jsonb "`{"v": <value>}`; validated per key by `_booking_policy_value_ok(key, value)`"
    - Check `booking_policy_settings_scope`: "exactly the scope column for the level is set."
    - Unique live: "`(org_id, level, coalesce(branch_id, department_id, doctor_id), key) where deleted_at is null`"
    - Index: "`(org_id, key, level) where deleted_at is null`", plus indexes on each FK column.
  - `_booking_policy_value_ok(text, jsonb) returns boolean immutable` uses the same ranges as T010.
  - Drop `doctor_booking_settings`, along with any function that references it. Run `grep -rln doctor_booking_settings supabase/migrations` to find them, and rewrite or drop each such function in this file.
- [X] T018 `…100100_appointments_policy_columns.sql` (DM `## 2.`, `## 3.`, `## 4.`).
  - Columns on `appointments`, word for word:
    - `booking_mode` text not null default `'fixed_time'` "`fixed_time` \| `period` \| `booking_order` \| `walk_in`"
    - `period_id` uuid null, "FK `doctor_periods (id, org_id)`; required for `period`, `booking_order`"
    - `booking_no` smallint null, "1–999; required for `booking_order`, null otherwise"
    - `policy_snapshot` jsonb not null default `'{}'`, "keys `policy, slot_minutes, period_max, late_after_min, queue_rule`"
    - `is_extra` boolean not null default false
    - `extra_reason_code` text null, "`vip`, `emergency`, `doctor_asked`, `follow_up`, `other`"
    - `extra_reason_text` text null, "≤ 200; required when code = `other`"
    - `extra_by` uuid null, FK members
    - `extra_approved_by` uuid null, "FK members; null when `extra_by` holds `appointments.overbook`"
    - `extra_approval_id` uuid null, FK approvals
  - Replace `appointments_times`: "times required iff `booking_mode = 'fixed_time'`; `kind = 'walk_in'` ⇒ `booking_mode = 'walk_in'`".
  - Add `appointments_extra`: "`is_extra` ⇒ `extra_reason_code` and `extra_by` not null".
  - Partial indexes (`deleted_at is null`):
    - "`(org_id, doctor_id, branch_id, date, period_id)`"
    - "`(org_id, doctor_id, branch_id, date, period_id, booking_no) where booking_no is not null`"
  - Index each new FK column.
  - **No** unique index on `booking_no`.
  - `contacts.needs_completion` boolean not null default false, with partial index "`(org_id) where needs_completion and deleted_at is null`".
  - `queue_tickets.late_reason` text null, check in (`arrived_late`).
  - `queue_tickets.booking_no` smallint null.
- [X] T019 `…100200_members_doctor_link_and_role.sql` (DM `## 5.`).
  - `members.doctor_id` uuid null, "FK `doctors (id, org_id)`; unique `(org_id, doctor_id) where doctor_id is not null`".
  - The role key check becomes "`('owner','receptionist','accountant','branch_manager','doctor')`".
  - In `seed_org_roles()` only, add the preset `doctor` role with "`room.use, visits.record, patients.view, patients.alerts.view`". Rewrite it with the exact-anchor method.
  - Do **not** backfill existing orgs here; T020 does that.
- [X] T020 `…100300_permissions_overbook_booking_room.sql` (DM `## 9.`).
  - Add three keys to the catalogue: `appointments.overbook`, `booking.settings`, `room.use`.
  - Update `role_template_limits()`, word for word: "Owner has all; Receptionist gets none of the three; Branch manager gets `booking.settings` for own branches".
  - Update `supabase/tests/fixtures/permission_keys.txt` to 25 keys.
  - **At the end** of the file, backfill the `doctor` role for every existing org by calling the same insert that `seed_org_roles()` uses, `on conflict do nothing`.
- [X] T021 [P] `…100400_room_signals.sql` (DM `## 6.`).
  - Use the common pattern.
  - Columns:
    - `branch_id` FK branches
    - `doctor_id` FK doctors
    - `date` date
    - `ready_at` timestamptz null
    - `ready_by` uuid null FK members
    - `cleared_at` timestamptz null
  - The id is "`_uuid_v5(org || branch || doctor || date)`". The app computes it, and the server only needs a matching unique `(org_id, branch_id, doctor_id, date)`.
  - Index "`(org_id, branch_id, date)`", plus FK indexes.
- [X] T022 [P] `…100500_booking_conflicts.sql` (DM `## 7.`).
  - Use the common pattern.
  - Columns:
    - `kind` "`time_clash` \| `same_number` \| `over_limit` \| `patient_twice` \| `period_gone`"
    - `branch_id`, `doctor_id` FKs
    - `date`
    - `period_id` uuid null
    - `appointment_ids` uuid[] "sorted, ≥ 1" (check `cardinality(appointment_ids) >= 1`)
    - `detail` jsonb
    - `status` "`open` \| `closed`"
    - `opened_at`
    - `closed_at` null
    - `closed_reason` "`resolved` \| `day_passed`"
    - `resolved_by` uuid null
  - Indexes "`(org_id, branch_id, status, date)`" and "`(org_id, doctor_id, date)`".
  - If `alerts` has a kind check, add `booking_conflict` to it (`grep -rn "alerts_kind" supabase/migrations`).
- [X] T023 `…100600_detect_booking_conflicts.sql` **(Opus review)**. Open SC `## \`resolve_booking_policy(…)\`` and `## \`detect_booking_conflicts(…)\``.
  - `resolve_booking_policy` is stable, granted to `authenticated`, and returns `{"<key>": {"v":…, "from":…}}` for all 11 keys. "Caller must be a member of `p_org`".
  - `detect_booking_conflicts` is internal and not granted:
    - insert `on conflict (id) do update set status='open', closed_at=null, closed_reason=null`
    - close the missing ones with `closed_reason='resolved'`
    - one alert per newly opened id, `on conflict do nothing`
  - Statement triggers `appointments_detect_conflicts` (AFTER INSERT OR UPDATE, `REFERENCING NEW TABLE AS n` [and `OLD TABLE AS o` for update], FOR EACH STATEMENT) loop over `select distinct org_id, doctor_id, branch_id, date from n` (union `o` on update).
  - `doctor_periods_detect_conflicts` does the same, but only for today and future dates. Use separate INSERT and UPDATE triggers if Postgres refuses transition tables on a combined event.
- [X] T024 [P] `…100700_approvals_overbook.sql` (DM `## 8.`): "Kind check adds `overbook`. `subject_id` = the appointment id; `amount_minor` and `pct` null." Add a check `kind <> 'overbook' or (amount_minor is null and pct is null)`.
- [X] T025 `…100800_rpc_set_booking_policy.sql` **(Opus review)**. Open SC `## \`set_booking_policy(...) returns jsonb\``. Implement:
  - the exact signature
  - the four checks, with the errors `forbidden`, `bad_key`, `bad_value` and `bad_scope`
  - `p_value null` = soft-delete, which means follow
  - `p_apply_down` none / all / choose: soft-delete the same key at the lower levels in scope, all or only `p_apply_ids`
  - the deterministic id from DM: "`_uuid_v5(org_id || ':' || level || ':' || coalesce(scope id,'') || ':' || key)`"
  - one `audit_log` row per changed row, with actions `booking_policy.set` / `booking_policy.follow` and before/after
  - idempotent behaviour
  - the return `{"changed": n, "ids": [...]}`

  Grant to `authenticated`.
- [X] T026 `…100900_merge_row_booking.sql` **(Opus review)**. Open SC `## \`merge_row\` changes (…)`. Use an exact-anchor rewrite (template `20261120100900_merge_row_profile.sql`).
  - Whitelist the new columns of `appointments`, `queue_tickets` and `contacts`, plus all `room_signals` columns.
  - Do **not** whitelist `booking_conflicts` or `booking_policy_settings`.
  - Add every rule in the SC table with its error.
  - The `is_extra` rule also runs when an update changes `is_extra` from false to true. This is the "Keep both" action from FR-043. Note this in the migration comment.
  - `booking_mode`, `period_id` and `policy_snapshot` are insert-only "except via a "move" patch that also sets a new `booking_no`".
  - Do not refuse over-`over_max` or a duplicate `booking_no`.
- [X] T027 [P] `…101000_cron_close_past_conflicts.sql`. Open SC `## \`close_past_booking_conflicts() returns int\``.
  - The function closes rows where `date < (now() at time zone org tz)::date`, with `closed_reason='day_passed'`.
  - Schedule it with `cron.schedule('close-past-booking-conflicts', '30 0 * * *', $$select public.close_past_booking_conflicts()$$)`.
- [X] T028 [P] Write `supabase/tests/010_policy_resolver.test.sql`. It proves every case in `policy-resolver-cases.json`. Embed each case as a `select is(resolve_booking_policy(...), '<expected>'::jsonb)` after inserting its rows. It also proves:
  - apply-down none / all / choose
  - the audit rows
  - `bad_key` and `forbidden`

  Run the pgTAP flow.
- [X] T029 [P] Write `supabase/tests/010_numbering.test.sql`. It proves:
  - a duplicate `booking_no` is accepted
  - a `same_number` conflict opens
  - cancelling one booking closes the conflict with `closed_reason='resolved'`
- [X] T030 [P] Write `supabase/tests/010_conflicts.test.sql`. It proves:
  - every case in `conflict-cases.json`
  - the id equals `expected_id`
  - a conflict re-opens
  - exactly one alert per opening
  - `close_past_booking_conflicts()` closes yesterday's conflicts with `day_passed`
- [X] T031 [P] Write `supabase/tests/010_overbook.test.sql`. It proves:
  - permission → accepted
  - approved overbook approval → accepted
  - neither → `overbook_forbidden`
  - `allow_over=false` → `overbook_off`
  - an approvals row of kind `overbook` with money columns → refused
- [X] T032 [P] Write `supabase/tests/010_doctor_scope.test.sql`. It proves:
  - `not_your_room` on `visits` and `room_signals` for another doctor
  - a doctor's `appointments` insert → `forbidden`
  - role key `doctor` exists for a new org and an old org
  - 25 permission keys equal the fixture file
  - RLS is on, with only a select policy, on `booking_policy_settings`, `room_signals` and `booking_conflicts`
- [X] T033 Run the final `get_advisors` (security and performance) and `list_migrations`, and copy both results into `notes.md`.

### 2c. Sync and local schema

- [X] T034 Edit `powersync/sync-config.yaml`, stream `clinic`. Open SC `## Sync rules (…)`.
  - Add these three queries, word for word:
    - `booking_policy_settings: select * from booking_policy_settings where org_id = bucket.org_id`
    - `room_signals: select * from room_signals where org_id = bucket.org_id and date >= current_date - 1`
    - `booking_conflicts: select * from booking_conflicts where org_id = bucket.org_id and (status = 'open' or closed_at > now() - interval '30 days')`
  - Remove `doctor_booking_settings`.
  - Add a note in `notes.md` that the owner must deploy the sync config.
- [X] T035 Edit `lib/core/db/schema.dart`, `lib/core/db/tables.dart` and the cols files:
  - Add the tables `booking_policy_settings`, `room_signals` and `booking_conflicts`. Store `appointment_ids` as JSON text.
  - Add the new columns to `appointments`, `queue_tickets`, `contacts` and `members` (DM `## 2.`–`## 5.`).
  - Remove `doctor_booking_settings`.
  - Create `lib/core/db/cols/booking_policy_cols.dart`, `room_signals_cols.dart` and `booking_conflicts_cols.dart`. Extend `booking_cols.dart`, `contacts_cols.dart` and `members_cols.dart`, plus the queue ticket cols (`grep -rln "queue_tickets" lib/core/db/cols`).
  - Add local indexes matching the two appointment partial indexes and `(org_id, branch_id, status, date)` on conflicts.
- [X] T036 [P] Update `test/core/db/schema_test.dart`: the new tables and columns are present, and `doctor_booking_settings` is absent.
- [X] T037 [P] Edit `lib/core/sync/data/upload_classifier.dart`:
  - Classify the nine error keys as permanent, user-facing rejections. Copy how an existing key such as `forbidden` is classified.
  - `stale_transition` is shown as "Already changed — refreshed", not as a sync issue.
  - Add a test case for each key in the classifier's existing test file (`grep -rln upload_classifier test`).
- [X] T038 [P] Edit `lib/core/sync/data/synapse_connector.dart`: remove the `doctor_booking_settings` reference. Make sure the new tables upload through `merge_row`, except `booking_conflicts` and `booking_policy_settings`, which are read-only locally (add them to the connector's skip list if one exists).

### 2d. App foundation

- [X] T039 Remove the old booking settings UI: delete `lib/features/booking/presentation/manager/booking_settings_cubit.dart`, `widgets/booking_settings_form.dart` and `widgets/doctor_booking_tab.dart`.
  - Remove their import at `lib/core/router/app_router.dart` (around line 61), along with every use (`grep -rn "BookingSettingsCubit\|DoctorBookingTab\|BookingSettingsForm" lib test`).
  - Delete their tests.
- [X] T040 Remove `doctor_booking_settings` from `lib/features/booking/data/datasources/local_booking_datasource.dart` and `booking_sql.dart`. Settings now come from `PolicyRepository` (T041). Run `grep -rn doctor_booking_settings lib test`; it must print nothing.
- [X] T041 Write `lib/core/region/policy_repository.dart` (abstract) and `lib/core/region/policy_repository_impl.dart`, plus `lib/core/region/policy_sql.dart`.
  - `Stream<List<PolicyRow>> watchRows(orgId)` reads live rows from local SQLite.
  - `Stream<BookingSettings> watchFor({branchId, doctorId})` looks up the doctor's `department_id` and resolves with `PolicyResolver`.
  - `Future<Either<Failure, int>> set({level, branchId, departmentId, doctorId, key, value, applyDown, applyIds})` calls the RPC `set_booking_policy` through Supabase. **Online only**: offline, it returns a failure with `DeskStrings.deskOfflinePolicy`.

  Test `test/core/region/policy_repository_impl_test.dart` with a fake DB.
- [X] T042 [P] Edit `lib/core/approvals/domain/entities/approval.dart`: add `overbook('overbook')` to the kind enum, and show it in the inbox with `ApprovalStrings.approvalKindOverbook`.
- [X] T043 [P] Edit `lib/core/auth/domain/entities/permission.dart`: add `appointmentsOverbook('appointments.overbook')`, `bookingSettings('booking.settings')` and `roomUse('room.use')`. Update the roles group UI `lib/features/roles/presentation/widgets/permission_group_section.dart` so they appear (booking group / room group). Update the permission count test if one exists (`grep -rn "22\b" test/features/roles test/core/auth | head`).
- [X] T044 [P] Edit `lib/core/auth/domain/entities/member_entity.dart` and `lib/core/auth/data/member_model.dart`:
  - Add `String? doctorId`, and `bool get isRoomOnly => can(Permission.roomUse) && !can(Permission.appointmentsManage)`.
  - Add the role key `doctor` wherever role keys are listed (`grep -rn "branch_manager" lib | grep -v strings`).
- [X] T045 [P] Extend `lib/features/booking/domain/entities/appointment_entity.dart` and `data/models/appointment_model.dart` with the DM `## 2.` fields:
  - `bookingMode` (enum `BookingMode { fixedTime, period, bookingOrder, walkIn }` with wire names)
  - `periodId`, `bookingNo`, `policySnapshot` (Map), `isExtra`, `extraReasonCode`, `extraReasonText`, `extraBy`, `extraApprovedBy`, `extraApprovalId`

  Add `ApptLite fromEntity`. Write a model round-trip test.
- [X] T046 [P] Extend `lib/features/queue/domain/entities/ticket_entity.dart` and `data/models/ticket_model.dart` with `lateReason` and `bookingNo`. Extend the contact/patient entity and model with `needsCompletion` (`grep -rln "class Contact" lib/features/patients lib/core | head`).
- [X] T047 Register `PolicyRepository` in get_it under a new marker `// slice 010 booking` in `lib/core/utils/services_locator.dart`, and assert it in `test/core/utils/services_locator_test.dart`.

**Checkpoint (Opus review)**:

- The gate is green.
- `grep -rn doctor_booking_settings lib test powersync` is empty.
- All five pgTAP files are `ok`.
- No new advisor ERROR.

Stop for review.

---

## Phase 3: US3 — Five policies at four levels (P1)

**Goal**: An owner or branch manager sets the booking policy at institution, branch, department or doctor level, with "Apply to lower levels?" and "Go back to following".

**Independent test**: Q1, Q2.

US3 comes before US1 and US2 because every booking needs the resolved policy.

- [X] T048 [P] [US3] Write `lib/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart`.
  - State: a tree of Institution → Branches → Departments → Doctors, read from local SQLite (`branches`, `departments`, `doctors`), with the resolved `BookingSettings` per node and the selected node.
  - Actions:
    - `select(node)`
    - `setValue(key, value, applyDown, applyIds)`, which calls `PolicyRepository.set`
    - `follow(key)`, which sets the value to null
  - A branch manager sees only own branches (`member.branchIds`).

  Test `test/features/settings/presentation/booking_policies/booking_policies_cubit_test.dart` (bloc_test): select, set, follow, offline failure.
- [X] T049 [P] [US3] Write `lib/features/settings/presentation/booking_policies/widgets/policy_tree.dart`. It is the tree list, and each overridden key shows a tag from `BookingPolicyStrings.bpFrom` with the level name, e.g. "from Branch".
- [X] T050 [P] [US3] Write `lib/features/settings/presentation/booking_policies/widgets/policy_key_editor.dart`.
  - Show one row per key allowed at the node's level (`PolicyKey.allowedAt`), with a plain label from T005 and an editor matching the key: segmented control for enums, stepper with step 5 for `slot_minutes`, switch for bools, and a number field with "No limit" for `period_max`.
  - Show "Go back to following" on keys overridden at this level.
- [X] T051 [P] [US3] Write `lib/features/settings/presentation/booking_policies/widgets/apply_down_dialog.dart`. It opens when a level with children is edited and offers [Keep theirs] [Apply to all] [Choose…]. Choose shows a checklist of the lower nodes that override this key.
- [X] T052 [US3] Write `lib/features/settings/presentation/booking_policies/booking_policies_screen.dart`. Use the five data states. Open UI `## Booking policies — \`settings/presentation/booking_policies/\``. Put the tree on the left in LTR and on the right in RTL, and the editor in the other pane.
- [X] T053 [US3] Edit `lib/core/router/app_router.dart`:
  - Add the route `/settings/booking` (`AppRoutes.settingsBooking`), guarded by `_can(context, Permission.bookingSettings)`.
  - Add an entry in `lib/features/settings/presentation/settings_screen.dart`.
  - Remove any route or entry that opened the old doctor booking settings sheet.
- [X] T054 [US3] Write the widget test `test/features/settings/presentation/booking_policies/booking_policies_test.dart`. It covers:
  - the tree shows "from Branch" tags
  - editing at branch level opens the apply-down dialog
  - Keep theirs leaves the doctor's override
  - "Go back to following" calls `follow`
  - offline shows the offline message

**Checkpoint**: the gate is green. Walk Q1 and Q2 on the device and log the result in `notes.md`.

---

## Phase 4: US1 — Book a period, first come first served (P1, MVP)

**Goal**: For a doctor whose policy is `period` or `mixed`, reception books a period (not a time) and sees the load. The booking keeps its rules in `policy_snapshot`.

**Independent test**: Q3.

- [X] T055 [US1] Edit `lib/features/booking/data/datasources/booking_sql.dart` and `local_booking_datasource.dart`:
  - Insert and read the new appointment columns.
  - Add `watchPeriodAppts(doctorId, branchId, date, periodId)` using the partial index columns.
  - Add `watchDoctorPeriods(doctorId, branchId, date)`.
- [X] T056 [US1] Edit `lib/features/booking/domain/usecases/booking_usecases.dart` and `domain/repo/booking_repo.dart` + `data/repo/booking_repo_impl.dart`. Add `BookPeriod(params)`, which:
  1. resolves settings with `PolicyRepository.watchFor(...).first`
  2. builds `policy_snapshot` with exactly the keys "`policy, slot_minutes, period_max, late_after_min, queue_rule`"
  3. sets `booking_mode` (`period`, or `fixed_time` for a time pick in `mixed`), with `period_id` "required for `period`, `booking_order`", and `booking_no` null
  4. runs `decide()`; on `ok` it inserts, and otherwise it returns the decision to the UI (handled in US5)

  Add the params to `domain/params/booking_params.dart`.
- [X] T057 [US1] Edit `lib/features/booking/presentation/manager/book_cubit.dart`:
  - Expose the resolved policy, the periods with load ("18/25"), and the decision.
  - `fixed_time` keeps the existing times grid.
  - `walk_in` policy hides future booking and points to Walk-in.
- [X] T058 [US1] Edit `lib/features/booking/presentation/book_sheet.dart` (and create `widgets/period_list.dart` [P]). Show the period list with load (`BookingStrings.bookingPeriodLoad`) when the policy is `period`, and both times and periods when it is `mixed`. A full period shows its button per the decision; the US5 actions are added later.
- [X] T059 [US1] Edit `lib/features/queue/data/repo/queue_repo_impl.dart` (and `queue_sql.dart`). Feed `dueKeyFor` with the appointment's `booking_mode`, `period_id` start and `policy_snapshot.queue_rule`, so that a period's patients are ordered by arrival.
- [X] T060 [P] [US1] Tests:
  - `test/features/booking/presentation/manager/book_cubit_period_test.dart`: snapshot keys, load counts, and `walk_in` hiding
  - `test/features/booking/domain/usecases/book_period_test.dart`: the inserted row has the right `booking_mode`, `period_id` and snapshot

**Checkpoint**: the gate is green. Walk Q3.

---

## Phase 5: US2 — Booking order (P1)

**Goal**: For a `booking_order` doctor, each booking gets the next number in the period. The queue follows the numbers, and late arrivals are marked.

**Independent test**: Q8 (and the number part of Q3).

- [X] T061 [US2] In `BookPeriod` (T056), for `booking_order`, set `booking_no = nextBookingNo(all appts of that doctor/branch/date/period, deleted included)`. The rule is "1–999; required for `booking_order`". Show "#19" (`DeskStrings.deskPhoneNextNo`) before saving.
- [X] T062 [US2] On arrival, in `lib/features/queue/data/repo/queue_repo_impl.dart` where a ticket is created from an appointment:
  - Copy `booking_no` into the ticket.
  - Set `late_reason = 'arrived_late'` when `isArrivedLate(...)` is true.
- [X] T063 [P] [US2] Edit `lib/features/booking/presentation/widgets/day_grid.dart` and the queue list item in `lib/features/queue/presentation/queue_screen.dart`. Show `#n` and an "Arrived late" chip.
- [X] T064 [P] [US2] Tests:
  - `test/features/booking/domain/usecases/book_order_number_test.dart`: the next number counts cancelled and deleted bookings
  - `test/features/queue/data/repo/queue_late_test.dart`: `late_reason` and `booking_no` copied, and the order follows the `queue-order-cases` booking_order cases

**Checkpoint**: the gate is green. Walk Q8.

---

## Phase 6: US4 — Reception desk, the first screen (P1, MVP)

**Goal**: One screen with Walk-in (F2), Phone booking (F3), doctor cards with Next in / Out, Arriving now, Do now, and the day strip. It reads local SQLite only. It replaces Today as `/`.

**Independent test**: Q4–Q7.

- [X] T065 [P] [US4] Write `lib/features/desk/domain/desk_snapshot.dart`. Open DC `## \`features/desk/domain/\``. It defines `DeskSnapshot { doctors, tickets, appts, unpaidVisits, roomSignals, conflicts, approvals, now }` plus the small lite types it needs (`DoctorLite`, `TicketLite`, `UnpaidVisit`, `RoomSignalLite`, `ApprovalLite`).
- [X] T066 [P] [US4] Write `lib/features/desk/domain/do_now.dart`:
  - `List<DoNowItem> doNow(DeskSnapshot s, BookingSettings branchSettings)`.
  - There are 11 kinds, ranked in this order: doctor_ready, room_empty, to_pay, long_wait (`wait_limit_min`), late_arrival, complete_on_arrival, conflict_open, approval_pending, confirm_tomorrow (only after 12:00 clinic time), sync_issue, cash_not_opened.
  - `DoNowItem.id` is stable (`'$kind:$subjectId'`), and each item has one primary action enum.

  Test `test/features/desk/domain/do_now_test.dart`: each kind appears when it should and not otherwise, the rank order, and confirm_tomorrow at 11:59 vs 12:00.
- [X] T067 [P] [US4] Write `lib/features/desk/domain/to_pay.dart`: `List<ToPayRow> toPay(DeskSnapshot s)` returns, word for word from DM, "visits with items and invoice missing or balance > 0". Test `test/features/desk/domain/to_pay_test.dart`.
- [X] T068 [P] [US4] Write `lib/features/desk/domain/next_in.dart`:
  - `sealed class NextInResult { Done(undo), Changed(), QueueEmpty() }`.
  - `NextInPlan planNextIn(DeskSnapshot s, String doctorId, String? expectedInRoomTicketId)` is pure. It returns the ticket going out (if any), the ticket going in (the first by `dueKeyFor`), the appointment status changes, and whether to clear the room signal.

  Test `test/features/desk/domain/next_in_test.dart`: normal, empty queue, and expected id mismatch → Changed.
- [X] T069 [US4] Write `lib/features/desk/data/desk_sql.dart` + `local_desk_datasource.dart` + `lib/features/desk/data/desk_repository_impl.dart` (abstract in `lib/features/desk/domain/desk_repository.dart`).
  - `Stream<DeskSnapshot> watch(branchId, date)` combines the local watches for today's doctors working now, tickets, appts, unpaid visits, room_signals, open conflicts and pending approvals.
  - `Future<NextInResult> applyNextIn(plan)` runs **one SQLite write transaction with compare-and-set**: `update … where id = ? and status = <expected>`. If any update changes 0 rows, it rolls back and returns `Changed()`.
  - `undo(token)` is valid for 5 s and writes the reverse with `undo_of` set.
  - `out(doctorId)` marks the in-room ticket done.

  Test `test/features/desk/data/desk_repository_impl_test.dart` with an in-memory DB: compare-and-set race → Changed, undo within 5 s, undo after 5 s refused.
- [X] T070 [US4] Write `lib/features/desk/presentation/manager/desk_cubit.dart`. It holds the snapshot, the doNow list, the toPay rows and `branchSettings` (`PolicyRepository.watchFor` with branch only), with methods `nextIn`, `undo`, `out`, `arrived` and `act(DoNowItem)`. Register it in get_it under `// slice 010 booking`. Test `test/features/desk/presentation/manager/desk_cubit_test.dart`.
- [X] T071 [P] [US4] Write `lib/features/desk/presentation/widgets/doctor_card.dart`. Show name · room · In room · Next: #12 · waiting 4 · [Next in] [Out] · Ready badge · period 18/25 · conflict chip. When `work_mode = doctor_records` and the doctor has not yet recorded services, show "Waiting for doctor's services".
- [X] T072 [P] [US4] Write `lib/features/desk/presentation/widgets/do_now_list.dart`. Show at most 7 items, then "Show all". Each item has one primary action. Place the list on the right in LTR and on the left in RTL.
- [X] T073 [P] [US4] Write `lib/features/desk/presentation/widgets/arriving_now.dart` (due within 30 min, with [Arrived]) and `widgets/day_strip.dart` (extras ringed).
- [X] T074 [P] [US4] Write `lib/features/desk/presentation/widgets/desk_walk_in_sheet.dart`. Reuse `lib/features/queue/presentation/manager/walk_in_cubit.dart` and extend it.
  - The sheet has: patient search or new (name + phone), the doctor (only those working now), and the fee.
  - In one transaction it creates the appointment with `booking_mode='walk_in'` and `kind='walk_in'`, the ticket, and the visit fee item.
  - A known patient takes ≤ 3 taps.
- [X] T075 [P] [US4] Write `lib/features/desk/presentation/widgets/phone_booking_sheet.dart`.
  - Fields: name + phone only, which creates or uses a contact with `needs_completion=true`; the doctor; the day.
  - It shows the doctor's policy: a times grid (fixed), a period list with load, or the next number "#19". It reuses `BookPeriod`.
- [X] T076 [P] [US4] Write `lib/features/desk/presentation/widgets/complete_on_arrival_form.dart`. When [Arrived] is pressed on a `needs_completion` contact, this short form opens first. Saving the required profile fields clears `needs_completion`.
- [X] T077 [US4] Write `lib/features/desk/presentation/desk_page.dart`. Open UI `## Desk (one screen) — …` and `## Shortcuts`.
  - The top bar has branch · date · sync dot · F2 · F3 · search.
  - Use the five data states: a skeleton for ≤ 300 ms, the empty text `deskEmpty`, and an offline banner that never blocks.
  - Shortcuts via `Shortcuts`/`Actions`: F2, F3, Ctrl+F, Enter on a focused card = Next in, Ctrl+Z within 5 s = Undo.
  - Snackbars: "Already changed — refreshed" on Changed, and Undo for 5 s on Done.
- [X] T078 [US4] Edit `lib/core/router/app_router.dart`:
  - Add `AppRoutes.desk = '/'` as the initial route (lines ~334 and ~369 now point to today). Guard it with `appointments.manage` or `queue.manage`.
  - Move Today to `/today`, which is kept until Polish removes it.
  - Run `git status --short lib/features/shell` before the next task.
- [X] T079 [US4] Edit the shell navigation file that lists Today (`grep -rln "AppRoutes.today" lib/features/shell`). Point the first item to the Desk with `DeskStrings.deskTitle`, and show the open-conflicts badge count.
- [X] T080 [P] [US4] Write widget tests:
  - `test/features/desk/presentation/doctor_card_test.dart`: idle, ready, conflict, full
  - `test/features/desk/presentation/do_now_list_test.dart`: max 7 then Show all; RTL side
  - `test/features/desk/presentation/desk_page_test.dart`: F2 opens walk-in, F3 opens phone booking, Enter = Next in, Changed snackbar, Undo

**Checkpoint (Opus review)**: the gate is green. Walk Q4–Q7, including walk-in ≤ 20 s offline. This is the MVP; stop for review.

---

## Phase 7: US5 — Overbooking (P2)

**Goal**: A full period can take extra patients. A holder of "Overbook" adds one with a reason; anyone else asks for approval. It is refused when `allow_over` is off.

**Independent test**: Q9.

- [X] T081 [P] [US5] Write `lib/features/booking/presentation/widgets/extra_reason_picker.dart`. Use the codes "`vip`, `emergency`, `doctor_asked`, `follow_up`, `other`". Text is "≤ 200; required when code = `other`".
- [X] T082 [US5] Edit `book_cubit.dart` and `book_sheet.dart`, and the desk phone booking sheet (T075). Map the decision to the UI:
  - `fullCanOverbook` → "Full — Add extra". It needs a reason, then inserts with `is_extra=true`, `extra_reason_code`, `extra_reason_text` and `extra_by` = the member.
  - `fullNeedsApproval` → "Full — Ask approval". It needs a reason, then `askApproval(kind: overbook, subjectId: <new appointment id>)` (`lib/core/approvals/presentation/ask_approval.dart`). On approval it inserts with `extra_approval_id` and `extra_approved_by`.
  - `fullOverbookOff` → a disabled button with `bookingFullOff`.
  - `overMaxReached` → a warning, but it still lets an Overbook holder add. Over `over_max` is not refused on the server, so it becomes a conflict.

  The appointment id is generated before asking, so the approval's `subject_id` matches.
- [X] T083 [P] [US5] Edit `lib/core/approvals/presentation/manager/approvals_inbox_cubit.dart` (and its item widget). Show overbook requests with `approvalOverbookSubject`. On approve, the waiting booking flow continues.
- [X] T084 [P] [US5] Tests:
  - `test/features/booking/presentation/manager/book_cubit_overbook_test.dart`: the four decisions
  - `test/features/booking/presentation/widgets/extra_reason_picker_test.dart`: `other` needs text, and a 201-character text is refused

**Checkpoint**: the gate is green. Walk Q9.

---

## Phase 8: US6 — Offline double bookings as conflicts (P2)

**Goal**: Duplicates made offline survive sync and appear as conflicts on every PC. Reception resolves each one in ≤ 3 taps: move, next number, cancel, or keep both.

**Independent test**: Q10–Q12.

- [X] T085 [US6] Write `lib/features/conflicts/data/conflicts_sql.dart`, `local_conflicts_datasource.dart` and `conflicts_repository_impl.dart` (abstract in `lib/features/conflicts/domain/conflicts_repository.dart`).
  - `watchOpen(branchId)` and `watchForAppointment(id)` read `booking_conflicts` where `status='open'`.
  - Add a local preview: while offline, run `detect()` (T016) over local appts so the conflicts made on this PC show at once. Merge by id with the synced rows.
- [X] T086 [US6] Write `lib/features/conflicts/presentation/manager/conflict_cubit.dart`. It loads a conflict and its bookings, showing who booked, from which PC and when (`created_by`, `device_id`, `created_at`). The actions are:
  - `move(apptId, target)`: patch `booking_mode`/`period_id`/`policy_snapshot` + new `booking_no`, the "move" patch
  - `giveNextNumber(apptId)`
  - `cancel(apptId, reason)`: the existing cancel use case
  - `keepBoth(apptId, reason)`: set `is_extra=true` with the reason fields; the same permission or approval rules as US5

  The suggested fix is next number for `same_number`, and next free period for `over_limit`. After a renumber or move, show `bookingTellPatient`.
- [X] T087 [US6] Write `lib/features/conflicts/presentation/conflict_sheet.dart`. Show the kind title, the bookings, the suggested action first, and Move / Next number / Cancel / Keep both. Each fix takes ≤ 3 taps.
- [X] T088 [P] [US6] Add the conflict sign:
  - Desk doctor card chip (T071).
  - The `conflict_open` Do now item (T066 already lists it; wire its action to open the sheet).
  - Calendar `lib/features/booking/presentation/widgets/day_grid.dart`, and the queue list item.

  Each sign opens `conflict_sheet.dart`.
- [X] T089 [P] [US6] Register the conflicts repository and cubit in get_it under `// slice 010 booking`, and assert them in the locator test.
- [X] T090 [P] [US6] Tests:
  - `test/features/conflicts/presentation/manager/conflict_cubit_test.dart`: each action writes the right patch; suggestion per kind
  - `test/features/conflicts/presentation/conflict_sheet_test.dart`: ≤ 3 taps to resolve `same_number`
  - `test/features/conflicts/data/conflicts_repository_impl_test.dart`: the local preview merges with synced rows by id

**Checkpoint**: the gate is green. Walk Q10–Q12. Q11 includes the cron `day_passed`: run `select public.close_past_booking_conflicts()` with `execute_sql`.

---

## Phase 9: US7 — Doctor in the room (P2)

**Goal**: A doctor signs in and sees only the room screen: the current patient, the next 3, and Ready for next. A doctor can record services when `work_mode` allows. Writes to another doctor's room are refused (`not_your_room`).

**Independent test**: Q13.

- [X] T091 [P] [US7] Write `lib/features/room/domain/room_view.dart`. Open DC `## \`features/room/domain/\``. `RoomView roomView(DeskSnapshot s, String doctorId)` returns the current patient (name, age, alerts), the next 3, and the ready state.

  The state is "**idle** (`ready_at` null or `cleared_at ≥ ready_at`) → Ready → **ready** → Next in → **idle**".

  Test `test/features/room/domain/room_view_test.dart`.
- [X] T092 [US7] Write `lib/features/room/data/room_repository_impl.dart` (+ `room_sql.dart`, abstract `lib/features/room/domain/room_repository.dart`).
  - `watch(doctorId, branchId, date)` reuses the desk snapshot queries filtered to one doctor.
  - `setReady()` upserts `room_signals` with the deterministic id from `branch||doctor||date` and `ready_at = ClinicTime.now()`, `ready_by` = the member.
  - The desk's `applyNextIn` (T069) sets `cleared_at` in the same transaction.
- [X] T093 [US7] Write `lib/features/room/presentation/manager/room_cubit.dart` and `lib/features/room/presentation/room_page.dart`. Open UI `## Room — \`features/room/presentation/room_page.dart\``.
  - Use large type, and a **Ready for next** button.
  - Record services when `work_mode = doctor_records`, and always for the doctor's own visit. Reuse the existing visit item entry widget (`grep -rln "class .*VisitItem" lib/features | head`).
  - The file is read-only beyond the doctor's own visits.
  - Show no booking, no money, and no other doctors.
  - If `member.doctorId == null`, show `roomNotLinked`.
- [X] T094 [US7] Edit `lib/core/router/app_router.dart`:
  - Add the route `/room` (`AppRoutes.room`).
  - In the redirect, a member with `isRoomOnly` always goes to `/room` and cannot open other routes.
  - Register `RoomCubit` in get_it.
- [X] T095 [P] [US7] Edit the roles UI (`lib/features/roles/`): show the preset `doctor` role with `roleDoctor`. Then edit the staff/member edit screen (`lib/features/settings/presentation/staff_screen.dart`, or the member editor it opens), adding a "Linked doctor" picker that writes `members.doctor_id`. The picker is only for members with the doctor role, and the doctor must be unique in the org.
- [X] T096 [P] [US7] Make the desk react to the room:
  - The doctor card shows the Ready badge.
  - The `doctor_ready` Do now item is first.
  - "Waiting for doctor's services" appears in `doctor_records` mode. Check this in T071 and T066 and fix them if they are missing.
- [X] T097 [P] [US7] Tests:
  - `test/features/room/presentation/room_page_test.dart`: idle → Ready → after Next in back to idle; no money widgets; not-linked message
  - `test/core/router/room_redirect_test.dart`: a room-only member is sent to `/room`

**Checkpoint**: the gate is green. Walk Q13 with a real doctor sign-in. Also check that `not_your_room` appears as the mapped error when a doctor writes another doctor's visit.

---

## Phase 10: Polish and cross-cutting

- [X] T098 [P] Goldens `test/features/desk/presentation/desk_page_golden_test.dart`: AR + EN at 1366×768 and 1920×1080, so four goldens. Generate them with `flutter test --update-goldens <file>` once, check them by eye, then run without the flag.
- [X] T099 [P] Goldens or widget checks for `booking_policies_test.dart` and `room_page_test.dart`, in AR and EN. Use Western digits everywhere (Q14).
- [X] T100 Run `EXPLAIN (ANALYZE, BUFFERS)` with `execute_sql` on these:
  - `detect_booking_conflicts` for a key with 500 seeded bookings, ≤ 20 ms
  - the desk's local queries' server twins on the two appointment partial indexes
  - `resolve_booking_policy`

  Put the timings and plans (short) in `notes.md`. If one is over budget, write it under "Left for Opus".
- [X] T101 [P] Add a section `## Slice 010 — booking policies and conflicts` of ≤ 25 lines to `docs/SUPABASE.md` covering the new tables, RPCs, triggers, cron, sync rules and error keys.
- [X] T102 Remove `lib/features/today/` and its tests (`test/features/today`), the `/today` route, the imports at `app_router.dart` lines ~156–157, and `lib/core/strings/today_strings.dart` keys that are no longer used (`grep -rn "TodayStrings" lib test`; only delete it if there are no uses left). Run `flutter analyze`.
- [X] T103 Run `bash tool/check_no_stubs.sh` and `grep -rn "DateTime.now()" lib`. Both must be empty. Run `grep -rn "TODO\|UnimplementedError" lib/features/desk lib/features/room lib/features/conflicts lib/core/region` and fix any hit.
- [ ] T104 Walk Q1–Q14 from `quickstart.md`, including Q14's full evening offline. Write one line per Q in `notes.md` under "Quickstart".
- [X] T105 Run the full gate and log it. Then ask the owner whether to commit, and do not commit without a yes.

---

## Dependencies

- **Phase 1 → Phase 2**: strings are needed by the 2c error mapping and by all UI.
- **2a** has no server dependency and can run while 2b is waiting for review. T011 (merged BookingSettings) is needed by T012, T014 and T016.
- **2b** runs in file order: T017 → T018 → T019 → T020, and T023 needs T017, T018 and T022. T026 needs T018–T024. The pgTAP files (T028–T032) need all migrations.
- **2c** needs 2b, because the columns must exist before sync. **2d** needs 2c.
- **US3 (Phase 3)** comes before US1 and US2, which need resolved policies from `PolicyRepository`. It does not depend on US1 or US2.
- **US1 → US2**: US2 extends `BookPeriod` (T056).
- **US4** needs US1 (`BookPeriod` for phone booking) and the queue changes (T059, T062).
- **US5** needs US1 (decision) and T042. It also changes the US4 phone booking sheet.
- **US6** needs T016 and the US4 desk card. It can start after Phase 6.
- **US7** needs the US4 desk repository (T069) for the snapshot and the Next in clearing.
- **Polish** comes after all stories.

## Parallel opportunities

- **Phase 1**: T003–T009 are all different files.
- **2a**: T010, T012, T013, T014, T015 and T016 run in parallel after T011.
- **2b**: T021, T022, T024 and T027 run in parallel once T018 is applied. The pgTAP files T028–T032 run in parallel.
- **2c**: T036, T037 and T038 run in parallel after T035.
- **2d**: T042, T043, T044, T045 and T046 run in parallel.
- **US3**: T048–T051 run in parallel, then T052 → T053 → T054.
- **US4**: the domain files T065–T068 run in parallel, and the widgets T071–T076 run in parallel after T070.
- **US5 / US6 / US7**: after the MVP, US6 and US7 can be built in parallel sessions. They touch different features, except for small edits to the desk card (T088, T096); do those last, one at a time.

Example parallel batch (2a):

```
T010 booking_policy.dart   T013 booking_numbers.dart   T014 period_capacity.dart
T015 queue_rules.dart      T016 conflict_detector.dart T012 policy_resolver.dart
```

## Implementation strategy

1. **MVP = Phases 1–6**: setup, foundation, policies (US3), periods (US1), numbers (US2) and the desk (US4). Stop for Opus review after Phase 6.
2. Then add US5 (overbook), US6 (conflicts) and US7 (room), each as an increment that can be shipped. Run the gate at each checkpoint.
3. Polish last: goldens, EXPLAIN, docs, removing Today, the full quickstart.
4. Use one fresh session per phase. `notes.md` carries the state.

## Test budget

| Kind | Files | Count (about) |
|------|-------|---------------|
| Pure domain (with case files) | 9 | 160 |
| Repository / data | 6 | 40 |
| Cubit (bloc_test) | 6 | 45 |
| Widget | 9 | 45 |
| Golden | 2 | 8 |
| pgTAP | 5 | 90 |
| Schema / locator / classifier | 3 | 15 |

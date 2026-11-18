# رحلات العيادة اليومية — User stories & flows

Nov 18, 2026 · مراجعة الدور (queue flow review)

مرجع قصير لكل رحلة يومية في عيادة فيها أكتر من دكتور: الاستقبال (reception)، الدكتور (doctor،
شاشة الغرفة)، وصاحب العيادة (owner). لكل رحلة: الطريق العادي بالضغطات، اللي ممكن يغلط، وإزاي
يتصلح جوه البرنامج. القاعدة: **البرنامج مايفترضش حاجة حصلت من غير ما حد يأكدها، وأي غلطة النهارده
ليها تصليح.**

المصطلحات: Desk = شاشة الاستقبال الرئيسية (كارت لكل دكتور). Queue tab = تبويب الدور (الوصول،
الدور، خلصوا). Room = شاشة غرفة الدكتور. "رجّعي آخر خطوة" (Undo last step) = أيقونة جنب كل مريض.

## المبدأ: «نادي اللي بعده» بينادي بس، والواقع هو اللي بيأكد

| الحالة | معناها | مين يأكدها |
| --- | --- | --- |
| مستني (waiting) | وصل وقاعد | «وصل» |
| اتنادى (called) | اسمه اتقال بصوت عالي، لسه محدش أكد إنه دخل | «نادي اللي بعده» |
| جوه (in room) | دخل عند الدكتور | «دخل ✓» من الاستقبال أو من الدكتور |
| خلص (done) | خرج من الكشف، يروح «للدفع» | «خرج»، أو «نادي اللي بعده» للي جوه |
| مشي (left) | روّح قبل ما يدخل | «مشي» أو «مش موجود ✗» تاني مرة |

«نادي اللي بعده» مرة تانية والمريض اللي اتنادى محدش أكده = اعتباره دخل (وقت النداء) وخلص، وبعدين
نداء اللي بعده. ده الافتراض الوحيد، وهو مقصود: علشان اليوم العادي يبقى ضغطة واحدة لكل مريض.

## 1. الحجز (Booking)

- **الطريق العادي:** Ctrl+B ← اختاري المريض (أو سجليه بالاسم والتليفون) ← الدكتور والميعاد ← احجزي.
- **ممكن يغلط:** ميعاد غلط، دكتور غلط، نفس الميعاد اتحجز مرتين من جهازين أوفلاين، الفترة مليانة.
- **التصليح:** «غيّري المعاد» من الحجز (أو من مكالمة التأكيد على الـ Desk)، «إلغاء» بسبب. التعارض
  يظهر في «تعارضات» للريسبشن تحله. الفترة المليانة بتسأل «احجزي برضه؟» (بموافقة لو محتاجة).

## 2. من غير حجز (Walk-in)

- **الطريق العادي:** F4 (أو F2 على الـ Desk) ← المريض ← الدكتور ← «ضيفيه للدور» ← خدي تمن الكشف
  أو «بعدين». بياخد رقم دور على طول.
- **ممكن يغلط:** اتضاف لدكتور غلط، أو اتضاف وهو مش هيكشف.
- **التصليح:** «رجّعي آخر خطوة» على المريض = إلغاء الوصول (لو مفيش فلوس اتدفعت؛ لو فيه فلوس، رجّعيها
  الأول من فلوس المريض وبموافقة المدير لو محتاجة). لدكتور غلط: نقله من «قايمة النهارده» على كارت الدكتور.

## 3. الوصول (Arrival)

- **الطريق العادي:** على الـ Desk أو تبويب الوصول: «وصل» على المحجوز ← رقم الدور ← (لو العيادة بتاخد
  الكشف عند الوصول) خدي الفلوس.
- **ممكن يغلط:** «وصل» على المريض الغلط (اللي تحته في القايمة) — ده بالظبط كلام صاحب العيادة.
- **التصليح:** على المريض الغلط: «رجّعي آخر خطوة» ← «آخر خطوة: اتسجل وصوله. هيرجع: محجوز ولسه
  موصلش» ← «رجّعي». ضغطة واحدة (وهو مستني أو حتى بعد ما اتنادى بخطوتين). وبعدين «وصل» على الصح.
  لو اتدفع كشف على الوصول الغلط: البرنامج يرفض لحد ما الفلوس ترجع (مافيش فلوس بتتمسح من غير ما حد
  يشوف).

## 4. النداء (Call)

- **الطريق العادي:** «نادي اللي بعده» على كارت الدكتور (Enter) ← الاسم بيتقال في شريط النداء
  والمريض يبقى «اتنادى» على الكارت ومعاه زرارين صغيرين: «دخل ✓» و«مش موجود ✗».
- **ممكن يغلط:** نداء بالغلط، أو نداء للدكتور الغلط.
- **التصليح:** «تراجع» في أول 5 ثواني، أو «رجّعي آخر خطوة» أي وقت النهارده ← يرجع «مستني» في نفس
  مكانه بالظبط (مش آخر الدور).

## 5. دخل (Went in)

- **الطريق العادي (من غير ضغط زيادة):** محدش لازم يأكد. الضغطة الجاية على «نادي اللي بعده» بتقفل
  اللي جوه وتنادي اللي بعده.
- **لو حابين تأكيد:** «دخل ✓» على الكارت أو في تبويب الدور، أو الدكتور يدوس «دخل ✓» جنب الاسم في
  شاشة الغرفة. لو كان فيه مريض تاني جوه، بيتسجل إنه خلص (أوضة واحدة).
- **التصليح:** «رجّعي آخر خطوة» ← يرجع «اتنادى» (والمريض اللي اتقفل بسببه يرجع «جوه» بخطوته هو).

## 6. مش موجود (Not here)

- **الطريق العادي:** «مش موجود ✗» ← يرجع للدور بعد مريضين (الرقم من الإعدادات: «لما المريض يتنادى
  ومايكونش موجود») وينادي اللي بعده **في نفس الضغطة**.
- **تاني مرة:** سؤال واحد: «حطيه آخر الدور» أو «اعتبريه مشي» (الحجز يتحسب ماجاش).
- **ممكن يغلط:** المريض كان موجود فعلاً.
- **التصليح:** «تراجع» في 5 ثواني، أو «رجّعي آخر خطوة» ← يرجع «اتنادى» ومرات الغياب ترجع زي ما كانت.
  ولا مريض بيضيع: يا في الدور، يا «مشي» وظاهر في «خلصوا».

## 7. خلص (Done)

- **الطريق العادي:** «نادي اللي بعده» (اللي جوه يخلص)، أو «خرج» لآخر مريض، أو «خرج» من شاشة الدكتور.
  تسجيل الزيارة (الخدمات) لمريض اتنادى أو جوه = خلص كمان.
- **ممكن يغلط:** «خرج» بدري والمريض لسه جوه؛ أو زيارة اتسجلت لمريض لسه مستني.
- **التصليح:** «رجّعي آخر خطوة» ← يرجع «جوه» (لو مفيش حد تاني جوه؛ لو فيه، رجّعي خطوته الأول).
  زيارة اتسجلت لمريض مستني مابقتش بتطلّعه من الدور (اتصلحت في المراجعة دي).

## 8. الدفع (Pay)

- **الطريق العادي:** المريض الخارج يظهر في «للدفع» ← سجّلي الزيارة/الخدمات ← حصّلي ← إيصال.
- **ممكن يغلط:** خصم غلط، مبلغ غلط، خدمة اتنسيت.
- **التصليح:** الفلوس مابتتعدلش ولا بتتمسح: إلغاء فاتورة أو رد فلوس بحركة عكسية بسبب، وبموافقة
  المدير فوق حد الصلاحية. كل ده بيظهر لصاحب العيادة في السجل و«للمراجعة».

## 9. زيارة متابعة (Return visit)

- **الطريق العادي:** وقت الحساب «احجزي الزيارة الجاية»؛ أو لما يجي من غير حجز، البرنامج يقترح «متابعة»
  بسعر قاعدة المتابعة.
- **ممكن يغلط:** اتحسبت متابعة وهي كشف جديد أو العكس.
- **التصليح:** الاختيار نفسه بيتسجل في السجل (visit_kind_overridden)، والسعر يتصلح بإلغاء الفاتورة.

## 10. مشي / ماجاش (Left / no-show)

- **الطريق العادي:** «مشي» في تبويب الدور، أو «مش موجود ✗» تاني مرة ← «اعتبريه مشي». المحجوزين اللي
  ماوصلوش: «سجّلي … مجوش» من التقويم آخر اليوم.
- **ممكن يغلط:** اتسجل «مشي» وهو قاعد.
- **التصليح:** «رجّعي آخر خطوة» من «خلصوا» ← يرجع «مستني» في مكانه الأصلي والحجز يرجع «وصل».

## 11. نقل بين الدكاترة (Move between doctors)

- **الطريق العادي:** «قايمة النهارده» ← الدكتور مش موجود ← لكل مريض: دكتور بديل / ميعاد تاني /
  إلغاء، والمستنيين يتنقلوا لدور الدكتور التاني بنفس ترتيب وصولهم.
- **ممكن يغلط:** اتنقل للدكتور الغلط.
- **التصليح:** «رجّعي آخر خطوة» على المريض ← يرجع للدكتور الأول بنفس مكانه. (الحجوزات اللي لسه
  ماوصلتش: تتعدل من الحجز نفسه.)

## 12. الدكتور متأخر / مش جاي / اليوم اتقفل (Doctor late / absent / closed day)

- **الطريق العادي:** «قايمة النهارده» على كارت الدكتور: «جاي متأخر»، «مش جاي النهارده» (مع خطة
  المرضى)، «هيمشي دلوقتي»، «وقّفي الحجز النهارده» (أو أقصى عدد، أو ميعاد مشيه). قاعدة «لما الحجز يتقفل» بتحدد هل اللي محجوزين
  يكملوا ولا لأ. الدكتور الغايب: «نادي اللي بعده» بيقفل له.
- **ممكن يغلط:** اتعلّم غايب وهو جه.
- **التصليح:** «رجّعي الحجز النهارده» يرجّع اليوم عادي. المرضى اللي اتنقلوا يرجعوا بـ «رجّعي آخر خطوة».

## صاحب العيادة (Owner)

- **يشوف كل تصليح:** «تغييرات النهارده» في تبويب الدور (مين، إمتى، إيه)، وسجل التعديلات (Audit) فيه
  «اترجعت خطوة في الدور لـ ...» لكل تصليح. الفلوس: «للمراجعة» والموافقات.
- **يظبط:** «لما المريض يتنادى ومايكونش موجود» (بعد كام مريض)، «لما الحجز يتقفل»، أسباب تغيير الدور.

## Known gaps

What the review found and did not fix (each needs a decision or more than a small change):

1. **Server migration not applied yet.** `supabase/migrations/20261127100100_queue_step_history.sql`
   (step history columns, wider checks, `money_on_visit` guard) waits for the owner: the Supabase
   tool asked for a confirmation that nobody answered. Until it is applied, the new `queue_moves`
   rows are refused by the server and park in "Needs attention".
2. **Calls from another PC are not announced at reception.** A call made on the room screen (or on a
   second reception PC) is spoken only on the PC that pressed it; the Desk does not follow other
   PCs' calls. `lib/features/desk/presentation/desk_page.dart` (the `sentInSeq` listener),
   `lib/features/queue/presentation/manager/call_bar_cubit.dart`.
3. **Undoing a walk-in's arrival** retires the ticket but leaves the walk-in appointment "arrived"
   with no ticket (booked visits go back to "booked"). `_undoArrivalIn` in
   `lib/features/queue/data/datasources/local_queue_datasource.dart`.
4. **Tickets of past days are never closed.** A patient left "called", "waiting" or "in room" at the
   end of the day stays so; nothing closes or flags it at the day change.
   `lib/features/queue/data/datasources/local_queue_datasource.dart` (no day-end step).
5. **Two PCs correcting the same step offline.** The second correction is refused by the server
   (one `step_undone` per step) and parks in "Needs attention", but its ticket change may already
   have been applied, because uploads are per row, not per transaction.
   `lib/core/sync/data/synapse_connector.dart`, `lib/core/db/queue_step_log.dart`.
6. **"Went in" for one patient finishes the one inside** (one room per doctor). Right for most
   clinics, wrong for a doctor who sees two at once (an assistant room). Correctable with "Undo
   last step". `planRoom` in `lib/features/queue/domain/rules/queue_flow.dart`.
7. **Desk "To pay" rows have no "Undo last step";** done patients are corrected from the Queue tab's
   Done list. `lib/features/desk/presentation/widgets/to_pay_block.dart`.
8. **The doctor's room screen has no "Not here"**; the doctor tells reception.
   `lib/features/room/presentation/room_page.dart`.
9. **Booked (not arrived) patients moved by the absence plan** have no one-tap undo; the booking is
   edited back by hand. `ApplyAbsenceUsecase` in
   `lib/features/doctor_day/domain/usecases/doctor_day_usecases.dart`.
10. **Reorders and "urgent" are not part of "Undo last step";** they keep their own inverse (move
    back, "not urgent"). `lib/features/queue/domain/rules/step_history.dart`.
11. **"Call next" without finishing the room** (the Queue tab's old button) is gone from the UI; its
    use case and `QueueCubit.callNext` remain for compatibility.
    `lib/features/queue/domain/usecases/queue_usecases.dart`.

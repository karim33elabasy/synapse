# الـ Presets الجاهزة (Synapse) · Shipped presets

**مسودة لشريف يصححها.** كل نص رسالة هنا مسودة مكتوبة عشان شريف يصلّح الصياغة؛ بعد تصحيحه بتتحوّل لملفات
`supabase/seed/presets/*.json` (مهمة T045 في `specs/017-rules-flows-ai/tasks.md`). المصدر: FR-045 في
`specs/017-rules-flows-ai/spec.md` وقرارات كريم يوم ٢٤ نوفمبر ٢٠٢٦ (قسم «Decided» في الـ spec).

*Draft for Sherif to correct.* Every message text below is a draft written for Sherif to correct; once corrected it
becomes `supabase/seed/presets/*.json` (task T045). Arabic first, then English.

---

## بالعربي

### قبل ما تقرا

- **النوع والأولوية (قرار كريم):** كل flow نوعه **رعاية** أو **مبيعات**. الرعاية بتسبق المبيعات دايمًا: اللي جوّه flow
  رعاية مايدخلش flow مبيعات لحد ما يخلص. جوّه نفس النوع، كل flow ليه أولوية من ١ لـ ١٠ (الأصلي ٥)، الأعلى بيكسب
  وبياخد مكان التاني؛ ولو متساويين بيفضل في اللي دخله الأول.
- **الرد:** دوسة زرار **مش** بتوقف الـ flow، بتوجّهه بس. الكلام العادي أو زرار «كلّم حد» هو اللي بيوقفه ويسلّم الشخص
  للاستقبال.
- **الحدود (قرار كريم):** ساعات الهدوء من ١٠ بالليل لـ ٩ الصبح بتوقيت العيادة · ٤ رسايل تلقائية بالكتير لكل رقم في
  ٧ أيام، منهم ٢ تسويقي بالكتير · سقف مصاريف ٥ دولار في اليوم لكل عيادة.
- **الشباك المجاني بعد إعلان واتساب:** صفحة ميتا بتقول إنه بيفضل مفتوح **«لحد ٧ أيام»**، والعيادة بتشوف ٧٢ ساعة لما
  ترد في الوقت. الـ flow **مش بيحسب ساعات ثابتة**: بياخد ميعاد قفل الشباك من إشعار ميتا، ولو مفيش، من إعداد
  العيادة (٧٢ ساعة).
- **شباك الرد (٢٤ ساعة من آخر رسالة من الشخص):** جوّاه نقدر نبعت «رسالة محادثة» بأزرار من غير مراجعة ميتا. براه لازم
  **قالب** مقبول من ميتا (ببلاش برضه جوّه الشباك المجاني).
- **المتغيرات:** {الاسم} (لو مش موجود: «حضرتك») · {اسم العيادة} · {تليفون العيادة} · {الدكتور} (لو مش موجود: «الدكتور»)
  · {تاريخ الميعاد} · {وقت الميعاد} · {الخدمة} · {لينك الخريطة} · {كود الحجز}.
- **التكلفة** محسوبة من جدول الأسعار المبدئي (أرقام من مصادر خارجية، لسه هتتراجع على أسعار ميتا): مصر تسويقي ٠٫٠٦٤٤$
  وخدمي ٠٫٠٠٣٦$ · السعودية تسويقي ٠٫٠٤٥٥$ وخدمي ٠٫٠١١٥$. رسالة جوّه الشباك المجاني = ببلاش. رسالة محادثة جوّه شباك
  الرد = ببلاش طول ما أول ١٠٠٠ رسالة خدمة في الشهر لسه مخلصتش.

| # | الـ Preset | النوع | الأولوية | بيبدأ لما | الهدف | التكلفة للشخص (مصر / السعودية) |
|---|---|---|---|---|---|---|
| ١ | سباق الـ ٧٢ ساعة | مبيعات | ٨ | ليد جديد جاي من إعلان واتساب | حجز | ببلاش / ببلاش |
| ٢ | تذكير بالميعاد | رعاية | ٨ | اتحجز ميعاد | وصل للعيادة | ٠٫٠٠٧٢$ / ٠٫٠٢٣$ بالكتير |
| ٣ | متابعة كل ٦ شهور | رعاية | ٥ | اتسجلت خدمة «تنضيف جير» | حجز | ٠٫١٢٩$ / ٠٫٠٩١$ بالكتير |
| ٤ | طربوش بعد حشو العصب | رعاية | ٦ | اتسجلت خدمة «حشو عصب» | حجز طربوش | ٠٫٠٠٧٢$ / ٠٫٠٢٣$ بالكتير |
| ٥ | تعليمات بعد الإجراء | رعاية | ٧ | اتسجلت خدمة من قايمة الإجراءات (خلع، زراعة، حشو عصب…) | — (بيخلص لوحده) | ٠٫٠٠٧٢$ / ٠٫٠٢٣$ بالكتير |
| ٦ | متابعة اللي ماجاش | رعاية | ٤ | ماجاش للميعاد | حجز جديد | ٠٫٠٠٣٦$ / ٠٫٠١١٥$ |

### ١. سباق الـ ٧٢ ساعة

- **الهدف:** حجز. **النوع:** مبيعات. **الأولوية:** ٨. **الرد بيوقفه:** أيوه (كلام عادي أو «كلّم حد»).
  **الدخول تاني:** بعد ٣٠ يوم. **حد الدخول اليومي:** ٢٠٠.
- **القاعدة اللي بتشغّله:** لما «ليد جديد» · لو «جاي من إعلان واتساب» · اعمل: تاج «من إعلان» + ادخل «سباق الـ ٧٢ ساعة».
- **التاجات:** «من إعلان» · «مهتم بـ {الخدمة}» (من الزرار) · «سأل عن السعر».
- **قدام الاستقبال:** عدّاد الشباك المجاني في الرسائل («الرسايل ببلاش لمدة …») وتنبيه قبل ما يقفل.
- **الخطوات:**
  1. **رسالة فورية** (خلال ١٠ ثواني) · رسالة محادثة · ٣ أزرار: الخدمتين الأشهر في العيادة + «حاجة تانية».
  2. **لو** الزرار = خدمة → تاج «مهتم بـ {الخدمة}» → خطوة ٣. **لو** «حاجة تانية» → مهمة للاستقبال «ردّي على {الاسم}»
     والـ flow يستنى النتيجة.
  3. **رسالة** · رسالة محادثة · ٣ أزرار: «أقرب ميعاد» · «الأسبوع ده» · «عايز الأسعار الأول».
  4. **لو** «أقرب ميعاد» أو «الأسبوع ده» → **مهمة للاستقبال**: «ليد جاهز: كلّمي {الاسم} خلال ساعة» (مستعجل)، والـ flow
     يستنى النتيجة (حجز = الهدف).
  5. **لو** «عايز الأسعار الأول» → تاج «سأل عن السعر» → **رسالة محتوى** (فيديو الدكتور أو قبل وبعد، والتقسيط) ·
     رسالة محادثة · زرار «احجزلي» + «كلّم حد».
  6. **استنى** ٢٤ ساعة أو لحد ما يرد. لو مردّش → **رسالة محتوى تانية** (التعقيم والضمان) · **قالب تسويقي** (لأن شباك
     الرد غالبًا قفل) · ببلاش جوّه الشباك المجاني.
  7. **استنى** لحد **٤ ساعات قبل ما الشباك المجاني يقفل** (من إشعار ميتا؛ لو الشباك ٧٢ ساعة دي حوالي الساعة ٦٨).
  8. **رسالة آخر فرصة** · قالب تسويقي · ببلاش جوّه الشباك · **مش بعد** قفل الشباك.
  9. **النهاية.** بعد الحجز التذكيرات بتيجي من preset «تذكير بالميعاد» (قوالب خدمي أرخص).
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ١ | محادثة | أهلاً {الاسم} 👋 نورت {اسم العيادة}. تحب تعرف عن إيه؟ [زراعة] [تقويم] [حاجة تانية] | هلا {الاسم} 👋 حياك في {اسم العيادة}. وش حاب تعرف عنه؟ [زراعة] [تقويم] [شي ثاني] |
| ٣ | محادثة | تمام 👌 إمتى يناسبك نشوفك؟ [أقرب ميعاد] [الأسبوع ده] [عايز الأسعار الأول] | تمام 👌 متى يناسبك نشوفك؟ [أقرب موعد] [هالأسبوع] [أبي الأسعار أول] |
| ٥ | محادثة | الأسعار بتبدأ بعد الكشف والأشعة، وفيه تقسيط على ١٢ شهر. ده فيديو قصير من {الدكتور} بيشرح الخطوات: {لينك} [احجزلي] [كلّم حد] | الأسعار تتحدد بعد الكشف والأشعة، وفيه تقسيط على ١٢ شهر. هذا فيديو قصير من {الدكتور} يشرح الخطوات: {لينك} [احجز لي] [كلّم أحد] |
| ٦ | تسويقي | {الاسم}، كل الأدوات عندنا بتتعقم قدامك ومعاها ضمان مكتوب. لو حابب تحجز، رد بكلمة «احجز». [احجزلي] | {الاسم}، كل أدواتنا تتعقم قدامك ومعها ضمان مكتوب. إذا حاب تحجز، رد بكلمة «احجز». [احجز لي] |
| ٨ | تسويقي | {الاسم}، العرض اللي سألت عنه لسه متاح النهارده بس. نحجزلك؟ [أيوه احجزلي] [كلّم حد] | {الاسم}، العرض اللي سألت عنه متاح اليوم بس. نحجز لك؟ [إيه احجز لي] [كلّم أحد] |

- **التكلفة للشخص:** ببلاش في مصر والسعودية طول ما كل الرسايل جوّه الشباك المجاني (المدرب بينبّه لو خطوة وقعت بعده).

### ٢. تذكير بالميعاد

- **الهدف:** وصل للعيادة. **النوع:** رعاية. **الأولوية:** ٨. **الرد بيوقفه:** أيوه. **الدخول تاني:** دايمًا (مع كل حجز).
- **القاعدة:** لما «اتحجز ميعاد» · لو «عنده واتساب» · ادخل «تذكير بالميعاد» (الموضوع = الميعاد).
- **التاجات:** — .
- **الخطوات:**
  1. **استنى** لحد ٢٤ ساعة قبل الميعاد (لو الحجز أقرب من كده، يبعت على طول).
  2. **رسالة تأكيد** · قالب خدمي · أزرار «مؤكد» · «عايز أغيّر الميعاد» · **مش بعد** الميعاد.
  3. **لو** «عايز أغيّر الميعاد» → مهمة للاستقبال «غيّري ميعاد {الاسم}» والـ flow يستنى.
  4. **استنى** لحد ساعتين قبل الميعاد → **رسالة الطريق** · قالب خدمي (أو رسالة محادثة لو شباك الرد مفتوح، ببلاش) ·
     **مش بعد** الميعاد.
  5. **النهاية.**
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ٢ | خدمي | أهلاً {الاسم}، بنفكّرك بميعادك في {اسم العيادة} يوم {تاريخ الميعاد} الساعة {وقت الميعاد} مع {الدكتور}. [مؤكد] [عايز أغيّر الميعاد] | هلا {الاسم}، نذكّرك بموعدك في {اسم العيادة} يوم {تاريخ الميعاد} الساعة {وقت الميعاد} مع {الدكتور}. [مؤكد] [أبي أغيّر الموعد] |
| ٤ | خدمي | مستنيينك النهارده الساعة {وقت الميعاد}. ده لوكيشن العيادة: {لينك الخريطة} | ننتظرك اليوم الساعة {وقت الميعاد}. هذا موقع العيادة: {لينك الخريطة} |

- **التكلفة للشخص:** رسالتين خدمي بالكتير: مصر ٠٫٠٠٧٢$ · السعودية ٠٫٠٢٣$ (أقل لو الشباك مفتوح).

### ٣. متابعة كل ٦ شهور

- **الهدف:** حجز. **النوع:** رعاية. **الأولوية:** ٥. **الرد بيوقفه:** أيوه. **الدخول تاني:** بعد ١٥٠ يوم.
- **القاعدة:** لما «اتسجلت خدمة: تنضيف جير» · ادخل «متابعة كل ٦ شهور». (وقاعدة ليلية اختيارية: كل ليلة · لو تاج
  محسوب «مفيش زيارة من ٦ شهور» ومش جوّه الـ flow ده · ادخل.)
- **التشغيل:** عند التفعيل بيسأل «فيه N مريض عملوا تنضيف جير في آخر ٣٠/٦٠/٩٠ يوم، نضيفهم؟» والإجابة الأصلية «لأ».
- **التاجات:** «متابعة ٦ شهور».
- **الخطوات:**
  1. **استنى** ١٧٥ يوم، وبعدين لحد الساعة ١١ الصبح.
  2. **رسالة** · قالب تسويقي (ميتا غالبًا بتعتبر رسايل الرجوع تسويق) · زرار «احجزلي» · «بعدين».
  3. **لو** «بعدين» → استنى ٣٠ يوم → خطوة ٥. **لو** مفيش رد ٧ أيام → خطوة ٤.
  4. **مهمة للاستقبال:** «كلّمي {الاسم} عن معاد المتابعة» والـ flow يستنى النتيجة.
  5. **رسالة تانية** · قالب تسويقي · **مش بعد** ٢١٠ يوم من الخدمة.
  6. **النهاية.** (لو حجز أو جه قبل الرسالة، الهدف بيخلّص الـ flow ومفيش حاجة بتتبعت.)
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ٢ | تسويقي | أهلاً {الاسم}، عدّى ٦ شهور على آخر تنضيف عند {الدكتور}. ده الوقت المناسب للمتابعة. نحجزلك؟ [احجزلي] [بعدين] | هلا {الاسم}، مرّت ٦ شهور على آخر تنظيف عند {الدكتور}. هذا الوقت المناسب للمتابعة. نحجز لك؟ [احجز لي] [بعدين] |
| ٥ | تسويقي | {الاسم}، لسه بنفكّرك بميعاد المتابعة. المواعيد المتاحة الأسبوع ده قليلة. [احجزلي] | {الاسم}، نذكّرك بموعد المتابعة. المواعيد المتاحة هالأسبوع قليلة. [احجز لي] |

- **التكلفة للشخص:** رسالتين تسويقي بالكتير: مصر ٠٫١٢٩$ · السعودية ٠٫٠٩١$ (أغلب الناس رسالة واحدة).

### ٤. طربوش بعد حشو العصب

- **الهدف:** حجز طربوش. **النوع:** رعاية. **الأولوية:** ٦. **الرد بيوقفه:** أيوه. **الدخول تاني:** أبدًا (لنفس السنة).
- **القاعدة:** لما «اتسجلت خدمة: حشو عصب» · لو مفيش حجز «طربوش» · اعمل: ادخل «طربوش بعد حشو العصب» + افتح رحلة
  «طربوش» على مرحلة «خطة» (الموضوع = الكشف والسنة والدكتور).
- **التشغيل:** نفس سؤال الإضافة (٣٠/٦٠/٩٠ يوم، الأصلي «لأ»).
- **التاجات:** «محتاج طربوش».
- **الخطوات:**
  1. **استنى** ٣ أيام، وبعدين لحد الساعة ١٠ الصبح.
  2. **رسالة** · قالب خدمي (متابعة لعلاج بدأه) · واتساب تلقائي ← بالإيد ← مهمة مكالمة · **مش بعد** ١٤ يوم.
  3. **لو** ردّ أو حجز → النهاية.
  4. **لأ** → **استنى** ٤ أيام → **مهمة للاستقبال:** «كلّمي {الاسم} عن الطربوش» (النتايج: حجز · اتكلمنا · ماردش ·
     مش مهتم · رقم غلط).
  5. **لو** «ماردش» → **رسالة آخر تذكير** · قالب خدمي · **مش بعد** ٣٠ يوم.
  6. **النهاية.**
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ٢ | خدمي | أهلاً {الاسم}، {الدكتور} خلّص حشو العصب في السنة ({الخدمة}). عشان السنة تفضل قوية محتاجة طربوش في أقرب وقت. نحجزلك ميعاد؟ [احجزلي] [عندي سؤال] | هلا {الاسم}، {الدكتور} خلّص علاج العصب للسن ({الخدمة}). عشان يبقى السن قوي يحتاج تلبيسة بأقرب وقت. نحجز لك موعد؟ [احجز لي] [عندي سؤال] |
| ٥ | خدمي | {الاسم}، بنفكّرك إن السنة اللي اتعالجت لسه محتاجة طربوش. كلّمنا على {تليفون العيادة} أو رد هنا. [احجزلي] | {الاسم}، نذكّرك إن السن اللي تعالج يحتاج تلبيسة. كلّمنا على {تليفون العيادة} أو رد هنا. [احجز لي] |

- **ملحوظة لشريف:** «عندي سؤال» زرار «كلّم حد»: بيسلّم للاستقبال. «احجزلي» بيوجّه الـ flow بس.
- **التكلفة للشخص:** رسالتين خدمي بالكتير: مصر ٠٫٠٠٧٢$ · السعودية ٠٫٠٢٣$ (المكالمة ببلاش).

### ٥. تعليمات بعد الإجراء

- **الهدف:** مفيش (بيخلص لوحده). **النوع:** رعاية. **الأولوية:** ٧. **الرد بيوقفه:** أيوه. **الدخول تاني:** دايمًا.
- **القاعدة:** لما «اتسجلت خدمة» · لو الخدمة من قايمة الإجراءات اللي العيادة تختارها (مثلاً خلع، زراعة، حشو عصب) ·
  ادخل «تعليمات بعد الإجراء». نص التعليمات لكل خدمة بيتكتب في القالب نفسه (قالب لكل إجراء).
- **التاجات:** — .
- **الخطوات:**
  1. **استنى** ساعة بعد تسجيل الخدمة (مش في ساعات الهدوء).
  2. **رسالة التعليمات** · قالب خدمي (أو رسالة محادثة لو الشباك مفتوح) · **مش بعد** ١٢ ساعة.
  3. **استنى** يومين، وبعدين لحد الساعة ٦ المسا.
  4. **رسالة اطمئنان** · قالب خدمي · أزرار «تمام الحمد لله» · «عندي ألم أو سؤال».
  5. **لو** «عندي ألم أو سؤال» → مهمة للاستقبال «{الاسم} عنده ألم بعد {الخدمة}: بلّغي {الدكتور}» (مستعجل).
  6. **النهاية.**
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ٢ | خدمي | سلامتك يا {الاسم}. بعد {الخدمة}: ماتاكلش ولا تشرب سخن لمدة ساعتين، وخد العلاج زي ما {الدكتور} كتبه. لو فيه نزيف أو ألم شديد كلّمنا على {تليفون العيادة}. | سلامتك {الاسم}. بعد {الخدمة}: لا تاكل ولا تشرب شي حار لمدة ساعتين، وخذ العلاج مثل ما كتبه {الدكتور}. إذا فيه نزيف أو ألم قوي كلّمنا على {تليفون العيادة}. |
| ٤ | خدمي | {الاسم}، طمّنا عليك بعد {الخدمة}. [تمام الحمد لله] [عندي ألم أو سؤال] | {الاسم}، طمّنا عليك بعد {الخدمة}. [تمام الحمد لله] [عندي ألم أو سؤال] |

- **التكلفة للشخص:** رسالتين خدمي بالكتير: مصر ٠٫٠٠٧٢$ · السعودية ٠٫٠٢٣$.

### ٦. متابعة اللي ماجاش

- **الهدف:** حجز جديد. **النوع:** رعاية. **الأولوية:** ٤. **الرد بيوقفه:** أيوه. **الدخول تاني:** بعد ٧ أيام.
- **القاعدة:** لما «ماجاش للميعاد» · لو مش «ممنوع الرسايل» · ادخل «متابعة اللي ماجاش».
- **التاجات:** «ماجاش مرة».
- **الخطوات:**
  1. **استنى** ساعتين بعد الميعاد (مش في ساعات الهدوء).
  2. **رسالة** · قالب خدمي (متعلق بميعاد كان محجوز) · أزرار «احجزلي ميعاد جديد» · «كلّم حد».
  3. **لو** مفيش رد يوم → **مهمة للاستقبال:** «كلّمي {الاسم}: ماجاش لميعاده امبارح» والـ flow يستنى النتيجة.
  4. **النهاية.**
- **الرسايل (مسودة لشريف يصححها):**

| الخطوة | الفئة | مصري | خليجي |
|---|---|---|---|
| ٢ | خدمي | {الاسم}، افتقدناك النهارده في ميعادك مع {الدكتور}. نحجزلك ميعاد تاني يناسبك؟ [احجزلي ميعاد جديد] [كلّم حد] | {الاسم}، افتقدناك اليوم في موعدك مع {الدكتور}. نحجز لك موعد ثاني يناسبك؟ [احجز لي موعد جديد] [كلّم أحد] |

- **التكلفة للشخص:** رسالة خدمي: مصر ٠٫٠٠٣٦$ · السعودية ٠٫٠١١٥$ (لو ميتا اعتبرتها تسويق: ٠٫٠٦٤٤$ / ٠٫٠٤٥٥$).

---

## In English

### Before you read

- **Kind and priority (owner's decision):** every flow is **care** or **sales**. Care always beats sales: a person in
  a care flow does not enter a sales flow until it ends. Within a kind, each flow has a priority 1–10 (default 5);
  the higher wins and replaces the other run; on a tie the person stays in the flow they entered first.
- **Replies:** a button press does **not** stop a flow; it only routes it. Free text, or the "Talk to someone" button,
  stops it and hands the person to reception.
- **Limits (owner's decision):** quiet hours 22:00–09:00 clinic time · at most 4 automatic messages per number in 7
  days, at most 2 of them marketing · a daily spending cap of USD 5 per clinic.
- **The free entry window after a WhatsApp ad:** Meta's page says it stays open **"up to 7 days"**; a clinic sees 72
  hours when it answers in time. Flows **never count fixed hours**: the window's end comes from Meta's notice, else
  from the clinic's setting (72 hours).
- **The reply window (24 hours from the person's last message):** inside it, a conversation message with buttons
  needs no Meta review. Outside it a Meta-approved **template** is needed (still free inside the free entry window).
- **Variables:** {first name} (fallback "حضرتك" / "you") · {clinic name} · {clinic phone} · {doctor} (fallback "the
  doctor") · {appointment date} · {appointment time} · {service} · {map link} · {booking code}.
- **Cost** from the seeded price table (third-party figures, to be checked against Meta's rate card): Egypt marketing
  $0.0644, utility $0.0036 · Saudi Arabia marketing $0.0455, utility $0.0115. A message inside the free entry window
  is free; a conversation message inside the reply window is free while the month's first 1,000 service messages
  last.

| # | Preset | Kind | Priority | Starts when | Goal | Cost per person (Egypt / Saudi) |
|---|---|---|---|---|---|---|
| 1 | 72-hour race | Sales | 8 | A new lead writes from a WhatsApp ad | Booked | free / free |
| 2 | Appointment reminders | Care | 8 | An appointment is booked | Arrived | up to $0.0072 / $0.023 |
| 3 | 6-month recall | Care | 5 | Service recorded: scaling | Booked | up to $0.129 / $0.091 |
| 4 | Crown after root canal | Care | 6 | Service recorded: root canal | Crown booked | up to $0.0072 / $0.023 |
| 5 | Post-procedure instructions | Care | 7 | A service from the clinic's procedure list is recorded | — (ends by itself) | up to $0.0072 / $0.023 |
| 6 | No-show follow-up | Care | 4 | No-show | A new booking | $0.0036 / $0.0115 |

### 1. 72-hour race

- **Goal:** booked. **Kind:** sales. **Priority:** 8. **A reply stops it:** yes (free text or "Talk to someone").
  **Re-entry:** after 30 days. **Daily entry limit:** 200.
- **Rule:** when "lead created" · if "came from a WhatsApp ad" · do: tag "From ad" + enter "72-hour race".
- **Tags:** "From ad" · "Interested in {service}" (from the button) · "Asked about the price".
- **For reception:** the free-window countdown in the Inbox ("Messages are free for …") and an alert before it closes.
- **Steps:**
  1. **Instant message** (within 10 seconds) · conversation message · 3 buttons: the clinic's two most asked services
     + "Something else".
  2. **If** a service button → tag "Interested in {service}" → step 3. **If** "Something else" → task for reception
     "Answer {first name}"; the flow waits for the outcome.
  3. **Message** · conversation message · 3 buttons: "Earliest time" · "This week" · "Prices first".
  4. **If** "Earliest time" or "This week" → **task for reception**: "Ready lead: call {first name} within the hour"
     (urgent); the flow waits for the outcome (booked = goal).
  5. **If** "Prices first" → tag "Asked about the price" → **content message** (the doctor's video or before/after,
     and instalments) · conversation message · buttons "Book me" + "Talk to someone".
  6. **Wait** 24 hours or until a reply. No reply → **second content message** (sterilisation and guarantee) ·
     **marketing template** (the reply window has most likely closed) · free inside the free entry window.
  7. **Wait** until **4 hours before the free window closes** (from Meta's notice; with a 72-hour window that is about
     hour 68).
  8. **Last-chance message** · marketing template · free inside the window · **not after** the window closes.
  9. **End.** After booking, reminders come from the "Appointment reminders" preset (cheaper utility templates).
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 1 | Conversation | Hello {first name} 👋 welcome to {clinic name}. What would you like to know about? [Implants] [Braces] [Something else] |
| 3 | Conversation | Great 👌 When would suit you? [Earliest time] [This week] [Prices first] |
| 5 | Conversation | Prices are set after the check-up and X-ray, and you can pay over 12 months. Here is a short video from {doctor} explaining the steps: {link} [Book me] [Talk to someone] |
| 6 | Marketing | {first name}, every tool we use is sterilised in front of you and comes with a written guarantee. To book, reply "book". [Book me] |
| 8 | Marketing | {first name}, the offer you asked about is open today only. Shall we book you? [Yes, book me] [Talk to someone] |

- **Cost per person:** free in Egypt and Saudi Arabia while every message falls inside the free window (the coach warns
  when a step falls after it).

### 2. Appointment reminders

- **Goal:** arrived. **Kind:** care. **Priority:** 8. **A reply stops it:** yes. **Re-entry:** always (each booking).
- **Rule:** when "appointment booked" · if "has WhatsApp" · enter "Appointment reminders" (subject = the appointment).
- **Tags:** none.
- **Steps:**
  1. **Wait** until 24 hours before the appointment (sent at once when the booking is closer).
  2. **Confirmation** · utility template · buttons "Confirmed" · "I want to change the time" · **not after** the
     appointment.
  3. **If** "I want to change the time" → task for reception "Move {first name}'s appointment"; the flow waits.
  4. **Wait** until 2 hours before → **on-the-way message** · utility template (or a free conversation message when the
     reply window is open) · **not after** the appointment.
  5. **End.**
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 2 | Utility | Hello {first name}, a reminder of your appointment at {clinic name} on {appointment date} at {appointment time} with {doctor}. [Confirmed] [I want to change the time] |
| 4 | Utility | We are expecting you today at {appointment time}. The clinic's location: {map link} |

- **Cost per person:** at most two utility messages: Egypt $0.0072 · Saudi Arabia $0.023 (less when the window is open).

### 3. 6-month recall

- **Goal:** booked. **Kind:** care. **Priority:** 5. **A reply stops it:** yes. **Re-entry:** after 150 days.
- **Rule:** when "service recorded: scaling" · enter "6-month recall". (Optional nightly rule: every night · if the
  computed tag "No visit for 6 months" and not in this flow · enter.)
- **On activation:** the dialog "N patients had scaling in the last 30/60/90 days — add them?", default No.
- **Tags:** "6-month recall".
- **Steps:**
  1. **Wait** 175 days, then until 11:00.
  2. **Message** · marketing template (Meta usually treats come-back messages as marketing) · buttons "Book me" ·
     "Later".
  3. **If** "Later" → wait 30 days → step 5. **If** no reply in 7 days → step 4.
  4. **Task for reception:** "Call {first name} about the check-up"; the flow waits for the outcome.
  5. **Second message** · marketing template · **not after** 210 days from the service.
  6. **End.** (A booking or a visit before the message ends the flow through its goal; nothing is sent.)
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 2 | Marketing | Hello {first name}, it has been 6 months since your last cleaning with {doctor}. This is the right time for a check-up. Shall we book you? [Book me] [Later] |
| 5 | Marketing | {first name}, a reminder about your check-up. Few times are left this week. [Book me] |

- **Cost per person:** at most two marketing messages: Egypt $0.129 · Saudi Arabia $0.091 (most people get one).

### 4. Crown after root canal

- **Goal:** crown booked. **Kind:** care. **Priority:** 6. **A reply stops it:** yes. **Re-entry:** never (same tooth).
- **Rule:** when "service recorded: root canal" · if no "crown" booking · do: enter "Crown after root canal" + open a
  "Crown" journey at stage "plan" (subject = the visit, the tooth and the doctor).
- **On activation:** the same add-them dialog (30/60/90 days, default No).
- **Tags:** "Needs a crown".
- **Steps:**
  1. **Wait** 3 days, then until 10:00.
  2. **Message** · utility template (follow-up on a treatment already started) · WhatsApp automatic → by hand → call
     task · **not after** 14 days.
  3. **If** replied or booked → end.
  4. **No** → **wait** 4 days → **task for reception:** "Call {first name} about the crown" (outcomes: booked ·
     reached · no answer · not interested · wrong number).
  5. **If** "no answer" → **last reminder** · utility template · **not after** 30 days.
  6. **End.**
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 2 | Utility | Hello {first name}, {doctor} finished the root canal on your tooth ({service}). To keep the tooth strong it needs a crown soon. Shall we book you a time? [Book me] [I have a question] |
| 5 | Utility | {first name}, a reminder that the treated tooth still needs a crown. Call us on {clinic phone} or reply here. [Book me] |

- **Note for Sherif:** "I have a question" is a "Talk to someone" button: it hands over to reception. "Book me" only
  routes the flow.
- **Cost per person:** at most two utility messages: Egypt $0.0072 · Saudi Arabia $0.023 (the call is free).

### 5. Post-procedure instructions

- **Goal:** none (ends by itself). **Kind:** care. **Priority:** 7. **A reply stops it:** yes. **Re-entry:** always.
- **Rule:** when "service recorded" · if the service is on the clinic's procedure list (for example extraction,
  implant, root canal) · enter "Post-procedure instructions". The instructions for each service are written in its
  own template.
- **Tags:** none.
- **Steps:**
  1. **Wait** 1 hour after the service is recorded (outside quiet hours).
  2. **Instructions** · utility template (or a conversation message when the window is open) · **not after** 12
     hours.
  3. **Wait** 2 days, then until 18:00.
  4. **Check-in** · utility template · buttons "All good" · "I have pain or a question".
  5. **If** "I have pain or a question" → task for reception "{first name} has pain after {service}: tell {doctor}"
     (urgent).
  6. **End.**
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 2 | Utility | Get well soon, {first name}. After your {service}: no hot food or drink for 2 hours, and take the medicine as {doctor} prescribed. If there is bleeding or strong pain, call us on {clinic phone}. |
| 4 | Utility | {first name}, how are you feeling after your {service}? [All good] [I have pain or a question] |

- **Cost per person:** at most two utility messages: Egypt $0.0072 · Saudi Arabia $0.023.

### 6. No-show follow-up

- **Goal:** a new booking. **Kind:** care. **Priority:** 4. **A reply stops it:** yes. **Re-entry:** after 7 days.
- **Rule:** when "no-show" · if not "do not message" · enter "No-show follow-up".
- **Tags:** "Missed once".
- **Steps:**
  1. **Wait** 2 hours after the appointment (outside quiet hours).
  2. **Message** · utility template (about a booked appointment) · buttons "Book me a new time" · "Talk to someone".
  3. **If** no reply in a day → **task for reception:** "Call {first name}: missed yesterday's appointment"; the flow
     waits for the outcome.
  4. **End.**
- **Messages (drafts for Sherif to correct):**

| Step | Category | English |
|---|---|---|
| 2 | Utility | {first name}, we missed you today at your appointment with {doctor}. Shall we book you another time that suits you? [Book me a new time] [Talk to someone] |

- **Cost per person:** one utility message: Egypt $0.0036 · Saudi Arabia $0.0115 (if Meta treats it as marketing:
  $0.0644 / $0.0455).

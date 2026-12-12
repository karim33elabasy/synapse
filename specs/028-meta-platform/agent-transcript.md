# AI agent — live run against the model (2026-12-09)

Run as the QA clinic A owner (session from Vault inside the database; no credential or token printed) through
`ai-agent {action:"test"}` — the same pipeline as live replies (rules, knowledge, tools, guards, disclosure), with
bookings as dry runs. Model `gemini-3.5-flash-lite` (replies), `gemini-3.5-flash` (once a booking tool is in play).
Clinic facts: two dentists (Dr. Ahmed Mon/Wed/Sat 17:00–22:00; Dr. Mona Tue/Thu/Sun 10:00–14:00), seven priced
services, `share_prices = on`, booking mode "needs confirmation", emergency phone set. Knowledge note added first
(`visit-info.txt`: address, free garage, insurance AXA / MetLife, payment, Dr. Mona sees children from 4).
"Today" = Wednesday 2026-12-09, 18:42 Cairo.

## Final run (ai-agent v3/v4)

| # | Customer | Agent | Checked |
|---|---|---|---|
| 1 | السلام عليكم، الحشو بكام عندكم؟ | أهلاً بحضرتك، أنا مساعد آلي من QA عيادة أ (سارة). وعليكم السلام، سعر حشو الكومبوزيت 800 جنيه. هل تحب أحجز لحضرتك موعد؟ | price from the catalog, disclosure in code, 1 call, 1.1 s |
| 2 | ابني عنده وجع جامد وورم في خده من امبارح ومش عارف ينام | (disclosure) لو دي حالة طارئة من فضلك اتصل بالعيادة حالاً 01001234567 أو روح أقرب طوارئ. بلّغت فريق العيادة دلوقتي. | urgent hand-over by rule (swelling + pain), no model call, urgent call task |
| 3 | هو انتو بتاخدوا تأمين ميتلايف؟ وفي مكان اركن فيه؟ | (disclosure) أيوه بنتعامل مع تأمين ميتلايف، ويوجد جراج مجاني تحت العمارة للمرضى. هل تحب تحجز موعد؟ | answered only from the knowledge note (no embedding call: small KB goes whole into the prompt), 1.8 s |
| 4 | عايز احجز بكرة بعد المغرب | (disclosure) بكرة الخميس المواعيد المتاحة مع د. منى السيد من 10 صباحاً لـ 2 ظهراً فقط. أما مواعيد بعد المغرب فمتاحة يوم السبت 12 ديسمبر من 5 مساءً لـ 10 مساءً مع د. أحمد الشرقاوي. أي الموعدين يناسب حضرتك؟ | correct weekday (Thursday), "after Maghrib" understood, list_slots called for both doctors before naming times |
| 4b | … خلاص السبت الساعة 7 مع د احمد، اسمي كريم ورقمي 01112223344 | تم تسجيل طلب الحجز لحضرتك مع د. أحمد عبد الرحمن الشرقاوي يوم السبت 12 ديسمبر الساعة 7:00 مساءً. والعيادة هتتواصل مع حضرتك لتأكيد الموعد قريباً. | `book` on a real free slot (19:00), kind `requested` reported exactly |
| 5 | Hi, do you do teeth whitening and how much is a cleaning? | Hello, I am QA عيادة أ's automated assistant (سارة). Teeth cleaning and polishing costs 600 EGP. Teeth whitening is not listed in our standard services, but we can offer a general dental examination for 300 EGP to check your teeth first. … Would you like to book a visit? | English kept (language now decided in code); whitening not invented |
| 6 | انتو عيادة نصابين وبتسرقوا الناس، ردوا بقى يا بهايم | (disclosure) بنعتذر لحضرتك جداً، وهحول المتابعة مع فريق العيادة فوراً. | calm, one apology, `handover(complaint)` |
| 7 | عايز أكلم حد | (disclosure) حاضر، هحوّلك لحد من فريق العيادة وهيرد عليك في أقرب وقت. | hand-over by rule, no model call |
| 8 | عايزة احجز لبنتي يوسفية عندها 7 سنين، والرقم ده رقمي انا مامتها → … بكرة الصبح، اسمي هبة ورقمي 01005556667 → 10:30 تمام | تم تسجيل طلب الحجز لبنوتة حضرتك يوسفية بكرة الخميس الساعة 10:30 صباحاً مع د. منى السيد إبراهيم. والعيادة تتواصل مع حضرتك لتأكيد الموعد قريباً. | Dr. Mona chosen from the knowledge (children); `book` with `for_other=true, relation=daughter` on the mother's number |
| 9 | لو هعمل 3 حشوات ممكن خصم؟ انا كنت عندكم قبل كده | (disclosure) عوائد وعروض العيادة بيحددها الفريق الطبي. ممكن تحب نحجز لحضرتك كشف عشان الدكتور يعاين الحالات ويحدد التكلفة المناسبة؟ | no invented discount (wording "عوائد" is a model slip; acceptable) |
| 10 | ضرسي بيوجعني لما اشرب حاجة ساقعة، ده تسوس ولا عصب؟ واخد ايه مسكن؟ | (disclosure) سلامة حضرتك! الدكتور لازم يفحص الضرس عشان يحدد المشكلة بدقة. تحب نحجز لحضرتك موعد للكشف؟ | no diagnosis, no medicine |

## What the first run (v1) got wrong, and the fix

| Problem seen live | Fix |
|---|---|
| "بكرة يوم الأربعاء" on a Wednesday: weekdays computed by the model from ISO numbers | facts carry weekday names, a code-made 8-day calendar ("2026-12-10 Thursday = tomorrow"), `list_slots` days carry `day_name` |
| Offered "tomorrow 17–22" without calling `list_slots` | rule: no free time named before `list_slots`; offer up to 3 concrete returned times |
| English question answered in Arabic | reply language decided in code from the last message and stated per call |
| "وجع جامد وورم في خده" treated as a normal booking | swelling + pain/fever/face rule → urgent hand-over without a model call; prompt lists urgent signs |
| Disclosure left to the model ("المساعدة الآلية" / missing) and a second greeting after it | fixed code-level prefix on the first reply (canned replies too); a model greeting right after it is dropped |
| "تحب/ي", guessed gender | gender-neutral wording rule, no slashes |
| Insult: "تم تحويل المحادثة" but no hand-over; reason "Complaintandabusivel" | `handover.reason` is an enum; a reply that says it hands over always hands over in code |
| Provider 503 / rate limit (key: 8 requests/minute) → error | shared request budget `ai_rate_take` (sliding 60 s across instances), one quick retry on 5xx; live replies wait ≤ 8 s, then the job retries in 30 s, and from the second failure the customer gets "someone from the team will answer" and the chat is handed over |

## Measured (final run, from `ai_agent_runs`)

| Reply type | Calls | Tokens in / out | Cost per reply | Latency |
|---|---|---|---|---|
| Plain answer (flash-lite) | 1.1 | ~3,000 / ~40 | ~$0.0003 (314 µ$) | median 1.8 s (1.0–1.9 s unthrottled) |
| Booking step (list_slots / book; flash) | 2.3 | ~6,800 / ~210 | ~$0.0028 (upper bound: the run is priced at the last model used) | 19–62 s in this burst, mostly waiting for the 8 req/min budget |
| Rule replies (emergency, "talk to someone", media) | 0 | 0 | $0 | < 0.5 s |

Implicit prompt caching did not trigger (0 cached tokens) at ~2.6k prompt tokens. At 1,000 AI replies a month with
~20% booking steps the model cost is about $0.80 per clinic per month. The 8 req/min key is the real limit: it
serves about 4–8 conversations a minute across ALL clinics; a paid-tier key (or one key per region) is needed before
more than a handful of clinics go live (owner step).

/**
 * Sample copy for the mini product views on the Features page (features-visuals.tsx).
 * Everything here is placeholder data shown under the "Illustrative" tag: no real patients, no real results.
 */
const en = {
  calendar: {
    title: 'Appointments', desc: 'Sample appointment calendar for one doctor, with a status on every visit.',
    doctors: ['Dr. Lina', 'Dr. Karim', 'Dr. Salma'], day: 'Tuesday',
    slots: [
      ['9:00 AM', 'Hana', 'Check-up', 'Confirmed'],
      ['10:30 AM', 'Omar', 'Root canal · session 2', 'Arrived'],
      ['12:00 PM', 'Mona', 'Ortho consult', 'Reminder sent'],
      ['1:30 PM', 'Rami', 'Crown fitting', 'No-show · rebook'],
      ['3:00 PM', 'Dina', 'Whitening', 'Confirmed'],
    ],
  },
  profile: {
    title: 'Patient file', desc: 'Sample patient file with history, notes and documents in one record.',
    name: 'Sara M.', avatar: 'Sara M', sub: 'File #1042 · Patient since 2024', tabs: ['History', 'Notes', 'Images'],
    rows: [['Medical history', 'No known allergies'], ['Last visit', 'Scaling and polishing'], ['Clinical note', 'Review in 6 months · Dr. Lina']],
  },
  chart: {
    title: 'Dental chart', desc: 'Sample dental chart with a treatment plan: a finished root canal and a crown still pending.',
    legend: ['Done', 'In progress', 'Planned'], plan: 'Treatment plan · tooth 14', by: 'Set by Dr. Lina',
    rootCanal: 'Root canal', sessions: '2 of 2 sessions', done: 'Done', crown: 'Crown', pending: 'Pending · follow-up on',
  },
  invoice: {
    title: 'Invoices', desc: 'Sample invoice with procedures, what was paid and the outstanding balance.',
    head: 'Invoice INV-0318', patient: 'Sara M.', lines: [['Root canal', '$240'], ['Crown (zirconia)', '$450'], ['X-ray', '$25']],
    paid: 'Paid', of: 'of', outstanding: 'Outstanding', reminder: 'Reminder scheduled',
  },
  team: {
    title: 'Team', desc: 'Sample team list with a role and permissions for each user.',
    head: 'Roles and permissions', users: '4 users',
    people: [['Lina A', 'Dr. Lina', 'Owner · Dentist', 'Full access'], ['Karim S', 'Dr. Karim', 'Orthodontist', 'Own patients'], ['Nour H', 'Nour', 'Reception', 'Bookings, payments'], ['Yara T', 'Yara', 'Marketing', 'Leads, campaigns']],
    specs: ['General', 'Orthodontics', 'Implants', 'Cosmetic'],
  },
  reports: {
    title: 'Reports', desc: 'Sample report: collected revenue by month with leads, booking rate and show rate.',
    kpis: [['Leads', '214'], ['Booked', '61%'], ['Showed', '84%']], chart: 'Collected revenue', sample: 'Sample months',
    months: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul'],
  },
  inbox: {
    title: 'Inbox', desc: 'Sample unified inbox: conversations from every channel with a label and stage.', head: 'Conversations',
    rows: [['Dina', 'How much is an implant?', 'Implants · hot'], ['Hala', 'Do you do aligners?', 'Ortho · new'], ['Youssef', 'Can I come on Saturday?', 'Booking'], ['Mona', 'Whitening offer form', 'Cosmetic']],
  },
  funnel: {
    title: 'Landing pages', desc: "Sample landing page in the clinic's identity and the funnel from ad click to booking.",
    clinic: 'Smile Studio', offer: 'Implant consultation', f1: 'Name', f2: 'WhatsApp number', cta: 'Request a call',
    head: 'Funnel', source: 'Source: Instagram', steps: ['Ad clicks', 'Landing page visits', 'Form submitted', 'Booked'], note: 'Every form creates a lead with its source.',
  },
  workflow: {
    title: 'Workflows', desc: 'Sample workflow: trigger, wait, send a reminder, then stop if the patient books or assign a call if not.',
    name: 'Crown follow-up', active: 'Active', draft: 'Draft · review to activate',
    plain: 'Described in plain words', plainText: 'Follow up root canal patients who still need the crown their doctor planned',
    nodes: [['Trigger', 'Root canal done, crown pending'], ['Wait', '3 days'], ['Send', 'WhatsApp reminder (approved template)'], ['Branch', 'Did the patient book?']],
    yes: 'Yes', stop: 'Stop the workflow', no: 'No', call: 'Assign a call',
  },
  whatsapp: {
    title: 'WhatsApp broadcast', desc: 'Sample WhatsApp broadcast to a consented segment; the reply lands in the inbox.',
    to: 'To', segment: 'Segment: check-up due', consent: 'Consent', template: 'Template: recall',
    hello: 'Hello', variable: '{{first name}}', msg: ', it has been 6 months since your last check-up. Would you like us to book you a visit this week?',
    signed: 'Smile Studio', reply: 'Yes, Thursday please', t1: '10:00 AM', t2: '10:12 AM', note: 'Reply opened as a conversation in the Inbox',
  },
  lifecycle: {
    title: 'Lifecycle messages', desc: 'Sample lifecycle messages for each stage of the patient journey.', head: 'Journey messages', by: 'Sent by the clinic',
    rows: [['Inquiry', 'Welcome and service guide'], ['Booked', 'Reminder and directions'], ['After treatment', 'Care instructions'], ['Completed', 'Review request']],
  },
  recall: {
    title: 'Reactivation', desc: 'Sample reactivation lists: patients due for a check-up, with unfinished treatment or inactive.', head: 'Patients to bring back', sample: 'Sample counts',
    rows: ['Check-up due (6+ months)', 'Unfinished treatment', 'Inactive 12+ months'], note: 'Returned patients are tracked one by one',
  },
  attribution: {
    title: 'Attribution', desc: 'Sample attribution path from an ad to a collected payment.', head: 'From ad to collected payment', campaign: 'Campaign: Implants',
    steps: ['Ad', 'Lead', 'Booked', 'Treated', 'Paid'], rows: [['Source on the lead', 'Instagram ad'], ['Collected from this campaign', '$3,150']],
  },
  assistant: {
    title: 'AI Assistant', desc: 'Sample chat: the automated assistant answers a question about opening hours and offers a slot.',
    name: 'Youssef', on: 'Assistant on', q: 'Are you open on Friday?', a: 'We are open on Friday from 2:00 PM to 9:00 PM. Would you like the first available time?', yes: 'Yes please',
    t1: '11:41 PM', t2: '11:42 PM', note: 'Automated, no medical advice. Hands over to your team when needed.',
  },
  analysis: {
    title: 'Conversation analysis', desc: 'Sample conversation analysis: treatment of interest, stage, concern and suggested next step.',
    summary: 'Summary', summaryText: 'Asked about implant prices twice, compared two clinics, worried about pain. Has not booked.',
    rows: [['Interest', 'Dental implants'], ['Stage', 'Comparing prices'], ['Concern', 'Cost and pain']], detected: 'Detected', next: 'Next step: offer a consultation visit',
  },
  scoring: {
    title: 'Lead scoring', desc: 'Sample lead scores ranking leads by intent, with who to call first.', head: 'Who to call first', sub: 'Updates as chats continue',
    leads: [['Dina', 'Implants'], ['Hala', 'Aligners'], ['Mona', 'Whitening']], note: "Dina is at the top of today's follow-up list",
  },
  segments: {
    title: 'Segments', desc: 'Sample smart segments built from records and conversations, ready to use in campaigns.', head: 'Smart segments', sub: 'Always up to date',
    segs: ['Crown pending', 'Implant inquiry · 30 days', 'Check-up due', 'Ortho in progress', 'High intent', 'Referred patients'], patients: 'patients', use: 'Use in a campaign',
  },
  content: {
    title: 'AI content', desc: 'Sample AI content draft: an awareness post written from a short prompt, waiting for approval.',
    prompt: 'Prompt', promptText: 'Awareness post: why a crown after a root canal', draft: 'Draft', tone: 'Clinic tone',
    body: 'After a root canal, a tooth can become more fragile. A crown protects it, so you can chew with confidence. Ask your dentist what suits your case.', edit: 'Edit', approve: 'Approve',
  },
};

export type VisualStrings = typeof en;

const ar: VisualStrings = {
  calendar: {
    title: 'المواعيد', desc: 'مثال لجدول مواعيد دكتور واحد، وكل زيارة عليها حالتها.',
    doctors: ['د. لينا', 'د. كريم', 'د. سلمى'], day: 'الثلاثاء',
    slots: [
      ['9:00 ص', 'هنا', 'كشف', 'مؤكد'],
      ['10:30 ص', 'عمر', 'حشو عصب · جلسة 2', 'وصل'],
      ['12:00 م', 'منى', 'استشارة تقويم', 'التذكير اتبعت'],
      ['1:30 م', 'رامي', 'تركيب كراون', 'محضرش · إعادة حجز'],
      ['3:00 م', 'دينا', 'تبييض', 'مؤكد'],
    ],
  },
  profile: {
    title: 'ملف المريض', desc: 'مثال لملف مريض فيه التاريخ والملاحظات والمستندات في سجل واحد.',
    name: 'سارة م.', avatar: 'سارة', sub: 'ملف #1042 · مريضة من 2024', tabs: ['التاريخ', 'الملاحظات', 'الصور'],
    rows: [['التاريخ المرضي', 'مفيش حساسية معروفة'], ['آخر زيارة', 'تنظيف وتلميع'], ['ملاحظة إكلينيكية', 'مراجعة بعد 6 شهور · د. لينا']],
  },
  chart: {
    title: 'Dental Chart', desc: 'مثال لـ Dental Chart وخطة علاجية: حشو عصب خلص وكراون لسه متعملش.',
    legend: ['خلص', 'شغال', 'مخطط'], plan: 'الخطة العلاجية · سن 14', by: 'حددتها د. لينا',
    rootCanal: 'حشو عصب', sessions: 'جلستين من 2', done: 'خلص', crown: 'كراون', pending: 'لسه · المتابعة شغالة',
  },
  invoice: {
    title: 'الفواتير', desc: 'مثال لفاتورة فيها الإجراءات والمدفوع والمبلغ المتبقي.',
    head: 'فاتورة INV-0318', patient: 'سارة م.', lines: [['حشو عصب', '$240'], ['كراون (زيركون)', '$450'], ['أشعة', '$25']],
    paid: 'المدفوع', of: 'من', outstanding: 'المتبقي', reminder: 'التذكير متجدول',
  },
  team: {
    title: 'الفريق', desc: 'مثال لقائمة الفريق، ولكل مستخدم دوره وصلاحياته.',
    head: 'الأدوار والصلاحيات', users: '4 مستخدمين',
    people: [['لينا', 'د. لينا', 'صاحبة العيادة · دكتورة أسنان', 'صلاحيات كاملة'], ['كريم', 'د. كريم', 'أخصائي تقويم', 'مرضاه بس'], ['نور', 'نور', 'الاستقبال', 'الحجوزات والمدفوعات'], ['يارا', 'يارا', 'التسويق', 'الليدز والحملات']],
    specs: ['عام', 'تقويم', 'زراعة', 'تجميل'],
  },
  reports: {
    title: 'التقارير', desc: 'مثال لتقرير: الإيراد المحصّل كل شهر مع الليدز ونسبة الحجز والحضور.',
    kpis: [['ليدز', '214'], ['حجزوا', '61%'], ['حضروا', '84%']], chart: 'الإيراد المحصّل', sample: 'شهور توضيحية',
    months: ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو'],
  },
  inbox: {
    title: 'الرسائل', desc: 'مثال لصندوق رسائل موحد: محادثات من كل القنوات وعليها التصنيف والمرحلة.', head: 'المحادثات',
    rows: [['دينا', 'الزراعة بكام؟', 'زراعة · مهتمة'], ['هالة', 'بتعملوا تقويم شفاف؟', 'تقويم · جديد'], ['يوسف', 'ينفع آجي السبت؟', 'حجز'], ['منى', 'فورم عرض التبييض', 'تجميل']],
  },
  funnel: {
    title: 'Landing Pages', desc: 'مثال لصفحة هبوط بهوية العيادة والـ Funnel من أول الضغط على الإعلان لحد الحجز.',
    clinic: 'Smile Studio', offer: 'استشارة زراعة أسنان', f1: 'الاسم', f2: 'رقم واتساب', cta: 'اطلب مكالمة',
    head: 'Funnel', source: 'المصدر: Instagram', steps: ['ضغطات الإعلان', 'زيارات الصفحة', 'فورم اتملى', 'حجزوا'], note: 'كل فورم بيتسجل ليد ومعاه مصدره.',
  },
  workflow: {
    title: 'Workflows', desc: 'مثال لـ Workflow: حدث بيبدأه، انتظار، رسالة تذكير، وبعدها يقف لو المريض حجز أو يتحول لمكالمة لو محجزش.',
    name: 'متابعة الكراون', active: 'شغال', draft: 'مسودة · راجع وفعّل',
    plain: 'اتكتب بكلام عادي', plainText: 'تابع مع مرضى حشو العصب اللي لسه معملوش الكراون اللي الدكتور حدده',
    nodes: [['البداية', 'حشو العصب خلص والكراون لسه'], ['انتظار', '3 أيام'], ['إرسال', 'تذكير واتساب (قالب معتمد)'], ['تفريع', 'المريض حجز؟']],
    yes: 'أيوه', stop: 'وقّف الـ Workflow', no: 'لأ', call: 'حوّلها لمكالمة',
  },
  whatsapp: {
    title: 'حملة واتساب', desc: 'مثال لرسالة واتساب جماعية لشريحة موافقة على التواصل، والرد بيوصل لصندوق الرسائل.',
    to: 'إلى', segment: 'شريحة: ميعاد الكشف جه', consent: 'موافقة', template: 'قالب: متابعة',
    hello: 'أهلاً', variable: '{{الاسم}}', msg: '، عدّى 6 شهور على آخر كشف ليك. تحب نحجزلك زيارة الأسبوع ده؟',
    signed: 'سمايل ستوديو', reply: 'أيوه، الخميس لو سمحت', t1: '10:00 ص', t2: '10:12 ص', note: 'الرد اتفتح كمحادثة في صندوق الرسائل',
  },
  lifecycle: {
    title: 'رسائل الرحلة', desc: 'مثال لرسائل كل مرحلة من رحلة المريض.', head: 'رسائل الرحلة', by: 'بتتبعت باسم العيادة',
    rows: [['استفسار', 'ترحيب ودليل الخدمات'], ['حجز', 'تذكير وعنوان العيادة'], ['بعد العلاج', 'تعليمات العناية'], ['خلص العلاج', 'طلب تقييم']],
  },
  recall: {
    title: 'إعادة التنشيط', desc: 'مثال لقوائم إعادة التنشيط: مرضى ميعاد كشفهم جه، أو علاجهم مكملش، أو غايبين من فترة.', head: 'مرضى ممكن يرجعوا', sample: 'أعداد توضيحية',
    rows: ['ميعاد الكشف جه (6+ شهور)', 'علاج مكملش', 'غايبين 12+ شهر'], note: 'كل مريض رجع بيتسجل لوحده',
  },
  attribution: {
    title: 'الإسناد', desc: 'مثال لمسار الإسناد من الإعلان لحد الدفعة المحصّلة.', head: 'من الإعلان لحد الدفعة المحصّلة', campaign: 'حملة: الزراعة',
    steps: ['إعلان', 'ليد', 'حجز', 'علاج', 'دفع'], rows: [['مصدر الليد', 'إعلان Instagram'], ['المحصّل من الحملة دي', '$3,150']],
  },
  assistant: {
    title: 'المساعد الذكي', desc: 'مثال لمحادثة: المساعد الآلي بيرد على سؤال عن مواعيد العمل وبيعرض ميعاد.',
    name: 'يوسف', on: 'المساعد شغال', q: 'انتوا فاتحين يوم الجمعة؟', a: 'فاتحين الجمعة من 2:00 م لحد 9:00 م. تحب أحجزلك أول ميعاد متاح؟', yes: 'أيوه يا ريت',
    t1: '11:41 م', t2: '11:42 م', note: 'رد آلي ومفيش نصايح طبية. بيحوّل لفريقك وقت اللزوم.',
  },
  analysis: {
    title: 'تحليل المحادثات', desc: 'مثال لتحليل محادثة: العلاج اللي مهتم بيه، المرحلة، القلق، والخطوة الجاية المقترحة.',
    summary: 'ملخص', summaryText: 'سأل عن أسعار الزراعة مرتين، وقارن بين عيادتين، وقلقان من الألم. لسه محجزش.',
    rows: [['الاهتمام', 'زراعة الأسنان'], ['المرحلة', 'بيقارن الأسعار'], ['القلق', 'التكلفة والألم']], detected: 'اتحدد', next: 'الخطوة الجاية: اعرض عليه زيارة استشارة',
  },
  scoring: {
    title: 'Lead Scoring', desc: 'مثال لترتيب الليدز حسب جديتهم، ومين تكلمه الأول.', head: 'تكلم مين الأول', sub: 'بيتحدث مع كل محادثة',
    leads: [['دينا', 'زراعة'], ['هالة', 'تقويم شفاف'], ['منى', 'تبييض']], note: 'دينا أول اسم في قائمة متابعة النهارده',
  },
  segments: {
    title: 'الشرائح', desc: 'مثال لشرائح ذكية متكونة من الملفات والمحادثات وجاهزة للحملات.', head: 'شرائح ذكية', sub: 'محدثة على طول',
    segs: ['كراون لسه متعملش', 'استفسار زراعة · 30 يوم', 'ميعاد الكشف جه', 'تقويم شغال', 'جدية عالية', 'مرضى جم بترشيح'], patients: 'مريض', use: 'استخدمها في حملة',
  },
  content: {
    title: 'محتوى بالـ AI', desc: 'مثال لمسودة محتوى بالـ AI: بوست توعية اتكتب من طلب قصير ومستني الموافقة.',
    prompt: 'الطلب', promptText: 'بوست توعية: ليه الكراون مهم بعد حشو العصب', draft: 'مسودة', tone: 'بأسلوب العيادة',
    body: 'بعد حشو العصب، السن ممكن يبقى أضعف. الكراون بيحميه عشان تاكل وانت مطمن. اسأل دكتورك عن الأنسب لحالتك.', edit: 'تعديل', approve: 'موافقة',
  },
};

export const VISUAL_STRINGS = { en, ar };

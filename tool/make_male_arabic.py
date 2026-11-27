#!/usr/bin/env python3
"""Builds assets/translations/ar-EG-male.json: the complete Egyptian Arabic for a male user.

ar-EG.json is written for a female user ("اختاري", "تقدري", "ليكي"). The male file holds EVERY key
of ar-EG.json, with each word that addresses the user turned to the male form ("اختار", "تقدر",
"ليك"). Words about the patient or another person ("المريضة", "موظفة الاستقبال") are left alone.

    python3 tool/make_male_arabic.py           # writes ar-EG-male.json
    python3 tool/make_male_arabic.py --check   # exits 1 when the file is out of date or a word
                                               # looks female and has no male form yet
    python3 tool/make_male_arabic.py --adopt   # after a merge: keeps male wordings other
                                               # branches wrote into ar-EG-male.json

Re-run it (with --adopt) after merging work that added keys to ar-EG.json or ar-EG-male.json. On
a merge conflict in ar-EG-male.json, take either side: the file is rebuilt from ar-EG.json.

Each key's male text comes from, in order:
1. tool/ar_eg_male_overrides.json: {key: {"female": ar-EG text, "male": male text}}. Used only
   while ar-EG still holds that exact female text; when the female text changed the override is
   reported as stale and the rules below are used instead (fix the override by hand).
   `add_strings.py` records every explicit "ar-EG-male" value here.
2. The word list below (whole words only): the user-addressed female forms seen in the app.
   Words that can also mean something else (e.g. "عدّي" pass / count, "دوري" periodic / search)
   are not in the list; give those keys an override.

Keys whose text has a word that looks like a female form but is not in the list are printed, so
a new word is noticed (add it to WORDS, or to NOT_FEMALE when it is not addressed to the user).
"""
import collections
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEMALE_PATH = os.path.join(ROOT, 'assets', 'translations', 'ar-EG.json')
MALE_PATH = os.path.join(ROOT, 'assets', 'translations', 'ar-EG-male.json')
OVERRIDES_PATH = os.path.join(ROOT, 'tool', 'ar_eg_male_overrides.json')

# Arabic letters, tatweel and marks (shadda, harakat). Not punctuation (، ؛ ؟).
WORD = re.compile(r'[ء-غـ-ٰٟ-ۓ]+')

# Female word -> male word. Whole words only.
WORDS = {
    'اكتبي': 'اكتب', 'اقفلي': 'اقفل', 'وافتحيه': 'وافتحه', 'وصّلي': 'وصّل', 'وجرّبي': 'وجرّب',
    'ليكي': 'ليك', 'اسألي': 'اسأل', 'شوفي': 'شوف', 'تقدري': 'تقدر', 'تكمّلي': 'تكمّل',
    'ارجعي': 'ارجع', 'بتكتبيه': 'بتكتبه', 'بتكتبيها': 'بتكتبها', 'بتكتبي': 'بتكتب',
    'علّمي': 'علّم', 'تسجّلي': 'تسجّل', 'وتقدري': 'وتقدر', 'تدوّري': 'تدوّر', 'دوّري': 'دوّر',
    'اتأكدي': 'اتأكد', 'سجّليه': 'سجّله', 'سجّلي': 'سجّل', 'تسيبي': 'تسيب', 'كتبتيه': 'كتبته',
    'كتبتيها': 'كتبتها', 'كتبتي': 'كتبت', 'امسحيها': 'امسحها', 'كمّلي': 'كمّل', 'افتحي': 'افتح',
    'انسخي': 'انسخ', 'احفظي': 'احفظ', 'وابدئي': 'وابدأ', 'فتحتي': 'فتحت', 'غيّري': 'غيّر',
    'أظهري': 'أظهر', 'ابعتي': 'ابعت', 'صغّري': 'صغّر', 'وشوفي': 'وشوف', 'حمّلي': 'حمّل',
    'امسحي': 'امسح', 'املي': 'املا', 'شغليها': 'شغّلها', 'تحجزي': 'تحجز', 'اختاري': 'اختار',
    'جرّبتي': 'جرّبت', 'تفتحي': 'تفتح', 'اخرجي': 'اخرج', 'استخدمي': 'استخدم',
    'متستخدميش': 'متستخدمش', 'تجهّزي': 'تجهّز', 'نسيتي': 'نسيت', 'وتختاري': 'وتختار',
    'مختارتيش': 'مختارتش', 'اختاريه': 'اختاره', 'شيليه': 'شيله', 'تشيلي': 'تشيل', 'شيلي': 'شيل',
    'هتفتحي': 'هتفتح', 'اكتبيه': 'اكتبه', 'إداكي': 'إداك', 'جهّزي': 'جهّز', 'وكمّلي': 'وكمّل',
    'تخرجي': 'تخرج', 'هتحتاجي': 'هتحتاج', 'تدخلي': 'تدخل', 'خليكي': 'خليك', 'ضيفي': 'ضيف',
    'تشوفي': 'تشوف', 'أضيفي': 'أضف', 'أعيدي': 'أعد', 'فانتي': 'فانت', 'بتعرفيها': 'بتعرفها',
    'اربطي': 'اربط', 'سيبيها': 'سيبها', 'تشوفيه': 'تشوفه', 'تغيري': 'تغيّر', 'طبّقي': 'طبّق',
    'تطبّقي': 'تطبّق', 'اسحبي': 'اسحب', 'تختاريها': 'تختارها', 'اختاريها': 'اختارها',
    'تكتبي': 'تكتب', 'اقفليها': 'اقفلها', 'تدوسي': 'تدوس', 'سيبيه': 'سيبه',
    'بتتعاملي': 'بتتعامل', 'محتاجاه': 'محتاجه', 'ضيفيهم': 'ضيفهم', 'حدديه': 'حدده',
    'وتعملي': 'وتعمل', 'جرّبي': 'جرّب', 'هتسيبيه': 'هتسيبه', 'تعرفي': 'تعرف', 'ابدئي': 'ابدأ',
    'بتشتغلي': 'بتشتغل', 'عليكي': 'عليك', 'تغيّريها': 'تغيّرها', 'ابحثي': 'ابحث', 'حددي': 'حدد',
    'جهزي': 'جهّز', 'ودوسي': 'ودوس', 'تسيبيه': 'تسيبه', 'وتضيفيه': 'وتضيفه', 'تغيّريه': 'تغيّره',
    'بتوريكي': 'بتوريك', 'ترجّعي': 'ترجّع', 'تحبي': 'تحب', 'تحفظيه': 'تحفظه', 'انسخيها': 'انسخها',
    'تنسخيها': 'تنسخها', 'عدّلي': 'عدّل', 'شيليها': 'شيلها', 'بتغيّري': 'بتغيّر', 'تختاري': 'تختار',
    'تعرفيه': 'تعرفه', 'احجزي': 'احجز', 'دوسي': 'دوس', 'وغيّري': 'وغيّر', 'اعرضي': 'اعرض',
    'راجعي': 'راجع', 'اخترتي': 'اخترت', 'تغيّري': 'تغيّر', 'اخترتيها': 'اخترتها', 'اطلبي': 'اطلب',
    'بلّغي': 'بلّغ', 'تعملي': 'تعمل', 'بتغيري': 'بتغيّر', 'قدّميه': 'قدّمه', 'أخّريه': 'أخّره',
    'اعمليها': 'اعملها', 'حطي': 'حط', 'فكّريني': 'فكّرني', 'إنتي': 'إنت', 'قلتي': 'قلت',
    'حبيتي': 'حبيت', 'غيّريه': 'غيّره', 'راجعيهم': 'راجعهم', 'واختاري': 'واختار', 'تضيفي': 'تضيف',
    'تقفلي': 'تقفل', 'وروحي': 'وروح', 'وضيفي': 'وضيف', 'تروحي': 'تروح', 'فتقدري': 'فتقدر',
    'وتحددي': 'وتحدد', 'انتي': 'انت', 'وانتي': 'وانت', 'كمّليهم': 'كمّلهم', 'خلّصي': 'خلّص',
    'وارجعي': 'وارجع', 'كمّليها': 'كمّلها', 'رجّعي': 'رجّع', 'اقبليها': 'اقبلها', 'واطبعي': 'واطبع',
    'اطبعي': 'اطبع', 'حصّلي': 'حصّل', 'هتحصّلي': 'هتحصّل', 'اعكسيها': 'اعكسها', 'اقبلي': 'اقبل',
    'اعكسي': 'اعكس', 'تبتّي': 'تبتّ', 'ضيفيه': 'ضيفه', 'تحفظي': 'تحفظ', 'فاسحبي': 'فاسحب',
    'تقارنيهم': 'تقارنهم', 'توقفي': 'توقف', 'تستلمي': 'تستلم', 'اضبطيهم': 'اضبطهم', 'تبدأي': 'تبدأ',
    'سيبي': 'سيب', 'تحوّلي': 'تحوّل', 'حوّليه': 'حوّله', 'حوّلي': 'حوّل', 'اعكسيه': 'اعكسه',
    'بتعكسيه': 'بتعكسه', 'عايزاها': 'عايزها', 'تطلّعي': 'تطلّع', 'استلمي': 'استلم', 'قولي': 'قول',
    'واقفلي': 'واقفل', 'نفّذي': 'نفّذ', 'خلصتي': 'خلصت', 'كلّمي': 'كلّم', 'دخّلي': 'دخّل',
    'أكّدي': 'أكّد', 'سجّليها': 'سجّلها', 'اتصلي': 'اتصل', 'تنسخيه': 'تنسخه', 'تاخدي': 'تاخد',
    'خدي': 'خد', 'دخّليه': 'دخّله', 'تحددي': 'تحدد', 'وسيبيها': 'وسيبها', 'تعلّمي': 'تعلّم',
    'تطبّقيها': 'تطبّقها', 'تختاريه': 'تختاره', 'هتختاريها': 'هتختارها', 'تظبطي': 'تظبط',
    'انقلي': 'انقل', 'انقليه': 'انقله', 'معندكيش': 'معندكش',
    'احتفظي': 'احتفظ', 'احذفي': 'احذف', 'احذفيها': 'احذفها', 'ادمجي': 'ادمج', 'ارفضي': 'ارفض',
    'اعملي': 'اعمل', 'بتضيفي': 'بتضيف', 'تتابعي': 'تتابع', 'تتجاهلي': 'تتجاهل', 'تحذفي': 'تحذف',
    'تحصّلي': 'تحصّل', 'تديري': 'تدير', 'تراجعي': 'تراجع', 'تسجلي': 'تسجل', 'تسجليه': 'تسجله',
    'تعدلي': 'تعدل', 'تفرّقي': 'تفرّق', 'تكملي': 'تكمل', 'توافقي': 'توافق', 'سجليه': 'سجله',
    'قارني': 'قارن', 'قرّبي': 'قرّب', 'مستنياكي': 'مستنياك', 'وافقي': 'وافق', 'وتقفلي': 'وتقفل',
    'وتنقلي': 'وتنقل', 'وعدّلي': 'وعدّل', 'اخفي': 'اخفِ', 'متأكدة': 'متأكد', 'عارفة': 'عارف',
}

# Words that end like a female form but are not addressed to the user (or read the same for a
# man): never reported. Egyptian final-weak verbs ("تلغي", "تمشي", "خلّي") are the same for both.
NOT_FEMALE = set('''
التقريبي بتتنسي وإنجليزي
فاللي توري وتلاقي
الفاضي والتنبيه اليدوي هتنادي الشهري الوهمي وتنادي بالأخصائي الإنجليزي الماضي وتعديله الأسامي اتفضلي التجاري
أنهي لأنهي إزاي أي إيه بإيه وإيه اللي باللي للي واللي في وفي دي ودي زي هي ليه ليها ليهم فيه فيها
وفيه عليه عليها عليهم وعليها بيه بيها تاني مستني ييجي بييجي هييجي بتيجي هتيجي يعني ماشي فاضي
خلّي تلغي بتلغي تمشي يلغي تلاقي هتلاقيه تسمّي يدي ويدي يديها اديه اديله ذكّرني بتخلي هيخلي
بيمشي مشي جاي الجاي بدري ولي هادي نادي مالي ينتهي تنتهي بينتهي بيخفيه بينهيه يعدّي بتمشي بتمشّي
الغي دلوقتي تحصيله إجباري إجمالي الإجمالي إلكتروني الإلكتروني إنجليزي بالإنجليزي والإنجليزي
إنستاباي اختياري استشاري افتتاحي الافتتاحي الأساسي الافتراضي الباقي التالي التاني التلقائي
تلقائي تنبيه التنبيه الزمني السري العادي العربي بالعربي القومي المبدئي المتبقي الهجري بالهجري
اليومي بالمصري بنكي تجريبي تقريبي بياناتي بتختفي تلاقيه تلاقيها المرجعي الصافي والصافي الضريبي الأصلي والأصلي
عكسي الشاي وإجمالي الرمادي والباقي الشهري التجريبي الحقيقي بتوري بالإجمالي والملغي
بتوعي هتمشي تخلّيه الفرعي
اصطناعي الاصطناعي تسويقي المجاني بتودّي تخلّي
الأسبوعي تقديري
'''.split())

SUSPECT = re.compile(r'(?:^|^[وفب])(?:ت|بت|هت|ا|إ)[ء-يّ]{2,}(?:ي|يه|يها|يهم|تي|تيه|تيها|يش|يلي|يله|يلها)$|كي$|تي$|تيش$')


def flatten(d, prefix=''):
    for k, v in d.items():
        if isinstance(v, dict):
            yield from flatten(v, prefix + k + '.')
        else:
            yield prefix + k, v


def to_male(text):
    """The male form of [text] by the word list alone (no overrides)."""
    return WORD.sub(lambda m: WORDS.get(m.group(0), m.group(0)), text)


def suspects(text):
    """Words in [text] that look like a female form the list does not know."""
    out = []
    for w in WORD.findall(text):
        if w in WORDS or w in NOT_FEMALE or w in WORDS.values():
            continue
        if SUSPECT.search(w):
            out.append(w)
    return out


def load_overrides():
    if not os.path.exists(OVERRIDES_PATH):
        return collections.OrderedDict()
    return json.load(open(OVERRIDES_PATH, encoding='utf-8'),
                     object_pairs_hook=collections.OrderedDict)


def save_overrides(overrides):
    ordered = collections.OrderedDict(sorted(overrides.items()))
    with open(OVERRIDES_PATH, 'w', encoding='utf-8') as f:
        f.write(json.dumps(ordered, ensure_ascii=False, indent=2) + '\n')


def male_for(key, female, overrides):
    o = overrides.get(key)
    if o is not None and o.get('female') == female:
        return o['male'], None
    stale = o is not None
    return to_male(female), ('stale override' if stale else None)


def generate(check=False, adopt=False, quiet=False):
    """Writes (or with [check], only compares) ar-EG-male.json. Returns the problems found.

    With [adopt], a wording already in ar-EG-male.json that differs from what the rules give
    (for example a male value another branch added to the old overlay) is kept and recorded as
    an override, against the current female text. Use it once right after a merge.
    """
    female = json.load(open(FEMALE_PATH, encoding='utf-8'),
                       object_pairs_hook=collections.OrderedDict)
    current_text = open(MALE_PATH, encoding='utf-8').read() if os.path.exists(MALE_PATH) else ''
    current = dict(flatten(json.loads(current_text))) if current_text else {}
    overrides = load_overrides()
    problems = []
    adopted = []

    def walk(node, prefix=''):
        out = collections.OrderedDict()
        for k, v in node.items():
            key = prefix + k
            if isinstance(v, dict):
                out[k] = walk(v, key + '.')
                continue
            male, note = male_for(key, v, overrides)
            had = current.get(key)
            if key not in overrides and isinstance(had, str) and had not in (male, v):
                if adopt and had.count('{}') == v.count('{}'):
                    overrides[key] = {'female': v, 'male': had}
                    adopted.append(key)
                    male, note = had, None
                else:
                    problems.append(f'{key}: ar-EG-male.json says "{had}", the rules give "{male}" '
                                    '(run with --adopt to keep the file\'s wording)')
            if note:
                problems.append(f'{key}: {note} (female text changed); check the male wording')
            if key not in overrides or note:
                for w in suspects(v):
                    problems.append(f'{key}: "{w}" looks female and has no male form')
            if male.count('{}') != v.count('{}'):
                problems.append(f'{key}: placeholders differ')
            out[k] = male
        return out

    male_tree = walk(female)
    text = json.dumps(male_tree, ensure_ascii=False, indent=2) + '\n'
    if not quiet:
        for p in problems:
            print(p)
        for k in adopted:
            print(f'{k}: kept the wording from ar-EG-male.json (check it)')
    if check:
        if current_text != text:
            problems.append('ar-EG-male.json is out of date: run python3 tool/make_male_arabic.py')
            if not quiet:
                print(problems[-1])
        return problems
    if adopted:
        save_overrides(overrides)
    open(MALE_PATH, 'w', encoding='utf-8').write(text)
    if not quiet:
        n = sum(1 for _ in flatten(male_tree))
        print(f'ar-EG-male.json: {n} keys; {len(problems)} to check')
    return problems


def main():
    problems = generate(check='--check' in sys.argv, adopt='--adopt' in sys.argv)
    if '--check' in sys.argv and problems:
        sys.exit(1)


if __name__ == '__main__':
    main()

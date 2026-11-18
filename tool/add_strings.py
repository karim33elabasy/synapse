#!/usr/bin/env python3
"""Adds keys to a Strings constants class, to every translation file and to the glossary.

Usage: add_strings.py lib/core/strings/<file>.dart ClassName rows.json

rows.json is a list of rows, one per key:

    ["ConstName", "dotted.key", "English", {
        "ar-EG": "Egyptian, female voice (the base Egyptian wording)",
        "ar-EG-male": "Egyptian, male voice (required when the wording changes for a man)",
        "ar-SA": "Saudi",
        "ar": "Standard Arabic (neutral, no gender)"
    }]

"ar-EG", "ar-SA" and "ar" are required: every Arabic file must hold every key, or the screen falls back
to English. ar-EG-male.json is complete too (every key, male voice), rebuilt from ar-EG.json by
tool/make_male_arabic.py. Give "ar-EG-male" whenever the Egyptian text speaks to the user ("اختاري",
"تقدري", "ليكي"); it is recorded in tool/ar_eg_male_overrides.json. Left out, the male text is taken
from ar-EG only when the male rules leave it unchanged and no word looks female; otherwise the
script stops and shows what it would write. Every value must keep the English text's {}
placeholders. The glossary row uses the Egyptian wording.
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_male_arabic  # noqa: E402

REQUIRED = ('ar-EG', 'ar-SA', 'ar')

path, cls, rows_path = sys.argv[1], sys.argv[2], sys.argv[3]
rows = json.load(open(rows_path, encoding='utf-8'))

for row in rows:
    if len(row) != 4 or not isinstance(row[3], dict):
        sys.exit(f'{row[0]}: give the Arabic as an object with keys {", ".join(REQUIRED)} (and ar-EG-male when it differs)')
    missing = [k for k in REQUIRED if not row[3].get(k)]
    if missing:
        sys.exit(f'{row[0]}: missing {", ".join(missing)}')
    if not row[3].get('ar-EG-male'):
        guess = make_male_arabic.to_male(row[3]['ar-EG'])
        odd = make_male_arabic.suspects(row[3]['ar-EG'])
        if guess != row[3]['ar-EG'] or odd:
            sys.exit(f'{row[0]}: give "ar-EG-male" (the male wording). The rules would write: {guess}'
                     + (f' (unknown female-looking words: {", ".join(odd)})' if odd else ''))
    holes = row[2].count('{}')
    for lang, text in row[3].items():
        if text.count('{}') != holes:
            sys.exit(f'{row[0]} ({lang}): has {text.count("{}")} {{}} placeholders, English has {holes}')

s = open(path, encoding='utf-8').read()
existing = set(re.findall(r"static const String (\w+)", s))
add = [f"  static const String {r[0]} = '{r[1]}';" for r in rows if r[0] not in existing]
s = s.rstrip()
assert s.endswith('}')
s = s[:-1].rstrip() + '\n' + '\n'.join(add) + '\n}\n'
open(path, 'w', encoding='utf-8').write(s)


def put(file_name, key, value):
    jp = f'assets/translations/{file_name}.json'
    d = json.load(open(jp, encoding='utf-8'), object_pairs_hook=collections.OrderedDict)
    node = d
    parts = key.split('.')
    for part in parts[:-1]:
        node = node.setdefault(part, collections.OrderedDict())
    node[parts[-1]] = value
    open(jp, 'w', encoding='utf-8').write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')


overrides = make_male_arabic.load_overrides()
for name, key, en, ar in rows:
    put('en', key, en)
    for lang in ('ar-EG', 'ar-SA', 'ar'):
        put(lang, key, ar[lang])
    male = ar.get('ar-EG-male')
    if male and male != make_male_arabic.to_male(ar['ar-EG']):
        overrides[key] = {'female': ar['ar-EG'], 'male': male}
    elif key in overrides:
        del overrides[key]
make_male_arabic.save_overrides(overrides)
# The male file is rebuilt whole (every key, in ar-EG's order).
make_male_arabic.generate(quiet=True)

glossary = open('docs/glossary.md', encoding='utf-8').read()
new_rows = [f'| `{key}` | {ar["ar-EG"]} | {en} |' for _, key, en, ar in rows if f'| `{key}` |' not in glossary]
if new_rows:
    with open('docs/glossary.md', 'a', encoding='utf-8') as g:
        g.write(('' if glossary.endswith('\n') else '\n') + '\n'.join(new_rows) + '\n')
print(cls, 'added', len(add), 'constants;', len(new_rows), 'glossary rows')

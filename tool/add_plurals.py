#!/usr/bin/env python3
"""Adds PLURAL keys (a count in the text) to a Strings class and to every translation file.

Usage: add_plurals.py lib/core/strings/<file>.dart rows.json

rows.json: a list of rows ["ConstName", "dotted.key", {"en": {...}, "ar-EG": {...}, "ar-SA": {...}, "ar": {...}}]
where each language is an object of plural forms: en needs one + other; every Arabic file needs
zero, one, two, few, many, other (CLDR: 0 / 1 / 2 / 3-10 / 11-99 / 100+). Every form keeps the
English {} placeholders (the first {} is the count). Read the text with
`'key'.plural(n, args: [...])` (easy_localization, `ignorePluralRules: false`). ar-EG-male.json is
rebuilt from ar-EG.json by tool/make_male_arabic.py (give an override there when the wording
addresses a woman).
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_male_arabic  # noqa: E402

path, rows_path = sys.argv[1], sys.argv[2]
rows = json.load(open(rows_path, encoding='utf-8'))
AR = ('zero', 'one', 'two', 'few', 'many', 'other')
for name, key, langs in rows:
    holes = langs['en']['other'].count('{}')
    for lang, forms in langs.items():
        need = ('one', 'other') if lang == 'en' else AR
        miss = [f for f in need if f not in forms]
        if miss:
            sys.exit(f'{name} ({lang}): missing forms {miss}')
        for f, text in forms.items():
            # "one" / "two" / "zero" may write the count in words ("يوم واحد"): then no {} for it,
            # but never more placeholders than the English text has.
            n = text.count('{}')
            if n > holes or (n < holes and f not in ('zero', 'one', 'two')):
                sys.exit(f'{name} ({lang}.{f}): needs {holes} {{}} placeholders')

s = open(path, encoding='utf-8').read()
existing = set(re.findall(r"static const String (\w+)", s))
add = [f"  static const String {r[0]} = '{r[1]}';" for r in rows if r[0] not in existing]
if add:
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
    node[parts[-1]] = collections.OrderedDict((f, value[f]) for f in AR if f in value)
    open(jp, 'w', encoding='utf-8').write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')


for name, key, langs in rows:
    for lang in ('en', 'ar-EG', 'ar-SA', 'ar'):
        put(lang, key, langs[lang])
make_male_arabic.generate(quiet=False)

glossary = open('docs/glossary.md', encoding='utf-8').read()
new_rows = [f'| `{key}` | {l["ar-EG"]["other"]} | {l["en"]["other"]} |' for _, key, l in rows
            if f'| `{key}` |' not in glossary]
if new_rows:
    with open('docs/glossary.md', 'a', encoding='utf-8') as g:
        g.write(('' if glossary.endswith('\n') else '\n') + '\n'.join(new_rows) + '\n')
print('added', len(rows), 'plural keys')

#!/usr/bin/env python3
"""Adds keys to a Strings constants class and to both translation files. Usage: add_strings.py file ClassName rows.json"""
import json, collections, re, sys
path, cls, rows_path = sys.argv[1], sys.argv[2], sys.argv[3]
rows = json.load(open(rows_path, encoding='utf-8'))  # [[ConstName, dotted.key, en, ar], ...]
s = open(path, encoding='utf-8').read()
existing = set(re.findall(r"static const String (\w+)", s))
add = [f"  static const String {n} = '{k}';" for n, k, _, _ in rows if n not in existing]
s = s.rstrip()
assert s.endswith('}')
s = s[:-1].rstrip() + '\n' + '\n'.join(add) + '\n}\n'
open(path, 'w', encoding='utf-8').write(s)
for lang, idx in (('en', 2), ('ar', 3)):
    jp = f'assets/translations/{lang}.json'
    d = json.load(open(jp, encoding='utf-8'), object_pairs_hook=collections.OrderedDict)
    for row in rows:
        parts = row[1].split('.')
        node = d
        for part in parts[:-1]:
            node = node.setdefault(part, collections.OrderedDict())
        node[parts[-1]] = row[idx]
    open(jp, 'w', encoding='utf-8').write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
print(cls, 'added', len(add))

#!/usr/bin/env python3
"""Prints `permission_catalogue()` and `role_templates()` built from the permissions matrix.

    python3 tool/gen_permission_sql.py > /tmp/permissions.sql

`supabase/tests/fixtures/permissions.json` is the single source (constitution IV, review D item 21): a
new key or a preset decision goes there first, then into a migration made from this script's output.
The pgTAP test `supabase/tests/permission_matrix.test.sql` fails when the live functions drift from it.
The owner preset is every catalogue key (it is built from the catalogue, never listed); room_assistant
and cashier are offered presets that the owner may change (is_system = false).
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
M = json.load(open(os.path.join(ROOT, 'supabase', 'tests', 'fixtures', 'permissions.json'), encoding='utf-8'))
NOT_SYSTEM = {'room_assistant', 'cashier'}


def arr(xs):
    return 'array[]::text[]' if not xs else 'array[' + ', '.join(f"'{x}'" for x in xs) + ']'


rows = []
for k, v in M['keys'].items():
    rows.append(f"    ('{k}', '{M['server_groups'][v['group']]}', {arr(v['requires'])}, {str(v['sensitive']).lower()})")
print("""create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
set search_path = ''
as $$
  select * from (values
""" + ',\n'.join(rows) + """
  ) as t(key, group_key, requires, is_sensitive)
$$;
""")

parts = ["""  select 'owner', 'owner', true,
         (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)"""]
for p in M['presets']:
    if p == 'owner':
        continue
    keys = [k for k, v in M['keys'].items() if v['presets'][p]]
    body = json.dumps({k: True for k in keys})
    parts.append(f"""  select '{p}', '{p}', {str(p not in NOT_SYSTEM).lower()},
         '{body}'::jsonb""")
print("""create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
""" + '\n  union all\n'.join(parts) + """
$$;""")

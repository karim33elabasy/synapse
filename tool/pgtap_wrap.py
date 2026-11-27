#!/usr/bin/env python3
# Wraps a pgTAP test file so it can run through the Supabase MCP execute_sql call:
# the whole run is one transaction that ends with an exception carrying the TAP output,
# so nothing is kept. Usage: python3 tool/pgtap_wrap.py supabase/tests/<name>.test.sql > /tmp/run.sql
# A line `--@include <file> org=<sql expression>` is replaced by that file (a psql script such as a seed), with its
# psql variable :'org' replaced by the expression as text (specs/018 group 1 loads the ad sample's people).
# A line `--@json <file> as <name>` replaces :'name' with the file's JSON as a jsonb literal. With psql, set it with
# \set name `cat <file>` and use :'name'::jsonb.
import json,re,sys
src=open(sys.argv[1],encoding='utf-8').read()
def _include(m):
    body=open(m.group(1),encoding='utf-8').read()
    return body.replace(":'org'",'('+m.group(2)+')::text')
src=re.sub(r'^--@include (\S+) org=(.+)$',_include,src,flags=re.M)
# A line `--@json <file> as <name>` puts that JSON file where the test says :'name' (a jsonb literal), so a
# test reads a shared fixture such as supabase/tests/fixtures/permissions.json (review D item 21).
for jf,name in re.findall(r'^--@json (\S+) as (\w+)$',src,flags=re.M):
    body=json.dumps(json.load(open(jf,encoding='utf-8')),ensure_ascii=False,separators=(',',':'))
    assert '$fx$' not in body
    src=src.replace(":'"+name+"'",'$fx$'+body+'$fx$::jsonb')
src=re.sub(r'^begin;\s*','',src,flags=re.M)
src=re.sub(r'^rollback;\s*','',src,flags=re.M)
pat=re.compile(r'^select (?:\* from )?(plan|ok|is|isnt|is_empty|isnt_empty|throws_ok|lives_ok|results_eq|cmp_ok|finish|pass|fail|skip)\(',re.M)
src=pat.sub(lambda m:'insert into tap_out(line) '+m.group(0),src)
out="begin;\ncreate extension if not exists pgtap with schema extensions;\nset local search_path = public, extensions;\ncreate temp table tap_out(n serial primary key, line text);\ngrant all on tap_out to public;\ngrant usage on sequence tap_out_n_seq to public;\n"+src+"\nreset role;\ndo $$ begin raise exception E'TAP\\n%', (select string_agg(line, E'\\n' order by n) from tap_out); end $$;\n"
sys.stdout.write(out)

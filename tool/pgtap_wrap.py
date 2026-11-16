#!/usr/bin/env python3
# Wraps a pgTAP test file so it can run through the Supabase MCP execute_sql call:
# the whole run is one transaction that ends with an exception carrying the TAP output,
# so nothing is kept. Usage: python3 tool/pgtap_wrap.py supabase/tests/<name>.test.sql > /tmp/run.sql
import re,sys
src=open(sys.argv[1],encoding='utf-8').read()
src=re.sub(r'^begin;\s*','',src,flags=re.M)
src=re.sub(r'^rollback;\s*','',src,flags=re.M)
pat=re.compile(r'^select (?:\* from )?(plan|ok|is|isnt|is_empty|isnt_empty|throws_ok|lives_ok|results_eq|cmp_ok|finish|pass|fail|skip)\(',re.M)
src=pat.sub(lambda m:'insert into tap_out(line) '+m.group(0),src)
out="begin;\ncreate extension if not exists pgtap with schema extensions;\nset local search_path = public, extensions;\ncreate temp table tap_out(n serial primary key, line text);\ngrant all on tap_out to public;\ngrant usage on sequence tap_out_n_seq to public;\n"+src+"\nreset role;\ndo $$ begin raise exception E'TAP\\n%', (select string_agg(line, E'\\n' order by n) from tap_out); end $$;\n"
sys.stdout.write(out)

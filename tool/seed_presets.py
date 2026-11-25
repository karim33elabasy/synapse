#!/usr/bin/env python3
"""Loads the shipped presets (specs/017 T045) from supabase/seed/presets/*.json through preset_save_blueprint.

Each file is one JSON blueprint (key, kind, names, descriptions, department_hint and the content: tags, templates,
rules and flows by key, never ids). The script checks the files, then prints one SQL statement per preset; a
preset whose content did not change keeps its version.

Usage:
    python3 tool/seed_presets.py                  # check the files and print the SQL
    python3 tool/seed_presets.py --check          # check the files only
    python3 tool/seed_presets.py --psql "$DB_URL" # run the SQL with psql (a direct database session is trusted)

The printed SQL can also be run through the Supabase MCP execute_sql call or the SQL editor. The blueprints carry
"wording_status": "draft" until Sherif corrects the wording of docs/presets.md (task T004); load them only into a
test clinic's environment until then.
"""
import glob
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = os.path.join(ROOT, "supabase", "seed", "presets", "*.json")
KEY = re.compile(r"^[a-z][a-z0-9_]{1,40}$")
VARIABLE = re.compile(r"\{\{([a-z_]+)\}\}")
VARIABLES = {"patient_name", "first_name", "clinic_name", "clinic_phone", "doctor_name", "appointment_date",
             "appointment_time", "service_name", "branch_name", "branch_map_link", "booking_code"}


def problems(path, doc):
    out = []
    c = doc.get("content", {})
    if not KEY.match(doc.get("key", "")):
        out.append("key")
    if c.get("wording_status") not in ("draft", "approved"):
        out.append("wording_status must be draft or approved")
    tags = {t["key"] for t in c.get("tags", [])}
    templates = {t["key"]: t for t in c.get("templates", [])}
    flows = {f["key"] for f in c.get("flows", [])}
    for t in templates.values():
        texts = [t] + list(t.get("dialects", {}).values())
        for x in texts:
            for v in VARIABLE.findall(x.get("body", "")):
                if v not in VARIABLES:
                    out.append(f"template {t['key']}: unknown variable {v}")
            if len(x.get("body", "")) > 1024:
                out.append(f"template {t['key']}: body over 1,024")
            for b in x.get("buttons", []):
                if len(b.get("text", "")) > 20:
                    out.append(f"template {t['key']}: button over 20 '{b.get('text')}'")
        if (t.get("kind", "template") == "template") != ("category" in t):
            out.append(f"template {t['key']}: category")
    for f in c.get("flows", []):
        # specs/019 R14: every flow names its report group; reminders and care never count in "Synapse earned you".
        if f.get("report_group") not in ("new_leads", "bring_back", "next_treatment", "care"):
            out.append(f"flow {f['key']}: report_group must be new_leads, bring_back, next_treatment or care")
        keys = [s["step_key"] for s in f.get("steps", [])]
        if len(keys) != len(set(keys)):
            out.append(f"flow {f['key']}: repeated step keys")
        for s in f.get("steps", []):
            for ref in ("next_key", "else_key"):
                if ref in s and s[ref] not in keys:
                    out.append(f"flow {f['key']}.{s['step_key']}: {ref} {s[ref]}")
            for ref in ("template_key", "session_template_key"):
                if ref in s and s[ref] not in templates:
                    out.append(f"flow {f['key']}.{s['step_key']}: {ref} {s[ref]}")
            if "tag_key" in s and s["tag_key"] not in tags:
                out.append(f"flow {f['key']}.{s['step_key']}: tag {s['tag_key']}")
    for r in c.get("rules", []):
        for a in r.get("actions", []):
            if "tag_key" in a and a["tag_key"] not in tags:
                out.append(f"rule {r['key']}: tag {a['tag_key']}")
            if "flow_key" in a and a["flow_key"] not in flows:
                out.append(f"rule {r['key']}: flow {a['flow_key']}")
    return [f"{os.path.basename(path)}: {p}" for p in out]


def statement(doc):
    body = json.dumps(doc, ensure_ascii=False, separators=(",", ":"))
    tag = "preset"
    while f"${tag}$" in body:
        tag += "_"
    return f"select public.preset_save_blueprint(${tag}${body}${tag}$::jsonb);"


def main(argv):
    paths = sorted(glob.glob(FILES))
    docs, errors = [], []
    for p in paths:
        with open(p, encoding="utf-8") as f:
            doc = json.load(f)
        errors += problems(p, doc)
        docs.append(doc)
    if errors:
        sys.stderr.write("\n".join(errors) + "\n")
        return 1
    if "--check" in argv:
        print(f"{len(docs)} presets ok")
        return 0
    sql = "\n".join(statement(d) for d in docs) + "\n"
    if "--psql" in argv:
        i = argv.index("--psql")
        if i + 1 >= len(argv):
            sys.stderr.write("--psql needs the database URL\n")
            return 2
        return subprocess.run(["psql", argv[i + 1], "-v", "ON_ERROR_STOP=1", "-c", sql]).returncode
    sys.stdout.write(sql)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

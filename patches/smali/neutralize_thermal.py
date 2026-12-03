#!/usr/bin/env python3
import re, sys, pathlib
TARGETS = ["getThermalStatus", "getCurrentThermalStatus", "getThermalLevel"]
NEW_BODY = "    .locals 1\n    const/4 v0, 0x0\n    return v0\n"
def patch(p):
    t = p.read_text(); hits = []
    for n in TARGETS:
        pat = re.compile(rf"(\.method[^\n]*\b{re.escape(n)}\(\)I[ \t]*\n)(.*?)(\.end method)", re.S)
        def repl(m):
            if re.search(r"\b(abstract|native)\b", m.group(1)): return m.group(0)
            hits.append(n); return m.group(1) + NEW_BODY + m.group(3)
        t = pat.sub(repl, t)
    if hits:
        p.write_text(t); print(f"[+] {hits} in {p}")
for f in pathlib.Path(sys.argv[1]).rglob("*.smali"): patch(f)

#!/usr/bin/env python3
import re, sys, pathlib
TARGETS = ["getThermalStatus", "getCurrentThermalStatus", "getThermalLevel"]
def patch(p):
    t = p.read_text()
    for n in TARGETS:
        pat = re.compile(rf"(\.method[^\n]*\b{re.escape(n)}\([^)]*\)I\s*\n)(.*?)(\.end method)", re.S)
        t, c = pat.subn(lambda m: f"{m.group(1)}    const/4 v0, 0x0\n    return v0\n{m.group(3)}", t)
        if c: print(f"[+] {n} in {p}")
    p.write_text(t)
for f in pathlib.Path(sys.argv[1]).rglob("*.smali"): patch(f)

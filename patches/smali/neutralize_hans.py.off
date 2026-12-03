#!/usr/bin/env python3
# PLACEHOLDER — verify against docs/SIGNATURES.txt first
import re, sys, pathlib
TARGETS = {
    "isImportantPkg":         ("Z", "    const/4 v0, 0x1\n    return v0\n"),
    "hansFreezeLocked":       ("V", "    return-void\n"),
    "isBlockedForStrictMode": ("Z", "    const/4 v0, 0x0\n    return v0\n"),
}
def patch(p):
    t = p.read_text()
    for n, (r, body) in TARGETS.items():
        pat = re.compile(rf"(\.method[^\n]*\b{re.escape(n)}\([^)]*\){r}\s*\n)(.*?)(\.end method)", re.S)
        t, c = pat.subn(lambda m: f"{m.group(1)}{body}{m.group(3)}", t)
        if c: print(f"[+] {n} in {p}")
    p.write_text(t)
for f in pathlib.Path(sys.argv[1]).rglob("*.smali"): patch(f)

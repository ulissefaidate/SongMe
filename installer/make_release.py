#!/usr/bin/env python3
"""Build the release asset that installed copies of Canto download when they update.

Run it from the repository root:      python installer/make_release.py
It reads the version from the VERSION file and creates  dist/canto-app-v<version>.zip
(the files are at the root of the zip, no top-level folder). Upload that zip to the GitHub release.
The name MUST start with "canto-app-" and end with ".zip": the installer and the launcher look for it.
"""
import hashlib
import py_compile
import sys
import zipfile
from pathlib import Path

FILES = ["canto.py", "canto_gui.py", "requirements.txt", "requirements-optional.txt",
         "constraints.txt", "VERSION", "LICENSE", "README.md", "INSTALL.md"]

root = Path(__file__).resolve().parent.parent
version = (root / "VERSION").read_text(encoding="utf-8").strip()
missing = [f for f in FILES if not (root / f).exists()]
if missing:
    sys.exit(f"Missing files: {missing}")
for f in ("canto.py", "canto_gui.py"):                       # never ship code that does not even compile
    py_compile.compile(str(root / f), doraise=True)

out = root / "dist" / f"canto-app-v{version}.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in FILES:
        z.write(root / f, f)
sha = hashlib.sha256(out.read_bytes()).hexdigest()
print(f"Created {out}  ({out.stat().st_size // 1024} KB)")
print(f"SHA-256: {sha}")

#!/usr/bin/env python3
"""Restore binary assets stored as base64 text (*.b64) in this repository.

The Muse GitHub connector only pushes UTF-8 text, so binary assets
(WebP/JPG/PNG/TTF) are committed as base64 text files. Run this script
once after cloning (CI does it automatically) to recreate the binaries.
"""
import base64
import os
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
count = 0
for dirpath, _dirnames, filenames in os.walk(root):
    if ".git" in dirpath.split(os.sep):
        continue
    for name in filenames:
        if name.endswith(".b64"):
            path = os.path.join(dirpath, name)
            out = path[: -len(".b64")]
            with open(path, "r", encoding="utf-8") as fh:
                data = base64.b64decode(fh.read())
            with open(out, "wb") as fh:
                fh.write(data)
            os.remove(path)
            count += 1
print(f"decoded {count} binary assets")
if count == 0:
    print("no .b64 files found (already decoded?)", file=sys.stderr)

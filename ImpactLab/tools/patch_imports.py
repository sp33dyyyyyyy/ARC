#!/usr/bin/env python3
"""Sets VRAM compression (ETC2/ASTC on Android) and mipmaps on every imported
texture under assets/. Run after `godot --headless --import`, then import again.
Normal maps (names containing 'normal' or 'nor_gl') use the normal-map codec."""
import os, re, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
n = 0
for d, _, files in os.walk(root):
    for f in files:
        if not f.endswith((".jpg.import", ".png.import")):
            continue
        p = os.path.join(d, f)
        s = open(p).read()
        o = s
        s = re.sub(r"compress/mode=\d", "compress/mode=2", s)
        s = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", s)
        is_nrm = ("normal" in f) or ("nor_gl" in f)
        s = re.sub(r"compress/normal_map=\d", "compress/normal_map=%d" % (1 if is_nrm else 0), s)
        s = re.sub(r"compress/high_quality=\w+", "compress/high_quality=false", s)
        if s != o:
            open(p, "w").write(s)
            n += 1
print("patched", n)

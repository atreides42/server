#!/usr/bin/env python3
"""Mirror the gamemode into plain Lua (GLua operators and `continue` translated) for the harness."""
import os, sys, shutil
here = os.path.dirname(os.path.abspath(__file__))
ns = {}
exec(open(os.path.join(here, 'glua_check.py')).read().split('bad = 0')[0], ns)
src, dst = sys.argv[1], sys.argv[2]
if os.path.exists(dst): shutil.rmtree(dst)
for root, _, files in os.walk(src):
    for f in files:
        if f.endswith('.lua'):
            p = os.path.join(root, f)
            out = os.path.join(dst, os.path.relpath(p, src))
            os.makedirs(os.path.dirname(out), exist_ok=True)
            open(out, 'w').write(ns['translate'](open(p).read(), True))

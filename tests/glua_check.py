#!/usr/bin/env python3
"""Translate GLua-specific syntax to plain Lua 5.1 and syntax-check with luajit."""
import re, subprocess, sys, tempfile, os

def translate(src, real_continue=False):
    out = []
    stack = []  # entries: [kind, id, used]
    pending_loop = [False]
    counter = [0]
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        # long strings / comments
        if src.startswith('--', i):
            m = re.match(r'--\[(=*)\[', src[i:])
            if m:
                close = ']' + m.group(1) + ']'
                j = src.find(close, i + len(m.group(0)))
                j = n if j < 0 else j + len(close)
                out.append(src[i:j]); i = j; continue
            j = src.find('\n', i); j = n if j < 0 else j
            out.append(src[i:j]); i = j; continue
        if src.startswith('//', i):
            j = src.find('\n', i); j = n if j < 0 else j
            out.append('--' + src[i+2:j]); i = j; continue
        if src.startswith('/*', i):
            j = src.find('*/', i + 2); j = n if j < 0 else j + 2
            body = src[i:j]
            out.append('--[==[' + body[2:-2] + ']==]'); i = j; continue
        m = re.match(r'\[(=*)\[', src[i:])
        if m:
            close = ']' + m.group(1) + ']'
            j = src.find(close, i + len(m.group(0)))
            j = n if j < 0 else j + len(close)
            out.append(src[i:j]); i = j; continue
        if c in '"\'':
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == '\\': j += 1
                elif src[j] == '\n': break
                j += 1
            out.append(src[i:j+1]); i = j + 1; continue
        if src.startswith('!=', i): out.append('~='); i += 2; continue
        if src.startswith('&&', i): out.append(' and '); i += 2; continue
        if src.startswith('||', i): out.append(' or '); i += 2; continue
        if c == '!': out.append(' not '); i += 1; continue
        m = re.match(r'[A-Za-z_][A-Za-z0-9_]*', src[i:])
        if m:
            w = m.group(0)
            prev = src[i-1] if i > 0 else ' '
            if prev == '.' or prev == ':':
                out.append(w); i += len(w); continue
            if w in ('for', 'while'):
                counter[0] += 1; stack.append(['loop', counter[0], False]); pending_loop[0] = True
            elif w == 'do':
                if pending_loop[0]: pending_loop[0] = False
                else: stack.append(['block', 0, False])
            elif w in ('function', 'if'):
                stack.append(['block', 0, False])
            elif w == 'repeat':
                stack.append(['repeat', 0, False])
            elif w == 'until':
                if stack: stack.pop()
            elif w == 'end':
                if stack:
                    top = stack.pop()
                    if top[0] == 'loop' and top[2] and real_continue:
                        out.append('::__cont%d:: ' % top[1])
            if w == 'continue':
                loop = next((e for e in reversed(stack) if e[0] in ('loop', 'repeat')), None)
                if real_continue and loop and loop[0] == 'loop':
                    loop[2] = True
                    out.append('goto __cont%d' % loop[1])
                else:
                    out.append('do end')
            else:
                out.append(w)
            i += len(w); continue
        out.append(c); i += 1
    return ''.join(out)

bad = 0
for path in sys.argv[1:]:
    with open(path, encoding='utf-8') as f:
        src = f.read()
    t = translate(src)
    with tempfile.NamedTemporaryFile('w', suffix='.lua', delete=False) as tf:
        tf.write(t); name = tf.name
    r = subprocess.run(['luajit', '-bl', name], capture_output=True, text=True)
    os.unlink(name)
    if r.returncode == 0:
        allowed = {'PLUGIN','ITEM','FACTION','ATTRIBUTE','LANGUAGE','ENT','Schema'} | set(re.findall(r'FACTION_[A-Z]+', src))
        g = set(re.findall(r'GSET.*"([A-Za-z_0-9]+)"', r.stdout)) - allowed
        if g: print(path + ': globals set: ' + ', '.join(sorted(g)))
    if r.returncode != 0:
        bad += 1
        print(path + ': ' + (r.stderr.strip().splitlines() or ['?'])[0].replace(name, ''))
print(f'{len(sys.argv)-1} files, {bad} with errors')
sys.exit(1 if bad else 0)

"""Wraps the text given to :SetText, :SetFormattedText, :AddLine and :AddDoubleLine
in FI.Tr(...), so it's shown in the player's language (Locale.lua). Run again after
adding UI: it skips what's already wrapped. Usage: python3 tools/l10n/wrap.py [files]"""
import re, sys, glob, os
sys.path.insert(0, os.path.dirname(__file__))
from luatok import tokens

METHODS = {'SetText': 1, 'SetFormattedText': 1, 'AddLine': 1, 'AddDoubleLine': 2}
# text boxes the player types in (and the AH's own search box): never translated
SKIP_RECEIVER = re.compile(r'(?i)(search|browse|edit|box|input)')

def files():
    root = os.path.join(os.path.dirname(__file__), '..', '..')
    out = []
    for f in sorted(glob.glob(os.path.join(root, '*.lua')) + glob.glob(os.path.join(root, 'UI', '*.lua'))):
        if os.path.basename(f) in ('Locale.lua',): continue
        out.append(os.path.normpath(f))
    return out

def wrap(src):
    toks = [t for t in tokens(src) if t[0] not in ('space', 'comment')]
    edits = []
    for k in range(2, len(toks) - 1):
        kind, text, s, e = toks[k]
        if kind != 'name' or text not in METHODS: continue
        if toks[k - 1][1] != ':' or toks[k + 1][1] != '(': continue
        recv = toks[k - 2]
        if k >= 3 and toks[k - 3][1] == 'function': continue  # its definition
        if recv[0] == 'name' and SKIP_RECEIVER.search(recv[1]): continue
        # the arguments, split at top-level commas
        depth, j, args, start = 0, k + 2, [], toks[k + 1][3]
        first = None
        while j < len(toks):
            t = toks[j]
            if t[1] in ('(', '[', '{'): depth += 1
            elif t[1] in (')', ']', '}'):
                if depth == 0:
                    args.append((start, t[2], first)); break
                depth -= 1
            elif t[1] == ',' and depth == 0:
                args.append((start, t[2], first)); start = t[3]; first = None; j += 1; continue
            if first is None: first = j
            j += 1
        for a in args[:METHODS[text]]:
            s0, e0, fi = a
            if fi is None: continue
            body = src[s0:e0].strip()
            if not body or body in ('nil', '""', "''") or re.fullmatch(r'[\d.]+', body): continue
            if body.startswith('FI.Tr(') or body.startswith('Tr('): continue
            ft = toks[fi]
            if ft[0] == 'str' and not re.search(r'[A-Za-z]{2}', body): continue
            lead = len(src[s0:e0]) - len(src[s0:e0].lstrip())
            trail = len(src[s0:e0]) - len(src[s0:e0].rstrip())
            edits.append((s0 + lead, e0 - trail))
    for s0, e0 in sorted(edits, reverse=True):
        src = src[:s0] + 'FI.Tr(' + src[s0:e0] + ')' + src[e0:]
    return src, len(edits)

if __name__ == '__main__':
    total = 0
    for f in (sys.argv[1:] or files()):
        src = open(f, encoding='utf-8').read()
        if not re.search(r'\bFI\b', src): continue
        out, n = wrap(src)
        if n:
            open(f, 'w', encoding='utf-8').write(out); total += n
    print('wrapped', total)

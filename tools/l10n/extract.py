"""Lists the text Goonberg shows, for translating: every string literal that reads
as words (one line each: long hints are translated line by line), and the shapes of
text glued together with .. ("Sold " .. n .. " for " .. price -> "Sold %s for %s").
Adds new ones to the end of tools/l10n/strings.txt (newlines as \\n). Usage: extract.py"""
import re, os, sys, glob
sys.path.insert(0, os.path.dirname(__file__))
from luatok import tokens, unquote
from wrap import files

PATTERNISH = re.compile(r'%[awlpuxcSDWAPLUXC]|\(\.[-*+]\)|%[\[\]().]|^\^|[^%]\$$')
IDENT = re.compile(r'^[a-z][A-Za-z0-9_]*$|^[A-Z0-9_]+$|^[A-Za-z]+[_.:\\/][\w.:\\/]*$|^[a-z]+[A-Z]\w*$')

def wanted(s):
    s = s.strip()
    if len(s) < 2 or not re.search(r'[A-Za-z]{2}', s): return False
    if s.startswith('/') or s.startswith('|T') or s.startswith('Interface'): return False
    if PATTERNISH.search(s): return False
    if ' ' not in s:
        if IDENT.match(s): return False
        if re.match(r'^[A-Z][a-z]+[A-Z]\w*(%s)?$', s): return False  # FontString, ChatFrame%s
        if not re.match(r'^[A-Z][a-z]', s) and not re.match(r'^[A-Z]{2,5}$', s): return False
    if re.fullmatch(r'[A-Z][A-Z0-9_]+', s) and '_' in s: return False
    if re.search(r'\\|Fonts|\.tga|\.blp|\.ttf|\.ogg', s): return False
    return True

def twostage(s):
    # ("|c%s%%s|r"):format(colour) then :format(...): what's shown has the second's shape
    return s.replace('%%', '%') if re.search(r'%%[-\d.]*[sd]', s) else s

def lines(s):
    s = twostage(s)
    out = []
    for line in s.split('\n'):
        t = line.strip()
        if wanted(t): out.append(t)
    return out

def chains(toks):
    """Templates from a .. b .. c runs"""
    out = []
    i = 0
    n = len(toks)
    while i < n:
        if toks[i][1] != '..': i += 1; continue
        # walk back to the run's first operand
        j = i
        while True:
            # operand before toks[j] ('..')
            k = j - 1; depth = 0
            while k >= 0:
                t = toks[k][1]
                if t in (')', ']', '}'): depth += 1
                elif t in ('(', '[', '{'):
                    if depth == 0: break
                    depth -= 1
                elif depth == 0 and (t in (',', '=', 'and', 'or', 'return', 'then', 'not', '==', '~=', 'local', 'do', 'else', 'if', '..', ';')): break
                k -= 1
            start = k + 1
            if k >= 0 and toks[k][1] == '..': j = k; continue
            break
        # forward from start: operands split by .. at depth 0
        parts, cur, depth, k = [], [], 0, start
        while k < n:
            t = toks[k][1]
            if t in ('(', '[', '{'): depth += 1
            elif t in (')', ']', '}'):
                if depth == 0: break
                depth -= 1
            elif depth == 0 and t in (',', 'and', 'or', 'then', 'do', 'end', '==', '~=', 'else', 'elseif', ';', '=', 'local', 'return', 'if'): break
            elif depth == 0 and t == '..':
                parts.append(cur); cur = []; k += 1; continue
            if depth == 0 and toks[k][0] == 'name' and cur and toks[k-1][0] in ('name', 'str', 'num') and toks[k-1][1] not in ('.', ':'):
                break  # a new statement
            cur.append(toks[k]); k += 1
        parts.append(cur)
        tpl = []
        for p in parts:
            if len(p) == 1 and p[0][0] == 'str':
                tpl.append(unquote(p[0][1]).replace('%', '%%'))
            else:
                tpl.append('%s')
        t = ''.join(tpl)
        out.append(t)
        i = k
    return out

def main():
    found = {}
    for f in files():
        src = open(f, encoding='utf-8').read()
        if 'Data.lua' in f: continue
        toks = [t for t in tokens(src) if t[0] not in ('space', 'comment')]
        for idx, t in enumerate(toks):
            # (game names in data tables: the game has them in its own language)
            if idx >= 2 and toks[idx-1][1] == '=' and toks[idx-2][1] in ('name', 'quest') and 'Darkmoon' in f: continue
            if t[0] == 'str':
                for l in lines(unquote(t[1])): found.setdefault(l, f)
        for tpl in chains(toks):
            tpl = twostage(tpl)
            for l in tpl.split('\n'):
                l = l.strip()
                if '%s' not in l: continue
                lit = re.sub(r'%s|\|c%x{8}|\|r', ' ', l)
                if not re.search(r'[A-Za-z]{3}', lit): continue
                if PATTERNISH.search(l.replace('%%', '')): continue
                found.setdefault(l, f)
    # (the translations refer to lines of strings.txt by number: keep those, add new
    # text at the end, and list it so it can be translated)
    path = os.path.join(os.path.dirname(__file__), 'strings.txt')
    old = [l.rstrip('\n') for l in open(path, encoding='utf-8')] if os.path.exists(path) else []
    have = set(old)
    new = [x.replace('\n', '\\n') for x in sorted(found) if x.replace('\n', '\\n') not in have]
    with open(path, 'a', encoding='utf-8') as fh:
        for x in new: fh.write(x + '\n')
    for i, x in enumerate(new): print(len(old) + i + 1, x, sep='\t')
    print(len(new), 'new strings (numbered above); translate them in tools/l10n/tr/*.txt, then run build.py')

if __name__ == '__main__': main()

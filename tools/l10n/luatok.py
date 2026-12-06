"""A small Lua tokenizer: enough to find calls, their arguments and string literals
without being fooled by strings or comments. Tokens: (kind, text, start, end) with
kind in name, str, num, op, comment, space."""
import re

LONG = re.compile(r'\[(=*)\[')

def tokens(src):
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c in ' \t\r\n':
            j = i
            while j < n and src[j] in ' \t\r\n': j += 1
            yield ('space', src[i:j], i, j); i = j; continue
        if src.startswith('--', i):
            m = LONG.match(src, i + 2)
            if m:
                end = src.find(']' + m.group(1) + ']', m.end())
                j = n if end < 0 else end + len(m.group(1)) + 2
            else:
                j = src.find('\n', i); j = n if j < 0 else j
            yield ('comment', src[i:j], i, j); i = j; continue
        if c in '"\'':
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == '\\' else 1
            yield ('str', src[i:j + 1], i, j + 1); i = j + 1; continue
        m = LONG.match(src, i)
        if m:
            end = src.find(']' + m.group(1) + ']', m.end())
            j = end + len(m.group(1)) + 2
            yield ('lstr', src[i:j], i, j); i = j; continue
        if c.isalpha() or c == '_':
            j = i
            while j < n and (src[j].isalnum() or src[j] == '_'): j += 1
            yield ('name', src[i:j], i, j); i = j; continue
        if c.isdigit():
            m = re.compile(r'0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?').match(src, i)
            yield ('num', m.group(0), i, m.end()); i = m.end(); continue
        for op in ('...', '..', '==', '~=', '<=', '>='):
            if src.startswith(op, i):
                yield ('op', op, i, i + len(op)); i += len(op); break
        else:
            yield ('op', c, i, i + 1); i += 1

ESC = {'n': '\n', 't': '\t', '\\': '\\', '"': '"', "'": "'", 'r': '\r', 'a': '\a', '|': '|'}

def unquote(lit):
    """The value of a quoted Lua string literal."""
    body, out, i = lit[1:-1], [], 0
    while i < len(body):
        ch = body[i]
        if ch == '\\' and i + 1 < len(body):
            nx = body[i + 1]
            if nx.isdigit():
                m = re.match(r'\d{1,3}', body[i + 1:]); out.append(chr(int(m.group(0)))); i += 1 + len(m.group(0)); continue
            if nx == '\n': out.append('\n'); i += 2; continue
            out.append(ESC.get(nx, nx)); i += 2; continue
        out.append(ch); i += 1
    return ''.join(out)

def quote(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\r', '\\r').replace('\t', '\\t') + '"'

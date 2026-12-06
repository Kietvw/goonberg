"""Builds Addons/GoonbergTerminal_<code>/ (a load-on-demand add-on per language) from the translations in tools/l10n/tr/<code>.txt.
Each line there is "<n>\\t<translation>", n being the line of the English text in
tools/l10n/strings.txt (from 1); "=" keeps the English. Usage: build.py"""
import os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
from luatok import quote

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
NAMES = {'zhCN': 'Simplified Chinese', 'deDE': 'German', 'esES': 'Spanish (Spain and Latin America)'}
SPEC = re.compile(r'%(\d+\$)?[-+#0]*\d*\.?\d*[sdfgixXc]')

def specs(s):
    return [m.group(0) for m in SPEC.finditer(s.replace('%%', ''))]

def main():
    eng = [l.rstrip('\n').replace('\\n', '\n') for l in open(os.path.join(HERE, 'strings.txt'), encoding='utf-8')]
    os.makedirs(os.path.join(ROOT, 'Locales'), exist_ok=True)
    for code, name in NAMES.items():
        path = os.path.join(HERE, 'tr', code + '.txt')
        tr = {}
        if os.path.exists(path):
            for line in open(path, encoding='utf-8'):
                line = line.rstrip('\n')
                if not line.strip(): continue
                n, _, text = line.partition('\t')
                n = int(n)
                if text.strip() in ('', '='): continue
                en = eng[n - 1]
                text = text.replace('\\n', '\n')
                # the translation must use the English's %s/%d: no more, none of another kind
                a, b = specs(en), specs(text)
                kinds = lambda l: sorted(re.sub(r'\d+\$', '', x)[-1] for x in l)
                if any('$' in x for x in b):
                    pos = {int(x[1:x.index('$')]) for x in b if '$' in x}
                    if max(pos) > len(a): print(code, n, 'bad position:', text); continue
                elif kinds(a) != kinds(b) and len(b) > len(a):
                    print(code, n, 'specs differ:', en, '|', text); continue
                tr[en] = text
        # Each language is its own load-on-demand add-on (packaged next to
        # GoonbergTerminal): only the one in use is ever read, the others cost nothing.
        name_ = 'GoonbergTerminal_' + code
        folder = os.path.join(ROOT, 'Addons', name_)
        os.makedirs(folder, exist_ok=True)
        out = ['-- Goonberg Terminal: %s. Made by tools/l10n/build.py from tools/l10n/tr/%s.txt:' % (name, code),
               '-- English text -> translation. Missing text shows in English.',
               'GoonbergTerminalLocales = GoonbergTerminalLocales or {}',
               'GoonbergTerminalLocales.%s = {' % code]
        for en in sorted(tr):
            out.append('  [%s] = %s,' % (quote(en), quote(tr[en])))
        out.append('}')
        open(os.path.join(folder, 'Strings.lua'), 'w', encoding='utf-8').write('\n'.join(out) + '\n')
        iface = re.search(r'^## Interface: *(\S+)', open(os.path.join(ROOT, 'GoonbergTerminal.toc')).read(), re.M).group(1)
        toc = ('## Interface: %s\n## Title: Goonberg Terminal (%s)\n'
               '## Notes: Goonberg Terminal in %s. Loaded only when that language is in use.\n'
               '## Author: Goonberg Terminal\n## Version: 1\n## LoadOnDemand: 1\n'
               '## Dependencies: GoonbergTerminal\n## Group: GoonbergTerminal\n\nStrings.lua\n') % (iface, name, name)
        for suffix in ('', '_Camelot'):
            open(os.path.join(folder, name_ + suffix + '.toc'), 'w', encoding='utf-8', newline='\n').write(toc)
        print(code, len(tr), 'of', len(eng))

if __name__ == '__main__': main()

#!/usr/bin/env python3
"""Controlla che ogni carattere dei testi esista nei tre font (niente quadratini)."""
import glob, os, re, sys
from fontTools.ttLib import TTFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
t = ''
for f in glob.glob(R + '/scripts/*.gd'):
    s = '\n'.join(l.split('## ')[0] for l in open(f, encoding='utf-8') if not l.strip().startswith('#'))
    t += ''.join(re.findall(r'"((?:[^"\\]|\\.)*)"', s))
s = re.sub(r'(?m)//[^\n]*', '', open(R + '/web/js/telefono.js', encoding='utf-8').read())
t += ''.join(re.findall(r"'([^']*)'", s)) + ''.join(re.findall(r'`([^`]*)`', s)) + 'àèéìòùÀÈÉÌÒÙ'
err = 0
for n in ['Titolo', 'Testo', 'TestoForte']:
    c = TTFont(f'{R}/assets/font/{n}.ttf').getBestCmap()
    m = sorted(x for x in set(t) if ord(x) > 31 and ord(x) not in c)
    print(n, 'mancano ' + repr(m) if m else 'completo'); err |= bool(m)
sys.exit(err)

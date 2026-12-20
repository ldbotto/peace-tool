#!/usr/bin/env python3
# Recompute cached values of every formula in the PEACE sheets and write them into <v>.
import sys, os, re
from lxml import etree
d = sys.argv[1]; NS = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'; N = {'d': NS}; q = lambda t: '{%s}%s' % (NS, t)
R = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id'
sst = etree.parse(os.path.join(d, 'xl/sharedStrings.xml')).getroot()
strs = [''.join(si.xpath('.//d:t/text()', namespaces=N)) for si in sst]
wb = etree.parse(os.path.join(d, 'xl/workbook.xml')).getroot()
rels = {r.get('Id'): r.get('Target') for r in etree.parse(os.path.join(d, 'xl/_rels/workbook.xml.rels')).getroot()}
sheets = {s.get('name'): os.path.join(d, 'xl', rels[s.get(R)]) for s in wb.find('d:sheets', N)}
trees, val, form, cells = {}, {}, {}, {}
def ci(c): n = 0; [n := n * 26 + ord(ch) - 64 for ch in c]; return n
def cs(n): s = ''; 
def cs(n):
    s = ''
    while n: n, r = divmod(n - 1, 26); s = chr(65 + r) + s
    return s
REF = re.compile(r"(?:('(?:[^']|'')+'|[A-Za-z_][A-Za-z0-9_.>]*)!)?(\$?)([A-Z]{1,3})(\$?)(\d+)")
def shift(f, dr, dc):
    def rep(m):
        sh, cd, c, rd, r = m.groups()
        c2 = c if cd else cs(ci(c) + dc); r2 = r if rd else str(int(r) + dr)
        return (sh + '!' if sh else '') + cd + c2 + rd + r2
    return REF.sub(rep, f)
for name, path in sheets.items():
    t = etree.parse(path); trees[name] = (t, path); masters = {}
    for c in t.getroot().iterfind('.//d:sheetData/d:row/d:c', N):
        r = c.get('r'); v = c.find(q('v')); f = c.find(q('f')); cells[(name, r)] = c
        x = None
        if v is not None:
            x = strs[int(v.text)] if c.get('t') == 's' else (v.text if c.get('t') in ('str', 'e') else float(v.text))
        elif c.get('t') == 'inlineStr': x = ''.join(c.xpath('.//d:t/text()', namespaces=N))
        val[(name, r)] = x
        if f is not None:
            if f.get('t') == 'shared':
                if f.text: masters[f.get('si')] = (f.text, r)
                form[(name, r)] = ('shared', f.get('si'), f.text)
            else: form[(name, r)] = ('n', None, f.text)
    for k, (kind, si, txt) in list(form.items()):
        if k[0] == name and kind == 'shared':
            ft, mr = masters[si]; m1 = re.match(r'([A-Z]+)(\d+)', mr); m2 = re.match(r'([A-Z]+)(\d+)', k[1])
            form[k] = ('n', None, shift(ft, int(m2.group(2)) - int(m1.group(2)), ci(m2.group(1)) - ci(m1.group(1))))
memo = {}
RNG = re.compile(r"(?:('(?:[^']|'')+'|[A-Za-z_][A-Za-z0-9_.>]*)!)?\$?([A-Z]{1,3})\$?(\d+):\$?([A-Z]{1,3})\$?(\d+)")
def rngv(s, c1, r1, c2, r2): return [ev(s, cs(c) + str(r)) for c in range(c1, c2 + 1) for r in range(r1, r2 + 1)]
def SUM(*a): return sum(x for v in a for x in (v if isinstance(v, list) else [v]) if isinstance(x, (int, float)))
def ev(name, r):
    k = (name, r)
    if k in memo: return memo[k]
    if k not in form: x = val.get(k); memo[k] = 0.0 if x is None else x; return memo[k]
    f = form[k][2]
    def rep(m):
        sh = m.group(1); s = sh.strip("'").replace("''", "'") if sh else name
        return 'ev(%r,%r)' % (s, m.group(3) + m.group(5))
    def rng(m):  # A1:B2 ranges -> rngv(sheet, c1, r1, c2, r2); numeric args so REF below leaves them alone
        sh = m.group(1); s = sh.strip("'").replace("''", "'") if sh else name
        return 'rngv(%r,%d,%d,%d,%d)' % (s, ci(m.group(2)), int(m.group(3)), ci(m.group(4)), int(m.group(5)))
    expr = REF.sub(rep, RNG.sub(rng, f))
    try: x = eval(expr)
    except ZeroDivisionError: x = '#DIV/0!'
    memo[k] = x; return x
changed = 0
for k in form:
    x = ev(*k); c = cells[k]; v = c.find(q('v'))
    if v is None: v = etree.SubElement(c, q('v'))
    if isinstance(x, str):
        if x.startswith('#'): c.set('t', 'e')
        else: c.set('t', 'str')
        new = x
    else:
        if c.get('t') in ('str', 'e'): del c.attrib['t']
        new = repr(float(x))
    old = v.text
    if old != new:
        try: same = abs(float(old) - float(new)) <= 1e-9 * max(1, abs(float(new)))
        except: same = False
        if not same: changed += 1
    v.text = new
for name, (t, path) in trees.items(): t.write(path, xml_declaration=True, encoding='UTF-8', standalone=True)
print(len(form), 'formulas evaluated;', changed, 'cached values changed')

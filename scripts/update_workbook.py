"""Apply the PEACE web-app corrections (data/updates.json) to the original Excel workbook.

    python3 scripts/update_workbook.py peace_tool_2026_open.xlsx peace_tool_2026_updated.xlsx

Edits the workbook XML in place (formatting, images, comments and charts are kept), recomputes the
cached values of every formula (scripts/recalc_workbook.py), sets Excel to recalculate on open, and adds
a "Corrections 2026" sheet listing each changed cell. Needs Python 3 with lxml.
"""
import sys, os, re, json, shutil, subprocess, tempfile, zipfile
from lxml import etree
from copy import deepcopy
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
xlsx_in, out = sys.argv[1], sys.argv[2]
upd_path = os.path.join(ROOT, 'data', 'updates.json')
src = tempfile.mkdtemp()
with zipfile.ZipFile(xlsx_in) as z: z.extractall(src)
NS = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'; N = {'d': NS}
q = lambda t: '{%s}%s' % (NS, t)
U = json.load(open(upd_path))
P = lambda *a: os.path.join(src, *a)
LOG = []   # (sheet, cell, old, new)

ss_tree = etree.parse(P('xl/sharedStrings.xml')); sst = ss_tree.getroot()
def si_text(si): return ''.join(si.xpath('.//d:t/text()', namespaces=N))
def add_string(text):
    si = etree.SubElement(sst, q('si')); t = etree.SubElement(si, q('t')); t.text = text
    t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
    sst.set('uniqueCount', str(len(sst))); return len(sst) - 1

SHEETS = {'us': 'sheet9.xml', 'dash': 'sheet2.xml', 'res': 'sheet3.xml', 'smoking': 'sheet4.xml', 'diabetes': 'sheet5.xml', 'obesity': 'sheet6.xml'}
NAMES = {'us': 'US example', 'dash': 'data entry DASHBOARD', 'res': 'select results DASHBOARD', 'smoking': 'Smoking', 'diabetes': 'Diabetes PG', 'obesity': 'BMI>30'}
trees = {k: etree.parse(P('xl/worksheets', v)) for k, v in SHEETS.items()}
def cell(sh, ref):
    c = trees[sh].getroot().find('.//d:sheetData/d:row/d:c[@r="%s"]' % ref, N)
    if c is None: raise SystemExit('missing cell %s!%s' % (sh, ref))
    return c
def cur(c):
    v = c.find(q('v')); f = c.find(q('f'))
    s = None if v is None else v.text
    if c.get('t') == 's' and s is not None: s = si_text(sst[int(s)])
    return ('=' + f.text if f is not None and f.text else '') or s
def set_text(sh, ref, text):
    c = cell(sh, ref); old = cur(c)
    for ch in list(c): c.remove(ch)
    c.set('t', 's'); v = etree.SubElement(c, q('v')); v.text = str(add_string(text))
    LOG.append((NAMES[sh], ref, old, text))
def set_num(sh, ref, x):
    c = cell(sh, ref); old = cur(c)
    for ch in list(c): c.remove(ch)
    if 't' in c.attrib: del c.attrib['t']
    v = etree.SubElement(c, q('v')); v.text = repr(float(x)) if x != int(x) else str(int(x))
    LOG.append((NAMES[sh], ref, old, x))
def set_formula(sh, ref, ftext):
    c = cell(sh, ref); f = c.find(q('f')); old = '=' + f.text; f.text = ftext
    LOG.append((NAMES[sh], ref, old, '=' + ftext))

# 1. Odds ratios and their references
OR = {(o['riskFactor'], o['outcome']): o for o in U['orUpdates']}
OR_CELLS = [('smoking', 29, 'Sudden infant death', 'A50'),
            ('diabetes', 13, 'All major congenital anomalies', 'A25'),
            ('diabetes', 12, 'Preterm birth', 'A24'),
            ('diabetes', 11, 'Perinatal death', 'A23'),
            ('diabetes', 10, 'Stillbirth', None),
            ('obesity', 16, 'Large for gestational age', 'A43'),
            ('obesity', 17, 'Macrosomia > 4,000 g', 'A44'),
            ('smoking', 11, 'Placenta previa', 'A40'),
            ('smoking', 25, 'Clubfoot', '+A45'),          # same source (Hackshaw, A45): the note is added to it
            ('smoking', 27, 'Craniosynostosis', '+A45'),
            ('smoking', 34, 'Acute lymphoblastic leukemia', 'A54')]
def append_ref(sh, text):
    # a new reference row after the last reference on the sheet (same layout and merge as that row)
    root = trees[sh].getroot(); data = root.find('d:sheetData', N)
    last = max((rw for rw in data.findall(q('row')) if (lambda c: c is not None and cur(c))(rw.find('d:c[@r="A%s"]' % rw.get('r'), N))), key=lambda rw: int(rw.get('r')))
    lr = int(last.get('r')); nr = deepcopy(last); nr.set('r', str(lr + 1))
    for c in nr.findall(q('c')): c.set('r', re.sub(r'\d+$', str(lr + 1), c.get('r')))
    last.addnext(nr)
    mc = root.find('d:mergeCells', N); m0 = [x for x in mc if re.match(r'A%d:' % lr, x.get('ref'))]
    if m0:
        e = deepcopy(m0[0]); e.set('ref', re.sub(r'\d+', str(lr + 1), e.get('ref'))); mc.append(e); mc.set('count', str(len(mc)))
    set_text(sh, 'A%d' % (lr + 1), text)
    dim = root.find('d:dimension', N); dim.set('ref', re.sub(r'\d+$', str(lr + 1), dim.get('ref')))

for sh, row, outcome, refcell in OR_CELLS:
    lab = cur(cell(sh, 'A%d' % row)).strip()
    assert lab == outcome, (sh, row, lab)
    o = OR[(sh, outcome)]
    set_num(sh, 'D%d' % row, o['or']); set_num(sh, 'F%d' % row, o['lo']); set_num(sh, 'H%d' % row, o['hi'])
    if refcell and refcell[0] == '+': set_text(sh, refcell[1:], cur(cell(sh, refcell[1:])).rstrip() + ' ' + o['note'])
    elif refcell: set_text(sh, refcell, o['ref'] + ' ' + o['note'])
    else: append_ref(sh, o['ref'] + ' ' + o['note'])   # the workbook gave no reference for this outcome

# 2. Exposure prevalence defaults (stored as proportions) and their references
for i, d in enumerate(U['rfDefaults']):
    set_num('dash', 'E%d' % (8 + i), round(d['prev'] / 100, 6))
    set_text('dash', 'A%d' % (62 + i), d['exposureRef'])

# 3. Cases prevented: potential impact fraction (shared master formula; relative refs carry down)
for sh, ref in [('smoking', 'AB9'), ('diabetes', 'AB9'), ('obesity', 'AB9')]:
    set_formula(sh, ref, 'K9*(B$6*AA$6*(D9-1))/(1+B$6*(D9-1))')

# 4. Defaults: blank region, 0% reduction
set_text('dash', 'B4', '')
for sh in ('smoking', 'diabetes', 'obesity'): set_num(sh, 'AA6', 0)

# 5. Outcome renames (child outcomes)
REN = U['renameOutcomes']
for sh, ref, row in [('dash', 'A55', '55'), ('dash', 'A56', '56'), ('dash', 'A57', '57'),
                     ('obesity', 'A34', '55'), ('smoking', 'A32', '56'), ('smoking', 'A33', '57'),
                     ('res', 'A55', '55'), ('res', 'A56', '56'), ('res', 'A57', '57')]:
    set_text(sh, ref, REN[row])

# 6. Notes on outcomes the app leaves out or shows as a fraction only: written in empty column H beside the
#    outcome's reference (A:G is merged), so the reference text, which the app matches by outcome name, is unchanged
NOTE_X = 'Note (2026): the PEACE web app leaves this outcome out, because it mostly occurs without a birth, so case counts per birth do not apply.'
NOTE_E = 'Note (2026): measured per pregnancy, not per birth, so the PEACE web app shows the attributable fraction only.'
def new_cell(sh, ref):
    m = re.match(r'([A-Z]+)(\d+)', ref); root = trees[sh].getroot()
    row = root.find('.//d:sheetData/d:row[@r="%s"]' % m.group(2), N)
    key = lambda r: (len(r), r)
    c = etree.Element(q('c')); c.set('r', ref)
    after = [x for x in row.findall(q('c')) if key(re.match(r'[A-Z]+', x.get('r')).group(0)) < key(m.group(1))]
    if row.find('d:c[@r="%s"]' % ref, N) is not None: raise SystemExit('cell exists: ' + ref)
    (after[-1].addnext(c) if after else row.insert(0, c))
    spans = row.get('spans')
    if spans: lo, hi = map(int, spans.split(':')); row.set('spans', '%d:%d' % (lo, max(hi, 8)))
for ref, note, lab in [('H66', NOTE_X, 'Female infertility'), ('H74', NOTE_X, 'Spontaneous abortion'), ('H67', NOTE_E, 'Ectopic pregnancy')]:
    assert cur(cell('dash', 'A' + ref[1:])).startswith(lab), ref
    new_cell('dash', ref); set_text('dash', ref, note)

# 6b. US example sheet: odds ratios linked to the Smoking sheet, and attributable cleft cases for each state.
#     Its exposure data is smoking among women of childbearing age, not during pregnancy, so the counts are illustrative.
def get_cell(sh, ref):
    m = re.match(r'([A-Z]+)(\d+)', ref); data = trees[sh].getroot().find('d:sheetData', N)
    row = data.find('d:row[@r="%s"]' % m.group(2), N)
    if row is None:
        row = etree.Element(q('row')); row.set('r', m.group(2))
        later = [x for x in data.findall(q('row')) if int(x.get('r')) > int(m.group(2))]
        (later[0].addprevious(row) if later else data.append(row))
    c = row.find('d:c[@r="%s"]' % ref, N)
    if c is None:
        key = lambda col: (len(col), col)
        c = etree.Element(q('c')); c.set('r', ref)
        before = [x for x in row.findall(q('c')) if key(re.match(r'[A-Z]+', x.get('r')).group(0)) < key(m.group(1))]
        (before[-1].addnext(c) if before else row.insert(0, c))
        if row.get('spans'): row.attrib.pop('spans')
    return c
def put_formula(sh, ref, ftext, style=None):
    c = get_cell(sh, ref); old = cur(c) if len(c) else None
    for ch in list(c): c.remove(ch)
    c.attrib.pop('t', None)
    if style is not None: c.set('s', str(style))
    f = etree.SubElement(c, q('f')); f.text = ftext; etree.SubElement(c, q('v')).text = '0'
    LOG.append((NAMES[sh], ref, old, '=' + ftext))
# number style for case counts: a copy of the column's cell style with format #,##0
st_path = P('xl/styles.xml'); st = open(st_path).read()
m = re.search(r'<cellXfs count="(\d+)">(.*?)</cellXfs>', st, re.S); xfs = re.findall(r'<xf\b[^>]*?(?:/>|>.*?</xf>)', m.group(2), re.S)
base = xfs[409]
nx = re.sub(r'numFmtId="\d+"', 'numFmtId="3"', base)
nx = nx.replace('<xf ', '<xf applyNumberFormat="1" ', 1) if 'applyNumberFormat' not in nx else re.sub(r'applyNumberFormat="\d"', 'applyNumberFormat="1"', nx)
CNT = len(xfs)
st = st.replace(m.group(0), '<cellXfs count="%d">%s%s</cellXfs>' % (CNT + 1, m.group(2), nx))
open(st_path, 'w').write(st)
assert cur(cell('us', 'K5')) == cur(cell('us', 'B5')) == 'Alabama' and cur(cell('us', 'K55')) == cur(cell('us', 'B55'))
set_text('us', 'H1', 'OR, cleft lip with or without palate (Smoking sheet)')
set_text('us', 'I1', 'OR, cleft palate (Smoking sheet)')
put_formula('us', 'H2', 'Smoking!D22'); put_formula('us', 'I2', 'Smoking!D21')
set_text('us', 'H3', 'Cleft lip with or without palate: cases attributable to smoking')
set_text('us', 'I3', 'Cleft palate: cases attributable to smoking')
for r in range(5, 56):
    for col, srow in (('H', 22), ('I', 21)):
        put_formula('us', '%s%d' % (col, r),
            '$C{r}*Smoking!$B${s}/10000*($L{r}/100*({c}$2-1))/(1+$L{r}/100*({c}$2-1))'.format(r=r, s=srow, c=col), CNT)
get_cell('us', 'B61'); set_text('us', 'B61', 'Total, 50 states and District of Columbia')
put_formula('us', 'C61', 'SUM(C5:C55)', cell('us', 'C55').get('s'))
put_formula('us', 'H61', 'SUM(H5:H55)', CNT); put_formula('us', 'I61', 'SUM(I5:I55)', CNT)
get_cell('us', 'B1'); set_text('us', 'B1', 'Illustrative only (2026): attributable cleft cases = births x cleft prevalence (Smoking sheet, per 10,000) x PAF, '
    'with PAF from Levin\'s formula using the odds ratios on the Smoking sheet. The exposure in column L is smoking among women of '
    'childbearing age, which is higher than smoking during pregnancy, so these counts overstate the cases attributable to smoking in pregnancy. '
    'The previous relative risks (1.31 and 1.49) had no source in the workbook. Territories have no smoking data and are left blank.')

# 6c. Added odds ratios: new outcome rows on a risk-factor sheet (data/updates.json "orAdditions"), inserted after
#     row afterRow so outcomes stay in data-entry order. Rows below shift down, with every reference to them
#     (formulas on the sheet and on the results dashboard, merged cells, conditional formats, pictures).
REF_RE = re.compile(r"(?:('(?:[^']|'')+'|[A-Za-z_][\w.]*)!)?(\$?)([A-Z]{1,3})(\$?)(\d+)(?![\w(])")
def shift_refs(ftext, at, n, on_sheet, sheet_name):
    """Shift row numbers >= at by n in references that point to sheet_name (unqualified refs count when on_sheet)."""
    def rep(m):
        sh = m.group(1); target = sh.strip("'").replace("''", "'") if sh else None
        if (target == sheet_name) if sh else on_sheet:
            r = int(m.group(5))
            if r >= at: return (sh + '!' if sh else '') + m.group(2) + m.group(3) + m.group(4) + str(r + n)
        return m.group(0)
    return REF_RE.sub(rep, ftext)
def shift_ref_attr(ref, at, n):
    return ':'.join(re.sub(r'(\$?[A-Z]+\$?)(\d+)', lambda m: m.group(1) + str(int(m.group(2)) + n if int(m.group(2)) >= at else int(m.group(2))), x) for x in ref.split(':'))
def insert_rows(sh, at, n):
    root = trees[sh].getroot(); data = root.find('d:sheetData', N); name = NAMES[sh]
    for row in reversed(data.findall(q('row'))):
        r = int(row.get('r'))
        for c in row.findall(q('c')):
            f = c.find(q('f'))
            if f is not None:
                if f.text: f.text = shift_refs(f.text, at, n, True, name)
                if f.get('ref'): f.set('ref', shift_ref_attr(f.get('ref'), at, n))
            if r >= at: c.set('r', re.sub(r'\d+$', str(r + n), c.get('r')))
        if r >= at: row.set('r', str(r + n))
    for tag, attr in (('mergeCell', 'ref'), ('conditionalFormatting', 'sqref'), ('dimension', 'ref'), ('selection', 'sqref'), ('selection', 'activeCell')):
        for el in root.iter(q(tag)):
            if el.get(attr): el.set(attr, ' '.join(shift_ref_attr(x, at, n) for x in el.get(attr).split()))
    for k, t in trees.items():   # references from other sheets
        if k == sh: continue
        for f in t.getroot().iter(q('f')):
            if f.text and name in f.text.replace('&gt;', '>'): f.text = shift_refs(f.text, at, n, False, name)
    # pictures and shapes anchored at or below the insertion point (0-based rows in the drawing)
    rels = open(P('xl/worksheets/_rels', SHEETS[sh] + '.rels')).read()
    for tgt in re.findall(r'Target="\.\./drawings/(drawing\d+\.xml)"', rels):
        dp = P('xl/drawings', tgt); dx = open(dp).read()
        dx = re.sub(r'(<xdr:(?:from|to)>.*?<xdr:row>)(\d+)(</xdr:row>)', lambda m: m.group(1) + str(int(m.group(2)) + n if int(m.group(2)) >= at - 1 else int(m.group(2))) + m.group(3), dx, flags=re.S)
        open(dp, 'w').write(dx)
A = U.get('orAdditions')
if A:
    sh = A['riskFactor']; at = A['afterRow'] + 1; n = len(A['rows'])
    root = trees[sh].getroot(); data = root.find('d:sheetData', N)
    tmpl = data.find('d:row[@r="%d"]' % A['afterRow'], N)
    insert_rows(sh, at, n)
    for i, (sn, ref, o, nv) in enumerate(LOG):   # earlier log entries name cells by their new address
        m = re.match(r'([A-Z]+)(\d+)$', ref)
        if sn == NAMES[sh] and m and int(m.group(2)) >= at: LOG[i] = (sn, m.group(1) + str(int(m.group(2)) + n), o, nv)
    FORM = {'K': 'B{r}*B$4/10000', 'M': '(B$6*(D{r}-1))/((1+B$6*(D{r}-1)))', 'O': '(B$6*(F{r}-1))/((1+B$6*(F{r}-1)))',
            'Q': '(B$6*(H{r}-1))/((1+B$6*(H{r}-1)))', 'T': 'M{r}*$K{r}', 'V': 'O{r}*$K{r}', 'X': 'Q{r}*$K{r}',
            'AA': 'T{r}-AB{r}', 'AB': 'K{r}*(B$6*AA$6*(D{r}-1))/(1+B$6*(D{r}-1))'}
    prev = tmpl
    for i, a in enumerate(A['rows']):
        r = at + i; row = deepcopy(tmpl); row.set('r', str(r))
        assert cur(cell('dash', 'A%d' % a['deRow'])).strip() == a['outcome'], a
        for c in row.findall(q('c')):
            col = re.match(r'[A-Z]+', c.get('r')).group(0); c.set('r', '%s%d' % (col, r))
            f = c.find(q('f'))
            if col == 'B': f.text = "'data entry DASHBOARD'!B%d" % a['deRow']
            elif col in FORM:
                for ch in list(c): c.remove(ch)
                etree.SubElement(c, q('f')).text = FORM[col].format(r=r); etree.SubElement(c, q('v')).text = '0'
            elif col in ('D', 'F', 'H'):
                c.find(q('v')).text = repr(float(a[{'D': 'or', 'F': 'lo', 'H': 'hi'}[col]]))
            elif col == 'J':
                for ch in list(c): c.remove(ch)
                c.attrib.pop('t', None)
        prev.addnext(row); prev = row
        ca = cell(sh, 'A%d' % r); [ca.remove(ch) for ch in list(ca)]; ca.attrib.pop('t', None)
        set_text(sh, 'A%d' % r, a['outcome'])
        for col in ('D', 'F', 'H'): LOG.append((NAMES[sh], '%s%d' % (col, r), None, a[{'D': 'or', 'F': 'lo', 'H': 'hi'}[col]]))
        # results dashboard: attributable cases and fraction for this outcome
        for col, src_col in (('D', 'T'), ('E', 'M')):
            c = cell('res', '%s%d' % (col, a['deRow'])); assert c.find(q('f')) is None
            etree.SubElement(c, q('f')).text = "'%s'!%s%d" % (NAMES[sh], src_col, r); etree.SubElement(c, q('v')).text = '0'
            LOG.append((NAMES['res'], '%s%d' % (col, a['deRow']), None, "='%s'!%s%d" % (NAMES[sh], src_col, r)))
    append_ref(sh, A['ref'] + ' ' + A['note'])   # the reference, after the last one on the sheet

# 7. Text corrections in all shared strings (FAQ, labels, references)
fixes = [(r['find'], r['replace']) for r in U['replaceText']]
fixes = [(f, "'bias factor' field on the data entry dashboard") if 'Population inputs' in r else (f, r) for f, r in fixes]
for f, r in fixes:
    hits = 0
    for si in sst:
        whole = si_text(si)
        if f not in whole: continue
        ts = [t for t in si.findall('.//' + q('t'))]
        while f in si_text(si):
            texts = [t.text or '' for t in ts]; whole = ''.join(texts); a = whole.index(f); b = a + len(f)
            pos = 0; first = True
            for t, tx in zip(ts, texts):
                s0, s1 = pos, pos + len(tx); pos = s1
                if s1 <= a or s0 >= b: continue
                keep_l = tx[:max(0, a - s0)]; keep_r = tx[max(0, b - s0):] if s1 > b else ''
                t.text = keep_l + (r if first else '') + keep_r; first = False
                t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
            hits += 1
    LOG.append(('(all sheets)', 'text', f, r)); print('replace %-45r -> %d string(s)' % (f[:45], hits))

# write sheets and strings
for k, t in trees.items(): t.write(P('xl/worksheets', SHEETS[k]), xml_declaration=True, encoding='UTF-8', standalone=True)

# calcChain: removed (rows were inserted and cells changed); Excel rebuilds it on the full recalculation at open
os.remove(P('xl/calcChain.xml'))
rl = open(P('xl/_rels/workbook.xml.rels')).read()
rl = re.sub(r'<Relationship [^>]*Target="calcChain.xml"/>', '', rl); open(P('xl/_rels/workbook.xml.rels'), 'w').write(rl)
ct = open(P('[Content_Types].xml')).read()
ct = re.sub(r'<Override PartName="/xl/calcChain.xml"[^>]*/>', '', ct); open(P('[Content_Types].xml'), 'w').write(ct)

# workbook: full recalculation on open
wb = open(P('xl/workbook.xml')).read()
wb = wb.replace('<calcPr calcId="191029"/>', '<calcPr calcId="191029" fullCalcOnLoad="1"/>')

# 8. New sheet listing every change
def esc(s): return str(s).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
def col(i): return chr(65 + i)
rows = [('PEACE workbook: corrections applied in 2026 (matching the PEACE web app, https://ldbotto.github.io/peace-tool/)',),
        ('Cases prevented now use the potential impact fraction: K x p x r x (RR - 1) / [1 + p(RR - 1)], where p is the adjusted exposure prevalence and r the reduction. The earlier formula, expected cases x [PAF(p) - PAF(p\u2032)], understated cases prevented by a factor of 1 / [1 + p\u2032(RR - 1)].',),
        ('Odds ratios: this workbook uses each odds ratio directly as a relative risk in Levin\u2019s formula. The web app, by default, converts odds ratios to relative risks for the outcome and exposure prevalence entered (Zhang\u2013Yu), which lowers the estimates for common outcomes (10% or more) and leaves rare outcomes such as congenital anomalies practically unchanged. With the conversion switched off, the app gives the same results as this workbook.',),
        (),
        ('Sheet', 'Cell', 'Previous value', 'New value')] + [tuple('(empty)' if x is None else str(x) for x in l) for l in LOG]
xr = []
for i, r in enumerate(rows, 1):
    cs = ''.join('<c r="%s%d" t="inlineStr"%s><is><t xml:space="preserve">%s</t></is></c>' % (col(j), i, ' s="0"', esc(v)) for j, v in enumerate(r))
    xr.append('<row r="%d">%s</row>' % (i, cs))
sheet = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<worksheet xmlns="%s"><cols><col min="1" max="1" width="24" customWidth="1"/>'
         '<col min="2" max="2" width="10" customWidth="1"/><col min="3" max="4" width="80" customWidth="1"/></cols><sheetData>%s</sheetData></worksheet>') % (NS, ''.join(xr))
open(P('xl/worksheets/sheet10.xml'), 'w').write(sheet)
wb = wb.replace('</sheets>', '<sheet name="Corrections 2026" sheetId="37" r:id="rId99"/></sheets>')
open(P('xl/workbook.xml'), 'w').write(wb)
rl = open(P('xl/_rels/workbook.xml.rels')).read()
rl = rl.replace('</Relationships>', '<Relationship Id="rId99" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet10.xml"/></Relationships>')
open(P('xl/_rels/workbook.xml.rels'), 'w').write(rl)
ct = open(P('[Content_Types].xml')).read()
ct = ct.replace('</Types>', '<Override PartName="/xl/worksheets/sheet10.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>')
open(P('[Content_Types].xml'), 'w').write(ct)
ss_tree.write(P('xl/sharedStrings.xml'), xml_declaration=True, encoding='UTF-8', standalone=True)
subprocess.run([sys.executable, os.path.join(ROOT, 'scripts', 'recalc_workbook.py'), src], check=True)
names = sorted(os.path.relpath(os.path.join(dp, f), src) for dp, _, fs in os.walk(src) for f in fs)
names.remove('[Content_Types].xml')
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for n in ['[Content_Types].xml'] + names: z.write(os.path.join(src, n), n)
shutil.rmtree(src)
print(len(LOG), 'cell changes; written', out)

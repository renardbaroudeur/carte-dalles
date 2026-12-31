"""lieux.py <geojsonseq> <conditions> <dalles> <dossier> <date> : un zip par dalle de 5 degrés, une entrée par case d'un demi-degré.
Entrées : P/ parkings, R/ grandes routes, L/ lieux, suivi de <plancher(lat*2)>_<plancher(lon*2)>. Une ligne par objet :
identifiant, lat min, lon min, lat max, lon max, puis l'objet comme le rendrait Overpass, séparés par des tabulations."""
import collections, json, math, re, sys, zipfile
src, cond, dalles, sortie, date = sys.argv[1:6]
COND = re.compile(r'\[([a-z_:]+)(?:(=|!=|~|!~)"?([^"\]]*)"?)?\]')
CONDITIONS = [(l.startswith('node'), COND.findall(l)) for l in open(cond, encoding='utf-8') if l.strip()]
ROUTES = {a + b for a in ('motorway', 'trunk', 'primary') for b in ('', '_link')}
GARDES = {'P': ('access', 'fee', 'fee:conditional', 'maxstay', 'name'), 'R': ()}
CLES = ('name', 'access', 'shelter_type') + tuple({c[0] for _, l in CONDITIONS for c in l})
BORD_MAX, PAS_M, MARE_M = 400, 25, 100

def ok(c, t):
    v, op, a = t.get(c[0], ''), c[1], c[2]
    if not op: return v != ''
    if op == '=': return v == a
    if op == '!=': return v != a
    return (re.fullmatch(a.strip('^$'), v) is not None) == (op == '~')
def dist(p, q): return math.hypot((p[0] - q[0]) * 111320, (p[1] - q[1]) * 111320 * math.cos(math.radians(p[0])))
def alleger(l, reste):
    """Un point tous les 25 m au moins, sans dépasser la part du bord que Carte lit."""
    pas = PAS_M
    while True:
        s = [l[0]]
        for p in l[1:]:
            if dist(s[-1], p) >= pas: s.append(p)
        if len(l) > 1 and s[-1] != l[-1]: s.append(l[-1])
        if len(s) <= reste: return s
        pas *= 1.5
def pt(c): return (round(c[1], 5), round(c[0], 5))
def lignes(g):
    t, c = g['type'], g['coordinates']
    if t == 'Point': return [[pt(c)]]
    if t == 'LineString': return [[pt(x) for x in c]]
    if t == 'Polygon': return [[pt(x) for x in c[0]]]
    if t == 'MultiPolygon': return [[pt(x) for x in p[0]] for p in c]
    if t == 'MultiLineString': return [[pt(x) for x in p] for p in c]
    return []
def geo(l): return [{'lat': a, 'lon': b} for a, b in l]

cases, vus, nb = collections.defaultdict(list), set(), collections.Counter()
def ajouter(k, ident, z, o):
    if (k, ident) in vus: return
    vus.add((k, ident)); nb[k] += 1
    s = '\t'.join([ident] + ['%.5f' % v for v in z] + [json.dumps(o, ensure_ascii=False, separators=(',', ':'))])
    for a in range(math.floor(z[0] * 2), math.floor(z[2] * 2) + 1):
        for b in range(math.floor(z[1] * 2), math.floor(z[3] * 2) + 1): cases[k, a, b].append(s)
for ligne in open(src, encoding='utf-8'):
    f = json.loads(ligne); t = f['properties']; i = f['id']
    noeud = i[0] == 'n'
    if i[0] == 'a': i = ('r' if int(i[1:]) % 2 else 'w') + str(int(i[1:]) // 2)
    ls = [l for l in lignes(f['geometry']) if l]
    if not ls: continue
    tous = [p for l in ls for p in l]
    z = (min(p[0] for p in tous), min(p[1] for p in tous), max(p[0] for p in tous), max(p[1] for p in tous))
    if t.get('amenity') == 'parking':
        c = ((z[0] + z[2]) / 2, (z[1] + z[3]) / 2)
        ajouter('P', i, (c[0], c[1], c[0], c[1]), {'lat': round(c[0], 5), 'lon': round(c[1], 5), 'tags': {k: t[k] for k in GARDES['P'] if k in t}})
    if t.get('highway') in ROUTES and i[0] == 'w': ajouter('R', i, z, {'geometry': geo(ls[0])})
    if not any((not n or noeud) and all(ok(c, t) for c in l) for n, l in CONDITIONS): continue
    if t.get('natural') == 'water' and not t.get('name') and dist(z[:2], z[2:]) < MARE_M: continue  # mares sans nom
    o = {'tags': {k: t[k] for k in CLES if k in t}}
    if noeud: o.update(lat=ls[0][0][0], lon=ls[0][0][1])
    elif len(ls) == 1: o['geometry'] = geo(alleger(ls[0], BORD_MAX))
    else:
        ls.sort(key=len, reverse=True); ls = ls[:40]
        o['members'] = [{'role': 'outer', 'geometry': geo(alleger(l, max(4, BORD_MAX // len(ls))))} for l in ls]
    ajouter('L', i, z, o)
print(dict(nb), 'cases :', len(cases))
if min(nb['P'], nb['R'], nb['L']) == 0: sys.exit('couche vide')

def bornes(d):
    m = re.fullmatch(r'([EW])(\d+)_([NS])(\d+)', d); s = lambda c, v: -int(v) if c in 'WS' else int(v)
    return s(m[3], m[4]), s(m[1], m[2])
for d in dalles.split(','):
    la, lo = bornes(d)
    with zipfile.ZipFile(f'{sortie}/{d}.lieux.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        # Toujours là, même en pleine mer : l'application sait ainsi que le fichier est entier.
        z.writestr('LISEZMOI.txt', f"Format 1. Extrait d'OpenStreetMap du {date}. © les contributeurs d'OpenStreetMap, ODbL 1.0.\n")
        for k, a, b in sorted(cases):
            if la * 2 <= a < la * 2 + 10 and lo * 2 <= b < lo * 2 + 10: z.writestr(f'{k}/{a}_{b}', '\n'.join(sorted(cases[k, a, b])) + '\n')

"""points.py <geojsonseq> <conditions> <dossier> <date> : points d'intérêt de Boussole, un fichier gzip par case d'un demi-degré.
Chaque ligne : latitude, longitude, puis l'objet comme le rendrait Overpass (« out center »), séparés par des tabulations.
points.index : « Format 1 », date, conditions, puis une ligne par case (nom, octets, SHA-256). Une case absente de l'index est vide."""
import collections, gzip, hashlib, json, math, re, sys
src, cond, sortie, date = sys.argv[1:5]
lignes = [l.strip() for l in open(cond, encoding='utf-8') if l.strip()]
COND = {k: set(v.split(',')) for k, v in (l.split('=') for l in lignes)}
GENRES = {'n': 'node', 'w': 'way', 'r': 'relation'}
if not re.match(r'\d{4}-\d\d-\d\dT', date): sys.exit('date absente')

def garde(t):
    if any(t.get(k) in v for k, v in COND.items() if k != 'atm'): return True
    return t.get('atm') == 'yes' and t.get('amenity') in ('bank', 'post_office')
def positions(c):
    if isinstance(c[0], (int, float)): yield c
    else:
        for x in c: yield from positions(x)

cases, vus = collections.defaultdict(list), set()
for ligne in open(src, encoding='utf-8'):
    f = json.loads(ligne); t, i, g = f['properties'], f['id'], f['geometry']
    if not garde(t) or not g['coordinates']: continue
    if i[0] == 'a': i = ('r' if int(i[1:]) % 2 else 'w') + str(int(i[1:]) // 2)
    if i in vus: continue
    vus.add(i)
    p = list(positions(g['coordinates']))
    lo, la = (round((min(c[k] for c in p) + max(c[k] for c in p)) / 2, 7) for k in (0, 1))
    o = {'type': GENRES[i[0]], 'id': int(i[1:])}
    o.update({'lat': la, 'lon': lo} if i[0] == 'n' else {'center': {'lat': la, 'lon': lo}})
    o['tags'] = t
    cases[math.floor(la * 2), math.floor(lo * 2)].append((i, f'{la}\t{lo}\t' + json.dumps(o, ensure_ascii=False, separators=(',', ':'), sort_keys=True)))
if not vus: sys.exit('aucun point')
with open(f'{sortie}/points.index', 'w', encoding='utf-8') as index:
    index.write(f"Format 1\n{date}\n© les contributeurs d'OpenStreetMap, ODbL 1.0\n{' '.join(lignes)}\n")
    for (a, b), l in sorted(cases.items()):
        nom = f'points_{a}_{b}.gz'
        z = gzip.compress(('\n'.join(s for _, s in sorted(l)) + '\n').encode(), 9, mtime=0)
        with open(f'{sortie}/{nom}', 'wb') as s: s.write(z)
        index.write(f'{nom}\t{len(z)}\t{hashlib.sha256(z).hexdigest()}\n')
print(len(vus), 'points,', len(cases), 'cases')

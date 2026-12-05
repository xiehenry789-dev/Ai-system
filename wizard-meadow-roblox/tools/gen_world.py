"""Turns assets/world.json (from tools/export_world.js) into the Roblox world:
  src/shared/WorldData.luau      where everything is, in studs
  src/shared/WorldPieces.luau    the blocks the buildings are made of (packed)
  src/shared/Looks/LandN.luau    every other static mesh, baked into world cells (Looks format)
The browser game's metres become studs (x3)."""
import base64, json, math, os, struct

S = 3.0
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
W = json.load(open(os.path.join(ROOT, 'assets', 'world.json')))
D = W['data']

def v3(x, y, z):
    return 'Vector3.new(%.2f, %.2f, %.2f)' % (x * S, y * S, z * S)

def lua(v, ind=1):
    t = '\t' * ind
    if isinstance(v, Raw):
        return str(v)
    if isinstance(v, bool):
        return 'true' if v else 'false'
    if isinstance(v, (int, float)):
        return repr(round(v, 3)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, list):
        if all(not isinstance(x, (dict, list)) for x in v):
            return '{ ' + ', '.join(lua(x) for x in v) + ' }'
        return '{\n' + ''.join(t + '\t' + lua(x, ind + 1) + ',\n' for x in v) + t + '}'
    if isinstance(v, dict):
        items = []
        for k, x in v.items():
            key = k if k.isidentifier() else '[' + json.dumps(k) + ']'
            items.append(key + ' = ' + (x if isinstance(x, Raw) else lua(x, ind + 1)))
        return '{ ' + ', '.join(items) + ' }'
    if isinstance(v, Raw):
        return v
    return 'nil'

class Raw(str):
    pass

# ── the realms: the meadow is the hub, and each of the twelve biomes becomes its own dimension,
# moved far out along its own direction (and up into the sky for the sky realms) ──
K = D['consts']
B = D['biomes']
def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
def weights(x, z):
    r = math.hypot(x, z)
    o, o2, o3 = smooth(K['RING0'], K['RING1'], r), smooth(K['OUT0'], K['OUT1'], r), smooth(K['OUT2'], K['OUT3'], r)
    k = 1 - o3
    th = math.atan2(z, x)
    w = []
    for i in range(8):
        d = th - B[i]['a']
        c, c2 = math.cos(d), math.cos(2 * d)
        e = c2 * c2 if (c > 0 and c2 > 0) else 0
        w.append((o * ((1 - o2) * (c * c if c > 0 else 0) + o2 * e) if i < 4 else o * o2 * e) * k)
    for i in range(8, 12):
        c = math.cos(th - B[i]['a'])
        w.append(o * o3 * c * c if c > 0 else 0)
    return o, w
# six realms, each two neighbouring biomes of the browser game joined into one land
GROUPS = [
    {'key': 'frozen', 'name': 'The Frozen Peaks', 'members': [0, 4], 'kind': 'surface', 'unlock': 25, 'element': 'frost', 'outer': False},
    {'key': 'mire', 'name': 'The Mire Below', 'members': [3, 7], 'kind': 'under', 'unlock': 100, 'element': 'poison', 'outer': False},
    {'key': 'wild', 'name': 'The Wild South', 'members': [2, 6], 'kind': 'surface', 'unlock': 220, 'element': 'nature', 'outer': False},
    {'key': 'burning', 'name': 'The Burning Lands', 'members': [1, 5], 'kind': 'surface', 'unlock': 380, 'element': 'fire', 'outer': False},
    {'key': 'shore', 'name': 'The Far Shore', 'members': [10, 11], 'kind': 'surface', 'unlock': 550, 'element': 'arcane', 'outer': True},
    {'key': 'skyreach', 'name': 'Skyreach', 'members': [8, 9], 'kind': 'sky', 'unlock': 750, 'element': 'wind', 'outer': True},
]
GROUP_OF = {}
for gi, g in enumerate(GROUPS):
    for m in g['members']:
        GROUP_OF[m] = gi + 1
def assign(x, z):
    """the realm a point of the browser game's world (in metres) belongs to: 0 the meadow, 1-6 a realm; and by how much it wins"""
    o, w = weights(x, z)
    scores = [1 - o] + [max(w[m] for m in g['members']) for g in GROUPS]
    order = sorted(range(len(scores)), key=lambda i: -scores[i])
    return order[0], scores[order[0]] - scores[order[1]]
def angleOf(g):
    xs = sum(math.cos(B[m]['a']) for m in g['members'])
    zs = sum(math.sin(B[m]['a']) for m in g['members'])
    return math.atan2(zs, xs)
REALMS = [{'key': 'meadow', 'name': 'Meadowvale', 'kind': 'hub', 'off': (0.0, 0.0, 0.0), 'unlock': 1, 'members': [], 'element': 'light', 'sub': 'Home'}]
for g in GROUPS:
    th = angleOf(g)
    dist = 18000.0 if g['outer'] else 7500.0
    REALMS.append({'key': g['key'], 'name': g['name'], 'kind': g['kind'], 'unlock': g['unlock'], 'members': [m + 1 for m in g['members']], 'element': g['element'],
                   'sub': ' and '.join(B[m]['name'] for m in g['members']), 'angle': th,
                   'off': (math.cos(th) * dist, 1800.0 if g['kind'] == 'sky' else 0.0, math.sin(th) * dist)})
def realmOf(x, z):
    return assign(x, z)[0]
def off(x, z):
    return REALMS[realmOf(x, z)]['off']
def v3r(x, y, z):
    o = off(x, z)
    return 'Vector3.new(%.2f, %.2f, %.2f)' % (x * S + o[0], y * S + o[1], z * S + o[2])
def inSky(o):
    return o.get('y', 0) > 60 and o['z'] > 1400
# each realm's extent (original metres), where you arrive, its portal in the meadow and its waystone
ext = {}
for gx in range(-1700, 1701, 10):
    for gz in range(-1700, 1701, 10):
        if math.hypot(gx, gz) > K['PLAY_R']:
            continue
        ri, m = assign(gx, gz)
        if m < 0.06:
            continue
        e = ext.setdefault(ri, [gx, gx, gz, gz])
        e[0], e[1], e[2], e[3] = min(e[0], gx), max(e[1], gx), min(e[2], gz), max(e[3], gz)
WAYS = [{'name': D['ways'][0]['name'], 'x': D['ways'][0]['x'], 'z': D['ways'][0]['z'], 'found': True, 'realm': 0}]
for ri, r in enumerate(REALMS):
    e = ext[ri]
    r['bbox'] = [(e[0] - 30) * S, (e[1] + 30) * S, (e[2] - 30) * S, (e[3] + 30) * S]
    if ri == 0:
        continue
    a = r['angle']
    arr = None
    for rr in range(200, 1700, 4):
        x, z = math.cos(a) * rr, math.sin(a) * rr
        ri2, m = assign(x, z)
        if ri2 == ri and m > 0.3:
            arr = (math.cos(a) * (rr + 24), math.sin(a) * (rr + 24))
            break
    assert arr, r['name']
    r['arrive'] = (arr[0] * S + r['off'][0], arr[1] * S + r['off'][2])
    r['portal'] = (math.cos(a) * 214 * S, math.sin(a) * 214 * S)
    # the realm's waystone, a little to one side of where you arrive
    side = (-math.sin(a), math.cos(a))
    WAYS.append({'name': r['name'], 'x': arr[0] + side[0] * 12 + math.cos(a) * 10, 'z': arr[1] + side[1] * 12 + math.sin(a) * 10, 'found': False, 'realm': ri})

def at(o, y=None):
    return Raw(v3r(o['x'], o['y'] if y is None else y, o['z']))

out = ['-- Generated by tools/gen_world.py from the browser game\'s own world. Do not edit by hand.',
       '-- Everything is in studs (the browser game\'s metres x 3).', 'local W = {}', 'W.SCALE = 3']
# places
pl = {}
for k, p in D['places'].items():
    e = {'pos': Raw(v3(p['x'], p['y'], p['z']))}
    for extra in ('r', 'yaw', 'hw', 'hd'):
        if extra in p:
            e[extra] = p[extra] * (S if extra in ('r', 'hw', 'hd') else 1)
    pl[k.lower()] = e
out.append('W.places = ' + lua(pl))
c = D['consts']
out.append('W.consts = ' + lua(c))
out.append('W.biomes = ' + lua([{'key': b['key'], 'name': b['name'], 'a': b['a'], 'center': Raw(v3(b['cx'], 0, b['cz'])), 'element': b['el'], 'sub': b['sub'],
                                 'fog': Raw('Color3.new(%.3f, %.3f, %.3f)' % tuple(b['fog']))} for b in D['biomes']]))
out.append('W.villages = ' + lua([{'name': v['name'], 'pos': at(v), 'r': v['r'] * S, 'yaw': v['yaw'], 'style': v.get('style', 'meadow')} for v in D['villages']]))
out.append('W.camps = ' + lua([{'name': k['name'], 'kind': k['kind'], 'pos': at(k), 'r': k['r'] * S, 'crew': k['crew'], 'landmark': k['landmark'], 'lv': k['lv'], 'rune': k.get('rune') or 'arcane'} for k in D['camps']]))
out.append('W.roamers = ' + lua([{'pos': at(k), 'r': k['r'] * S, 'crew': k['crew']} for k in D['roamers']]))
out.append('W.lava = ' + lua([{'pos': Raw(v3(k['x'], k['y'], k['z'])), 'r': k['r'] * S, 'crater': k['crater']} for k in D['lava']]))
out.append('W.realms = ' + lua([{'key': r['key'], 'name': r['name'], 'kind': r['kind'], 'unlock': r['unlock'], 'members': r['members'], 'element': r['element'], 'sub': r['sub'], 'offset': Raw('Vector3.new(%.1f, %.1f, %.1f)' % r['off']),
    'bbox': r['bbox'], 'arrive': Raw('Vector3.new(%.1f, 0, %.1f)' % r['arrive']) if 'arrive' in r else None, 'portal': Raw('Vector3.new(%.1f, 0, %.1f)' % r['portal']) if 'portal' in r else None} for r in REALMS]))
out.append('W.pads = ' + lua([[p[0] * S, p[1] * S, p[2] * S, p[3] * S] for p in D['pads']]))
out.append('W.ways = ' + lua([{'name': w['name'], 'pos': Raw('Vector3.new(%.2f, 0, %.2f)' % (w['x'] * S + REALMS[w['realm']]['off'][0], w['z'] * S + REALMS[w['realm']]['off'][2])), 'found': w['found']} for w in WAYS]))
out.append('W.guards = ' + lua([{'id': g['id'], 'land': g['land'], 'base': g['base'], 'name': g['name'], 'title': g['title'], 'scale': g['scale'], 'lv': g['lv'], 'weak': g['weak'],
                                 'color': Raw('Color3.fromRGB(%d, %d, %d)' % ((g['orb'] >> 16) & 255, (g['orb'] >> 8) & 255, g['orb'] & 255)), 'moves': g['moves'], 'minions': g['minions'],
                                 'pos': at(g), 'r': g['r'] * S} for g in D['guards']]))
out.append('W.solids = ' + lua([[s[0] * S + off(s[0], s[1])[0], s[4] * S + off(s[0], s[1])[1], s[1] * S + off(s[0], s[1])[2], s[2] * S, s[3] * S] for s in D['solids']]))
out.append('W.houses = ' + lua([{'pos': Raw(v3r(h['cx'], h['y0'], h['cz'])), 'yaw': h['yaw'], 'W': h['W'] * S, 'D': h['D'] * S, 'Tk': h['Tk'] * S, 'ix': h['ix'] * S, 'iz': h['iz'] * S,
                                 'bed': [x * S for x in h['bed']], 'hearth': [x * S for x in h['hearth']], 'drawers': [x * S for x in h['drawers']]} for h in D['houses']]))
out.append('W.lamps = ' + lua([Raw(v3r(l[0], l[1], l[2])) for l in D['lamps']]))
out.append('W.signs = ' + lua([Raw(v3r(s[0], s[2], s[1])) for s in D['signs']]))
out.append('W.chests = ' + lua([{'pos': at(k), 'yaw': k['yaw'], 'el': k['el']} for k in D['chests'] if not inSky(k)]))
out.append('W.nodes = ' + lua([{'id': n['id'], 'pos': at(n)} for n in D['nodes'] if not inSky(n)]))
out.append('W.lore = ' + lua([{'id': n['id'], 'kind': n.get('kind') or 'stone', 'pos': at(n)} for n in D['lore'] if not inSky(n)]))
out.append('W.paths = ' + lua([[p[0] * S, p[1] * S, p[2] * S, p[3] * S] for p in D['paths']]))
out.append('W.etypes = ' + lua(D['etypes']))
out.append('W.levels = ' + lua(D['elv']))
out.append('return W\n')
open(os.path.join(ROOT, 'src', 'shared', 'WorldData.luau'), 'w').write('\n'.join(out))

# the blocks: centre (int32, 1/64 stud), half size (uint16, 1/256 stud), rotation (4 x int16), colour (3 x uint8), rubble (uint8)
b = bytearray()
for p in W['pieces']:
    x, y, z, hx, hy, hz, qx, qy, qz, qw, r, g, bl, rub = p
    o = off(x, z)
    x, y, z = x + o[0] / S, y + o[1] / S, z + o[2] / S
    b += struct.pack('<3i', round(x * S * 64), round(y * S * 64), round(z * S * 64))
    b += struct.pack('<3H', *[min(65535, round(h * S * 256)) for h in (hx, hy, hz)])
    b += struct.pack('<4h', *[round(q * 32767) for q in (qx, qy, qz, qw)])
    b += bytes([r, g, bl, rub])
open(os.path.join(ROOT, 'src', 'shared', 'WorldPieces.luau'), 'w').write(
    '-- Generated by tools/gen_world.py: the browser game\'s building blocks, packed. Do not edit by hand.\n'
    'return { count = %d, size = 30, data = "%s" }\n' % (len(W['pieces']), base64.b64encode(bytes(b)).decode()))

# the land meshes, regrouped into 600 m cells so there are fewer, fuller meshes
colors = W['land']['colors']
def colour(key):
    return [round(((key >> 10) & 31) * 255 / 31), round(((key >> 5) & 31) * 255 / 31), round((key & 31) * 255 / 31)]
cells = {}
for node in W['land']['nodes']:
    p, s = node['p'], node['s']
    for t in range(len(s)):
        tri = p[t * 9:t * 9 + 9]
        o = off(tri[0] / S, tri[2] / S)
        tri = [tri[j] + o[j % 3] for j in range(9)]
        x, z = tri[0], tri[2]
        k = (math.floor(x / 1800), math.floor(z / 1800))
        cells.setdefault(k, []).append((tri, s[t]))
landdir = os.path.join(ROOT, 'src', 'shared', 'Looks')
for f in os.listdir(landdir):
    if f.startswith('Land'):
        os.remove(os.path.join(landdir, f))
files, cur, cursize, names = [], [], 0, []
MAXT = 19000
for k in sorted(cells):
    tris = cells[k]
    for a in range(0, len(tris), MAXT):
        chunk = tris[a:a + MAXT]
        idx, verts, faces = {}, [], []
        for pt, sw in chunk:
            f = []
            for j in range(3):
                key = (pt[j * 3], pt[j * 3 + 1], pt[j * 3 + 2])
                if key not in idx:
                    idx[key] = len(verts)
                    verts.append(key)
                f.append(idx[key])
            if len(set(f)) == 3:
                faces.append((f, sw))
        if not faces:
            continue
        mn = [min(v[i] for v in verts) for i in range(3)]
        mx = [max(v[i] for v in verts) for i in range(3)]
        span = [max(1e-3, mx[i] - mn[i]) for i in range(3)]
        used = sorted(set(c for _, c in faces))
        local = {c: i for i, c in enumerate(used)}
        buf = bytearray()
        for v in verts:
            buf += struct.pack('<3H', *[round((v[i] - mn[i]) / span[i] * 65535) for i in range(3)])
        for f, _ in faces:
            buf += struct.pack('<3H', *f)
        for _, c in faces:
            buf.append(local[c])
        name = 'Land_%d_%d_%d' % (k[0], k[1], a // MAXT + 1)
        entry = ('\t["%s"] = { min = Vector3.new(%.2f, %.2f, %.2f), size = Vector3.new(%.3f, %.3f, %.3f), verts = %d, tris = %d,\n\t\tpalette = { %s },\n\t\tdata = "%s" },'
                 % (name, mn[0], mn[1], mn[2], span[0], span[1], span[2], len(verts), len(faces), ', '.join('{ %d, %d, %d }' % tuple(colour(colors[c])) for c in used),
                    base64.b64encode(bytes(buf)).decode()))
        cur.append(entry)
        names.append((name, (mn[0] + mx[0]) / 2, (mn[2] + mx[2]) / 2))
        cursize += len(entry)
        if cursize > 900000:
            files.append(cur)
            cur, cursize = [], 0
if cur:
    files.append(cur)
for i, entries in enumerate(files):
    open(os.path.join(landdir, 'Land%d.luau' % (i + 1)), 'w').write(
        '-- Generated by tools/gen_world.py: the browser game\'s scenery, baked. Do not edit by hand.\nreturn {\n' + '\n'.join(entries) + '\n}\n')
print('places ok; pieces', len(W['pieces']), 'land meshes', len(names), 'in', len(files), 'files',
      sum(os.path.getsize(os.path.join(landdir, f)) for f in os.listdir(landdir) if f.startswith('Land')) // 1024, 'KB; data',
      os.path.getsize(os.path.join(ROOT, 'src', 'shared', 'WorldData.luau')) // 1024, 'KB; pieces',
      os.path.getsize(os.path.join(ROOT, 'src', 'shared', 'WorldPieces.luau')) // 1024, 'KB')

"""Builds WizardMeadow.rbxlx, a Roblox place file you can open straight in Roblox Studio.

It follows default.project.json the way Rojo would: *.server.luau becomes a Script,
*.client.luau a LocalScript, any other .luau a ModuleScript, and folders become Folders.
Usage: python3 build_place.py  (writes WizardMeadow.rbxlx next to this file)
"""
import json, os, itertools
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
ref = itertools.count(1)

def item(cls, name, children=(), source=None):
    props = f'<string name="Name">{escape(name)}</string>'
    if source is not None:
        props += '<ProtectedString name="Source"><![CDATA[' + source.replace(']]>', ']]]]><![CDATA[>') + ']]></ProtectedString>'
    return f'<Item class="{cls}" referent="RBX{next(ref)}"><Properties>{props}</Properties>{"".join(children)}</Item>'

def from_path(name, path):
    full = os.path.join(HERE, path)
    if os.path.isdir(full):
        kids = [from_path(None, os.path.join(path, f)) for f in sorted(os.listdir(full)) if f.endswith('.luau') or os.path.isdir(os.path.join(full, f))]
        return item('Folder', name or os.path.basename(path), kids)
    base = os.path.basename(path)
    src = open(full, encoding='utf-8').read()
    for suffix, cls in (('.server.luau', 'Script'), ('.client.luau', 'LocalScript'), ('.luau', 'ModuleScript')):
        if base.endswith(suffix):
            return item(cls, name or base[:-len(suffix)], source=src)
    raise ValueError(path)

# enum properties Studio cannot set from a script, written into the place instead
ENUMS = {'Technology': {'Legacy': 0, 'Voxel': 1, 'Compatibility': 2, 'ShadowMap': 3, 'Future': 4},
         'StreamingIntegrityMode': {'Default': 0, 'Disabled': 1, 'MinimumRadiusPause': 2, 'PauseOutsideLoadedArea': 3}}

def node(name, spec):
    if '$path' in spec:
        return from_path(name, spec['$path'])
    kids = [node(k, v) for k, v in spec.items() if not k.startswith('$')]
    x = item(spec.get('$className', name), name, kids)
    props = spec.get('$properties', {})
    extra = ''.join(f'<token name="{k}">{ENUMS[k][v]}</token>' for k, v in props.items() if k in ENUMS)
    extra += ''.join(f'<bool name="{k}">{"true" if v else "false"}</bool>' for k, v in props.items() if isinstance(v, bool))
    extra += ''.join(f'<int name="{k}">{v}</int>' for k, v in props.items() if isinstance(v, int) and not isinstance(v, bool))
    return x.replace('</Properties>', extra + '</Properties>', 1)

tree = json.load(open(os.path.join(HERE, 'default.project.json')))['tree']
services = [node(k, v) for k, v in tree.items() if not k.startswith('$')]
xml = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">' + ''.join(services) + '</roblox>'
out = os.path.join(HERE, 'WizardMeadow.rbxlx')
open(out, 'w', encoding='utf-8').write(xml)
print('wrote', out, len(xml), 'bytes')

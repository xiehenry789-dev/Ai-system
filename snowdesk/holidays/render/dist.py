# puts the whole background together: dist/ (web) and lively/ (wallpaper)
import re, os, shutil, sys, json
HERE = os.path.dirname(os.path.abspath(__file__)); D = HERE + '/dist'; os.makedirs(D + '/scenes', exist_ok=True); P = HERE + '/page/'
ids = 'lunar valentine patrick easter eid july4 halloween diwali thanksgiving hanukkah christmas'.split(); only = sys.argv[1:] 
shutil.copy(P + 'shell.html', D + '/index.html')
for f in ('engine.js', 'fireworks.js'): shutil.copy(P + f, D + '/' + f)
for i in ids: open(f'{D}/scenes/{i}.js', 'w').write(open(f'{HERE}/pack/{i}.js').read() + '\n' + open(f'{P}s_{i}.js').read())
s = open(HERE + '/../ny3d/index.html').read(); hint = re.search(r'<div id="hint">(.*?)</div>', s).group(1); js = s[s.index('<script>') + 8:s.rindex('</script>')]; assert js.count("location.hash === '#test'") == 1 and js.count("location.hash !== '#test'") == 1
js = js.replace("location.hash === '#test'", "location.hash.includes('test')").replace("location.hash !== '#test'", "!location.hash.includes('test')").replace("'use strict';", '', 1); assert js.count('ready = true;') == 1; js = js.replace('ready = true;', 'ready = true; window.READY = () => true;'); assert js.count('const plain = () => {') == 1; js = js.replace('const plain = () => {', 'const plain = () => { window.READY = () => true;')
open(D + '/scenes/newyear.js', 'w').write(f"document.getElementById('hint').textContent = {json.dumps(hint)};\n(() => {{\n'use strict';{js}}})();\n")
L = HERE + '/lively'; shutil.rmtree(L, ignore_errors=True); shutil.copytree(D, L); q = open(L + '/index.html').read(); assert q.count('window.WALL = false;') == 1; open(L + '/index.html', 'w').write(q.replace('window.WALL = false;', 'window.WALL = true;'))
print({f: os.path.getsize(f'{D}/scenes/{f}') >> 10 for f in sorted(os.listdir(D + '/scenes'))}, 'KB')

# the zip for Lively, its thumbnail, and one labelled picture of every scene
import os, io, json, shutil, zipfile, sys
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__)); L = H + '/lively'
N = [('newyear', "New Year's"), ('lunar', 'Lunar New Year'), ('valentine', "Valentine's Day"), ('patrick', "St. Patrick's Day"), ('easter', 'Easter'), ('eid', 'Eid'), ('july4', 'Fourth of July'), ('halloween', 'Halloween'), ('diwali', 'Diwali'), ('thanksgiving', 'Thanksgiving'), ('hanukkah', 'Hanukkah'), ('christmas', 'Christmas')]
w, h, g, t = 1120, 630, 26, 58; S = Image.new('RGB', (3 * w + 4 * g, 4 * (h + t) + g), (18, 19, 23)); d = ImageDraw.Draw(S); f = ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf', 34)
for i, (k, n) in enumerate(N): x, y = g + i % 3 * (w + g), g + i // 3 * (h + t); S.paste(Image.open(f'{H}/shot/{k}.jpg').resize((w, h), Image.LANCZOS), (x, y)); d.text((x + 4, y + h + 9), n, font=f, fill=(226, 220, 208))
S.save(H + '/all-holidays.jpg', quality=90, optimize=True, progressive=True)
T = Image.new('RGB', (1280, 720)); 
for i, k in enumerate(('halloween', 'eid', 'christmas', 'july4')): T.paste(Image.open(f'{H}/shot/{k}.jpg').resize((640, 360), Image.LANCZOS), (i % 2 * 640, i // 2 * 360))
T.save(L + '/thumb.jpg', quality=86)
json.dump({"AppVersion": "1.0.0.0", "Title": "Realistic Holidays", "Thumbnail": "thumb.jpg", "Preview": "thumb.jpg", "Desc": "Twelve realistic places, one for each holiday, that you can play with. It follows the date, or pick a holiday from the calendar button at the top right.", "Author": "Realistic Holidays", "License": "", "Contact": "", "Type": 1, "FileName": "index.html", "Arguments": "", "IsAbsolutePath": False}, open(L + '/LivelyInfo.json', 'w'), indent=2)
z = H + '/RealisticHolidays.zip'; os.path.exists(z) and os.remove(z)
with zipfile.ZipFile(z, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as Z:
    for r, _, fs in os.walk(L):
        for q in sorted(fs): Z.write(os.path.join(r, q), os.path.relpath(os.path.join(r, q), L))
Z = zipfile.ZipFile(z); assert Z.testzip() is None; print(os.path.getsize(z) >> 10, 'KB', len(Z.namelist()), 'files'); print(S.size, os.path.getsize(H + '/all-holidays.jpg') >> 10, 'KB')
# --- one zip per holiday, each with only its own place in it
O = H + '/separate'; shutil.rmtree(O, ignore_errors=True); os.makedirs(O)
ABOUT = dict(newyear='A city harbor at night with a live countdown to the new year. Launch fireworks, or click the sign for the last ten seconds.', lunar='A misty lake with a pavilion. Release paper lanterns and light the firecrackers.', valentine='A rainy window with roses and a candle. Draw on the foggy glass.', patrick='Irish hills by the sea. Bring on rain and a rainbow, and look for the four-leaf clover.', easter='A garden table with eggs to paint.', eid='A courtyard with a pool. Light the brass lanterns.', july4='A lake dock at dusk. Draw with a sparkler and launch fireworks.', halloween='Foggy woods and an old house. Your mouse is the flashlight.', diwali='A stone floor full of oil lamps. Light them and pour colored powder.', thanksgiving='A harvest table under the maples. Blow the leaves around.', hanukkah='A menorah by a snowy window. Light the candles and spin the dreidel.', christmas='A snowy cabin. Build snowmen, throw snowballs and look out for Santa.')
base = json.load(open(L + '/LivelyInfo.json')); page = open(L + '/index.html').read(); assert page.count("window.ONLY = '';") == 1
for k, n in N:
    f = {'index.html': page.replace("window.ONLY = '';", f"window.ONLY = '{k}';").replace('<title>Holiday background</title>', f'<title>{n}</title>'), 'LivelyInfo.json': json.dumps({**base, 'Title': n, 'Author': n, 'Desc': ABOUT[k]}, indent=2), f'scenes/{k}.js': open(f'{L}/scenes/{k}.js').read()}
    if k != 'newyear': f['engine.js'] = open(L + '/engine.js').read()
    if k == 'july4': f['fireworks.js'] = open(L + '/fireworks.js').read()
    import re; f['index.html'] = re.sub(r'<meta name="claude:search"[^>]*>\n', '', f['index.html'])
    b = io.BytesIO(); Image.open(f'{H}/shot/{k}.jpg').resize((1280, 720), Image.LANCZOS).save(b, 'JPEG', quality=86); z = f"{O}/{n.replace("'", '').replace('.', '').replace(' ', '-')}.zip"
    with zipfile.ZipFile(z, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as Z: [Z.writestr(q, v) for q, v in f.items()]; Z.writestr('thumb.jpg', b.getvalue())
    print(os.path.basename(z), os.path.getsize(z) >> 10, 'KB')

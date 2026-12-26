# the zip for Lively, its thumbnail, and one labelled picture of every scene
import os, json, shutil, zipfile, sys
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

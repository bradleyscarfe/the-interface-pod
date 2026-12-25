"""Draws the HUD to a picture without the game, to look at sizes and places. The game's own pictures are coloured squares.
Needs Pillow, lua5.1 and Playwright for node. Usage, from the repo's root:
python3 tools/test/preview.py <fight|rest|edit|edit:part> <out.png> [background.jpg]
SET="player.portrait=round hud.light=true" in front changes settings first."""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageFont

scene, out = sys.argv[1], os.path.abspath(sys.argv[2])
tmp = tempfile.mkdtemp()
with open(tmp + "/letters.lua", "w") as file:  # how wide each letter is at size 1, by font
    file.write("return {")
    for path in glob.glob("Media/Fonts/*.ttf"):
        name, font = os.path.basename(path), ImageFont.truetype(path, 100)
        shutil.copy(path, tmp)
        file.write(f'["{name}"]={{' + ",".join(f'["\\{c}"]={font.getlength(chr(c)) / 100:.3f}' for c in range(32, 127)) + "},")
    file.write("}")
for path in glob.glob("Media/*.tga"):
    Image.open(path).save(f"{tmp}/{os.path.basename(path)[:-4]}.png")
if len(sys.argv) > 3:
    shutil.copy(sys.argv[3], tmp + "/back.jpg")
subprocess.run(["lua5.1", "tools/test/preview.lua", tmp + "/page.html", tmp + "/letters.lua", scene], check=True)
script = f"""const {{ chromium }} = require('playwright');
(async () => {{ const browser = await chromium.launch({{ args: ['--allow-file-access-from-files'] }});
const page = await browser.newPage({{ viewport: {{ width: 2134, height: 1200 }}, deviceScaleFactor: 1.5 }});
await page.goto('file://{tmp}/page.html'); await page.waitForTimeout(300); await page.screenshot({{ path: '{out}' }}); await browser.close(); }})();"""
subprocess.run(["node", "-e", script], check=True)

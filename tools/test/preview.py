"""Paints the HUD without the game, to look at: a picture of the whole screen, 3440 x 1440. Needs lua5.1, Pillow and numpy,
and the-pod beside this repo (or THE_POD=<its folder>). Usage, from the repo's root:
    python3 tools/test/preview.py out.png <fight|fight:3|rest|bars|chat|scrolled|edit|edit:part> [left top width height, to cut out a piece]
What there is to see is in scene.lua. In front, SET="player.portrait=false" changes settings and THEME=light the design of
the windows; BACK=<picture> puts one behind the HUD, and ART=<folder> has pictures for the icons (any names), map.png,
player.png and target.png. Without them the game's pictures are coloured squares.

It works as the game does for what the HUD uses: corners that keep their size, pictures cut and leaned by their
coordinates, light that is added, clipped frames and masks."""
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFont

POD = os.getenv("THE_POD") or "../the-pod"
FONTS = POD + "/Media/Fonts/"
ART = os.getenv("ART")
WIDTH, HEIGHT = 3440, 1440


def letters(folder):
    """How wide each letter is at size 1, by font, for the stand-in to measure texts with."""
    with open(folder + "/letters.lua", "w", encoding="utf-8") as file:
        file.write("return {")
        for path in glob.glob(FONTS + "*.ttf"):
            font = ImageFont.truetype(path, 100)
            each = [(f"\\{c}", chr(c)) for c in range(32, 127)] + [(c, c) for c in "…·×"]
            file.write(f'["{os.path.basename(path)}"]={{' + ",".join(f'["{key}"]={font.getlength(c) / 100:.3f}' for key, c in each) + "},")
        file.write("}")


files, sheets = {}, {}


def load(path):
    if path not in files:
        files[path] = np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32) / 255
    return files[path]


ICONS = sorted(p for p in glob.glob(ART + "/*.png") if os.path.basename(p) not in ("map.png", "player.png", "target.png")) if ART else []


def theirs(name):
    """One of the game's own pictures."""
    if name.endswith("UI-RaidTargetingIcons"):
        size = 64
        picture = Image.new("RGBA", (size, size))
        ImageDraw.Draw(picture).polygon([(32, 2), (62, 32), (32, 62), (2, 32)], fill=(240, 240, 240, 255))
        return np.asarray(picture, dtype=np.float32) / 255
    word = name.split("\\")[-1]
    if ART and "Portraits" in name:
        return load(f"{ART}/{word}.png")
    number = int(word) if word.isdigit() else sum(map(ord, word))
    if ICONS:
        return load(ICONS[number % len(ICONS)])
    down = np.linspace(0.75, 0.3, 32, dtype=np.float32)[:, None, None]
    hue = np.array([0.5 + 0.4 * np.sin(number * 1.7 + turn) for turn in (0, 2, 4)], dtype=np.float32)
    return np.concatenate([np.broadcast_to(down * hue, (32, 32, 3)), np.ones((32, 32, 1), np.float32)], 2)


def sample(picture, u, v, tiled):
    """The picture's colours at u, v (0 to 1), smoothly; beyond its edge the edge goes on, or it starts again."""
    high, wide = picture.shape[:2]
    x, y = u * wide - 0.5, v * high - 0.5
    left, top = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - left)[..., None].astype(np.float32), (y - top)[..., None].astype(np.float32)

    def at(yy, xx):
        if tiled:
            return picture[yy % high, xx % wide]
        return picture[np.clip(yy, 0, high - 1), np.clip(xx, 0, wide - 1)]

    # Colours count by how solid they are, so a see-through edge brings no colour with it.
    corners = [(at(top, left), (1 - fx) * (1 - fy)), (at(top, left + 1), fx * (1 - fy)), (at(top + 1, left), (1 - fx) * fy), (at(top + 1, left + 1), fx * fy)]
    alpha = sum(c[..., 3:] * w for c, w in corners)
    colour = sum(c[..., :3] * c[..., 3:] * w for c, w in corners) / np.maximum(alpha, 1e-6)
    return np.concatenate([colour, alpha], 2)


def smaller(picture, across, down):
    """The game keeps smaller copies of a picture and takes the one that fits."""
    high, wide = picture.shape[:2]
    while wide >= across * 2 and high >= down * 2 and wide % 2 == 0 and high % 2 == 0:
        alpha = picture[..., 3:]
        full = np.concatenate([picture[..., :3] * alpha, alpha], 2)
        full = (full[::2, ::2] + full[1::2, ::2] + full[::2, 1::2] + full[1::2, 1::2]) / 4
        picture = np.concatenate([full[..., :3] / np.maximum(full[..., 3:], 1e-6), full[..., 3:]], 2)
        high, wide = picture.shape[:2]
    return picture


def nine(at, size, picture, margin, scale):
    """Coordinates along one side of a picture whose corners keep their size."""
    whole = picture / 1.0
    edge = min(margin * scale, size / 2)
    middle = margin + (at - edge) / max(size - 2 * edge, 1e-6) * (whole - 2 * margin)
    start, end = at / edge * margin, whole - (size - at) / edge * margin
    return np.where(at < edge, start, np.where(at > size - edge, end, middle)) / whole


class Screen:
    def __init__(self, back):
        if back:
            self.pixels = np.asarray(Image.open(back).convert("RGB").resize((WIDTH, HEIGHT)), dtype=np.uint8).copy()
        else:
            self.pixels = np.empty((HEIGHT, WIDTH, 3), np.uint8)
            self.pixels[:] = np.linspace((122, 90, 72), (74, 56, 40), HEIGHT)[:, None]

    def put(self, left, top, layer, item):
        """Lays colours with their alpha on the screen, inside the item's clips."""
        x0, y0, x1, y1 = max(left, 0), max(top, 0), min(left + layer.shape[1], WIDTH), min(top + layer.shape[0], HEIGHT)
        for x, y, w, h in item["clips"]:
            x0, y0, x1, y1 = max(x0, round(x)), max(y0, round(y)), min(x1, round(x + w)), min(y1, round(y + h))
        if x1 <= x0 or y1 <= y0:
            return
        layer = layer[y0 - top:y1 - top, x0 - left:x1 - left]
        under = self.pixels[y0:y1, x0:x1].astype(np.float32) / 255
        alpha = layer[..., 3:] * item["alpha"]
        out = under + layer[..., :3] * alpha if item.get("blend") == "ADD" else under * (1 - alpha) + layer[..., :3] * alpha
        self.pixels[y0:y1, x0:x1] = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)

    def texture(self, item):
        x, y, w, h = item["box"]
        left, top, right, bottom = round(x), round(y), round(x + w), round(y + h)
        wide, high = right - left, bottom - top
        if wide <= 0 or high <= 0:
            return
        lean = item.get("lean") or 0
        corners, lean = (lean, max(map(abs, lean))) if isinstance(lean, list) else (None, lean)
        tint = np.array([*(item.get("tint") or (1, 1, 1)), 1][:4], np.float32)
        plain = "WHITE8X8" in item["picture"] or item.get("file", "").endswith("/White.tga")
        if plain and not lean and not item.get("masks") and not item.get("gradient"):
            self.put(left, top, np.broadcast_to(tint, (high, wide, 4)), item)
            return
        picture = np.ones((8, 8, 4), np.float32) if plain else load(item["file"]) if "file" in item else theirs(item["picture"])
        out = int(np.ceil(abs(lean)))
        across, down = np.meshgrid(np.arange(-out, wide + out) + 0.5, np.arange(high) + 0.5)
        if item.get("slice"):
            u = nine(across, wide, picture.shape[1], item["slice"], item["scale"])
            v = nine(down, high, picture.shape[0], item["slice"], item["scale"])
            layer = sample(picture, u, v, False)
        elif corners:  # each corner moved by itself: the upper and lower left, then the right ones
            s = down / high
            start, end = corners[0] * (1 - s) + corners[1] * s, wide + corners[2] * (1 - s) + corners[3] * s
            layer = sample(picture, across / wide, s, False)
            layer[..., 3] *= np.clip(across - start + 0.5, 0, 1) * np.clip(end - across + 0.5, 0, 1)
        elif item["tiled"]:
            from_ = lean * down / high  # how far the lower corners are moved
            layer = sample(picture, (across - from_) / picture.shape[1], down / picture.shape[0], True)
            inside = np.clip(across - from_ + 0.5, 0, 1) * np.clip(wide + from_ - across + 0.5, 0, 1)
            layer[..., 3] *= inside
        else:
            c = item.get("coord") or [0, 1, 0, 1]
            if len(c) == 4:
                c = [c[0], c[2], c[0], c[3], c[1], c[2], c[1], c[3]]
            s, t = across / wide, down / high
            u = (c[0] * (1 - s) + c[4] * s) * (1 - t) + (c[2] * (1 - s) + c[6] * s) * t
            v = (c[1] * (1 - s) + c[5] * s) * (1 - t) + (c[3] * (1 - s) + c[7] * s) * t
            share = max(abs(c[4] - c[0]), 1e-3), max(abs(c[3] - c[1]), 1e-3)
            layer = sample(smaller(picture, wide / share[0], high / share[1]), u, v, False)
        if item.get("gradient"):
            low, up = (np.array(c, np.float32) for c in item["gradient"])
            layer[..., :3] *= up + (low - up) * (down / high)[..., None]
        if item.get("grey"):
            layer[..., :3] = layer[..., :3].mean(2, keepdims=True)
        for mask in item.get("masks", ()):  # beyond a mask there is nothing, or its edge goes on
            mx, my, mw, mh = mask["box"]
            u, v = (across + left - mx) / mw, (down + top - my) / mh
            shape = sample(smaller(load(mask["file"]), mw, mh), u, v, False)[..., 3]
            layer[..., 3] *= np.where((u < 0) | (u > 1) | (v < 0) | (v > 1), 0, shape) if mask["ends"] else shape
        self.put(left - out, top, layer * tint, item)

    def disc(self, item):
        x, y, w, h = (round(n) for n in item["box"])
        across, down = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
        if ART:
            layer = sample(smaller(load(ART + "/map.png"), w, h), across / w, down / h, False)
        else:
            layer = np.ones((h, w, 4), np.float32) * np.array((0.42, 0.35, 0.24, 1), np.float32)
        layer[..., 3] = np.clip(w / 2 - np.hypot(across - w / 2, down - h / 2) + 0.5, 0, 1)
        self.put(x, y, layer, item)

    def cooldown(self, item):
        x, y, w, h = (round(n) for n in item["box"])
        across, down = np.meshgrid(np.arange(w) + 0.5 - w / 2, np.arange(h) + 0.5 - h / 2)
        turn = np.arctan2(across, -down) / (2 * np.pi) % 1
        layer = np.zeros((h, w, 4), np.float32)
        layer[...] = item["tint"]
        layer[..., 3] *= turn > 1 - item["share"]
        self.put(x, y, layer, item)

    def text(self, item):
        size, tint = item["size"] * item["scale"], item.get("tint") or [1, 1, 1, 1]
        font = ImageFont.truetype(FONTS + item["font"], size)
        x, y, w, h = item["box"]
        step = (item["size"] + item["spacing"]) * item["scale"]
        tall = size + step * (len(item["lines"]) - 1)
        y += 0 if item["top"] else (h - tall) / 2
        room = 6
        line = 1 if item["outline"] else 0
        under = 1 if item.get("shadow") else 0
        base = tuple(round(255 * c) for c in tint[:3])
        for i, words in enumerate(item["lines"]):
            words = re.sub(r"\|H.*?\|h|\|h", "", words)
            bare = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", words)
            wide = font.getlength(bare)
            if item["cut"] and wide > w + 1:
                while bare and font.getlength(bare + "…") > w:
                    bare = bare[:-1]
                words = bare = bare + "…"
                wide = font.getlength(bare)
            at = x + {"LEFT": 0, "CENTER": (w - wide) / 2, "RIGHT": w - wide}[item["justify"]]
            left, top = int(at) - room, int(y + i * step) - room
            canvas = Image.new("RGBA", (int(wide) + 2 * room + 2, int(size * 1.5) + 2 * room), (*((0, 0, 0) if line or under else base), 0))
            draw = ImageDraw.Draw(canvas)
            for dark in ((True, False) if line or under else (False,)):  # the outline or the shadow first
                stroke, by = (line, under) if dark else (0, 0)
                pen, colour = room + at - int(at) + by, base
                for code, piece in re.findall(r"(\|c[0-9a-fA-F]{8}|\|r|)((?:(?!\|c|\|r).)*)", words):
                    colour = base if code == "|r" else tuple(int(code[n:n + 2], 16) for n in (4, 6, 8)) if code else colour
                    if piece:
                        draw.text((pen, room + size * 0.86 + by), piece, font=font, anchor="ls", fill=(0, 0, 0, 255) if dark else colour, stroke_width=stroke)
                        pen += font.getlength(piece)
            layer = np.asarray(canvas, dtype=np.float32) / 255
            self.put(left, top, layer * np.array((1, 1, 1, tint[3] if len(tint) > 3 else 1), np.float32), item)


def main():
    out, scene, cut = sys.argv[1], sys.argv[2], [int(n) for n in sys.argv[3:7]]
    with tempfile.TemporaryDirectory() as folder:
        letters(folder)
        subprocess.run(["lua5.1", "tools/test/draw.lua", folder, scene], check=True)
        items = [json.loads(line) for line in open(folder + "/list.json", encoding="utf-8")]
    screen = Screen(os.getenv("BACK"))
    paint = {"Texture": screen.texture, "Minimap": screen.disc, "Cooldown": screen.cooldown, "FontString": screen.text, "EditBox": screen.text}
    for item in items:
        paint[item["kind"]](item)
    picture = Image.fromarray(screen.pixels)
    if cut:
        picture = picture.crop((cut[0], cut[1], cut[0] + cut[2], cut[1] + cut[3]))
    picture.save(out)


main()

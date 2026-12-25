"""Draws the addon's pictures into Media: white shapes that the addon colours itself.
Needs Pillow and cairosvg. Usage, from the repo's root: python3 tools/make_media.py

The marks (leader, elite, boss, fight, resting, mail) come from tools/art, drawn in the Designer project.
Shapes that are stretched keep a fixed corner, which Core/Look.lua and Core/Style.lua know the size of.
"""
import io
import pathlib

import cairosvg
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
OVER = 8  # shapes are drawn this much larger and shrunk, for smooth edges


def save(name, alpha):
    picture = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    picture.putalpha(alpha)
    picture.save(ROOT / "Media" / f"{name}.tga")


def shape(name, size, *steps):
    """Each step is (what to draw, its box or points, 255 to fill or 0 to cut out, and more for the drawing)."""
    large = Image.new("L", (size * OVER, size * OVER), 0)
    draw = ImageDraw.Draw(large)
    for kind, where, tone, more in steps:
        scaled = [n * OVER for n in where]
        if kind == "round":
            scaled = [scaled[0], scaled[1], scaled[2] - 1, scaled[3] - 1]
            draw.rounded_rectangle(scaled, radius=more["corner"] * OVER, fill=tone, corners=more.get("corners"))
        elif kind == "circle":
            draw.ellipse([scaled[0], scaled[1], scaled[2] - 1, scaled[3] - 1], fill=tone)
        else:
            draw.line(scaled, fill=tone, width=round(more["width"] * OVER), joint="curve")
    save(name, large.resize((size, size), Image.LANCZOS))


def rounded(name, corner, line=None, corners=None, size=64):
    steps = [("round", (0, 0, size, size), 255, {"corner": corner, "corners": corners})]
    if line:
        steps.append(("round", (line, line, size - line, size - line), 0, {"corner": max(0, corner - line), "corners": corners}))
    shape(name, size, *steps)


# Drawn at 0.375 of their size: a corner of 6, and lines of 1 and 2.
rounded("Panel", 16)
rounded("Edge", 16, 1 / 0.375)
rounded("Outline", 16, 2 / 0.375)
rounded("SlotOn", 0, 2 / 0.375)
rounded("Small", 4 / 0.375)
# Drawn at 0.5: a corner of 8 and a line of 1.
rounded("Window", 16)
rounded("WindowEdge", 16, 2)
rounded("Head", 16, corners=(True, True, False, False))
# Round ends.
rounded("Pill", 32)
PILL = ("round", (0, 0, 64, 64), 255, {"corner": 32})
shape("Left", 64, PILL, ("round", (32, 0, 64, 64), 255, {"corner": 0}))
shape("Right", 64, PILL, ("round", (0, 0, 32, 64), 255, {"corner": 0}))
# The map's mask, large as the map can be, and the line around it.
shape("Round", 512, ("circle", (0, 0, 512, 512), 255, {}))
shape("Ring", 512, ("circle", (0, 0, 512, 512), 255, {}), ("circle", (2, 2, 510, 510), 0, {}))
# One dash and one gap.
dash = Image.new("L", (16, 16), 0)
dash.paste(255, (0, 0, 8, 16))
save("Dash", dash)
shape("Close", 32, ("line", (7, 7, 25, 25), 255, {"width": 2.6}), ("line", (25, 7, 7, 25), 255, {"width": 2.6}))
shape("Down", 32, ("line", (8, 12, 16, 20, 24, 12), 255, {"width": 3}))

for art in sorted((ROOT / "tools" / "art").glob("*.svg")):
    png = cairosvg.svg2png(url=str(art), output_width=64, output_height=64)
    save(art.stem.capitalize(), Image.open(io.BytesIO(png)).convert("RGBA").getchannel("A"))

"""Draws the addon's pictures into Media: white shapes that the addon colours itself.
Needs Pillow and cairosvg. Usage, from the repo's root: python3 tools/make_media.py

The marks (leader, elite, boss, fight, resting, mail) and the dragons come from tools/art, drawn in the Designer project;
the map's and nameplates' signs there are from Material Symbols. Shapes that are stretched keep a fixed corner, which
Core/Look.lua and Core/Style.lua know the size of. Light and shadow (Sheen, IconSheen, RingShade ...), the arrow and the dragons
are the only pictures with colours of their own.
"""
import io
import math
import pathlib

import cairosvg
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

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
            draw.rounded_rectangle(scaled, radius=more["corner"] * OVER, fill=tone)
        else:
            draw.ellipse([scaled[0], scaled[1], scaled[2] - 1, scaled[3] - 1], fill=tone)
    save(name, large.resize((size, size), Image.LANCZOS))


def rounded(name, corner, line=None, size=64):
    steps = [("round", (0, 0, size, size), 255, {"corner": corner})]
    if line:
        steps.append(("round", (line, line, size - line, size - line), 0, {"corner": max(0, corner - line)}))
    shape(name, size, *steps)


# Drawn at 0.375 of their size: a corner of 6, and lines of 1 and 2.
rounded("Panel", 16)
rounded("Edge", 16, 1 / 0.375)
rounded("Outline", 16, 2 / 0.375)
rounded("Small", 4 / 0.375)
# Round ends.
rounded("Pill", 32)
# The map's mask, large as the map can be.
shape("Round", 512, ("circle", (0, 0, 512, 512), 255, {}))
# The same for what is small, as the game doesn't smooth a picture that is drawn much smaller.
shape("Disc", 128, ("circle", (0, 0, 128, 128), 255, {}))
shape("Dot", 32, ("circle", (0, 0, 32, 32), 255, {}))
# One dash and one gap.
dash = Image.new("L", (16, 16), 0)
dash.paste(255, (0, 0, 8, 16))
save("Dash", dash)



def shades(name, width, height, tone):
    """A picture of its own colours: tone(across, down), both from 0 to 1, gives a grey (0 to 255) and a strength (0 to 1)."""
    picture = Image.new("RGBA", (width, height))
    for y in range(height):
        for x in range(width):
            grey, strength = tone((x + 0.5) / width, (y + 0.5) / height)
            picture.putpixel((x, y), (grey, grey, grey, round(255 * max(0, min(1, strength)))))
    picture.save(ROOT / "Media" / f"{name}.tga")


def ramp(at, *stops):
    """The value at a place between stops, each (place, value)."""
    for (a, low), (b, high) in zip(stops, stops[1:]):
        if at <= b:
            return low + (high - low) * max(0, at - a) / (b - a)
    return stops[-1][1]


def light_to_dark(light, dark):
    """White at the top, nothing at 45%, black at the bottom."""
    return lambda _, down: (255, light * (1 - down / 0.45)) if down < 0.45 else (0, dark * (down - 0.45) / 0.55)


def polygon(name, width, height, points, corner, over=4, left=False):
    """A shape with round corners, in units of points, stretched over the whole picture. left: also the other way around."""
    (wide, high), points = points
    large = Image.new("L", (width * over, height * over), 0)
    scale_x, scale_y = width * over / wide, height * over / high
    outline = []
    for i, (x, y) in enumerate(points):
        (ax, ay), (bx, by) = points[i - 1], points[(i + 1) % len(points)]
        r = corner
        to_a, to_b = math.hypot(ax - x, ay - y), math.hypot(bx - x, by - y)
        ua, ub = ((ax - x) / to_a, (ay - y) / to_a), ((bx - x) / to_b, (by - y) / to_b)
        half = math.acos(ua[0] * ub[0] + ua[1] * ub[1]) / 2
        far, out = r / math.tan(half), r / math.sin(half)
        middle = ((ua[0] + ub[0]) / 2, (ua[1] + ub[1]) / 2)
        long = math.hypot(*middle)
        cx, cy = x + middle[0] / long * out, y + middle[1] / long * out
        start = math.atan2(y + ua[1] * far - cy, x + ua[0] * far - cx)
        end = math.atan2(y + ub[1] * far - cy, x + ub[0] * far - cx)
        turn = (end - start + math.pi) % (2 * math.pi) - math.pi
        for step in range(17):
            a = start + turn * step / 16
            outline.append(((cx + r * math.cos(a)) * scale_x, (cy + r * math.sin(a)) * scale_y))
    ImageDraw.Draw(large).polygon(outline, fill=255)
    small = large.resize((width, height), Image.LANCZOS)
    save(name, small)
    if left:
        save(name + "Left", ImageOps.mirror(small))


# The bars' light, the same on every bar and picture: white above, black below.
shades("Sheen", 8, 64, light_to_dark(0.22, 0.18))
shades("IconSheen", 8, 64, light_to_dark(0.20, 0.20))
shades("EmptySlot", 8, 64, lambda _, down: (0, 0.45 * (1 - down)))
shades("Press", 64, 64, lambda x, y: (0, 0.4 + 0.6 * max(0, 1 - y / 0.2, 1 - x / 0.1, 1 - (1 - x) / 0.1) ** 2 * 0.8))
# A bar's second colour, stronger towards the end of what is full.
shades("Fade", 64, 8, lambda x, _: (255, (x * 64 - 0.5) / 63))


def spark(name, glow):
    """The light on a bar's end: the glow, a line of 2, and 6 behind it. Its first and last columns are empty, as they are stretched."""
    wide = glow + 8

    def tone(x, _):
        x *= wide
        if x < 1 or x > wide - 1:
            return 255, 0
        return 255, 0.5 * x / glow if x < glow else 1 if x < glow + 2 else 0.35 * (wide - x) / 6

    shades(name, 32, 8, tone)  # the game wants sides of 8, 16, 32 and so on


spark("Spark", 24)
spark("SparkSmall", 16)  # for the pet and the target's target
# Half of a rectangle: below the line from the top right to the bottom left.
large = Image.new("L", (32 * OVER, 32 * OVER), 0)
ImageDraw.Draw(large).polygon([(32 * OVER, 0), (32 * OVER, 32 * OVER), (0, 32 * OVER)], fill=255)
save("Slant", large.resize((32, 32), Image.BOX))

# Slanted ends, leaning 60 degrees. The numbers are what Core/Look.lua calls Look.ends: the end's height and corner.
LEAN = 1 / math.tan(math.radians(60))


def end(name, size, high, corner, left=False):
    """The right end of a bar. left: the same for the left, as a picture of its own."""
    cut = high * LEAN
    wide = cut + 2 * corner
    polygon(name, *size, ((wide, high), [(-50, 0), (wide, 0), (wide - cut, high), (-50, high)]), corner, left=left)


end("BodyEnd", (64, 64), 56, 6)  # behind the player's bars
end("PlateEnd", (32, 32), 16, 4)  # behind a nameplate's bar
# What cuts a bar to its shape: the health bar, and the power bar and a nameplate's bar.
end("ThickMask", (32, 64), 32, 2, True)
end("ThinMask", (16, 16), 12, 2, True)
# The same three for the pet and the target's target.
end("BodyEndSmall", (32, 32), 29, 4)
end("ThickMaskSmall", (16, 16), 14, 2, True)
end("ThinMaskSmall", (8, 8), 6, 2, True)

# Black around round corners of 2 (at 0.375), to lie on something square.
rounded("Corners", 2 / 0.375)
corners = Image.open(ROOT / "Media" / "Corners.tga").getchannel("A")
save("Corners", Image.eval(corners, lambda a: 255 - a))
rounded("SlotLine", 2 / 0.375, 2 / 0.375)
# A glow of 8 around something with square corners; it lies 8 further out on each side and is empty in the middle.
shades("Glow", 64, 64, lambda x, y: (255, 0 if max(abs(x - 0.5), abs(y - 0.5)) < 0.5 - 21 / 64 else max(0, 1 - math.hypot(max(0, 21 - 64 * min(x, 1 - x)), max(0, 21 - 64 * min(y, 1 - y))) / 21) ** 2))
# The same around something with a corner of 6, which lies on its middle. Drawn at half its size.
shades("Halo", 64, 64, lambda x, y: (255, max(0, 1 - max(0, math.hypot(max(0, 28 - 64 * min(x, 1 - x)), max(0, 28 - 64 * min(y, 1 - y))) - 12) / 16) ** 2))
# Between two combo points: 3 wide and 8 high, and leaning.
wide = 3 + 8 * LEAN
large = Image.new("L", (32 * OVER, 32 * OVER), 0)
ImageDraw.Draw(large).polygon([(n * 32 * OVER / wide, m * 32 * OVER) for n, m in ((8 * LEAN, 0), (wide, 0), (3, 1), (0, 1))], fill=255)
save("Gap", large.resize((32, 32), Image.BOX))
corner = Image.new("L", (16 * OVER, 16 * OVER), 0)
ImageDraw.Draw(corner).polygon([(0, 0), (16 * OVER, 0), (16 * OVER, 16 * OVER)], fill=255)
save("Corner", corner.resize((16, 16), Image.BOX))
# The arrow of a slot that opens more spells: white, with a dark rim to stand out from any icon. It points up.
points = [(16, 8), (28, 22), (4, 22)]
arrow, rim = Image.new("L", (32 * OVER, 32 * OVER), 0), Image.new("L", (32 * OVER, 32 * OVER), 0)
ImageDraw.Draw(arrow).polygon([(x * OVER, y * OVER) for x, y in points], fill=255)
ImageDraw.Draw(rim).polygon([(x * OVER, y * OVER) for x, y in points], fill=255, outline=255, width=1)
rim = rim.filter(ImageFilter.MaxFilter(4 * OVER + 1)).filter(ImageFilter.GaussianBlur(OVER))
arrow, rim = arrow.resize((32, 32), Image.BOX), rim.resize((32, 32), Image.BOX)
picture = Image.merge("RGBA", (arrow, arrow, arrow, ImageChops.lighter(arrow, rim)))
picture.save(ROOT / "Media" / "Arrow.tga")


# The ring around a portrait: light at the top, dark at the bottom; and the shadow inside the portrait's edge.
def in_circle(x, y):
    return math.hypot(x - 0.5, y - 0.5) * 2


def ring(x, y):
    grey, strength = (255, ramp(y, (0, 0.18), (0.45, 0))) if y < 0.45 else (0, ramp(y, (0.45, 0), (1, 0.52)))
    return grey, strength * max(0, min(1, (1 - in_circle(x, y)) * 64 + 0.5))


def face(wide):
    """The shadow is so wide, as a share of the portrait's radius."""
    def tone(x, y):
        far = in_circle(x, y)
        return 0, 0 if far > 1 else ramp(far, (0, 0), (1 - wide, 0), (1 - wide / 2, 0.28), (1, 0.8))
    return tone


shades("RingShade", 128, 128, ring)
shades("FaceShade", 128, 128, face(4 / 40))
shades("FaceShadeSmall", 64, 64, face(3 / 22))
shape("PlateRing", 32, ("circle", (0, 0, 32, 32), 255, {}), ("circle", (32 / 12, 32 / 12, 32 - 32 / 12, 32 - 32 / 12), 0, {}))

# A shield's stripes: 2 of white and 3 between, across a bar that leans. The game leans the picture with the bar, so here
# they stand steeper. The picture repeats after 64.
stripes = Image.new("L", (64 * OVER, 64 * OVER), round(255 * 0.15))
draw = ImageDraw.Draw(stripes)
for i in range(-5, 10):
    x = i * 64 / 9
    draw.polygon([(n * OVER, m * OVER) for n, m in ((x, 64), (x + 64 / 9 * 0.4, 64), (x + 64 / 9 * 4.4, 0), (x + 64 / 9 * 4, 0))], fill=round(255 * 0.45))
stripes = stripes.resize((64, 64), Image.LANCZOS)
save("Stripes", stripes)
save("StripesLeft", ImageOps.mirror(stripes))

for art in sorted((ROOT / "tools" / "art").glob("*.svg")):
    dragon = art.stem.startswith("dragon-")
    size = 256 if dragon else 32
    picture = Image.open(io.BytesIO(cairosvg.svg2png(url=str(art), output_width=size, output_height=size))).convert("RGBA")
    if dragon:  # it keeps its colours, and looks from the target's portrait to its bars
        ImageOps.mirror(picture).save(ROOT / "Media" / f"Dragon{art.stem[7:].capitalize()}.tga")
    else:
        save(art.stem.capitalize(), picture.getchannel("A"))

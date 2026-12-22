"""Builds assets/fonts/SanBidet-SemiBold.ttf, the font of the wordmark.

It is Fredoka SemiBold (SIL Open Font License) cut down to Latin, with the dots
of i and j redrawn as water drops.

    pip install fonttools
    python tool/brand/build_font.py path/to/Fredoka[wdth,wght].ttf
"""
import sys

from fontTools import subset
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT = "assets/fonts/SanBidet-SemiBold.ttf"

font = instantiateVariableFont(TTFont(sys.argv[1]), {"wght": 600, "wdth": 100})

options = subset.Options(layout_features=["kern", "mark", "mkmk"], hinting=False)
options.name_IDs = ["*"]
subsetter = subset.Subsetter(options)
subsetter.populate(unicodes=[*range(0x20, 0x7F), *range(0xA0, 0x100)])
subsetter.subset(font)

glyphs, cmap = font.getGlyphSet(), font.getBestCmap()


def contours(name):
    """The outline as a list of contours, each a list of pen commands."""
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    out = []
    for command in pen.value:
        if command[0] == "moveTo":
            out.append([])
        out[-1].append(command)
    return out


def bounds(contour):
    points = [p for _, args in contour for p in args if p]
    xs, ys = zip(*points)
    return min(xs), min(ys), max(xs), max(ys)


def drop(pen, cx, bottom, width):
    r = width / 2
    cy = bottom + r
    k = r * 0.4142
    p = lambda x, y: (round(cx + x), round(cy + y))
    pen.moveTo(p(0, r * 2.15))
    pen.qCurveTo(p(r * 0.2, r * 2.15), p(r, r * 0.75), p(r, 0))
    pen.qCurveTo(p(r, -k), p(k, -r), p(0, -r))
    pen.qCurveTo(p(-k, -r), p(-r, -k), p(-r, 0))
    pen.qCurveTo(p(-r, r * 0.75), p(-r * 0.2, r * 2.15), p(0, r * 2.15))
    pen.closePath()


for char in "ij":
    name = cmap[ord(char)]
    parts = sorted(contours(name), key=lambda c: bounds(c)[1])
    dot = bounds(parts.pop())
    pen = TTGlyphPen(None)
    for contour in parts:
        for op, args in contour:
            getattr(pen, op)(*args)
    drop(pen, (dot[0] + dot[2]) / 2, dot[1] + 14, (dot[2] - dot[0]) * 1.2)
    font["glyf"][name] = pen.glyph()
    advance, _ = font["hmtx"][name]
    font["glyf"][name].recalcBounds(font["glyf"])
    font["hmtx"][name] = (advance, font["glyf"][name].xMin)

for record in list(font["name"].names):
    if record.nameID in (1, 3, 4, 6, 16, 17, 25):
        value = {1: "SanBidet", 3: "SanBidet SemiBold 1.0", 4: "SanBidet SemiBold",
                 6: "SanBidet-SemiBold", 16: "SanBidet", 17: "SemiBold"}.get(record.nameID)
        if value is None:
            font["name"].removeNames(nameID=record.nameID)
        else:
            record.string = value

font.save(OUT)
print(OUT, len(font.getGlyphOrder()), "glyphs")

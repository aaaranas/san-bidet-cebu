"""Builds the fonts in assets/fonts from the Funnel family (SIL Open Font
License, https://github.com/Dicotype/Funnel).

Adds the peso sign, which Funnel lacks, and makes the wordmark font, whose i is
dotted with a water drop.

    pip install fonttools
    python tool/brand/build_font.py FunnelDisplay[wght].ttf FunnelSans[wght].ttf
"""
import sys

from fontTools import subset
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT = "assets/fonts/"
PESO = 0x20B1


def contours(font, name):
    """The outline as a list of contours, each a list of pen commands."""
    glyphs = font.getGlyphSet()
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    out = []
    for command in pen.value:
        if command[0] == "moveTo":
            out.append([])
        out[-1].append(command)
    return out


def bounds(contour):
    xs, ys = zip(*[p for _, args in contour for p in args if p])
    return min(xs), min(ys), max(xs), max(ys)


def replay(pen, parts):
    for contour in parts:
        for op, args in contour:
            getattr(pen, op)(*args)


def drop(pen, cx, bottom, width):
    r = width / 2
    cy = bottom + r
    k = r * 0.4142
    p = lambda x, y: (round(cx + x), round(cy + y))
    pen.moveTo(p(0, r * 2.35))
    pen.qCurveTo(p(r * 0.2, r * 2.35), p(r, r * 0.8), p(r, 0))
    pen.qCurveTo(p(r, -k), p(k, -r), p(0, -r))
    pen.qCurveTo(p(-k, -r), p(-r, -k), p(-r, 0))
    pen.qCurveTo(p(-r, r * 0.8), p(-r * 0.2, r * 2.35), p(0, r * 2.35))
    pen.closePath()


def set_glyph(font, name, pen, advance):
    font["glyf"][name] = pen.glyph()
    font["glyf"][name].recalcBounds(font["glyf"])
    font["hmtx"][name] = (advance, font["glyf"][name].xMin)


def add_peso(font):
    """P with two bars through its bowl."""
    p = font.getBestCmap()[ord("P")]
    parts = contours(font, p)
    x0, _, x1, top = bounds([c for part in parts for c in part])
    thick = round(top * 0.075)
    over = round((x1 - x0) * 0.16)
    pen = TTGlyphPen(None)
    shift = lambda a: tuple((x + over, y) for x, y in a)
    replay(pen, [[(op, shift(args)) for op, args in part] for part in parts])
    for y in (round(top * 0.76), round(top * 0.58)):
        pen.moveTo((x0, y))
        pen.lineTo((x0, y + thick))
        pen.lineTo((x1 + over * 2, y + thick))
        pen.lineTo((x1 + over * 2, y))
        pen.closePath()
    font.setGlyphOrder([*font.getGlyphOrder(), "peso"])
    set_glyph(font, "peso", pen, font["hmtx"][p][0] + over * 2)
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[PESO] = "peso"


def drop_dots(font):
    for char in "ij":
        name = font.getBestCmap()[ord(char)]
        parts = sorted(contours(font, name), key=lambda c: bounds(c)[1])
        dot = bounds(parts.pop())
        pen = TTGlyphPen(None)
        replay(pen, parts)
        drop(pen, (dot[0] + dot[2]) / 2, dot[1] - 6, (dot[2] - dot[0]) * 1.18)
        set_glyph(font, name, pen, font["hmtx"][name][0])


def build(source, family, style, weight, wordmark=False):
    font = instantiateVariableFont(TTFont(source), {"wght": weight})
    options = subset.Options(layout_features=["*"], hinting=False)
    options.name_IDs = ["*"]
    subsetter = subset.Subsetter(options)
    latin = [*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0x2010, 0x2040)]
    subsetter.populate(unicodes=[ord(c) for c in "SanBidetsbCcu j"] if wordmark else latin)
    subsetter.subset(font)
    drop_dots(font) if wordmark else add_peso(font)
    post = family.replace(" ", "") + "-" + style
    names = {1: family, 3: post, 4: f"{family} {style}", 6: post, 16: family, 17: style}
    for record in list(font["name"].names):
        if record.nameID in names:
            record.string = names[record.nameID]
        elif record.nameID == 25:
            font["name"].removeNames(nameID=25)
    font["OS/2"].usWeightClass = weight
    font.save(f"{OUT}{post}.ttf")
    print(post, len(font.getGlyphOrder()), "glyphs")


display, sans = sys.argv[1:3]
build(display, "Funnel Display", "Bold", 700)
build(display, "Funnel Display", "ExtraBold", 800)
build(sans, "Funnel Sans", "Regular", 400)
build(sans, "Funnel Sans", "SemiBold", 600)
build(sans, "Funnel Sans", "Bold", 700)
build(display, "SanBidet", "ExtraBold", 800, wordmark=True)

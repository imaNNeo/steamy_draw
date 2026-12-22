"""Makes the handwriting fonts in assets/fonts from their variable originals.

    pip install fonttools
    python3 tool/make_handwriting_fonts.py Mikhak.ttf PlaypenSansArabic.ttf

Each font is cut down to the characters listed in WritableText. Turkish, Azeri
and Kurdish letters that an original lacks are put together from its own parts.
"""

import re
import sys
from io import BytesIO
from pathlib import Path

from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.reverseContourPen import ReverseContourPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).parent.parent
LIST = ROOT / "lib/editor/engine/writable_text.dart"

FONTS = {
    "mikhak.ttf": dict(wght=250, DSTY=2.8, KSHD=100),
    "playpen-sans-arabic.ttf": dict(wght=100),
}


def writable():
    ranges = re.search(r"_ranges = \[(.*?)\];", LIST.read_text(), re.S)[1]
    return {
        rune
        for first, last in re.findall(r"\(0x(\w+), 0x(\w+)\)", ranges)
        for rune in range(int(first, 16), int(last, 16) + 1)
    }


class LetterMaker:
    """Adds letters to a font of single thin strokes."""

    def __init__(self, font):
        self.font = font
        self.glyphs = font.getGlyphSet()
        self.letters = font.getBestCmap()
        self.stroke = self.box("l")[2] - self.box("l")[0]
        # As far above the letters as this font puts the two dots of ü.
        dots = self.box("¨")
        self.gap = self.box("ü")[3] - (dots[3] - dots[1]) - self.box("u")[3]

    def box(self, letter):
        pen = BoundsPen(self.glyphs)
        self.glyphs[self.letters[ord(letter)]].draw(pen)
        return pen.bounds

    def put(self, letter, base, *drawings, turn=False, height=None):
        """Makes [letter] of [base] and what [drawings] add to it."""
        if ord(letter) in self.letters:
            return
        name = "uni%04X" % ord(letter)
        source = self.letters[ord(base)]
        advance, _ = self.font["hmtx"][source]
        pen = TTGlyphPen(None)
        left, bottom, right, top = self.box(base)
        change = Transform()
        if turn:
            size = height / (top - bottom) if height else 1
            advance = round(advance * size)
            change = Transform(-size, 0, 0, -size, advance, bottom + top * size)
        self.trace(source, change, pen)
        for draw in drawings:
            draw(pen, (left + right) / 2, top)
        glyph = pen.glyph()
        glyph.recalcBounds(self.font["glyf"])
        self.font["glyf"][name] = glyph
        self.font["hmtx"][name] = (advance, glyph.xMin)
        for table in self.font["cmap"].tables:
            if table.isUnicode() and table.format != 14:
                table.cmap[ord(letter)] = name

    def trace(self, source, change, pen):
        recording = DecomposingRecordingPen(self.glyphs)
        self.glyphs[source].draw(recording)
        mirrored = change[0] * change[3] < 0
        out = ReverseContourPen(pen) if mirrored else pen
        recording.replay(TransformPen(out, change))

    def dots(self, pen, middle, top):
        self.accent("¨", pen, middle, top)

    def caron(self, pen, middle, top):
        self.accent("ˆ", pen, middle, top, upside_down=True)

    def accent(self, letter, pen, middle, top, upside_down=False):
        left, bottom, right, up = self.box(letter)
        flip = -1 if upside_down else 1
        change = Transform(
            1, 0, 0, flip,
            middle - (left + right) / 2,
            top + self.gap - (-up if upside_down else bottom),
        )
        self.trace(self.letters[ord(letter)], change, pen)

    def dot(self, pen, middle, top):
        left, bottom, right, _ = self.box(".")
        change = Transform().translate(
            middle - (left + right) / 2, top + self.gap - bottom
        )
        self.trace(self.letters[ord(".")], change, pen)

    def cedilla(self, pen, middle, _):
        left, bottom, right, _ = self.box("¸")
        # Hangs from the letter as it does in ç.
        change = Transform().translate(
            middle - (left + right) / 2, self.box("ç")[1] - bottom
        )
        self.trace(self.letters[ord("¸")], change, pen)

    def breve(self, pen, middle, top):
        """A bowl of one stroke."""
        half = self.stroke * 2.4
        depth = self.stroke * 2.6
        s = self.stroke
        top += self.gap
        at = lambda x, y: (round(middle + x), round(top + y))
        pen.moveTo(at(-half, depth))
        pen.qCurveTo(at(-half + s * 0.5, depth + s * 0.4), at(-half + s, depth))
        pen.qCurveTo(at(-half + s * 1.1, s), at(0, s))
        pen.qCurveTo(at(half - s * 1.1, s), at(half - s, depth))
        pen.qCurveTo(at(half - s * 0.5, depth + s * 0.4), at(half, depth))
        pen.qCurveTo(at(half - s * 0.1, 0), at(0, 0))
        pen.qCurveTo(at(-half + s * 0.1, 0), at(-half, depth))
        pen.closePath()


def make(source, target, axes, runes):
    font = instantiateVariableFont(TTFont(source), axes)
    for table in ("vhea", "vmtx"):  # for writing downwards
        if table in font:
            del font[table]
    make = LetterMaker(font)
    for base, letter in ("sş", "SŞ"):
        make.put(letter, base, make.cedilla)
    for base, letter in ("gğ", "GĞ"):
        make.put(letter, base, make.breve)
    make.put("İ", "I", make.dot)
    make.put("ə", "e", turn=True)
    make.put("Ə", "e", turn=True, height=make.box("O")[3] - make.box("O")[1])
    for base, letter in ("xẍ", "XẌ", "hḧ", "HḦ"):
        make.put(letter, base, make.dots)
    for base, letter in ("rř", "RŘ"):
        make.put(letter, base, make.caron)

    # Written out and read again, so that every table knows the new letters.
    complete = BytesIO()
    font.save(complete)
    font = TTFont(complete)
    missing = runes - set(font.getBestCmap())
    if missing:
        sys.exit(f"{source} lacks {''.join(map(chr, sorted(missing)))}")
    options = Options(layout_features=["*"], hinting=False, notdef_outline=True)
    options.name_IDs = ["*"]
    subsetter = Subsetter(options)
    subsetter.populate(unicodes=runes)
    subsetter.subset(font)
    font.save(target)


if __name__ == "__main__":
    for source, (name, axes) in zip(sys.argv[1:], FONTS.items(), strict=True):
        make(source, ROOT / "assets/fonts" / name, axes, writable())

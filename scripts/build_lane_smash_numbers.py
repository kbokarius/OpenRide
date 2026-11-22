"""Derive equal-width ASCII digits from the bundled OFL Rajdhani face.

Run with Python/fontTools. Shapes are unchanged, centred in a 533-unit advance.
The renamed derivative retains the original copyright and SIL OFL license.
"""
from pathlib import Path
from fontTools.ttLib import TTFont

fonts = Path(__file__).resolve().parents[1] / "games/assets/fonts"
font = TTFont(fonts / "Rajdhani-SemiBold.ttf", recalcTimestamp=False)
cmap = font.getBestCmap()
width = max(font["hmtx"][cmap[ord(c)]][0] for c in "0123456789")
for digit in "0123456789":
    name = cmap[ord(digit)]
    advance, bearing = font["hmtx"][name]
    shift = (width - advance) // 2
    glyph = font["glyf"][name]
    assert not glyph.isComposite()
    glyph.coordinates.translate((shift, 0))
    glyph.recalcBounds(font["glyf"])
    font["hmtx"][name] = (width, bearing + shift)
for record in font["name"].names:
    replacements = {1: "Lane Smash Numbers", 2: "SemiBold", 3: "LaneSmashNumbers-SemiBold-v1",
                    4: "Lane Smash Numbers SemiBold", 6: "LaneSmashNumbers-SemiBold",
                    16: "Lane Smash Numbers", 17: "SemiBold"}
    if record.nameID in replacements:
        record.string = replacements[record.nameID].encode(record.getEncoding())
font.save(fonts / "LaneSmashNumbers-SemiBold.ttf")
print(f"Generated Lane Smash Numbers: all digits advance {width} units")

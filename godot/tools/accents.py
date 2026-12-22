"""Accents de la police du jeu : complète FishoFont.ttf avec tous les caractères du français.

Usage : python3 tools/accents.py assets/font/FishoFont.ttf

FishoFont est dessinée sur une grille : chaque pixel est un carré de 32 unités. Une lettre accentuée est ici
la lettre d'origine, inchangée, avec un accent posé deux pixels au-dessus : l'accent ne touche jamais la lettre
et « é » a la même forme que « e ». Le script peut être relancé, il repart toujours des lettres sans accent.
"""
import sys

from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

UNIT = 32
GAP = 2         # pixels vides entre la lettre et son accent
CAPITAL = 24    # hauteur d'une majuscule accentuée : l'accent doit tenir sous la ligne du dessus

MARKS = {
    "acute": """
......##.
....####.
..#####..
.#####...
.####....
..##.....""",
    "circumflex": """
.....###.....
....#####....
...#######...
.#####.#####.
.####...####.
..##.....##..""",
    "dieresis": """
..##......##..
.####....####.
.####....####.
..##......##..""",
}
MARKS["grave"] = "\n".join(row[::-1] for row in MARKS["acute"].split("\n"))
# Accents des majuscules : une rangée de moins.
FLAT = {
    "acute": """
.....###.
...#####.
.######..
.####....
..##.....""",
    "circumflex": """
.....###.....
...#######...
.#####.#####.
.####...####.
..##.....##..""",
    "dieresis": MARKS["dieresis"],
}
FLAT["grave"] = "\n".join(row[::-1] for row in FLAT["acute"].split("\n"))

CEDILLA = """
...###....
...####...
....#####.
.....####.
.########.
..#####..."""

ACCENTED = {
    "grave": "àèùÀÈÙ", "acute": "éÉ", "circumflex": "âêîôûÂÊÎÔÛ", "dieresis": "äëïöüÿÄËÏÖÜŸ",
}
PLAIN = str.maketrans("àèùÀÈÙéÉâêîôûÂÊÎÔÛäëïöüÿÄËÏÖÜŸçÇ", "aeuAEUeEaeiouAEIOUaeiouyAEIOUYcC")

# Signes absents : (dessin, rangée du bas).
SIGNS = {
    "−": ("""
.############.
##############
##############
.############.""", 11),
    "•": ("""
...####...
.########.
.########.
##########
##########
##########
##########
.########.
.########.
...####...""", 8),
    "→": ("""
..........##......
..........####....
...........####...
.###############..
##################
##################
.###############..
...........####...
..........####....
..........##......""", 8),
    "↑": ("""
........##........
.......####.......
......######......
.....########.....
...############...
..#####.##.#####..
..####.####.####..
...##..####..##...
.......####.......
.......####.......
.......####.......
.......####.......
.......####.......
.......####.......
.......####.......
........##........""", 5),
    "€": ("""
........########..
......############
.....#######.#####
....#####.......#.
...#####..........
...####...........
.############.....
##############....
.############.....
...####...........
.############.....
##############....
.############.....
...####...........
...#####..........
....#####.......#.
.....#######.#####
......############
........########..""", 3),
}


def draw(rows, bottom=0):
    rows = rows.strip("\n").split("\n")
    return {(x, bottom + len(rows) - 1 - y) for y, row in enumerate(rows) for x, c in enumerate(row) if c == "#"}


def move(cells, dx=0, dy=0):
    return {(x + dx, y + dy) for x, y in cells}


def span(values):
    values = list(values)
    return min(values), max(values)


class Font:
    def __init__(self, path):
        self.path, self.tt = path, TTFont(path)
        self.map = self.tt.getBestCmap()

    def cells(self, char):
        """Pixels d'un caractère : un contour carré par pixel."""
        glyph = self.tt["glyf"][self.map[ord(char)]]
        points, ends, _ = glyph.getCoordinates(self.tt["glyf"])
        cells, start = set(), 0
        for end in ends:
            square = points[start:end + 1]
            cells.add((min(p[0] for p in square) // UNIT, min(p[1] for p in square) // UNIT))
            start = end + 1
        return cells

    def advance(self, char):
        return self.tt["hmtx"][self.map[ord(char)]][0] // UNIT

    def put(self, char, cells, advance):
        pen = TTGlyphPen(None)
        for x, y in sorted(cells):
            pen.moveTo((x * UNIT, y * UNIT))
            for dx, dy in ((0, 1), (1, 1), (1, 0)):
                pen.lineTo(((x + dx) * UNIT, (y + dy) * UNIT))
            pen.closePath()
        name = self.map.get(ord(char), "uni%04X" % ord(char))
        if name not in self.tt.getGlyphOrder():
            self.tt.setGlyphOrder(self.tt.getGlyphOrder() + [name])
        self.tt["glyf"][name] = pen.glyph()
        left = min((x for x, _ in cells), default=0) * UNIT
        self.tt["hmtx"][name] = (advance * UNIT, left)
        for table in self.tt["cmap"].tables:
            table.cmap[ord(char)] = name
        self.map[ord(char)] = name


def lower(cells):
    """Majuscule raccourcie : on retire les rangées les plus semblables à leur voisine, le trait garde son épaisseur."""
    cells = set(cells)
    while max(y for _, y in cells) > CAPITAL:
        low, top = span(y for _, y in cells)
        rows = {y: {x for x, r in cells if r == y} for y in range(low, top + 1)}
        cut = min(range(low + 5, top - 4), key=lambda y: (len(rows[y] ^ rows[y + 1]) + len(rows[y] ^ rows[y - 1]), abs(y - (low + top) / 2)))
        cells = {(x, y - (y > cut)) for x, y in cells if y != cut}
    return cells


def accent(font, char, mark):
    base = char.translate(PLAIN)
    letter, advance = font.cells(base), font.advance(base)
    if base == "i":
        letter = {(x, y) for x, y in letter if y < 22}      # sans le point
    if base.isupper():
        letter = lower(letter)
    top = max(y for _, y in letter)
    shape = draw((FLAT if base.isupper() else MARKS)[mark])
    # Centré sur le haut de la lettre, qui penche parfois.
    a, b = span(x for x, y in letter if y > top - 8)
    c, d = span(x for x, _ in shape)
    shape = move(shape, round((a + b - c - d) / 2), top + 1 + GAP)
    letter |= shape
    # Un accent plus large que sa lettre (î, ï) l'écarte de ses voisines.
    left, right = span(x for x, _ in letter)
    shift = max(0, -left)
    font.put(char, move(letter, shift), max(advance, right + 3) + shift)


def cedilla(font, char):
    base = char.translate(PLAIN)
    letter = font.cells(base)
    low, right = min(y for _, y in letter), max(x for x, _ in letter)
    hook = draw(CEDILLA)
    letter |= move(hook, right // 2 - 3, low - 6)
    font.put(char, letter, font.advance(base))


def ligature(font, char, first, second, overlap):
    """« œ » : le bord droit du o et le bord gauche du e sont confondus."""
    o, e = font.cells(first), font.cells(second)
    left = min(x for x, _ in e)
    offset = max(x for x, _ in o) + 1 - overlap - left
    e = move(e, offset)
    o = {(x, y) for x, y in o if x < offset + left + 3}
    font.put(char, o | e, font.advance(second) + offset)


def main(path):
    font = Font(path)
    for mark, chars in ACCENTED.items():
        for char in chars:
            accent(font, char, mark)
    cedilla(font, "ç")
    cedilla(font, "Ç")
    ligature(font, "œ", "o", "e", 5)
    ligature(font, "Œ", "O", "E", 9)
    for char, (rows, bottom) in SIGNS.items():
        cells = move(draw(rows, bottom), 1)
        font.put(char, cells, max(x for x, _ in cells) + 3)
    for char, source in (("←", "→"), ("↓", "↑")):
        cells = font.cells(source)
        (a, b), (c, d) = span(x for x, _ in cells), span(y for _, y in cells)
        font.put(char, {(a + b - x, y) if char == "←" else (x, c + d - y) for x, y in cells}, font.advance(source))
    dot, step = font.cells("."), 7
    font.put("…", dot | move(dot, step) | move(dot, 2 * step), font.advance(".") + 2 * step)
    quote = font.cells("’")
    wide = max(x for x, _ in quote) - min(x for x, _ in quote) + 3
    font.put("”", quote | move(quote, wide), font.advance("’") + wide)
    turned = font.cells("”")
    (a, b), (c, d) = span(x for x, _ in turned), span(y for _, y in turned)
    font.put("“", {(a + b - x, c + d - y) for x, y in turned}, font.advance("”"))
    for char in "\u00a0\u202f":      # espaces insécables
        font.put(char, set(), font.advance(" ") if char == "\u00a0" else font.advance(" ") // 2)
    font.tt["hhea"].numberOfHMetrics = len(font.tt.getGlyphOrder())
    font.tt.save(path)


main(sys.argv[1])

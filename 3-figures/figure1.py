"""Figure 1. Exposure pathways through which housing materials and design influence health.

Material properties (left, grey squares 1-8), house section (centre), design features
(right, purple circles 9-13), and a pathway legend along the bottom.

The house is drawn entirely by this script.

Input:   3-figures/inputs/figure1_pathway_icons.json  pathway icons and colours
Output:  output/figures/figure1.svg
Run:     python3 3-figures/figure1.py
"""
import json, math
from pathlib import Path

INPUTS = Path(__file__).resolve().parent / "inputs"
OUT = Path(__file__).resolve().parents[1] / "output" / "figures" / "figure1.svg"
NS = "http://www.w3.org/2000/svg"
INK, GREY, PIN, PINBG, PINTX = "#1a1a1a", "#5f5f5f", "#534AB7", "#EEEDFE", "#3C3489"

# ---------- pathways: name; (colour, icon body in a 24 x 24 box) ----------
ICON = json.load(open(INPUTS / "figure1_pathway_icons.json"))
ICON["F"] = ["#2A6488", '<g fill="none" stroke="#2A6488" stroke-width="2.3" stroke-linecap="round">'
             + "".join(f'<path d="M3 {y} q2.25 -3.4 4.5 0 t4.5 0 t4.5 0 t4.5 0"/>' for y in (7, 12.5, 18)) + "</g>"]
# bacteria icon for surface contamination: a rod bacterium with pili and a flagellum
_BC = ICON["G"][0]
ICON["G"] = [_BC, f'<g transform="rotate(-35 12 12)">'
             f'<path d="M3.4 12 q-1.1 -2.2 -2.2 0 t-2.2 0" fill="none" stroke="{_BC}" stroke-width="1.6" stroke-linecap="round"/>'
             f'<path d="M8 8.6 l-0.5 -2.1 M12.5 8.6 l0 -2.2 M17 8.6 l0.5 -2.1 M8 15.4 l-0.5 2.1 M12.5 15.4 l0 2.2 M17 15.4 l0.5 2.1" '
             f'stroke="{_BC}" stroke-width="1.6" stroke-linecap="round"/>'
             f'<rect x="3.4" y="7.8" width="18.4" height="8.4" rx="4.2" fill="{_BC}"/>'
             f'<circle cx="9" cy="12.6" r="1.1" fill="white"/><circle cx="13.6" cy="11.2" r="1.1" fill="white"/>'
             f'<circle cx="17.2" cy="12.8" r="1.1" fill="white"/></g>']
NAME = {"V": "Vector contact", "T": "Thermal exposure", "I": "Indoor air", "F": "Water and flooding",
        "G": "Pathogen contamination of surfaces", "X": "Material toxicants", "J": "Injury"}
LEGEND = ["V", "T", "I", "F", "G", "X", "J"]

# ---------- content ----------
DESIGN = [      # (number, category, [(feature, pathways)]), top to bottom
    (9, "Orientation and configuration", [("Orientation, courtyards", "T")]),
    (10, "Building systems", [("Chimneys, ventilation hoods", "VI"), ("Fans", "VTJ"),
                             ("Air conditioning", "TI"), ("Evaporative coolers", "VT")]),
    (11, "Envelope", [("Insulation", "TI"), ("Shading structures", "T"), ("Airtightness", "I")]),
    (12, "Openings", [("Eaves, windows, doors", "VTI")]),
    (13, "Foundation and elevation", [("Elevation", "VIF")]),
]
MATERIALS = [   # (number, name lines, example lines, pathways), top to bottom
    (1, ["Solar reflectance"], ["White or reflective roof coating"], "T"),
    (2, ["Flammability"], ["Thatch, wood, plastic sheeting"], "J"),
    (3, ["Structural instability"], ["Unreinforced brick, adobe,", "rubble masonry"], "J"),
    (4, ["Thermal mass"], ["Adobe, concrete, brick"], "T"),
    (5, ["Thermal conductivity"], ["Corrugated iron sheets"], "T"),
    (6, ["Hazardous constituents", "and emissions"], ["Lead paint, asbestos cement"], "X"),
    (7, ["Moisture retention"], ["Wood, earthen walls"], "I"),
    (8, ["Porosity and cracks"], ["Earthen walls and floors"], "VG"),
]

# ---------- helpers ----------
def text(x, y, s, size=20, weight=400, fill="#000", anchor="start"):
    return (f'<text x="{x:g}" y="{y:g}" font-size="{size}" font-weight="{weight}" fill="{fill}" '
            f'text-anchor="{anchor}">{s}</text>')

IS, IP = 30, 37          # icon size, pitch
def icon(k, x, y):
    return f'<g transform="translate({x:g} {y:g}) scale({IS/24:g})">{ICON[k][1]}</g>'

def icons_right(keys, xr, y):
    w = IS + (len(keys) - 1) * IP
    return "".join(icon(k, xr - w + i * IP, y) for i, k in enumerate(keys))

MS, MBG, MTX = "#6B6660", "#F1EFEB", "#3F3B36"      # material badge: stroke, fill, number
def badge(n, x, y, r=15, size=18):
    if n >= 9:
        shape, tx = f'<circle cx="{x:g}" cy="{y:g}" r="{r}" fill="{PINBG}" stroke="{PIN}" stroke-width="1.4"/>', PINTX
    else:
        a = r * 0.93
        shape, tx = (f'<rect x="{x-a:g}" y="{y-a:g}" width="{2*a:g}" height="{2*a:g}" rx="5" fill="{MBG}" '
                     f'stroke="{MS}" stroke-width="1.4"/>'), MTX
    return shape + text(x, y + size * 0.36, n, size, 700, tx, "middle")

def pin(n, x, y, tx, ty):
    c = PIN if n >= 9 else MS
    return (f'<line x1="{x}" y1="{y}" x2="{tx}" y2="{ty}" stroke="{c}" stroke-width="1.4"/>'
            f'<circle cx="{tx}" cy="{ty}" r="3.4" fill="{c}"/>' + badge(n, x, y, 16.5, 20))

def corrugated(x1, y1, x2, y2, amp=2.2, wl=9):
    L = math.hypot(x2 - x1, y2 - y1); ux, uy = (x2 - x1) / L, (y2 - y1) / L
    pts = []
    for i in range(int(L) + 1):
        a = amp * math.sin(2 * math.pi * i / wl)
        pts.append(f"{x1+ux*i-uy*a:.1f},{y1+uy*i+ux*a:.1f}")
    return f'<polyline points="{" ".join(pts)}" fill="none" stroke="#6E6E6E" stroke-width="2.8" stroke-linejoin="round"/>'

# ---------- drawing ----------
# Textures: small tiles of irregular dots and marks, listed as numbers so that the figure is reproducible
def rows(s):
    return [r.split(",") for r in s.split()]

DIRT_COLOURS = ["#7A5A36", "#8C6A43", "#A88A60", "#E6D5B8"]
# x, y, radius, colour index
DIRT_DOTS = rows("""
    27.1,33.6,1.0,3 30.5,35.2,0.6,3 37.8,47.6,0.5,3 18.2,5.4,0.5,3 57.9,39.2,1.3,0 37.4,49.9,0.5,1
    2.1,52.8,1.3,1 46.7,19.6,1.3,0 31.1,38.4,1.0,1 39.7,27.4,0.8,3 59.9,59.7,0.5,2 18.9,13.8,0.8,1
    4.2,46.0,1.0,1 50.8,23.2,0.5,1 12.8,55.6,0.5,3 22.5,42.5,1.0,1 34.0,11.9,0.8,2 5.2,20.0,1.0,1
    8.1,42.4,0.5,1 27.9,29.2,1.3,0 26.8,11.4,0.6,3 38.6,7.0,1.0,0 0.0,51.9,1.3,2 59.9,1.2,0.6,3
    59.8,36.1,1.3,1 2.5,8.8,1.0,2 0.6,36.6,0.8,3 4.4,5.4,1.3,0 0.9,22.1,1.3,3 7.6,35.2,1.3,0 52.0,11.0,0.6,2
    54.5,49.1,0.6,0 9.5,37.7,1.3,0 41.2,23.3,1.0,1 25.3,6.2,0.5,2 14.3,42.3,0.8,3 49.4,35.8,0.8,0
    55.8,58.6,0.6,0 28.8,39.2,1.3,1 16.8,55.0,0.6,1 4.1,24.7,0.6,1 2.8,16.9,1.3,0 5.5,8.3,1.0,2
    39.4,41.5,1.3,0 35.4,55.4,1.0,2 42.1,57.8,0.5,1 28.9,43.8,0.8,0 60.0,4.5,1.3,2 44.2,54.0,0.6,2
    21.1,41.1,0.5,3 56.7,1.8,1.0,1 37.5,22.9,1.3,1 36.5,4.8,0.5,2 52.8,43.7,1.0,3 26.4,50.3,0.5,1
    18.6,5.3,0.5,0 57.4,6.8,1.3,3 15.3,0.7,0.8,0 40.7,12.2,0.6,2 39.6,26.5,0.6,2 24.3,15.0,1.0,0
    52.8,23.1,1.3,2 12.6,8.1,0.8,1 42.7,57.0,0.8,0 6.8,28.3,0.6,3 23.0,31.2,0.8,3 19.2,49.7,0.8,1
    40.7,16.9,0.8,2 39.0,33.8,0.6,3 27.3,1.5,0.8,0
""")
# x, y, x radius, y radius
DIRT_STONES = rows("""
    44.5,45.4,3.5,2.4 10.0,9.7,2.8,2.0 37.3,23.2,2.1,1.5 14.3,46.8,2.4,1.7 41.1,43.3,2.8,2.0
    5.9,15.8,3.2,2.2
""")
DIRT_MARKS = rows("30.2,56.8 28.0,59.8 8.9,50.9 39.2,13.4 23.0,53.6 21.7,27.0 11.0,53.2 0.4,33.0")
# x, y, radius
CONCRETE_DOTS = rows("""
    4.0,16.6,0.6 6.8,20.2,0.45 19.4,12.3,0.6 12.7,18.9,0.35 8.9,14.0,0.35 3.5,18.0,0.35 16.7,10.5,0.6
    18.5,9.8,0.45 0.8,7.9,0.45 16.7,15.6,0.45 0.6,17.8,0.35 3.0,22.3,0.45 3.9,17.5,0.45 11.6,4.5,0.35
    11.3,19.7,0.35 18.7,5.0,0.6 18.1,18.3,0.6 23.7,1.7,0.6 11.4,19.8,0.35 8.2,3.5,0.6 9.8,8.8,0.45
    12.0,7.6,0.45 9.3,0.6,0.35 3.8,17.2,0.45 0.1,1.7,0.6 18.0,5.3,0.6 7.6,23.5,0.35 4.3,4.1,0.45
    20.0,8.0,0.6 22.3,5.9,0.35 1.6,19.5,0.45 9.0,16.4,0.6 12.5,15.8,0.35 9.8,23.7,0.6 14.2,21.2,0.45
    12.1,16.0,0.35 3.9,1.7,0.45 18.6,11.6,0.45 1.3,6.2,0.45 0.8,6.0,0.45
""")
CONCRETE_CHIPS = ["6.0,7.8 4.5,11.3 2.2,8.2", "16.4,13.8 14.6,10.5 18.3,10.6", "14.0,16.4 11.4,17.3 11.9,14.6",
                  "19.5,16.0 18.5,19.1 16.3,16.8", "11.6,12.1 11.3,15.0 9.0,13.3"]

def tile(name, size, body):
    return f'<pattern id="{name}" width="{size}" height="{size}" patternUnits="userSpaceOnUse">{body}</pattern>'

defs = (
    tile("mesh", 4, '<path d="M0 0 L4 4 M4 0 L0 4" stroke="#6b6b6b" stroke-width="0.5"/>')
    + tile("dirt", 60,
           "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{DIRT_COLOURS[int(c)]}"/>' for x, y, r, c in DIRT_DOTS)
           + "".join(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="#E2D2B4" stroke="#7A5A36" stroke-width="0.5"/>'
                     for x, y, rx, ry in DIRT_STONES)
           + "".join(f'<path d="M{x} {y} q3 -1 6 0" fill="none" stroke="#8C6A43" stroke-width="0.5"/>' for x, y in DIRT_MARKS))
    + tile("conc", 24,
           "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#555"/>' for x, y, r in CONCRETE_DOTS)
           + "".join(f'<polygon points="{p}" fill="none" stroke="#555" stroke-width="0.45"/>' for p in CONCRETE_CHIPS)))

def rect(x, y, w, h, fill, stroke=None, sw=1):
    line = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
    return f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" fill="{fill}"{line}/>'

def line(x1, y1, x2, y2, sw):
    return f'<line x1="{x1:g}" y1="{y1:g}" x2="{x2:g}" y2="{y2:g}" stroke="{INK}" stroke-width="{sw}"/>'

# earthen plinth: sloping sides and an uneven floor surface (one height every 10 units from x = 436).
# The left edge is moved out by SHIFT so that the veranda stands on the plinth.
SHIFT = 134
FLOOR_Y = [float(v) for v in """
    748.0 746.5 748.2 748.4 749.3 748.1 748.4 749.6 749.5 748.8 749.5 748.7 749.4 747.6 747.6 748.7 747.2
    746.7 747.7 747.2 746.0 746.9 747.3 746.4 747.7 746.8 747.6 747.4 747.9 749.9 748.8 750.2 749.1 749.4
    749.8 749.2 747.7 748.4 748.2 746.9 746.4 747.9 746.9 746.1 746.7 746.3 747.7 747.3 746.7 748.6 747.3
    748.0 747.7 749.5 748.3 749.3 748.3 748.0
""".split()]
FLOOR = [(436 + 10 * i, y) for i, y in enumerate(FLOOR_Y[:-1])] + [(1004, FLOOR_Y[-1])]
SLOPE_L = [(400, 800), (403.2, 793.5), (409.2, 787.0), (412.8, 780.5), (418.5, 774.0), (423.1, 767.5), (424.8, 761.0), (429.1, 754.5)]
SLOPE_R = [(1010.2, 754.5), (1011.8, 761.0), (1016.2, 767.5), (1024.5, 774.0), (1026.4, 780.5), (1032.7, 787.0), (1035.4, 793.5), (1040, 800)]
def points(ps):
    return " ".join(f"{x:g},{y:g}" for x, y in ps)
_edge = points([(x - SHIFT, y) for x, y in SLOPE_L + FLOOR[:1]] + FLOOR[1:] + SLOPE_R)
plinth = (f'<polygon points="{_edge}" fill="#CDB38C" stroke="{INK}" stroke-width="1.4" stroke-linejoin="round"/>'
          f'<polygon points="{_edge}" fill="url(#dirt)"/>')
floor = (f'<path d="M{436-SHIFT} 748 L446 746.5" stroke="#5C4429" stroke-width="2"/>'
         f'<polyline points="{points(FLOOR)}" fill="none" stroke="#5C4429" stroke-width="2" stroke-linejoin="round"/>'
         '<g transform="translate(-97 0)">'          # crack in the earthen floor
         '<path d="M906 746.8 L910 754 L908 760 L912 767 L913 774 L914 766 L916 759 L915 753 L918 746.2Z" '
         'fill="#3B2A18" stroke="#3B2A18" stroke-width="0.6" stroke-linejoin="round"/>'
         '<path d="M909 759 L903 764 L900 769 M915 763 L920 768" fill="none" stroke="#3B2A18" stroke-width="0.9" '
         'stroke-linecap="round"/></g>')

def concrete(shape):    # opaque base, then concrete texture and outline; shape is an element with a %s for its style
    return shape % 'fill="#DADADA"' + shape % f'fill="url(#conc)" stroke="{INK}" stroke-width="1.3"'

def footing(x, w, depth, foot, h):
    return concrete(f'<path d="M{x} 748 h{w} v{depth} h{foot} v{h} h-{w+2*foot} v-{h} h{foot}Z" %s/>')

def ring_beam(x, w):
    return concrete(f'<rect x="{x}" y="468" width="{w}" height="12" %s/>')

def wall(x, w, top, bottom, hollow=True):
    """Block wall in section: a joint every 10 units above the floor (y = 748), with a cavity in each block."""
    o = [rect(x, top, w, bottom - top, "#D4D4D4")]
    ys = [bottom] + [y for y in range(738, 400, -10) if top < y < bottom] + [top]
    for lo, hi in zip(ys, ys[1:]):
        h = lo - hi
        if hollow and h > 4:
            o.append(rect(x + 3.5, hi + h / 4, w - 7, h / 2, "#fff", "#6a6a6a", 0.5))
        if hi > top:
            o.append(line(x, hi, x + w, hi, 0.7))
    return "".join(o) + rect(x, top, w, bottom - top, "none", INK, 1.3)

def outer_wall(x):      # wall above and below a screened window
    return (wall(x, 16, 480, 560) + wall(x, 16, 655, 748)
            + rect(x, 560, 16, 95, "url(#mesh)", INK, 1) + line(x + 8, 560, x + 8, 655, 1))

walls = (
    f'<polygon points="486,748 486,444.9 718,342 950,444.9 950,748" fill="#fff"/>'       # interior
    + outer_wall(470) + outer_wall(950)
    + ring_beam(466, 24) + ring_beam(946, 24)
    + "".join(rect(x, 452.4, 16, 15.6, "url(#mesh)", INK, 0.8) for x in (470, 950))      # screened eaves
    + line(966, 554, 1010, 572, 4)                                                       # window shade
    + wall(708, 8, 480, 748, hollow=False) + ring_beam(704, 16))                         # partition

def insulation():
    s = ""
    for x0, x1 in ((486, 718), (718, 950)):
        yr = lambda x: 340 + abs(x - 718) * 0.4465
        a, b = 5, 18
        s += (f'<polygon points="{x0},{yr(x0)+a:.1f} {x1},{yr(x1)+a:.1f} {x1},{yr(x1)+b:.1f} {x0},{yr(x0)+b:.1f}" '
              f'fill="#FBE9B0" stroke="#8a7433" stroke-width="0.9"/>')
        pts, x, up = [], x0 + 2, True
        while x < x1 - 1:
            pts.append(f"{x:.1f},{yr(x)+(a+2 if up else b-2):.1f}"); up = not up; x += 4.5
        s += f'<polyline points="{" ".join(pts)}" fill="none" stroke="#B5963C" stroke-width="0.9" stroke-linejoin="round"/>'
    return s

veranda = (
    # shallow footing inside the plinth: opaque base + concrete texture, as for the house walls
    f'<path d="M301 748 h8 v28 h6 v8 h-20 v-8 h6Z" fill="#DADADA"/>'
    f'<path d="M301 748 h8 v28 h6 v8 h-20 v-8 h6Z" fill="url(#conc)" stroke="{INK}" stroke-width="1.3"/>'
    f'<rect x="301" y="593" width="8" height="155" fill="#fff" stroke="{INK}" stroke-width="1.4"/>'
    f'<rect x="296" y="586" width="18" height="8" fill="#fff" stroke="{INK}" stroke-width="1.3"/>'
    + corrugated(276, 590, 470, 521))

# Ceiling fan: drawn from a photograph taken by the authors (light fitting omitted).
# Dome mount, thin rod, cylindrical motor, narrow collar, four square-ended blades that widen outwards.
def blade(p):
    return f'<polygon points="{p}" fill="#fff" stroke="{INK}" stroke-width="1.1" stroke-linejoin="round"/>'
fan = (
    f'<path d="M787 388.8 L805 396.8 Q805 403 799 403 H793 Q787 400 787 388.8Z" fill="#E4E6E8" stroke="{INK}" stroke-width="1.1" stroke-linejoin="round"/>'
    f'<rect x="794.5" y="403" width="3" height="27" fill="#fff" stroke="{INK}" stroke-width="1"/>'
    + blade("789,453 717,458 725,462.5 789,457") + blade("797,456 829,467 816,470.5 791,457")
    + f'<rect x="785.5" y="430" width="21" height="20" rx="1.5" fill="#E4E6E8" stroke="{INK}" stroke-width="1.2"/>'
      f'<rect x="787.5" y="450" width="17" height="7.5" rx="1" fill="#E4E6E8" stroke="{INK}" stroke-width="1.1"/>'
    + blade("802,451.5 876,443 878,452 803,456.5") + blade("797,452.5 752,433 737,435.5 789,455.5"))

# Cookstove: adapted (mirrored, simplified, pots and flame added) from "Traditional village firewood stove
# AP India" by Shashi Bellamkonda, https://www.flickr.com/photos/drbeachvacation/1021838894, CC BY 2.0.
MUD = "#DCC4A4"
def pot(cx, y):         # plain open cooking pot standing in a pot hole at height y
    return (f'<ellipse cx="{cx}" cy="{y}" rx="16" ry="2.6" fill="#4a3b2e"/>'
            f'<path d="M{cx-17} {y-19} C{cx-19} {y-6} {cx-12} {y+1} {cx} {y+1} S{cx+19} {y-6} {cx+17} {y-19}Z" fill="#D3D6D9" stroke="{INK}" stroke-width="1.2"/>'
            f'<rect x="{cx-19}" y="{y-22}" width="38" height="3.6" rx="1.6" fill="#D3D6D9" stroke="{INK}" stroke-width="1.1"/>'
            f'<path d="M{cx-5} {y-28} q-7 -9 0 -18 q7 -9 0 -18 M{cx+6} {y-28} q-7 -9 0 -18 q7 -9 0 -18" fill="none" stroke="#a3a3a3" stroke-width="1.4" stroke-linecap="round"/>')
stove = (
    f'<path d="M557 748 C556 736 557 724 560 718 Q563 711 572 711 H615 Q622 711 625 705 Q628 699 636 699 H696 Q703 699 703 706 V748Z" '
    f'fill="{MUD}" stroke="{INK}" stroke-width="1.5" stroke-linejoin="round"/>'
    '<path d="M626 712 q4 14 1 28 M650 718 q12 3 26 0 M662 736 q10 2 22 -1" fill="none" stroke="#A98B66" stroke-width="0.8"/>'
    f'<path d="M575 748 V736 C575 724 580 720 588 720 S601 724 601 736 V748Z" fill="#2e2a26" stroke="{INK}" stroke-width="1.2"/>'
    '<path d="M582 746 q-1 -9 5 -15 q0 6 3 7 q3 -3 2 -8 q6 7 3 16Z" fill="#F08A3C"/><path d="M586 746 q0 -4 3 -7 q2 3 2 7Z" fill="#FCD27B"/>'
    '<path d="M575 748 q3 -4 8 -3 q6 -2 11 0 q5 0 7 3Z" fill="#C9C7C3"/>'
    f'<path d="M532 741.5 L584 743 V747.5 L532 747.5Z" fill="#C9A77C" stroke="{INK}" stroke-width="1" stroke-linejoin="round"/>'
    f'<ellipse cx="532" cy="744.5" rx="1.8" ry="3" fill="#E6CFA6" stroke="{INK}" stroke-width="0.9"/>'
    + pot(590, 711) + pot(652, 699))
collar = f'<path d="M684 700 L686 692 H702 L704 700Z" fill="{MUD}" stroke="{INK}" stroke-width="1.2" stroke-linejoin="round"/>'

# Bed: wooden frame with headboard, mattress, pillow and a draped blanket
WOOD, BLANKET = "#E6CFA6", "#A9C3DC"
bed = (
    f'<rect x="762" y="686" width="6" height="62" fill="{WOOD}" stroke="{INK}" stroke-width="1.2"/>'
    f'<rect x="904" y="654" width="7" height="94" rx="1.5" fill="{WOOD}" stroke="{INK}" stroke-width="1.2"/>'
    f'<rect x="768" y="699" width="136" height="8" fill="{WOOD}" stroke="{INK}" stroke-width="1.2"/>'
    f'<rect x="766" y="685" width="138" height="14" rx="4" fill="#fff" stroke="{INK}" stroke-width="1.3"/>'
    f'<path d="M869 685 C864 680 866 672 873 673 Q885 670 897 673 C904 672 905 680 901 685 Q885 687 869 685Z" '
    f'fill="#fff" stroke="{INK}" stroke-width="1.2" stroke-linejoin="round"/>'
    f'<path d="M761 688 Q761 681 769 681 Q812 678 856 681 Q861 682 861 687 V717 q-6 3 -12 0 t-12 0 t-12 0 t-12 0 t-12 0 t-12 0 t-12 0 t-12 0 q-2 1 -4 0Z" '
    f'fill="{BLANKET}" stroke="{INK}" stroke-width="1.2" stroke-linejoin="round"/>'
    f'<path d="M848 680.6 V717.5" stroke="{INK}" stroke-width="0.9"/>'
    '<path d="M782 692 q-2 11 0 22 M804 690 q2 12 0 24 M827 692 q-2 11 0 22" fill="none" stroke="#6F8FAE" stroke-width="1" stroke-linecap="round"/>')

north = (text(330, 196, "N", 20, 700, INK, "middle")
         + f'<circle cx="330" cy="224" r="21" fill="#fff" stroke="{INK}" stroke-width="1.6"/>'
           f'<path d="M330 208 L337 238 L330 231 L323 238Z" fill="{INK}"/>')

roof = (corrugated(372, 494.45, 718, 341, -2.4, 8.5) + corrugated(718, 340, 1064, 494.48, -2.4, 8.5)
        + '<path d="M702 344 L718 332 L734 344" fill="none" stroke="#6E6E6E" stroke-width="2.4"/>')
purlins = "".join(rect(x, y, 10, 10, "#E6CFA6", INK, 1.2) for x, y in (
    (495, 441.7), (549, 417.7), (603, 393.8), (657, 369.8), (765, 368.1), (819, 392), (873, 416), (927, 439.9)))
chimney = (
    rect(689, 292, 10, 402, "#fff", INK, 1.4) + collar
    + f'<path d="M681 292 h26 l-6 -10 h-14Z" fill="#fff" stroke="{INK}" stroke-width="1.4"/>'
      '<g fill="none" stroke="#9a9a9a" stroke-width="1.6" stroke-linecap="round">'
      '<path d="M692 276 q-12 -16 2 -30 q14 -14 2 -32"/><path d="M702 270 q-10 -18 6 -32 q14 -12 6 -30"/></g>')

# back to front
d = [
    '<rect x="30" y="800" width="1210" height="210" fill="#e4e4e4"/>',                   # soil
    plinth, footing(470, 16, 88, 14, 14), footing(950, 16, 88, 14, 14), footing(708, 8, 24, 6, 8), floor,
    walls, veranda,
    '<rect x="716.6" y="480" width="4" height="267" fill="#9FC1BC" stroke="#4f6f6b" stroke-width="0.6"/>',   # painted face
    roof, insulation(), purlins, stove, chimney, bed, fan, north,
    f'<path d="M30 800 H{400-SHIFT} M1040 800 H1240" stroke="{INK}" stroke-width="2.6"/>',                 # ground line
]

pins = [
    pin(1, 606, 304, 634, 376), pin(2, 500, 356, 552, 421), pin(3, 532, 524, 480, 524),
    pin(4, 1036, 702, 959, 702), pin(5, 1040, 412, 1020, 473), pin(6, 768, 610, 719, 610),
    pin(7, 910, 514, 931, 446), pin(8, 800, 838, 813, 757),
    pin(9, 392, 224, 351, 224),
    pin(10, 752, 252, 701, 286), pin(10, 800, 512, 796, 454),
    pin(11, 892, 338, 856, 413), pin(11, 316, 522, 332, 570),
    pin(12, 416, 607, 477, 607),
    pin(13, 1046, 838, 1022, 782), pin(13, 1046, 838, 959, 822),
]

# ---------- page ----------
M, LW, RW, G = 24, 372, 384, 28          # margin, left/right column widths, gutter
S = 0.82
X0, DW, Y1 = 262, 818, 868               # crop: left, width, bottom (drawing units)
FX, FY = M + LW + G, 24
FW = round(DW * S)
W = round(FX + FW + G + RW + M)
HEAD, NM, IT = 24, 21, 20              # font sizes
TOP = FY + 36                            # first item below the column titles

FH = 575                                 # height of the house panel and both lists

def column_design(x, y0, gap):
    o, y = [], y0
    for n, title, rows in DESIGN:
        o.append(badge(n, x + 15, y + 15)); o.append(text(x + 40, y + 22, title, NM, 700)); y += 30
        for name, keys in rows:
            o.append(icons_right(keys, x + RW, y + 1)); o.append(text(x + 40, y + 21, name, IT)); y += 34
        y += gap
    return o, y - gap

def column_materials(x, y0, gap):
    o, y = [], y0
    for n, names, examples, keys in MATERIALS:
        o.append(badge(n, x + 15, y + 15))
        for j, l in enumerate(names):
            o.append(text(x + 40, y + 22 + 24 * j, l, NM, 700))
        y += 26 + 24 * (len(names) - 1)
        o.append(icons_right(keys, x + LW, y - 1))
        for j, l in enumerate(examples):
            o.append(text(x + 40, y + 20 + 24 * j, l, IT))
        y += 26 + 24 * (len(examples) - 1) + gap
    return o, y - gap

def spread(col, x, n):
    _, y = col(x, TOP, 0)
    return col(x, TOP, (TOP + FH - y) / (n - 1))[0]

left, right = spread(column_materials, M, len(MATERIALS)), spread(column_design, FX + FW + G, len(DESIGN))
yr = TOP + FH
Y0 = Y1 - FH / S

o = [f'<rect width="{W:g}" height="@H@" fill="#fff"/>',
     f'<clipPath id="crop"><rect x="{X0}" y="{Y0:g}" width="{DW}" height="{FH/S:g}"/></clipPath>',
     f'<g transform="translate({FX-X0*S:g} {TOP-Y0*S:g}) scale({S})"><g clip-path="url(#crop)">', *d, "</g>", *pins, "</g>",
     f'<rect x="{FX}" y="{TOP}" width="{FW:g}" height="{FH:g}" fill="none" stroke="{INK}" stroke-width="1.2"/>',
     text(M, FY + 18, "Material properties", HEAD, 700), text(FX + FW + G, FY + 18, "Design features", HEAD, 700),
     *left, *right]

# legend: one row, full width
y = yr + 24
o.append(f'<line x1="{M}" y1="{y:g}" x2="{W-M:g}" y2="{y:g}" stroke="#bdbdbd" stroke-width="1"/>'); y += 34
o.append(text(M, y, "Exposure pathways", HEAD, 700)); y += 16
WID = {"V": 134, "T": 160, "I": 93, "F": 172, "G": 327, "X": 165, "J": 51}     # text widths at 20 px
free = (W - 2 * M - sum(WID.values()) - 7 * (IS + 9)) / 6
x = M
for k in LEGEND:
    o.append(icon(k, x, y)); o.append(text(x + IS + 9, y + 21.5, NAME[k], IT)); x += IS + 9 + WID[k] + free
H = int(y + IS + 24)

svg = (f'<svg xmlns="{NS}" width="{W:g}" height="{H}" viewBox="0 0 {W:g} {H}" font-family="Helvetica, Arial, sans-serif">'
       f"<defs>{defs}</defs>" + "\n".join(o).replace("@H@", str(H)) + "</svg>")
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(svg, encoding="utf-8")
print(W, H, "Y0", Y0, "body pt at 180 mm:", round(IT / W * 510.24, 2))

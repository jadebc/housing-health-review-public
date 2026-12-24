"""Figure 1. Exposure pathways through which housing materials and design influence health.

Material properties (left, grey squares 1-8), house section (centre), design features
(right, purple circles 9-13), and a pathway legend along the bottom.

Inputs:  3-figures/inputs/figure1_house_drawing.svg   house section
         3-figures/inputs/figure1_pathway_icons.json  pathway icons and colours
Output:  output/figures/figure1.svg
Run:     python3 3-figures/figure1.py
"""
import copy, json, math
import xml.etree.ElementTree as ET
from pathlib import Path

INPUTS = Path(__file__).resolve().parent / "inputs"
SRC = INPUTS / "figure1_house_drawing.svg"
OUT = Path(__file__).resolve().parents[1] / "output" / "figures" / "figure1.svg"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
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
root = ET.parse(SRC).getroot()
defs = "".join(ET.tostring(p, encoding="unicode") for p in root[0] if p.get("id") != "frame")
src = list(root[2])
def keep(i):
    return ET.tostring(src[i], encoding="unicode")

DROP = set(range(152, 200))                 # soil (drawn below), latrine, chicken coop
DROP |= set(range(0, 152))                # trees and bushes
DROP |= {298, 342, 362, 380, 401}        # banana plant, left awning, gutter, woman, baby, ground line
DROP |= set(range(368, 380))                # bed net
DROP |= set(range(389, 401))                # water tank, downpipe, tap, jerrycan
DROP |= {209, 210}                          # floor crack (repositioned below)
DROP |= set(range(343, 359)) | {363}        # source stove, pots and steam (own version drawn below)
DROP |= set(range(381, 389))                # source ceiling fan (own version drawn below)
DROP |= {341}                               # ceiling tie line below the fan
BED = range(364, 368)

# plinth: stretch the left edge so the veranda stands on it
SHIFT = 134
def stretch(i):
    e = copy.deepcopy(src[i]); out = []
    for p in e.get("points").split():
        x, y = map(float, p.split(","))
        out.append(f"{x-SHIFT if x < 440 else x:g},{y:g}")
    e.set("points", " ".join(out))
    return ET.tostring(e, encoding="unicode")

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

# Bed: wooden frame with headboard, mattress, pillow and a draped blanket (replaces the plain bed in the source)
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

d = []
for i in range(len(src)):
    if i == 152:
        d.append('<rect x="30" y="800" width="1210" height="210" fill="#e4e4e4"/>')
    if i == 343:
        d.append(stove)
    if i == 381:
        d.append(fan)
    if i in DROP:
        continue
    if i in range(333, 341):                # purlins: timber tint
        d.append(keep(i).replace('#fff', '#E6CFA6'))
    elif i in (200, 201):
        d.append(stretch(i))
    elif i == 208:
        d.append(f'<path d="M{436-SHIFT} 748 L446 746.5" stroke="#5C4429" stroke-width="2"/>' + keep(i)
                 + '<g transform="translate(-97 0)">' + keep(209) + keep(210) + "</g>")
    elif i == 359:                          # chimney pipe: lengthened to reach the new stove
        assert 'height="384"' in keep(i)
        d.append(keep(i).replace('height="384"', 'height="402"') + collar)
    elif i in BED:
        if i == BED[0]:
            d.append(bed)
    else:
        d.append(keep(i))
    if i == 332:
        d.append(insulation())

    if i == 329:
        d.append(veranda)
        # painted face of the partition wall
        d.append('<rect x="716.6" y="480" width="4" height="267" fill="#9FC1BC" stroke="#4f6f6b" stroke-width="0.6"/>')
d += [north,
      f'<path d="M30 800 H{400-SHIFT} M1040 800 H1240" stroke="{INK}" stroke-width="2.6"/>']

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

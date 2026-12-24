"""Figure 2. Housing materials and their influence on health exposure pathways.

Matrix of materials (rows, grouped by family) by exposure pathway (columns). Arrows show
the direction of effect: up = raises exposure or risk, down = lowers it, double-headed =
mixed or depends on conditions. Solid = supported by studies in the review; outlined =
plausible from the material's properties, no study found.

Inputs:  3-figures/inputs/figure2_pathway_assignments.csv  arrows for each material and pathway
           (x = evidence found, o = plausible; + raises, - lowers, ~ mixed; blank = none)
         3-figures/inputs/figure2_pathway_icons.json       pathway icons
Output:  output/figures/figure2.svg
Run:     python3 3-figures/figure2.py
"""
import csv
import json
from pathlib import Path

INPUTS = Path(__file__).resolve().parent / "inputs"
CSV = INPUTS / "figure2_pathway_assignments.csv"
OUT = Path(__file__).resolve().parents[1] / "output" / "figures" / "figure2.svg"

# ---- palette ----------------------------------------------------------------
INK, NOTE, RULE, FAINT = "#2B2A28", "#4A4744", "#DDD8D2", "#CFC9C2"
# (key in CSV, header lines, colour). Thermal, vector and
# indoor-air colours match Figure 3.
PATHS = [
    ("thermal", ["Thermal", "exposure"], "#B9441A"),
    ("vector contact", ["Vector", "contact"], "#E8799F"),
    ("ingestion & skin contact", ["Pathogen", "contamination", "of surfaces"], "#8F6A10"),
    ("inhalation (indoor air)", ["Indoor air"], "#7C9C30"),
    ("emissions & toxicants", ["Material", "toxicants"], "#7A4E8C"),
    ("injury", ["Injury"], "#5E6B78"),
]

# Pathway icons (24x24 line icons), recoloured per pathway. Two are drawn here instead.
icon_file = json.loads((INPUTS / "figure2_pathway_icons.json").read_text(encoding="utf-8"))
icons = [icon_file.get(key) for key, _, _ in PATHS]
# Injury: crossed bandages.
def _bandage(angle):
    return (f'<g transform="rotate({angle} 12 12)">'
            f'<rect x="0.5" y="8.3" width="23" height="7.4" rx="3.7" fill="#ffffff"/>'
            f'<rect x="8.6" y="8.3" width="6.8" height="7.4" fill="white" stroke="#ffffff" stroke-width="1.3"/>'
            f'<circle cx="10.6" cy="10.6" r="0.75" fill="#ffffff"/><circle cx="13.4" cy="10.6" r="0.75" fill="#ffffff"/>'
            f'<circle cx="10.6" cy="13.4" r="0.75" fill="#ffffff"/><circle cx="13.4" cy="13.4" r="0.75" fill="#ffffff"/></g>')
icons[5] = (f'<g transform="rotate(-45 12 12)"><rect x="0.5" y="8.3" width="23" height="7.4" rx="3.7" fill="#ffffff"/></g>'
            f'<g transform="rotate(45 12 12)"><rect x="-0.3" y="7.5" width="24.6" height="9" rx="4.5" fill="white"/></g>'
            + _bandage(45))

# Pathogen contamination of surfaces: rod bacterium with pili and a flagellum (same as Figure 1).
icons[2] = ('<g transform="rotate(-35 12 12)">'
            '<path d="M3.4 12 q-1.1 -2.2 -2.2 0 t-2.2 0" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round"/>'
            '<path d="M8 8.6 l-0.5 -2.1 M12.5 8.6 l0 -2.2 M17 8.6 l0.5 -2.1 M8 15.4 l-0.5 2.1 M12.5 15.4 l0 2.2 M17 15.4 l0.5 2.1" '
            'stroke="#ffffff" stroke-width="1.6" stroke-linecap="round"/>'
            '<rect x="3.4" y="7.8" width="18.4" height="8.4" rx="4.2" fill="#ffffff"/>'
            '<circle cx="9" cy="12.6" r="1.1" fill="white"/><circle cx="13.6" cy="11.2" r="1.1" fill="white"/>'
            '<circle cx="17.2" cy="12.8" r="1.1" fill="white"/></g>')

rows = list(csv.DictReader(open(CSV, encoding="utf-8")))

# ---- geometry (viewBox units; 1200 units = 180 mm) ---------------------------
W = 1200
PT = W / 510.24          # units per point
FS = 8.1 * PT            # body text size
LH = FS * 1.16
X0 = 20
NAME_X = 38               # material names, indented under the group label
RWF_X, RWF_P = 395, 26    # centre of the roof/wall/floor block, its pitch
COL0, CW = 505, 124       # first pathway column centre, column pitch
ROWH = 38
SQ = 9                    # side of the used-in mark (square, unlike pathway dots)
DOT_R = 10.5

out = []
a = out.append


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def text(x, y, s, size=FS, anchor="start", weight="normal", fill=INK, style="normal"):
    a(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size:.1f}" text-anchor="{anchor}" '
      f'font-weight="{weight}" font-style="{style}" fill="{fill}">{esc(s)}</text>')


def ln(x1, y1, x2, y2, col=RULE, w=1.0):
    a(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" stroke-width="{w}"/>')


def cx(i):
    return COL0 + i * CW


def arrow(x, y, d, col, filled, scale=1.0):
    """Large block arrow: '+' up (raises exposure), '-' down (lowers), '~' both (mixed).
    Solid = evidence found in the review; outlined = plausible, no study found."""
    h = 13.5 * scale          # half-length of the whole arrow
    hw = 9.5 * scale          # head half-width
    sw = 3.2 * scale          # shaft half-width
    hl = 10.0 * scale if d != "~" else 9.0 * scale   # head length
    top, bot = y - h, y + h
    pts = []
    if d in "+~":
        pts += [(x, top), (x + hw, top + hl), (x + sw, top + hl)]
    else:
        pts += [(x + sw, top)]
    if d in "-~":
        pts += [(x + sw, bot - hl), (x + hw, bot - hl), (x, bot),
                (x - hw, bot - hl), (x - sw, bot - hl)]
    else:
        pts += [(x + sw, bot), (x - sw, bot)]
    if d in "+~":
        pts += [(x - sw, top + hl), (x - hw, top + hl)]
    else:
        pts += [(x - sw, top)]
    p = " ".join(f"{px:.1f},{py:.1f}" for px, py in pts)
    if filled:
        a(f'<polygon points="{p}" fill="{col}" stroke="{col}" stroke-width="1" stroke-linejoin="round"/>')
    else:
        a(f'<polygon points="{p}" fill="white" stroke="{col}" stroke-width="2.2" stroke-linejoin="round"/>')


def dot(x, y, col, filled, d):
    arrow(x, y, d or "+", col, filled)


# ---- header -----------------------------------------------------------------
y = 22
hdr_base = y + 44 + 2 * LH        # baseline of the last header line
for i, (_, lines, col) in enumerate(PATHS):
    body = icons[i].replace("#ffffff", col)
    a(f'<g transform="translate({cx(i) - 13:.1f},{y:.1f}) scale(1.08)">{body}</g>')
    for j, s_ in enumerate(lines):
        text(cx(i), y + 44 + j * LH, s_, anchor="middle", weight="bold", fill=col)
text(X0, hdr_base, "Material", weight="bold")
text(RWF_X, hdr_base - FS * 2.9, "Used in", anchor="middle", weight="bold")
for k, L in enumerate(["Roof", "Wall", "Floor"]):
    x_ = RWF_X + (k - 1) * RWF_P + FS * 0.35
    a(f'<text x="{x_:.1f}" y="{hdr_base:.1f}" font-size="{FS:.1f}" fill="{NOTE}" '
      f'transform="rotate(-90 {x_:.1f} {hdr_base:.1f})">{L}</text>')
y = hdr_base + 12
ln(X0, y, W - X0, y, INK, 0.8)     # thin ground line
y += 26

# ---- body -------------------------------------------------------------------
fam = None
for r in rows:
    if r["family"] != fam:
        fam = r["family"]
        if y > hdr_base + 60:
            y += 16
        # Group divider: short thick rule + bold title (no full-width line).
        a(f'<rect x="{X0}" y="{y:.1f}" width="150" height="3" fill="{INK}"/>')
        text(X0, y + 10 + FS, fam, weight="bold", fill=INK)
        y += 12 + FS + 4
    else:
        ln(NAME_X, y, W - X0, y, RULE, 1.0)   # hairline between rows of one group
    mid = y + ROWH / 2
    text(NAME_X, mid + FS * 0.35, r["row in figure"])
    for k, L in enumerate("RWF"):
        if L in r["used in"]:
            a(f'<rect x="{RWF_X + (k - 1) * RWF_P - SQ / 2:.1f}" y="{mid - SQ / 2:.1f}" '
              f'width="{SQ}" height="{SQ}" fill="{INK}"/>')
    for i, (key, _, col) in enumerate(PATHS):
        v = r[key].strip().lower()
        if v:
            dot(cx(i), mid, col, v[0] == "x", v[1:])
    y += ROWH

# Compact key (fuller key in the figure legend): two rows.
y += 14
ln(X0, y, W - X0, y, INK, 0.8)
KEY = [[(True, "", "Supported by studies in the review"),
        (False, "", "Plausible; no study found")],
       [(True, "+", "Raises exposure / risk"),
        (True, "-", "Lowers exposure / risk"),
        (True, "~", "Mixed or depends on conditions")]]
ky = y + 30
for krow in KEY:
    kx = X0
    for filled, d, lab in krow:
        dot(kx + DOT_R, ky, NOTE, filled, d)
        text(kx + 2 * DOT_R + 8, ky + FS * 0.35, lab, fill=NOTE)
        kx += 390
    ky += 2 * DOT_R + 20
ky -= 2 * DOT_R + 20
H = int(ky + DOT_R + 20)

svg = (f'<svg xmlns="http://www.w3.org/2000/svg" '
       f'viewBox="0 0 {W} {H}" width="180mm" height="{H / W * 180:.1f}mm" '
       f'font-family="Helvetica Neue, Helvetica, Arial, sans-serif">'
       f'<rect width="{W}" height="{H}" fill="white"/>' + "\n".join(out) + "</svg>")
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(svg, encoding="utf-8")
print(f"wrote {OUT}  {W}x{H} units = 180 x {H / W * 180:.0f} mm; text {FS / PT:.1f} pt")

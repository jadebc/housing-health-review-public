"""Figure 4. Research methods for evaluating housing and health.

Columns are the steps of a theory of change from household needs to population health; each
row is one research method. Marks show the steps a method itself works with: circle =
exposure (what it compares or takes as input), square = outcome (what it measures or
estimates). Steps a study covers only by embedding another method (e.g. a trial that adds
vector sampling) are not marked; the triangulation bracket stands for combining methods.

Output:  3-figures/Figure4_interdisciplinary_sketch.svg
Run:     python3 3-figures/figure4.py
"""
import sys

HERE = __file__.rsplit("/", 1)[0] if "/" in __file__ else "."
OUT = sys.argv[1] if len(sys.argv) > 1 else f"{HERE}/Figure4_interdisciplinary_sketch.svg"

W = 1200                      # viewBox width = 180 mm
PT = W / 510.24               # viewBox units per point at 180 mm
FS_NAME, FS_TITLE = 8.5 * PT, 9 * PT
LH_NAME = FS_NAME * 1.18

INK = "#2B2A28"
HAIR = "#DDDAD4"
PANEL, BAND = "#F5F4F1", "#ECEAE5"
BOX = ("#F8F8F7", "#A9A59E")  # chain boxes: fill, stroke
C_EXP, C_OUT = "#3E63DD", "#0FBA67"   # exposure (blue circle), outcome (green square)


def mark(x, y, role):
    """Circle for an exposure, square of similar visual weight for an outcome."""
    if role == "exp":
        a(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="9.5" fill="{C_EXP}"/>')
    else:
        s = 18
        a(f'<rect x="{x - s/2:.1f}" y="{y - s/2:.1f}" width="{s}" height="{s}" rx="2.5" '
          f'fill="{C_OUT}"/>')

out = []
a = out.append


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def text(x, y, s, size=FS_NAME, weight="normal", fill=INK, anchor="start"):
    a(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size:.1f}" font-weight="{weight}" '
      f'fill="{fill}" text-anchor="{anchor}">{esc(s)}</text>')


# ---------------------------------------------------------------- layout
LX = 2                        # left edge (section titles); method names indented 14
X0, X1 = 300, 1140            # chain columns
NST = 6
GAP = 8                       # space between boxes
CW = (X1 - X0) / NST
CX = [X0 + CW * (i + 0.5) for i in range(NST)]
STAGES = [
    ["Household", "needs and", "constraints"],
    ["Housing", "design"],
    ["Indoor", "environment"],
    ["Human", "exposure"],
    ["Health", "outcomes"],
    ["Population", "burden"],
]
NEEDS, DESIGN, ENV, EXPO, HEALTH, BURDEN = range(NST)

# rows: (name lines, exposure steps, outcome steps)
SECTIONS = [
    ("Designing for adoption", [
        (["Human-centered design"], [NEEDS], [DESIGN]),
    ]),
    ("Measuring exposures", [
        (["Building simulation"], [DESIGN], [ENV]),
        (["Biological, chemical and", "vector sampling"], [DESIGN], [ENV, EXPO]),
        (["Experimental hut studies"], [DESIGN], [ENV, EXPO]),
        (["Thermal monitoring"], [DESIGN], [ENV, EXPO]),
    ]),
    ("Estimating health effects", [
        (["Observational studies"], [DESIGN], [HEALTH]),
        (["Randomized trials"], [DESIGN], [HEALTH]),
        (["Climate-chamber studies"], [EXPO], [HEALTH]),
        (["Quantitative risk assessment"], [EXPO], [HEALTH]),
        (["Transmission models"], [EXPO], [HEALTH, BURDEN]),
        (["Health impact assessment"], [HEALTH], [BURDEN]),
    ]),
]

# vertical layout: bracket label, bracket, boxes, then the body
TOC_LABEL_Y = 4 + FS_TITLE
TOC_BR_Y = TOC_LABEL_Y + 16   # horizontal line of the bracket
TOP = TOC_BR_Y + 12           # top of boxes
BOX_H = 92
SEC_GAP = 8                   # extra space after each section
SEC_H = 3 + 10 + FS_TITLE + 12     # rule, gap, title, gap
ROW_PAD = 22


def row_h(r):
    return len(r[0]) * LH_NAME + ROW_PAD


BODY_TOP = TOP + BOX_H + 28
BODY_H = sum(SEC_H + sum(row_h(r) for r in rows) + SEC_GAP for _, rows in SECTIONS)
PANEL_Y = BODY_TOP - 14
PANEL_H = BODY_H + 2
H = int(PANEL_Y + PANEL_H + 4)

a(f'<rect width="{W}" height="{H}" fill="white"/>')

# light panel behind the chain, with alternate column bands (clipped to the panel)
px0, px1 = X0 - 4, X1 + 4
panel = f'x="{px0:.1f}" y="{PANEL_Y:.1f}" width="{px1 - px0:.1f}" height="{PANEL_H:.1f}" rx="12"'
a(f'<defs><clipPath id="panel"><rect {panel}/></clipPath></defs>')
a(f'<rect {panel} fill="{PANEL}"/>')
a('<g clip-path="url(#panel)">')
for i in range(NST):
    if i % 2 == 1:
        bx = X0 + CW * i + 2
        bxe = px1 if i == NST - 1 else X0 + CW * (i + 1) - 2
        a(f'<rect x="{bx:.1f}" y="{PANEL_Y:.1f}" width="{bxe - bx:.1f}" '
          f'height="{PANEL_H:.1f}" fill="{BAND}"/>')
a('</g>')

# ---------------------------------------------------------------- theory-of-change bracket
bw = CW - GAP
bx0, bx1 = CX[0] - bw / 2, CX[-1] + bw / 2
a(f'<path d="M{bx0:.1f},{TOC_BR_Y + 8:.1f} V{TOC_BR_Y:.1f} H{bx1:.1f} V{TOC_BR_Y + 8:.1f}" '
  f'fill="none" stroke="{INK}" stroke-width="1.8"/>')
xm = (bx0 + bx1) / 2
a(f'<line x1="{xm:.1f}" y1="{TOC_BR_Y:.1f}" x2="{xm:.1f}" y2="{TOC_BR_Y - 8:.1f}" '
  f'stroke="{INK}" stroke-width="1.8"/>')
text(xm, TOC_LABEL_Y, "Theory of change", FS_TITLE, "bold", anchor="middle")

# ---------------------------------------------------------------- chain boxes
for i, title in enumerate(STAGES):
    bx, by = CX[i] - bw / 2, TOP
    a(f'<rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="{BOX_H}" rx="9" '
      f'fill="{BOX[0]}" stroke="{BOX[1]}" stroke-width="1.6"/>')
    ty = by + BOX_H / 2 - (len(title) - 1) * LH_NAME / 2 + FS_NAME * 0.35
    for k, s in enumerate(title):
        text(CX[i], ty + k * LH_NAME, s, FS_NAME, "bold", anchor="middle")
    if i < NST - 1:
        x1, x2, y = bx + bw, bx + bw + GAP, by + BOX_H / 2
        a(f'<line x1="{x1:.1f}" y1="{y:.1f}" x2="{x2 - 5:.1f}" y2="{y:.1f}" stroke="{INK}" stroke-width="1.6"/>')
        a(f'<polygon points="{x2:.1f},{y:.1f} {x2-7:.1f},{y-4.5:.1f} {x2-7:.1f},{y+4.5:.1f}" fill="{INK}"/>')

# "Method" heads the left column, level with the bottom of the chain boxes
text(LX, TOP + BOX_H - 4, "Method", FS_TITLE, "bold")

# key: circle colour = role of the step for that method (top-left corner)
for k_i, (role, lab) in enumerate((("exp", "Exposure or input"), ("out", "Outcome or output"))):
    ky = TOC_LABEL_Y + 8 + k_i * 32
    mark(LX + 23, ky - FS_NAME * 0.34, role)
    text(LX + 42, ky, lab, FS_NAME)

# ---------------------------------------------------------------- rows
y = BODY_TOP
row_ys = []
for sec, rows in SECTIONS:
    a(f'<rect x="{LX}" y="{y:.1f}" width="150" height="3" fill="{INK}"/>')
    text(LX, y + 3 + 10 + FS_TITLE * 0.95, sec, FS_TITLE, "bold")
    y += SEC_H
    for r_i, (name, exp_steps, out_steps) in enumerate(rows):
        if r_i > 0:  # hairline between rows
            a(f'<line x1="{LX + 14}" y1="{y - 9:.1f}" x2="{X1}" y2="{y - 9:.1f}" '
              f'stroke="{HAIR}" stroke-width="1"/>')
        base = y + FS_NAME
        cy = base - FS_NAME * 0.34 + (len(name) - 1) * LH_NAME / 2
        row_ys.append(cy)
        for k, s in enumerate(name):
            text(LX + 14, base + k * LH_NAME, s, FS_NAME)
        for steps, role in ((exp_steps, "exp"), (out_steps, "out")):
            for k in steps:
                mark(CX[k], cy, role)
        y += row_h((name,))
    y += SEC_GAP

# ---------------------------------------------------------------- triangulation bracket
bx = X1 + 12
y0, y1 = row_ys[0] - 12, row_ys[-1] + 12
a(f'<path d="M{bx-8},{y0:.1f} H{bx} V{y1:.1f} H{bx-8}" fill="none" stroke="{INK}" stroke-width="1.8"/>')
ym = (y0 + y1) / 2
a(f'<line x1="{bx}" y1="{ym:.1f}" x2="{bx+8}" y2="{ym:.1f}" stroke="{INK}" stroke-width="1.8"/>')
a(f'<g transform="translate({bx + 14 + FS_TITLE:.1f},{ym:.1f}) rotate(-90)">')
text(0, 0, "Triangulation", FS_TITLE, "bold", anchor="middle")
a('</g>')

svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="180mm" '
       f'height="{H / W * 180:.1f}mm" font-family="Helvetica Neue, Helvetica, Arial, sans-serif">'
       + "".join(out) + "</svg>")
with open(OUT, "w") as f:
    f.write(svg)
print(f"wrote {OUT}  {W}x{H} = 180 x {H / W * 180:.0f} mm")

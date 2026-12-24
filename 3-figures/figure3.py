"""Figure 3. Housing design features and the exposure pathways they modify.

Four rows of section drawings: (a) thermal exposure, (b) vector entry, (c) flooding,
(d) indoor air. The first tile in each row is the baseline house; each following tile adds
ONE design element, drawn in the row colour (not cumulative). The right-hand column shows
the elements combined, except for flooding, where the options are alternatives.

Output:  output/figures/figure3.svg
Run:     python3 3-figures/figure3.py
"""
import math
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "output" / "figures" / "figure3.svg"

# Muted palette; hues keep their meaning (orange heat, blue water, green air).
# Colours that appear together were checked under protan, deutan and tritan simulation.
C = {"thermal": "#B9441A", "vector": "#E8799F", "flood": "#2A6488", "air": "#7C9C30"}
INK, SUNC, AIRC, MOSQ = "#2B2A28", "#EBB93B", "#1E5E82", "#8F6A10"
NEW, NEWV = C["thermal"], C["vector"]

out = []
a = out.append


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def text(x, y, s, size=14, anchor="start", weight="normal", fill="#333", style="normal"):
    a(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" text-anchor="{anchor}" font-weight="{weight}" '
      f'font-style="{style}" fill="{fill}">{esc(s)}</text>')



# ---------------------------------------------------------------- thermal
def ln(x1, y1, x2, y2, col=INK, w=1.4, dash=None):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    a(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" stroke-width="{w}"{d} stroke-linecap="round"/>')


def ahead(x, y, dx, dy, col, s=7):
    n_ = math.hypot(dx, dy)
    dx, dy = dx / n_, dy / n_
    px_, py_ = -dy, dx
    bx, by = x - dx * s, y - dy * s
    a(f'<polygon points="{x:.1f},{y:.1f} {bx+px_*s*0.42:.1f},{by+py_*s*0.42:.1f} {bx-px_*s*0.42:.1f},{by-py_*s*0.42:.1f}" fill="{col}"/>')


def ray(x1, y1, x2, y2, col=SUNC, w=1.8, head=True):
    ln(x1, y1, x2, y2, col, w)
    if head:
        ahead(x2, y2, x2 - x1, y2 - y1, col)


def squig(x, y, dx, dy, L=12, amp=1.9, waves=2, col=SUNC, w=1.7):
    """Short wavy line from (x, y) along unit direction (dx, dy): heat entering."""
    px_, py_ = -dy, dx
    pts = []
    for i in range(25):
        s_ = i / 24
        o = amp * math.sin(2 * math.pi * waves * s_)
        pts.append(f"{x + dx*L*s_ + px_*o:.1f},{y + dy*L*s_ + py_*o:.1f}")
    a(f'<polyline points="{" ".join(pts)}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')


def tile(on, hl):
    """on: design features drawn; hl: features drawn in the row colour."""
    a('<g>')
    col = lambda i: NEW if i in hl else INK
    wd = lambda i, new, old: new if i in hl else old
    # sun
    a(f'<circle cx="186" cy="70" r="8" fill="{SUNC}"/>')
    # 1 orientation: the sun is to the south (right), so North points left, away from it
    if 1 in on:
        text(101, 80, "N", size=N_SIZE, anchor="middle", fill=col(1), weight="bold")
        ray(84, 69, 57, 69, col(1), 2.2)
    # roof; 2 overhang; 3 cool roof
    ex = 22 if 2 in on else 4
    a(f'<polyline points="32,135.2 86,92 140,135.2" fill="none" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>')
    if 2 in on:
        for sg in (-1, 1):
            ln(86 + sg * 54, 135.2, 86 + sg * (50 + ex), 132 + 0.8 * ex, col(2), wd(2, 2.8, 1.6))
    if 3 in on:
        lx, ly = 36 - ex, 132 + 0.8 * ex
        a(f'<polyline points="{lx-2.19:.1f},{ly-2.73:.1f} 86,87.5 {172-lx+2.19:.1f},{ly-2.73:.1f}" fill="none" '
          f'stroke="{col(3)}" stroke-width="{wd(3, 2.6, 1.2)}" stroke-linejoin="round"/>')
    # walls (section cut, solid); 4 windows on opposite walls; 6 insulation lining
    t = 4
    wc = INK
    big = 4 in on
    r_open = (146, 176) if big else (157, 171)
    l_open = (146, 176) if big else None
    for x0, op in ((36, l_open), (136 - t, r_open)):
        segs = [(132, 198)] if op is None else [(132, op[0]), (op[1], 198)]
        for y0, y1 in segs:
            a(f'<rect x="{x0}" y="{y0}" width="{t}" height="{y1-y0}" fill="{wc}"/>')
        if 6 in on:   # insulation lining on the inner face of the wall
            xi = x0 + t if x0 < 86 else x0 - 4
            for y0, y1 in segs:
                a(f'<rect x="{xi}" y="{y0}" width="4" height="{y1-y0}" fill="{col(6)}" fill-opacity="0.45"/>')
        if op is not None and big:
            for yy in op:
                ln(x0 - 3, yy, x0 + t + 3, yy, col(4), wd(4, 2.4, 1.0))
        if 7 in on and op is not None and not big:   # air conditioning: windows kept shut
            ln(x0 + t / 2, op[0], x0 + t / 2, op[1], "#7FA7BD", 1.6)
    if 6 in on:       # insulated ceiling
        a(f'<rect x="40" y="132" width="92" height="5" fill="{col(6)}" fill-opacity="0.45"/>')
        ln(40, 137, 132, 137, col(6), wd(6, 1.6, 1.0))
    # sun rays: same three rays in every tile; shorter once the house is well oriented
    ux, uy = -0.819, 0.573
    RL = 38 if 1 in on else 56
    st = lambda x, y: (x - ux * RL, y - uy * RL)
    spread = {3: (-1, 0, 1), 2: (-0.6, 0.6), 1: (0,)}
    base = 2 if 1 in on else 3
    n_roof = 1 if 3 in on else base
    if 3 in on:
        ray(*st(120.2, 114.9), 120.2, 114.9, head=False)
        ray(120.2, 114.9, 133.9, 81.5)
    else:
        ray(*st(118, 117.6), 118, 117.6)
    for o in spread[n_roof]:
        o *= 7
        squig(115.5 + 0.781 * o, 120.7 + 0.625 * o, -0.625, 0.781)
    # upper wall
    if 2 in on:
        sx_, sy_ = st(136, 150)
        ray(sx_, sy_, 148, 141.6, head=False)
    else:
        ray(*st(136, 150), 136, 150)
        for o in spread[base]:
            squig(136 - t - 3, 150 + o * 5, -1, 0)
    # lower wall
    ray(*st(136, 187), 136, 187)
    n_low = 1 if 6 in on else base
    t = 8 if 6 in on else 4       # heat squiggles sit inside the lining
    for o in spread[n_low]:
        squig(136 - t - 3, 187 + o * 5, -1, 0)
    # cross-ventilation
    if big:
        ray(2, 158, 30, 158, AIRC, 1.6)
        ln(46, 158, 124, 158, AIRC, 1.4, dash="4 4")
        ray(142, 158, 172, 158, AIRC, 1.6)
    # 5 ceiling fan (hangs from the ceiling when one is fitted)
    if 5 in on:
        f0, f1 = (137, 144) if 6 in on else (95, 118)
        ln(86, f0, 86, f1, col(5), wd(5, 2.2, 1.2))
        a(f'<ellipse cx="86" cy="{f1+2}" rx="15" ry="2.6" fill="{col(5)}"/>')
        for xx in (77, 95):
            ray(xx, f1 + 9, xx, f1 + 23, AIRC, 1.4)
    # 7 air conditioning: indoor split unit, outdoor condenser
    if 7 in on:
        a(f'<rect x="44" y="140" width="24" height="9" rx="2" fill="{col(7)}"/>')
        for xx in (50, 62):
            ray(xx, 152, xx + 6, 166, AIRC, 1.4)
        a(f'<rect x="14" y="178" width="17" height="18" fill="white" stroke="{col(7)}" stroke-width="1.4"/>')
        a(f'<circle cx="22.5" cy="187" r="5" fill="none" stroke="{col(7)}" stroke-width="1.1"/>')
        ln(31, 182, 36, 182, col(7), 1.1)
    a('</g>')


# ---------------------------------------------------------------- vectors
def mosq(x, y, flip=False, s=1.0):
    sx_ = -s if flip else s
    a(f'<g transform="translate({x:.1f},{y:.1f}) scale({sx_},{s})" stroke="{MOSQ}" fill="none" stroke-linecap="round" stroke-linejoin="round">'
      f'<ellipse cx="-3.4" cy="-4.3" rx="4.6" ry="1.2" transform="rotate(27 -3.4 -4.3)" fill="{MOSQ}" fill-opacity="0.25" stroke-width="0.5"/>'
      '<line x1="-0.5" y1="-0.3" x2="-7" y2="-3.6" stroke-width="1.5"/>'
      f'<circle cx="0" cy="0" r="1.7" fill="{MOSQ}" stroke="none"/><circle cx="2.3" cy="0.9" r="1.05" fill="{MOSQ}" stroke="none"/>'
      '<line x1="3" y1="1.4" x2="5.6" y2="3.8" stroke-width="0.6"/>'
      '<polyline points="0.8,1.2 2.4,3.6 2.0,6.8" stroke-width="0.6"/>'
      '<polyline points="-0.2,1.5 -0.6,4.2 -1.8,7" stroke-width="0.6"/>'
      '<polyline points="-1.2,1.0 -3.6,3.2 -5.6,6.6" stroke-width="0.6"/></g>')


def mpath(x1, y1, x2, y2, enter):
    d_ = math.hypot(x2 - x1, y2 - y1)
    ux_, uy_ = (x2 - x1) / d_, (y2 - y1) / d_
    mosq(x1 - ux_ * 7, y1 - uy_ * 7 + 1, flip=ux_ < 0)
    ln(x1, y1, x2, y2, MOSQ, 1.5)
    if enter:
        ahead(x2 + ux_ * 5, y2 + uy_ * 5, ux_, uy_, MOSQ, 6.5)


def vtile(on, hl):
    col = lambda i: NEWV if i in hl else INK
    wd = lambda i, new, old: new if i in hl else old
    lift = 36 if 4 in on else 0
    if 5 in on:   # evaporative cooler outside the wall; its water tray breeds Aedes
        a(f'<rect x="20" y="176" width="24" height="22" fill="white" stroke="{col(5)}" stroke-width="{wd(5, 2.4, 1.4)}"/>')
        for yy in (181, 185, 189):
            ln(23, yy, 41, yy, col(5), 0.9)
        a(f'<rect x="21.5" y="192" width="21" height="5" fill="#C5E0E8"/>')
        ray(44, 182, 60, 182, AIRC, 1.4)
        mosq(30, 172); mosq(41, 166)
    if lift:  # posts and raised floor; most mosquitoes now pass below it
        for xx in (50, 98, 146):
            ln(xx, 198 - lift, xx, 198, col(4), wd(4, 2.6, 1.6))
        ln(46, 198 - lift, 150, 198 - lift, col(4), wd(4, 2.6, 1.6))
        mpath(162, 169, 116, 169, True); mpath(172, 180, 116, 180, True); mpath(162, 191, 116, 191, True)
    a(f'<g transform="translate(0,{-lift})">')
    a(f'<polyline points="30,146.4 98,92 166,146.4" fill="none" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>')
    for x0, segs in ((48, [(144, 198)]), (144, [(144, 157), (171, 198)])):
        for y0, y1 in segs:
            a(f'<rect x="{x0}" y="{y0}" width="4" height="{y1-y0}" fill="{INK}"/>')
    if 1 in on:  # eaves closed or screened
        for xx in (50, 146):
            ln(xx, 133.5, xx, 144, col(1), wd(1, 3.0, 1.3), dash="2 1.6")
    if 2 in on:  # screened window
        ln(146, 157, 146, 171, col(2), wd(2, 3.0, 1.3), dash="2 1.6")
    if 3 in on:  # ceiling fan
        ln(98, 95, 98, 118, col(3), wd(3, 2.2, 1.2))
        a(f'<ellipse cx="98" cy="120" rx="15" ry="2.6" fill="{col(3)}"/>')
        for xx in (89, 107):
            ray(xx, 127, xx, 141, AIRC, 1.4)
    if 1 in on:
        mpath(33, 150, 47, 142.4, False); mpath(163, 150, 149, 142.4, False)
    else:
        mpath(33, 150, 70, 130, True); mpath(163, 150, 126, 130, True)
    if not lift:
        scr = 2 in on
        blk = scr or 3 in on                                     # fan turns some back
        mpath(170, 164, 150 if blk else 122, 164, not blk)       # window
    a('</g>')


# ---------------------------------------------------------------- flooding
WATER_F = "#C5E0E8"


def ftile(on, hl):
    acc = C["flood"]
    n = max(on, default=0)
    depth = (12, 12, 30, 40, 40)[n]
    lift = (0, 18, 40, 40, 40)[n]
    wl = 198 - depth
    a(f'<rect x="17" y="{wl}" width="190" height="{depth}" fill="{WATER_F}"/>')
    ln(17, wl, 207, wl, acc, 0.9)
    if n == 1:      # raised plinth
        a(f'<rect x="40" y="{198-lift}" width="120" height="{lift}" fill="{acc}"/>')
    elif n == 2:    # stilts or piles
        for xx in (54, 100, 146):
            ln(xx, 198 - lift, xx, 198, acc, 2.8)
    elif n >= 3:    # buoyant base; amphibious also has guide posts and rises with the flood
        if n == 3:
            for xx in (36, 164):
                ln(xx, 104, xx, 198, acc, 2.4)
            ray(182, 190, 182, 150, acc, 1.8)
        a(f'<rect x="46" y="{198-lift}" width="108" height="10" fill="white" stroke="{acc}" stroke-width="2.2"/>')
    a(f'<g transform="translate(0,{-lift})">')
    a(f'<polyline points="44,136.8 100,92 156,136.8" fill="none" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>')
    for x0, segs in ((50, [(132, 198)]), (146, [(132, 158), (172, 198)])):
        for y0, y1 in segs:
            a(f'<rect x="{x0}" y="{y0}" width="4" height="{y1-y0}" fill="{INK}"/>')
    if lift:
        ln(50, 198, 150, 198, INK, 1.6)
    a('</g>')


# ---------------------------------------------------------------- indoor air and crowding
SMOKE = "#625D59"


def figure(x, col="#A8A098"):
    """Slim scale figure, as in an architectural section."""
    a(f'<circle cx="{x}" cy="174.3" r="2.3" fill="{col}"/>'
      f'<path d="M{x-3.1},180 Q{x},177.2 {x+3.1},180 L{x+1.2},198 L{x-1.2},198 Z" fill="{col}"/>')


def atile(on, hl):
    acc = C["air"]
    col = lambda i: acc if i in hl else INK
    wd = lambda i, new, old: new if i in hl else old
    chim, hood, win = 1 in on, 2 in on, 3 in on
    a(f'<polyline points="32,135.2 86,92 140,135.2" fill="none" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>')
    segs = [(132, 148), (170, 198)] if win else [(132, 198)]
    for x0 in (36, 132):
        for y0, y1 in segs:
            a(f'<rect x="{x0}" y="{y0}" width="4" height="{y1-y0}" fill="{INK}"/>')
    if win:         # windows on opposite walls
        for x0 in (36, 132):
            for yy in (148, 170):
                ln(x0 - 3, yy, x0 + 7, yy, col(3), wd(3, 2.4, 1.0))
        ray(4, 159, 30, 159, AIRC, 1.6)
        ln(60, 159, 124, 159, AIRC, 1.4, dash="4 4")
        ray(140, 159, 160, 159, AIRC, 1.6)
    sx = 54
    if chim:        # chimney stove: flue straight up through the roof
        ln(sx, 190, sx, 100, col(1), wd(1, 3.0, 1.6))
        ln(sx - 7, 186, sx + 7, 186, col(1), wd(1, 2.4, 1.2))
    if hood:        # canopy hood over the fire, ducted out through the wall
        hc = col(2)
        a(f'<polygon points="{sx-12},176 {sx+12},176 {sx+5},168 {sx-5},168" fill="{hc}"/>')
        a(f'<polyline points="{sx},168 {sx},140 26,140" fill="none" stroke="{hc}" stroke-width="{wd(2, 3.0, 1.6)}" stroke-linejoin="round"/>')
    a(f'<rect x="{sx-5}" y="190" width="10" height="8" fill="{INK}"/>')
    pts = []
    if chim:
        pts += [(sx - 3, 97), (sx + 4, 84)]
    if hood:
        pts += [(22, 137), (17, 124)]
    if chim or hood:
        pts += [(64, 176)] if win else [(68, 178), (76, 160)]
    elif win:
        pts = [(50, 186), (64, 172), (76, 162)]
    else:
        pts = [(50, 186), (64, 172), (52, 158), (76, 160), (96, 150), (116, 162)]
    for x, y in pts:
        squig(x, y, 0, -1, L=13 if y < 187 else 9, amp=2.1, col=SMOKE, w=1.5)
    for x in (94, 106, 118):
        figure(x)
    specks = [(90, 164), (99, 160), (110, 163), (121, 159), (104, 152), (115, 168)]
    for x, y in (specks[:2] if win else specks):
        a(f'<circle cx="{x}" cy="{y}" r="1.7" fill="none" stroke="{SMOKE}" stroke-width="1"/>')


# ================================================================ layout
# Frontiers: full-width figures are 180 mm wide and text must be at least 8 pt at
# final size. W units = 180 mm = 510.2 pt; all text is FS (8.1 pt).
W = 1900
PT = W / 510.24
FS = 8.1 * PT
LH = FS * 1.16
TX, SC, NCOL, CGAP = 218, 0.90, 8, 50
N_SIZE = FS / SC            # compass 'N' is drawn inside the scaled tile
PITCH = (W - TX - 12 - CGAP) / (NCOL + 1)   # 7 individual columns + 1 combined column
XC = TX + NCOL * PITCH + CGAP               # x of the 'all combined' column
out.insert(0, '')              # placeholder for the svg header

_REG = dict(zip("abcdefghijklmnopqrstuvwxyz", [556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556,
                                                556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500]))
_BLD = dict(zip("abcdefghijklmnopqrstuvwxyz", [556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611,
                                                611, 611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500]))


def twidth(s, size, bold=False):
    """Approximate Helvetica text width (AFM widths), with a small safety margin."""
    t = _BLD if bold else _REG
    w_ = sum(t.get(ch, 700 if ch.isupper() else {" ": 278, ",": 278, "+": 584}.get(ch, 556)) for ch in s)
    return w_ / 1000 * size * 1.04


def wrapw(s, width, size, bold=False):
    lines, cur = [], ""
    for w_ in s.split():
        t = (cur + " " + w_).strip()
        if cur and twidth(t, size, bold) > width:
            lines.append(cur)
            cur = w_
        else:
            cur = t
    return lines + [cur]


def row(key, title, fn, tiles, combo, ytop, xoff, top):
    """Row label (short rule + title) at left. Each tile shows the baseline house
    with ONE design modification (not cumulative); the right-hand column shows all
    modifications together. combo is (on, name, why), or a plain string note when
    the options are alternatives that cannot be combined. Returns (y0, bottom y)."""
    y0 = ytop - top * SC
    a(f'<rect x="20" y="{ytop:.1f}" width="150" height="3" fill="{C[key]}"/>')
    for i, s_ in enumerate(title):
        a(f'<text x="20" y="{ytop + 12 + FS + i*LH:.1f}" font-size="{FS:.1f}" fill="{C[key]}">{esc(s_)}</text>')
    P = NCOL * PITCH / len(tiles)       # rows with fewer tiles spread across the full width
    items = [(TX + i * P, t_[0], t_[0], t_[1], t_[2], t_[3] if len(t_) > 3 else None) for i, t_ in enumerate(tiles)]
    if not isinstance(combo, str):
        items.append((XC, combo[0], combo[0], combo[1], combo[2], None))
    a(f'<g transform="translate(0,{y0:.1f})">')
    ln(TX, 198.4 * SC, TX + P * len(tiles) - 10, 198.4 * SC, INK, 0.8)
    if not isinstance(combo, str):
        ln(XC, 198.4 * SC, XC + PITCH - 10, 198.4 * SC, INK, 0.8)
    for x, on, hl, name, why, tr in items:
        a(f'<g transform="translate({x:.1f},0) scale({SC}) translate({xoff},0)">')
        fn(set(on), set(hl))
        a('</g>')
    a('</g>')
    yc = y0 + 198.4 * SC + 12 + FS
    nmax = 0
    for x, on, hl, name, why, tr in items:
        tw = (P if x < XC else PITCH) - 14
        x += 6
        l1 = wrapw(name, tw, FS, bold=True)
        l2 = wrapw(why, tw, FS)
        l3 = wrapw("Trade-off: " + tr, tw, FS) if tr else []
        for j, s_ in enumerate(l1):
            text(x, yc + j * LH, s_, size=FS, fill=C[key] if on else INK, weight="bold")
        for j, s_ in enumerate(l2):
            text(x, yc + (len(l1) + j) * LH + 4, s_, size=FS, fill="#4A4744", style="italic")
        for j, s_ in enumerate(l3):
            yy = yc + (len(l1) + len(l2) + j) * LH + 12
            if j == 0:
                a(f'<text x="{x:.1f}" y="{yy:.1f}" font-size="{FS:.1f}" fill="#4A4744"><tspan font-weight="bold">Trade-off:</tspan>'
                  f'{esc(s_[len("Trade-off:"):])}</text>')
            else:
                text(x, yy, s_, size=FS, fill="#4A4744")
        nmax = max(nmax, len(l1) + len(l2) + len(l3) + (0.25 if l3 else 0))
    if isinstance(combo, str):
        for j, s_ in enumerate(wrapw(combo, PITCH - 14, FS)):
            text(XC + 6, y0 + 150 * SC + j * LH, s_, size=FS, fill="#4A4744", style="italic")
    return y0, yc + (nmax - 1) * LH + 14


def label(x, y, s, col, anchor="start"):
    text(x, y, s, size=FS, anchor=anchor, fill=col, style="italic")


GAP = 52

y0, yb = row("thermal", ["a) Thermal", "exposure"], tile, [
    ((), "Baseline", "sun heats roof and walls"),
    ((1,), "Orientation", "fewer hours of direct sun"),
    ((2,), "Overhang or veranda", "upper walls in shade"),
    ((3,), "Cool or green roof", "less heat through the roof"),
    ((4,), "Windows on opposite walls", "air crosses the room"),
    ((6,), "Insulated ceiling or walls", "slows heat through roof and walls"),
    ((5,), "Ceiling fan", "cools the body, not the room"),
    ((7,), "Air conditioning", "cools and dries indoor air"),
], ((1, 2, 3, 4, 5, 6), "Combined", "passive temperature control + fan"), 24, 1, 36)
label(TX + 170 * SC, y0 + 62 * SC, "sun", "#8F6A10", "end")
label(TX + 4 * PITCH - 8, y0 + 186 * SC, "air", AIRC)

y0, yb = row("vector", ["b) Vector", "entry"], vtile, [
    ((), "Baseline", "open eaves and window"),
    ((1,), "Closed or screened eaves", "main entry point blocked"),
    ((2,), "Screened window", "fewer mosquitoes get in"),
    ((3,), "Ceiling fan", "moving air cuts entry"),
    ((4,), "Raised floor", "most mosquitoes stay below"),
], ((1, 2, 3, 4), "Combined", "entry routes closed"), yb + GAP, -11, 56)
label(TX - 4, y0 + 86 * SC, "mosquito", MOSQ)

y0, yb = row("flood", ["c) Flooding"], ftile, [
    ((), "Baseline", "floodwater enters the home"),
    ((1,), "Raised plinth", "floor above shallow floods"),
    ((2,), "Stilts or piles", "floor above deeper floods"),
    ((3,), "Amphibious", "house floats up as water rises"),
    ((4,), "Floating", "house lives on the water"),
], "Alternatives matched to flood depth; not combined", yb + GAP, -13, 52)
label(TX + 147 * SC, y0 + 180 * SC, "flood", C["flood"])

y0, yb = row("air", ["d) Indoor air"], atile, [
    ((), "Baseline", "pollutants build up indoors"),
    ((1,), "Chimney stove", "smoke carried out through the roof"),
    ((2,), "Ventilation hood", "smoke vented through the wall"),
    ((3,), "Windows on opposite walls", "air dilutes pollutants and pathogens"),
], ((1, 3), "Combined", "chimney stove and opposite windows"), yb + GAP, 1, 84)
label(TX - 4, y0 + 92 * SC, "pollutants", SMOKE)

H = int(yb + 10)
out[0] = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
          f'font-family="Helvetica Neue, Helvetica, Arial, sans-serif">\n<rect width="{W}" height="{H}" fill="white"/>')
a('</svg>')
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(out), encoding="utf-8")
print(f"wrote {OUT}  {W}x{H} units = 180 x {H/W*180:.0f} mm; text {FS/PT:.1f} pt")

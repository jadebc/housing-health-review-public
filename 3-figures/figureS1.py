"""Figure S1. Human and LLM workflow for identifying illustrative evidence.

Draws the SVG, then exports PDF and PNG with headless Google Chrome.
Edit this script rather than the SVG: re-running it overwrites all three files.

Outputs: output/figures/figureS1.svg, .pdf, .png
Run:     python3 3-figures/figureS1.py   (set CHROME below if Chrome is installed elsewhere)
"""
import subprocess
import tempfile
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "output" / "figures"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

W,H=1480,600
o=[]
a=o.append
a(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" font-family="Arial, Helvetica, sans-serif" font-size="21" fill="#1a1a1a">
<title>Human and LLM workflow for identifying illustrative evidence</title>
<defs><marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#444"/></marker></defs>
<rect width="{W}" height="{H}" fill="#fff"/>
<g id="lanes">
<rect x="10" y="76" width="1460" height="296" rx="8" fill="#f1f1f1"/>
<rect x="10" y="384" width="1460" height="200" rx="8" fill="#f1f8ec"/>
<text transform="translate(45 224) rotate(-90)" text-anchor="middle" font-weight="bold" font-size="24">Authors</text>
<text transform="translate(45 484) rotate(-90)" text-anchor="middle" font-weight="bold" font-size="24">LLM</text>
</g>''')
a('<g id="stages" font-weight="bold" font-size="22" text-anchor="middle">')
for x0,x1,t in [(70,280,"1. Search"),(320,550,"2. Pilot"),(590,810,"3. Screen and tag"),(846,1046,"4. Rank"),(1086,1460,"5. Select")]:
    a(f'<text x="{(x0+x1)/2}" y="42">{t}</text><line x1="{x0}" y1="58" x2="{x1}" y2="58" stroke="#444" stroke-width="2"/>')
a('</g>')
def box(x0,y0,x1,y1,lines,llm=False,dash=False):
    d=' stroke-dasharray="7 5"' if dash else ''
    a(f'<rect x="{x0}" y="{y0}" width="{x1-x0}" height="{y1-y0}" rx="5" fill="{"#d5ecc8" if llm else "#fff"}" stroke="#333" stroke-width="1.8"{d}/>')
    c=(y0+y1)/2-(len(lines)-1)*13+7
    a(f'<text text-anchor="middle">'+''.join(f'<tspan x="{(x0+x1)/2}" y="{c+26*i}">{l}</tspan>' for i,l in enumerate(lines))+'</text>')
a('<g id="boxes">')
box(70,92,280,180,["Define scope","and categories"])
box(70,256,280,356,["Finalize terms and","search PubMed","and Scopus"])
box(70,430,280,538,["Help draft","search terms"],True)
box(320,92,550,180,["Hand-screen","pilot sample"])
box(320,256,550,356,["Compare decisions","and refine prompt"])
box(320,430,550,538,["Screen same","pilot sample"],True)
box(590,415,810,553,["Assess eligibility","and assign","categories (titles","and abstracts)"],True)
box(846,430,1046,538,["Rank records","within each","category"],True)
box(1086,92,1258,200,["Review ranked","records; select","full texts"])
box(1288,92,1460,200,["Select","illustrative","references"])
box(1130,270,1416,356,["Targeted searches where","evidence is limited"],dash=True)
a('</g><g id="arrows" fill="none" stroke="#444" stroke-width="2.2">')
def ar(d,dash=False):
    a(f'<path d="{d}" marker-end="url(#arrow)"'+(' stroke-dasharray="7 5"' if dash else '')+'/>')
ar("M175,180 V254"); ar("M175,430 V358")
ar("M280,306 H300 V136 H318"); ar("M300,306 V484 H318")
ar("M435,180 V254")
ar("M405,430 V358"); ar("M465,356 V428")
ar("M550,306 H570 V484 H588")
ar("M810,484 H844")
ar("M1046,484 H1066 V146 H1084")
ar("M1258,146 H1286")
ar("M1172,200 V268",True); ar("M1374,270 V202",True)
a('</g></svg>')

# --- Save SVG, then export PDF and PNG with headless Chrome ---
OUT.mkdir(parents=True, exist_ok=True)
svg = "\n".join(o)
(OUT / "figureS1.svg").write_text(svg)

with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
    page = Path(tmp) / "page.html"
    page.write_text(f"<style>@page{{size:{W}px {H}px;margin:0}}body{{margin:0}}svg{{display:block}}</style>{svg}")
    base = [CHROME, "--headless", f"--user-data-dir={tmp}/chrome"]
    subprocess.run(base + ["--hide-scrollbars", "--force-device-scale-factor=2", f"--window-size={W},{H}",
                           f"--screenshot={OUT / 'figureS1.png'}", page.as_uri()], check=True)
    subprocess.run(base + ["--no-pdf-header-footer", f"--print-to-pdf={OUT / 'figureS1.pdf'}",
                           page.as_uri()], check=True)

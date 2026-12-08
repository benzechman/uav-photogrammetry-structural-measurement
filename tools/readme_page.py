#!/usr/bin/env python3
"""Draw the graphics at the top of README.md.

Writes docs/readme/<name>_light.svg and <name>_dark.svg for the hero, the cost
chart, the four step openers, the two results openers and the link buttons, and
docs/readme/<figure>_dark.png (or .jpg), a dark-mode copy of each white report figure in
DARK_FIGS and DARK_PHOTOS.
README.md itself is written by hand and only points at these files.

    python3 tools/readme_page.py          # rewrite what changed in docs/readme/
    python3 tools/readme_page.py --check  # exit 1 if docs/readme/ is out of date

Needs Python 3 with numpy and Pillow. Every number and sentence drawn here is
taken from the report in report/ or from this README. If a result changes,
change it in both places.

GitHub shows an SVG in a README through <img>, so these files use no script,
no external font and no external file. Pixel art is embedded as data: URIs.
The pixel art is cut from real project images: docs/images/ and
tools/readme_src/.
"""
import sys, os, io, re, math, base64, random, textwrap
from xml.sax.saxutils import escape as E
import numpy as np
from PIL import Image, ImageEnhance, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "readme")
IMG = os.path.join(ROOT, "docs", "images")
SRC = os.path.join(ROOT, "tools", "readme_src")

W, X0 = 920, 12                 # drawing width and side margin, px
FS, LH, CW = 16, 24, 9.63       # body font size, line height, monospace character width
FULL = 82                       # characters in a full-width line
SPEED = 430.0                   # px per second for the gold scan line
THEMES = {
    "light": dict(bg="#ffffff", ink="#24292f", key="#8a6d1f", val="#0a3069", gold="#9e7e38", rule="#d0d7de", mut="#57606a"),
    "dark":  dict(bg="#0d1117", ink="#c9d1d9", key="#d4b55a", val="#79c0ff", gold="#cfb53b", rule="#30363d", mut="#8b949e"),
}
FONT = 'ui-monospace,SFMono-Regular,Menlo,Consolas,"Liberation Mono","DejaVu Sans Mono",monospace'


def wrap(s, n):
    return textwrap.wrap(s, n, break_on_hyphens=False)


# ------------------------------------------------------------------ pixel art
class Art:
    pass


def png_uri(im):
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(b.getvalue()).decode()


def make_pix(path, wpx, scale, th, mask="all", crop=None, colors=12, thr=0.35, dither=True,
             sat=1.25, con=1.15, dark_mode="keep", gamma=1.0, feather=0.0, drop_red=False):
    """Reduce an image to wpx pixels across with a small palette.

    mask says what counts as background: "alpha", "white", "black" or "all" (keep everything).
    feather > 0 fades the outer part of the picture (that fraction of each side) to
    transparent with an ordered dither, so the art has no hard rectangular edge.
    drop_red treats pure red pixels (a viewer's axis marker) as background.
    The result is drawn at `scale` screen pixels per art pixel with image-rendering: pixelated.
    """
    im = Image.open(path).convert("RGBA")
    if crop:
        im = im.crop(crop)
    a = np.asarray(im).astype(float)
    rgb = a[..., :3]
    if mask == "alpha":
        fg = a[..., 3] > 60
    elif mask == "white":
        fg = np.linalg.norm(255 - rgb, axis=-1) > 30
    elif mask == "black":
        fg = rgb.max(-1) > 34
        if drop_red:
            fg &= ~((rgb[..., 0] > 140) & (rgb[..., 1] < 90) & (rgb[..., 2] < 90))
    else:
        fg = np.ones(rgb.shape[:2], bool)
    if mask != "all":
        ys, xs = np.where(fg)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        rgb, fg = rgb[y0:y1, x0:x1], fg[y0:y1, x0:x1]
    H, Wd = fg.shape
    hpx = max(1, int(round(wpx * H / Wd)))
    cov = np.asarray(Image.fromarray((fg * 255).astype(np.uint8)).resize((wpx, hpx), Image.BOX)).astype(float) / 255
    pre = Image.fromarray((rgb * fg[..., None]).astype(np.uint8)).resize((wpx, hpx), Image.BOX)
    small = (np.asarray(pre).astype(float) / np.maximum(cov, 1e-3)[..., None]).clip(0, 255)
    small = 255 * (small / 255) ** gamma
    if th == "dark" and dark_mode == "invert":
        small = 255 - small * 0.8
    elif th == "dark" and dark_mode == "lighten":
        small = small + (255 - small) * 0.45
    elif dark_mode == "tone":
        small = small * 0.62 if th == "light" else small + (255 - small) * 0.3
    elif th == "light" and dark_mode == "darken_on_light":
        small = small * 0.72
    img = Image.fromarray(small.astype(np.uint8))
    img = ImageEnhance.Color(img).enhance(sat)
    img = ImageEnhance.Contrast(img).enhance(con)
    q = img.quantize(colors=colors, method=Image.MEDIANCUT,
                     dither=Image.FLOYDSTEINBERG if dither else Image.NONE).convert("RGBA")
    arr = np.asarray(q).copy()
    m = cov >= thr
    if feather > 0:
        yy, xx = np.mgrid[0:hpx, 0:wpx]
        u = np.minimum((xx + 0.5) / wpx, 1 - (xx + 0.5) / wpx) / feather
        v = np.minimum((yy + 0.5) / hpx, 1 - (yy + 0.5) / hpx) / feather
        f = np.clip(u, 0, 1) * np.clip(v, 0, 1)                   # product, so the corners round off
        f = f * f * (3 - 2 * f)                                   # smooth fall-off, 0 at the edge
        bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32
        jit = np.random.default_rng(3).random((hpx, wpx))            # a little noise so the fade has no grid
        m &= f > 0.65 * bayer[yy % 4, xx % 4] + 0.35 * jit
    arr[..., 3] = m * 255
    A = Art()
    A.img, A.scale, A.mask, A.rows_n = Image.fromarray(arr), scale, m, hpx
    A.w, A.h = wpx * scale, hpx * scale
    return A


def place_pix(sec, A, x, top, grow=1.6):
    """Put pixel art on the page. It grows in from the ground up, one pixel row per step."""
    A.x, A.top, A.ext = x, top, []
    for r in range(A.rows_n):
        idx = np.where(A.mask[r])[0]
        A.ext.append((x + idx[0] * A.scale, x + (idx[-1] + 1) * A.scale) if len(idx) else None)
    sec.add(top + 4, f'<image class="px" @D@ data-g="{grow}" data-n="{A.rows_n}" x="{x:.1f}" y="{top:.1f}" '
                     f'width="{A.w}" height="{A.h}" href="{png_uri(A.img)}"/>')
    A.bottom = top + A.h


def no_art():
    A = Art()
    A.ext, A.top, A.scale, A.bottom = [], 0, 1, 0
    return A


def lim(A, side, y, x_default, n_default):
    """Start x and character count for a text line with baseline y beside art A (side = where the art is)."""
    lo, hi = y - 22, y + 10
    xs = [e for r, e in enumerate(A.ext) if e and A.top + r * A.scale < hi and A.top + (r + 1) * A.scale > lo]
    if not xs:
        return x_default, n_default
    if side == "R":
        xl = min(e[0] for e in xs) - 22
        return x_default, max(16, min(n_default, int((xl - x_default) / CW)))
    xr = max(e[1] for e in A.ext if e) + 26          # art on the left: one straight left edge reads better
    return xr, max(16, min(n_default, int((W - X0 - xr) / CW)))


def flow(sec, A, side, items, n_full=FULL, clear=True):
    """Set paragraphs, bullets and key/value rows so each line wraps around the art's silhouette."""
    for kind, text in items:
        if kind == "gap":
            sec.y += text
            continue
        if kind == "kv":
            k, v = text
            x, n = lim(A, side, sec.y, X0, n_full)
            sec.t(x, f'<tspan class="k">{E(k)}</tspan>', raw=True)
            sec.t(x + 26 * CW, v, "v b")
            sec.y += LH
            continue
        words = text.split()
        first = True
        ind = {"p": 0, "b": 2, "mu": 0, "hd": 0}[kind]
        cw = {"hd": 13.3}.get(kind, CW)
        while words:
            x, n = lim(A, side, sec.y, X0, n_full)
            n = int(n * CW / cw) - ind
            line = []
            while words and len(" ".join(line + [words[0]])) <= n:
                line.append(words.pop(0))
            if not line:
                line.append(words.pop(0))
            ln = " ".join(line)
            if kind == "p":
                sec.t(x, ln)
            elif kind == "mu":
                sec.t(x, ln, "mu")
            elif kind == "hd":
                sec.t(x, ln, "hd")
            elif first:
                sec.t(x, f'<tspan class="g b">&gt; </tspan>{E(ln)}', raw=True)
            else:
                sec.t(x + 2 * CW, ln)
            first = False
            sec.y += {"hd": 30}.get(kind, LH)
        sec.y += {"p": 10, "b": 5, "mu": 6, "hd": 8}[kind]
    if clear:
        sec.y = max(sec.y, A.bottom + 26)


# ------------------------------------------------------------------ sections
class Sec:
    def __init__(s, name, alt):
        s.name, s.alt = name, alt
        s.y, s.el, s.xcss = 26, [], ""

    def add(s, y, frag):
        s.el.append((y, frag))

    def t(s, x, txt, cls="", anchor=None, y=None, raw=False):
        y = s.y if y is None else y
        a = f' text-anchor="{anchor}"' if anchor else ""
        s.add(y, f'<text class="l {cls}" @D@ x="{x:.1f}" y="{y:.1f}"{a}>{txt if raw else E(txt)}</text>')

    def label(s, txt, rule=True):
        s.y += 6
        wpx = len(txt) * 10.4 + 14
        line = f'<line class="rl" x1="{X0 + wpx:.1f}" x2="{W - X0}" y1="{s.y - 4.5:.1f}" y2="{s.y - 4.5:.1f}"/>' if rule else ""
        s.add(s.y, f'<g class="l" @D@><text class="lab" x="{X0}" y="{s.y:.1f}">{E(txt)}</text>{line}</g>')
        s.y += 36

    def step(s, num, word):
        """Opener for a numbered step: a large gold numeral, the step name, and a rule."""
        s.y += 22
        nx = X0 + 62
        wpx = len(word) * 10.4 + 14
        s.add(s.y, f'<g class="l" @D@><text class="num" x="{X0}" y="{s.y:.1f}">{num}</text>'
                   f'<text class="lab" x="{nx}" y="{s.y - 6:.1f}">{E(word)}</text>'
                   f'<line class="rl" x1="{nx + wpx:.1f}" x2="{W - X0}" y1="{s.y - 10.5:.1f}" y2="{s.y - 10.5:.1f}"/></g>')
        s.y += 40


def tiles(sec, t, items, TH, img_h=64, pop0=0.0):
    """A row of five outlined tiles. item = (top label, mark, title, lines) where mark is
    ("img", uri, w, h) or ("txt", word, font size). Tiles pop in one after another."""
    GOLD = t["gold"]
    n = len(items)
    G = 14
    TW = (W - 2 * X0 - (n - 1) * G) / n
    y0 = sec.y
    for i, (top, mark, title, lines) in enumerate(items):
        x = X0 + i * (TW + G)
        cx = x + TW / 2
        o = [f'<rect class="tile" x="{x:.1f}" y="{y0}" width="{TW:.1f}" height="{TH}" rx="10"/>',
             f'<rect x="{x + 12:.1f}" y="{y0 + 13}" width="7" height="7" fill="{GOLD}"/>',
             f'<text class="yr" x="{x + 26:.1f}" y="{y0 + 20.5}">{E(top)}</text>']
        if mark[0] == "img":
            _, uri, mw, mh = mark
            o.append(f'<image class="pxi" x="{cx - mw / 2:.1f}" y="{y0 + 34 + (img_h - mh) / 2:.1f}" width="{mw}" height="{mh}" href="{uri}"/>')
        else:
            _, word, fs = mark
            o.append(f'<text class="big" x="{x + 12:.1f}" y="{y0 + 34 + img_h / 2 + fs * 0.36:.1f}" style="font-size:{fs}px">{E(word)}</text>')
        yy = y0 + 34 + img_h + 24
        if title:
            o.append(f'<text class="to" x="{x + 12:.1f}" y="{yy}">{E(title)}</text>')
            yy += 18
        for ln in lines:
            cls = "tr"
            if ln.startswith("!"):
                cls, ln = "tg", ln[1:]
            o.append(f'<text class="{cls}" x="{x + 12:.1f}" y="{yy}">{E(ln)}</text>')
            yy += 15
        sec.el.append((y0 + 10 + i * 0.001, f'<g class="pop p{i}" @POP{i}@>' + "".join(o) + "</g>"))
    sec.pop0 = pop0
    sec.xcss += (f'.tile{{fill:none;stroke:{t["rule"]};stroke-width:1.5}}.yr{{font-size:11.5px;font-weight:700;letter-spacing:1.5px;fill:{GOLD}}}'
                 f'.big{{font-weight:800;letter-spacing:.5px}}.to{{font-size:13.5px;font-weight:700}}.tr{{font-size:11px;fill:{t["val"]}}}.tg{{font-size:11px;fill:{t["mut"]}}}'
                 '.pop{transform-box:fill-box;transform-origin:50% 60%;animation:pop .5s cubic-bezier(.2,.9,.3,1.2) both}'
                 '@keyframes pop{0%{opacity:0;transform:translateY(14px) scale(.82)}60%{opacity:1}100%{opacity:1;transform:none}}'
                 '@media (prefers-reduced-motion:reduce){.pop{animation:none}}')
    sec.y = y0 + TH + 14


TRUSS_N = {0: (0.0, 0.0), 1: (0.5, 0.0), 2: (1.0, 0.0), 3: (0.0, 1.0), 4: (0.5, 1.0), 5: (1.0, 1.0)}
TRUSS_M = [(0, 2), (3, 5), (0, 3), (1, 4), (2, 5), (0, 4), (3, 1), (1, 5), (4, 2)]   # 2 chords, 3 verticals, 4 diagonals


def truss_wire(t, wpx=70, hpx=26, nodes=True, pad=2):
    """The nine-member, six-node test truss as a gold pixel wireframe (drawn, not cut from an image)."""
    cv = lambda u, v: (pad + int(round(u * (wpx - 1))), pad + int(round((1 - v) * (hpx - 1))))
    im = Image.new("RGBA", (wpx + 2 * pad, hpx + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for a, b in TRUSS_M:
        d.line([cv(*TRUSS_N[a]), cv(*TRUSS_N[b])], fill=t["gold"], width=1)
    if nodes:
        for u, v in TRUSS_N.values():
            cx, cy = cv(u, v)
            d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=t["ink"])
    return im, cv


def panel(path, box, wpx, th, max_h=33, **kw):
    """One panel cut from a report figure with a white background, as pixel art no taller than max_h art pixels."""
    kw.setdefault("colors", 10)
    kw.setdefault("thr", 0.22)
    kw.setdefault("sat", 1.5)
    A = make_pix(path, wpx, 2, th, mask="white", crop=box, **kw)
    if A.rows_n > max_h:
        A = make_pix(path, max(8, int(wpx * max_h / A.rows_n)), 2, th, mask="white", crop=box, **kw)
    return ("img", png_uri(A.img), A.w, A.h)


def cost_chart(sec, t):
    """System cost on a log scale, the same six bars as Fig. 2 of the report."""
    rows = [("This project, low", 1859, True, ""), ("This project, likely", 4145, True, "the kit priced in the report"),
            ("This project, high", 11270, True, ""), ("LiDAR, entry (DJI L2)", 31664, False, "7.6 times the likely kit"),
            ("LiDAR, middle (ROCK R3)", 44164, False, "10.7 times"), ("LiDAR, survey (RIEGL)", 167164, False, "40 times")]
    GOLD, GRAY = t["gold"], t["mut"]
    lx, bx0, bx1 = X0, X0 + 250, W - X0 - 250          # label column, bar start, bar end ($1,000,000)
    fx = lambda v: bx0 + (math.log10(v) - 3) / 3 * (bx1 - bx0)
    y = sec.y
    top = y - 16
    for i, (lab, v, mine, note) in enumerate(rows):
        yy = y + i * 34
        wbar = fx(v) - bx0
        money = f"${v:,}"
        sec.add(yy, f'<g class="l" @D@><text class="{"b" if mine else ""}" x="{lx}" y="{yy:.1f}" style="font-size:14.5px">{E(lab)}</text>'
                    f'<rect class="bar" @B@ x="{bx0}" y="{yy - 13:.1f}" width="{wbar:.1f}" height="17" fill="{GOLD if mine else GRAY}"/>'
                    f'<text class="{"g b" if mine else "b"}" x="{fx(v) + 10:.1f}" y="{yy:.1f}" style="font-size:14.5px">{money}</text>'
                    + (f'<text class="sm" x="{fx(v) + 10 + (len(money) + 1) * 8.75:.1f}" y="{yy:.1f}">{E(note)}</text>' if note else "") + "</g>")
    bot = y + len(rows) * 34 - 14
    ax = []
    for k, lab in ((3, "$1,000"), (4, "$10,000"), (5, "$100,000"), (6, "$1,000,000")):
        x = bx0 + (k - 3) / 3 * (bx1 - bx0)
        dash = "" if k == 3 else ' stroke-dasharray="2 5"'
        ax.append(f'<line class="rl" x1="{x:.1f}" x2="{x:.1f}" y1="{top:.1f}" y2="{bot + 6:.1f}"{dash}/>'
                  f'<text class="sm" x="{x:.1f}" y="{bot + 22:.1f}" text-anchor="middle">{lab}</text>')
    sec.add(top, f'<g class="l" @D@>{"".join(ax)}</g>')
    sec.xcss += ('.bar{transform-box:fill-box;transform-origin:0 50%;animation:bar .9s cubic-bezier(.2,.8,.2,1) both}'
                 '@keyframes bar{from{transform:scaleX(0)}to{transform:scaleX(1)}}@media (prefers-reduced-motion:reduce){.bar{animation:none}}')
    sec.y = bot + 50


# ------------------------------------------------------------------ content
def content(t, th):
    S = []

    def new(name, alt):
        s = Sec(name, alt)
        S.append(s)
        return s

    fig3 = os.path.join(IMG, "fig03_synthetic_levels.png")
    fig5 = os.path.join(IMG, "fig05_v3_after_each_script.png")

    # ---- hero
    s = new("01_hero", "Clayton Lab Research: members, measured from the air. Ben Zechman, Undergraduate Researcher. Advisor: Dr. Tricia Clayton. "
            "Wake Forest Engineering, EGR 381, Fall 2026. Five base MATLAB scripts with no toolboxes; 9 of 9 members found on synthetic trusses V1 to V4; "
            "0.31% to 0.65% median length error on V1 to V4; 85 members built on the West side of a real water tower; entry-level UAV LiDAR costs 7.6 times the $4,145 camera kit.")
    tower = make_pix(os.path.join(SRC, "tower_colour.png"), 92, 3, th, mask="alpha", colors=10, thr=0.22, sat=1.0, con=1.2, dark_mode="tone", gamma=0.9)
    place_pix(s, tower, W - X0 - tower.w - 6, 14, grow=2.0)
    s.y = 40
    s.label("WAKE FOREST ENGINEERING / EGR 381, FALL 2026", rule=False)
    s.y += 12
    s.t(X0, "CLAYTON LAB RESEARCH", "name")
    s.y += 36
    s.t(X0, "Members, measured from the air", "v b tag")
    s.y += 28
    s.t(X0, "Ben Zechman, Undergraduate Researcher  |  Advisor: Dr. Tricia Clayton", "mu")
    s.y += 38
    flow(s, tower, "R", [
        ("p", "A UAV-based structural measurement pipeline that turns drone photogrammetry into usable engineering measurements."),
        ("p", "The point cloud runs through five scripts in base MATLAB. S1 cleans out noise and stray points, S2 separates the structure from the ground, S3 splits it into flat surface patches, S4 joins the patches into members and measures each one, and S5 checks every member against the known truss."),
        ("b", "I verified the system on five synthetic point clouds of one truss with known member sizes and rising noise and clutter; on four of five it matched nine of nine members with a median length error under 0.7%."),
    ], 80)
    s.y += 4
    tiles(s, t, [
        ("SCRIPTS", ("txt", "5", 40), "Base MATLAB", ["S1 to S5,", "no toolboxes"]),
        ("MEMBERS FOUND", ("txt", "9 of 9", 30), "Synthetic trusses", ["on V1 CLEAN", "to V4 HEAVY"]),
        ("LENGTH ERROR", ("txt", "under 0.7%", 23), "Median, V1 to V4", ["0.31% to 0.65%, against", "a 2% tolerance"]),
        ("REAL SCAN", ("txt", "85", 40), "Members built", ["West side of a steel", "water tower"]),
        ("COST", ("txt", "7.6x", 40), "Entry UAV LiDAR", ["against the $4,145", "camera kit"]),
    ], TH=156, img_h=46, pop0=1.25)
    s.y += 2

    # ---- cost
    s = new("02_cost", "Cost context. Entry-level UAV LiDAR costs about 7.6 times the likely camera kit. System cost in 2026 US dollars on a log scale, computer not included: "
            "this project low $1,859, likely $4,145, high $11,270; UAV LiDAR entry (DJI L2) $31,664, middle (ROCK R3) $44,164, survey grade (RIEGL) $167,164.")
    s.label("COST CONTEXT")
    flow(s, no_art(), "R", [("hd", "Entry-level UAV LiDAR costs about 7.6 times the likely camera kit")], clear=False)
    s.y += 14
    cost_chart(s, t)
    flow(s, no_art(), "R", [
        ("mu", "System cost, 2026 USD, log scale, computer not included (report Fig. 2 and Tables A.1 to A.3)."),
        ("p", "Neither method removes the manual work of turning each cloud into dimensioned members, which is the cost this pipeline targets."),
    ], clear=False)
    s.y -= 4

    # ---- 01 fly
    s = new("03_fly", "Step 01, Fly: photograph every face. "
            "A cloud must meet three requirements before the scripts are relied on: noise at or below 10 mm, point spacing at or below 3.8 cm, and every face in at least three images. Field capture protocol (report Appendix B): passes 4.5 m from the steel, a photo every 0.65 m. "
            "Pixel art of the camera positions around the water tower.")
    s.step("01", "FLY")
    cams = make_pix(os.path.join(IMG, "capture_camera_positions.jpg"), 112, 3, th, mask="white", crop=(330, 40, 1400, 855),
                    colors=10, thr=0.5, sat=1.3, con=1.1, dark_mode="keep")
    place_pix(s, cams, W - X0 - cams.w - 4, s.y - 30)
    flow(s, cams, "R", [
        ("hd", "Photograph every face"),
        ("p", "A cloud must meet three requirements before the scripts are relied on:"),
        ("b", "Noise on member faces at or below 10 mm."),
        ("b", "Point spacing at or below 3.8 cm (about 700 points/m2)."),
        ("b", "Every face in at least three images."),
        ("gap", 6),
        ("mu", "Field capture protocol (report Appendix B): passes 4.5 m from the steel, a photo every 0.65 m."),
    ], 80)

    # ---- 02 reconstruct
    s = new("04_reconstruct", "Step 02, Reconstruct: turn photos into points. Photogrammetry rebuilds 3D points by matching features across overlapping photos. "
            "Existing Pix4D scans from spring 2026: steel water tower 2,215,384 points, downtown bridge face 882,142 points, Salem Creek Trail archway 128,986 points, downtown stairway 208,168 points. "
            "Pixel art of the downtown bridge face scan and of a highway overpass point cloud.")
    s.step("02", "RECONSTRUCT")
    bridge = make_pix(os.path.join(IMG, "real_bridgeface.jpg"), 124, 3, th, mask="black", colors=14, thr=0.45, sat=1.35, con=1.1,
                      dark_mode="keep" if th == "dark" else "darken_on_light")
    place_pix(s, bridge, X0, s.y - 6)
    flow(s, bridge, "L", [
        ("hd", "Turn photos into points"),
        ("p", "Photogrammetry rebuilds 3D points by matching features across overlapping photos."),
    ], clear=False)
    # The highway overpass sits on the right, under the opening lines and beside the scan list.
    hw = make_pix(os.path.join(SRC, "highway_overpass_scan.webp"), 150, 3, th, mask="black", colors=16, thr=0.4, sat=1.2, con=1.25,
                  dark_mode="tone", gamma=0.9, feather=0.17, drop_red=True)
    hx, hy = W - X0 - hw.w, s.y - 8
    place_pix(s, hw, hx, hy, grow=2.0)
    s.add(hy + hw.h + 14, f'<text class="l sm" @D@ x="{hx + hw.w / 2:.1f}" y="{hy + hw.h + 14:.1f}" text-anchor="middle">Highway overpass point cloud</text>')
    hw.bottom += 22
    s.y = max(s.y, bridge.bottom + 30)
    flow(s, hw, "R", [
        ("mu", "Existing Pix4D scans, spring 2026:"),
        ("kv", ("Steel water tower", "2,215,384 points")),
        ("kv", ("Downtown bridge face", "882,142 points")),
        ("kv", ("Salem Creek Trail archway", "128,986 points")),
        ("kv", ("Downtown stairway", "208,168 points")),
    ])

    # ---- 03 measure
    s = new("05_measure", "Step 03, Measure: find every member. The V3 MODERATE test cloud after each script: S1 Clean keeps 23,157 of 26,081 points; "
            "S2 Segment keeps 17,732 structure points; S3 Patches finds 82 patches; S4 Members returns 9 members; S5 Verify matches 9 of 9. "
            "S1 to S4 ran in 14.2 seconds and the full chain in 27.7 seconds.")
    s.step("03", "MEASURE")
    flow(s, no_art(), "R", [("hd", "Find every member")], clear=False)
    s.y += 6
    boxes = [(401, 80, 740, 260), (791, 80, 1130, 260), (1206, 80, 1498, 260), (1596, 80, 1888, 260)]
    tw = truss_wire(t)[0]
    marks = [panel(fig5, b, 72, th) for b in boxes] + [("img", png_uri(tw), tw.width * 2, tw.height * 2)]
    names = [("S1", "Clean", ["23,157 of 26,081", "points kept"]), ("S2", "Segment", ["17,732 structure", "points"]),
             ("S3", "Patches", ["82 flat surface", "patches"]), ("S4", "Members", ["9 members joined", "and measured"]),
             ("S5", "Verify", ["9 of 9 matched", "against the truth"])]
    tiles(s, t, [(f"{c}  {n.upper()}", m, "", ls) for (c, n, ls), m in zip(names, marks)], TH=158, img_h=70, pop0=0.5)
    s.xcss += f'.pop .tile{{animation:pn 10s linear infinite}}@keyframes pn{{0%,18%{{stroke:{t["gold"]};stroke-width:2.2}}20%,100%{{stroke:{t["rule"]};stroke-width:1.5}}}}' \
              + "".join(f'.p{i} .tile{{animation-delay:{4 + i * 2}s}}' for i in range(5)) \
              + '@media (prefers-reduced-motion:reduce){.pop .tile{animation:none}}'
    s.y += 20
    flow(s, no_art(), "R", [
        ("mu", "The V3 MODERATE test cloud after each script (report Fig. 5). S1 to S4 ran in 14.2 s and the full chain in 27.7 s."),
        ("p", "Distance thresholds are multiples of the point spacing s_grid, so the pipeline has no absolute tuning constants."),
    ], clear=False)
    s.y -= 4

    # ---- 04 deliver
    s = new("06_deliver", "Step 04, Deliver: hand off the drawing. S5 writes a georeferenced DXF R12 wireframe of the member axes, with one layer per S2 cluster, nodes, and a ground truth layer. "
            "One exported cloud becomes a table of measured members, a DXF wireframe, and error tables. Pixel drawing of the test truss wireframe with measured lengths: top chord 6.02 m, bottom chord 5.93 m, end posts 2.10 m and 2.09 m.")
    s.step("04", "DELIVER")
    im, cv = truss_wire(t, wpx=104, hpx=38, pad=3)
    sc = 3
    wire = Art()
    wire.img, wire.scale, wire.rows_n = im, sc, im.height
    wire.mask = np.ones((im.height, im.width), bool)
    wire.w, wire.h = im.width * sc, im.height * sc
    wx, wy = W - X0 - wire.w - 64, s.y + 6
    place_pix(s, wire, wx, wy, grow=1.2)
    px = lambda u, v: (wx + (cv(u, v)[0] + 0.5) * sc, wy + (cv(u, v)[1] + 0.5) * sc)
    dims = [(0.5, 1.0, 0, -12, "6.02 m", "middle"), (0.5, 0.0, 0, 24, "5.93 m", "middle"),
            (0.0, 0.5, -10, 4, "2.10 m", "end"), (1.0, 0.5, 10, 4, "2.09 m", "start")]
    lab = "".join(f'<text class="sm dm" x="{px(u, v)[0] + dx:.1f}" y="{px(u, v)[1] + dy:.1f}" text-anchor="{an}">{txt}</text>' for u, v, dx, dy, txt, an in dims)
    s.add(wy + wire.h, f'<g class="l" @D@>{lab}</g>')
    wire.ext = [(wx - 64, wx + wire.w + 60)] * wire.rows_n
    wire.top, wire.bottom = wy - 20, wy + wire.h + 30
    s.xcss += f'.dm{{fill:{t["ink"]};font-weight:700}}'
    flow(s, wire, "R", [
        ("hd", "Hand off the drawing"),
        ("p", "One exported cloud becomes a table of measured members, a DXF wireframe, and error tables."),
        ("kv", ("S5_member_axes.dxf", "DXF R12 wireframe")),
        ("kv", ("S4_member_table.csv", "one row per member")),
        ("kv", ("S5_member_errors.csv", "raw signed errors")),
    ], 80)

    # ---- results, synthetic
    s = new("07_results", "Results on the synthetic trusses, one 6.0 m planar truss with nine box-section members at five levels. "
            "V1 CLEAN: 9 of 9 members matched, Reliable. V2 LIGHT: 9 of 9, Reliable. V3 MODERATE: 9 of 9, Usable with care. V4 HEAVY: 9 of 9, Usable with care. V5 SEVERE: 8 of 9, Unreliable. "
            "Median length error 0.31% to 0.65% on V1 to V4 and 19.1% on V5.")
    s.label("RESULTS / SYNTHETIC TRUSSES")
    flow(s, no_art(), "R", [("hd", "All nine members found on the four cleaner trusses")], clear=False)
    s.y += 6
    cols = [(2, 104, 241, 224), (315, 104, 594, 224), (647, 104, 929, 224), (981, 104, 1263, 224), (1314, 104, 1598, 224)]
    lv = [("V1  CLEAN", "9 of 9", ["2 mm noise, 0% missing", "!Reliable"]), ("V2  LIGHT", "9 of 9", ["6 mm, 5% missing", "!Reliable"]),
          ("V3  MODERATE", "9 of 9", ["12 mm, 12% missing", "!Usable with care"]), ("V4  HEAVY", "9 of 9", ["22 mm, 22% missing", "!Usable with care"]),
          ("V5  SEVERE", "8 of 9", ["35 mm, 35% missing", "!Unreliable"])]
    tiles(s, t, [(a, panel(fig3, c, 72, th, colors=12, thr=0.3), b, ls) for (a, b, ls), c in zip(lv, cols)], TH=166, img_h=66, pop0=0.5)
    s.y += 20
    flow(s, no_art(), "R", [
        ("mu", "Members matched at IoU of 0.5 or more, with every setting at its default (report Section 7.1)."),
        ("p", "The median length error stayed between 0.31% and 0.65% on V1 to V4. On V5, one member was lost and the median length error rose to 19.1%."),
    ], clear=False)
    s.y -= 4

    # ---- field
    s = new("08_field", "First real scan: the West side of a rooftop steel water tower. The same settings built 85 members with no manual cleaning, and both struts repeated within tolerance. "
            "Points read 343,662; structure points inside a member 96.1%; upper strut 7.365 m; strut length on a repeat run +0.27% and -0.80%. "
            "No member on the tower has been taped yet, so these results show repeatability and consistency, not accuracy.")
    s.label("FIRST REAL SCAN")
    legs = make_pix(os.path.join(SRC, "tower_colour.png"), 96, 3, th, mask="alpha", crop=(0, 650, 755, 1620), colors=10, thr=0.22, sat=1.0, con=1.2,
                    dark_mode="tone", gamma=0.9)
    place_pix(s, legs, X0, s.y - 20, grow=1.8)
    flow(s, legs, "L", [
        ("hd", "West side of a rooftop steel water tower"),
        ("p", "The same settings built 85 members with no manual cleaning, and both struts repeated within tolerance."),
        ("kv", ("Points read", "343,662")),
        ("kv", ("Members built", "85")),
        ("kv", ("Points inside a member", "96.1%")),
        ("kv", ("Upper strut", "7.365 m")),
        ("kv", ("Strut length, repeat run", "+0.27% and -0.80%")),
        ("gap", 10),
        ("mu", "No member on the tower has been taped yet, so these results show repeatability and consistency, not accuracy."),
    ])
    return S


def render(sec, t, d0):
    H = int(sec.y + 8)
    T = lambda y: d0 + y / SPEED
    css = f'''text{{font-family:{FONT};white-space:pre;font-size:{FS}px;fill:{t["ink"]}}}
.name{{font-size:40px;font-weight:800;letter-spacing:2px}}.hd{{font-size:22px;font-weight:700}}.tag{{font-size:19px}}
.num{{font-size:44px;font-weight:800;fill:{t["gold"]};letter-spacing:1px}}
.lab{{font-size:13px;font-weight:700;letter-spacing:2.5px;fill:{t["gold"]}}}.rl{{stroke:{t["rule"]};stroke-width:1}}
.k{{fill:{t["key"]};font-weight:600}}.v{{fill:{t["val"]}}}.g{{fill:{t["gold"]}}}.mu{{fill:{t["mut"]};font-size:14.5px}}.b{{font-weight:700}}
.sm{{font-size:12.5px;fill:{t["mut"]}}}
.px,.pxi{{image-rendering:pixelated}}.px{{animation:grow 1.6s both}}@keyframes grow{{from{{clip-path:inset(100% 0 0 0)}}to{{clip-path:inset(0 0 0 0)}}}}
.l{{animation:in .45s ease-out both}}@keyframes in{{from{{opacity:0}}to{{opacity:1}}}}
.scan{{fill:{t["gold"]};opacity:0;animation:scan {H / SPEED:.2f}s linear {d0:.2f}s 1 both}}
@keyframes scan{{0%{{transform:translateY(0);opacity:.85}}99%{{opacity:.85}}100%{{transform:translateY({H}px);opacity:0}}}}
@media (prefers-reduced-motion:reduce){{.l,.scan,.px{{animation:none}}.scan{{opacity:0}}}}
''' + sec.xcss
    body = []
    for y, frag in sorted(sec.el, key=lambda e: e[0]):
        if 'class="px"' in frag:
            g = float(re.search(r'data-g="([^"]+)"', frag).group(1))
            n = int(re.search(r'data-n="([^"]+)"', frag).group(1))
            frag = re.sub(r' data-g="[^"]+" data-n="[^"]+"', "", frag)
            frag = frag.replace("@D@", f'style="animation-delay:{T(y):.2f}s;animation-duration:{g}s;animation-timing-function:steps({n})"')
        else:
            frag = frag.replace("@B@", f'style="animation-delay:{T(y) + 0.15:.2f}s"')
            frag = frag.replace("@D@", f'style="animation-delay:{T(y):.2f}s"')
            m = re.search(r"@POP(\d)@", frag)
            if m:
                frag = frag.replace(m.group(0), f'style="animation-delay:{d0 + getattr(sec, "pop0", 0) + int(m.group(1)) * 0.11:.2f}s"')
        body.append(frag)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-label="{E(sec.alt)}">\n'
            f'<style>{css}</style>\n' + "\n".join(body) + f'\n<rect class="scan" x="0" y="0" width="{W}" height="2" rx="1"/>\n</svg>\n')


# ------------------------------------------------------------------ link buttons
CTAS = [("report", "Full report (PDF)", True), ("website", "Research website", True), ("run", "How to run", False), ("scripts", "The five scripts", False)]
CTA_H = 38


def cta_icon(key, c):
    """16 x 16 icon drawn on the pixel grid."""
    R = lambda x, y, w, h: f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}"/>'
    if key == "report":     # a page with lines
        return f'<path d="M3 1h10v14h-10z" fill="none" stroke="{c}" stroke-width="2"/>' + R(5, 4, 6, 1) + R(5, 7, 6, 1) + R(5, 10, 4, 1)
    if key == "website":    # browser window
        return f'<path d="M1 2h14v12h-14z" fill="none" stroke="{c}" stroke-width="2"/>' + R(1, 5, 14, 2) + R(4, 9, 6, 1) + R(4, 11, 8, 1)
    if key == "run":        # play triangle
        return R(4, 2, 2, 12) + R(6, 4, 2, 8) + R(8, 5, 2, 6) + R(10, 7, 2, 2)
    if key == "scripts":    # angle brackets and a slash
        return (R(4, 3, 2, 2) + R(2, 5, 2, 2) + R(0, 7, 2, 2) + R(2, 9, 2, 2) + R(4, 11, 2, 2)
                + R(10, 3, 2, 2) + R(12, 5, 2, 2) + R(14, 7, 2, 2) + R(12, 9, 2, 2) + R(10, 11, 2, 2)
                + R(8, 2, 1, 4) + R(7, 6, 1, 4) + R(6, 10, 1, 4))
    return ""


def cta_svg(key, label, t, primary, idx):
    fs = 12.5
    tl = len(label) * fs * 0.602
    w = int(round(12 + 16 + 8 + tl + 22))
    GOLD = t["gold"]
    fg = t["bg"] if primary else t["ink"]
    ic = t["bg"] if primary else GOLD
    box = (f'<rect x="1" y="1" width="{w - 2}" height="{CTA_H - 2}" rx="9" fill="{GOLD}"/>' if primary
           else f'<rect x="1" y="1" width="{w - 2}" height="{CTA_H - 2}" rx="9" fill="none" stroke="{GOLD}" stroke-width="1.6"/>')
    d0 = 1.5 + idx * 0.09
    css = (f'text{{font-family:{FONT};font-size:{fs}px;font-weight:700;fill:{fg}}}'
           f'.b{{transform-box:fill-box;transform-origin:50% 50%;animation:pop .45s cubic-bezier(.2,.9,.3,1.2) {d0:.2f}s both}}'
           '@keyframes pop{0%{opacity:0;transform:translateY(8px) scale(.85)}60%{opacity:1}100%{opacity:1;transform:none}}'
           f'.go{{animation:go 2.4s ease-in-out {d0 + 0.6 + idx * 0.3:.2f}s infinite}}@keyframes go{{0%,60%,100%{{transform:translateX(0)}}80%{{transform:translateX(3px)}}}}'
           '@media (prefers-reduced-motion:reduce){.b,.go{animation:none}}')
    ax = w - 16
    arrow = "".join(f'<rect x="{ax + dx}" y="{CTA_H / 2 - 1 + dy:.0f}" width="2" height="2" fill="{ic}"/>' for dx, dy in ((0, -4), (2, -2), (4, 0), (2, 2), (0, 4)))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{CTA_H}" viewBox="0 0 {w} {CTA_H}" role="img" aria-label="{E(label)}">\n<style>{css}</style>\n'
            f'<g class="b">{box}<g transform="translate(12 11)">{cta_icon(key, ic)}</g>'
            f'<text x="36" y="{CTA_H / 2 + 4.5:.1f}" textLength="{tl:.1f}" lengthAdjust="spacingAndGlyphs">{E(label)}</text>'
            f'<g class="go">{arrow}</g></g>\n</svg>\n')


# ------------------------------------------------------------------ dark report figures
# Report figures in docs/images/ with a white background, given a dark version for the
# README's dark mode. In fig07 the black joint points turn light gray; the README caption says so.
DARK_FIGS = ["fig01_pipeline.png", "fig03_synthetic_levels.png", "fig07_direction_split.png", "fig08_s4_v3.png",
             "fig09_results.png", "fig10_west_panel.png", "fig11_repeatability.png", "figA_scans_vs_requirements.png",
             "figA_forsyth_structures.jpg"]
# Photographs of point clouds on white paper. Flipping their grays would darken light steel, so only
# the paper goes dark and only the caption bands (rows y0 to y1, in pixels) flip like a chart.
DARK_PHOTOS = {"fig04_scans.jpg": [(0, 36), (660, 705)]}

BG_D = np.array([0x0d, 0x11, 0x17]) / 255
INK_D = np.array([0xc9, 0xd1, 0xd9]) / 255


def flip_chart(c):
    """White paper becomes the dark page colour. Black and grey (text, axes, grey clouds) flip in
    lightness only; coloured data keeps its hue, and dark data colours are lifted a little."""
    w = np.clip(((c.max(-1) - c.min(-1)) - 0.10) / 0.20, 0, 1)[..., None]   # 0 = neutral, 1 = data colour
    neutral = BG_D + (INK_D - BG_D) * (1 - c.mean(-1, keepdims=True)) ** 0.75
    lum = (c * [0.2126, 0.7152, 0.0722]).sum(-1, keepdims=True)
    lift = np.clip((0.55 - lum) / 0.55, 0, 1) * 0.35
    return w * (c + (1 - c) * lift) + (1 - w) * neutral


def dark_figure(path):
    c = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255
    im = Image.fromarray((flip_chart(c).clip(0, 1) * 255 + 0.5).astype(np.uint8)).quantize(colors=256, method=Image.MEDIANCUT, dither=Image.NONE)
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return b.getvalue()


def dark_photo(path, bands):
    """Near-white paper fades to the dark page colour; the points keep their own colours."""
    c = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255
    a = np.clip(((1 - c).max(-1, keepdims=True) - 0.04) / 0.22, 0, 1)        # 0 = paper, 1 = point
    o = a * c + (1 - a) * BG_D
    for y0, y1 in bands:
        o[y0:y1] = flip_chart(c[y0:y1])
    b = io.BytesIO()
    Image.fromarray((o.clip(0, 1) * 255 + 0.5).astype(np.uint8)).save(b, "JPEG", quality=88, optimize=True)
    return b.getvalue()


def build():
    files = {}
    for i, (key, label, primary) in enumerate(CTAS):
        for th, t in THEMES.items():
            files[f"cta_{key}_{th}.svg"] = cta_svg(key, label, t, primary, i)
    for th, t in THEMES.items():
        random.seed(7)
        for k, sec in enumerate(content(t, th)):
            files[f"{sec.name}_{th}.svg"] = render(sec, t, 0.0 if k == 0 else 0.35)
    for n in DARK_FIGS:
        files[f"{os.path.splitext(n)[0]}_dark.png"] = dark_figure(os.path.join(IMG, n))
    for n, bands in DARK_PHOTOS.items():
        files[f"{os.path.splitext(n)[0]}_dark.jpg"] = dark_photo(os.path.join(IMG, n), bands)
    return files


def pixels(data):
    return np.asarray(Image.open(io.BytesIO(data)).convert("RGBA")).astype(int)


def same_image(a, b):
    """Two encoded images match if they have the same size and transparency and their colours differ
    by rounding only. Pillow, zlib and libjpeg versions differ between machines in the last bit."""
    if a == b:
        return True
    pa, pb = pixels(a), pixels(b)
    if pa.shape != pb.shape or (pa[..., 3] != pb[..., 3]).any():
        return False
    d = np.abs(pa - pb)[..., :3]
    return d.mean() < 1.0 and np.percentile(d.max(-1), 99) <= 3


URI = re.compile(r"data:image/png;base64,([A-Za-z0-9+/=]+)")


def same(old, new):
    """--check comparison. SVG text must match exactly (line endings aside, since Git for Windows
    checks out CRLF); embedded and standalone images must match by same_image."""
    if isinstance(new, bytes):
        return same_image(old, new)
    old = old.decode("utf-8").replace("\r\n", "\n")
    if old == new:
        return True
    ua, ub = URI.findall(old), URI.findall(new)
    return (URI.sub("", old) == URI.sub("", new) and len(ua) == len(ub)
            and all(same_image(base64.b64decode(x), base64.b64decode(y)) for x, y in zip(ua, ub)))


if __name__ == "__main__":
    files = build()
    stale = [n for n, body in files.items() if not os.path.exists(os.path.join(OUT, n))
             or not same(open(os.path.join(OUT, n), "rb").read(), body)]
    if "--check" in sys.argv:
        print("docs/readme/ is up to date" if not stale else "out of date: " + ", ".join(stale))
        sys.exit(1 if stale else 0)
    # Only changed files are written, so a run on another machine does not churn the pixel art.
    os.makedirs(OUT, exist_ok=True)
    for n in stale:
        body = files[n]
        with open(os.path.join(OUT, n), "wb") as f:
            f.write(body.encode("utf-8") if isinstance(body, str) else body)
        print(f"{n:36s} {len(body) / 1024:6.1f} KB")
    if not stale:
        print("docs/readme/ is up to date")

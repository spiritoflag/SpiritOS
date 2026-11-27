#!/usr/bin/env python3
"""Generates Spirit OS artwork into system_files/. All shapes are original.

    python3 theme/generate.py        (needs python3-numpy, python3-pil)

Outputs: Plasma style (frosted panel, popups, tooltips, task buttons), window
decoration, logo, wallpapers, color schemes, yellow-folder icon theme index.
"""
import pathlib

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent / "system_files"
SHARE = ROOT / "usr/share"
ACCENT = "#0a6cff"


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


# --- frosted frames ---------------------------------------------------------
# Plasma draws a resizable frame from nine named SVG pieces. "mask-*" pieces
# tell KWin which area to blur; "currentColor" follows the color scheme, so the
# same glass works in light and dark mode.
STYLE = """<style type="text/css" id="current-color-scheme">
.ColorScheme-Background { color:#f3f6fb; }
.ColorScheme-Text { color:#1b1b1f; }
.ColorScheme-ButtonFocus { color:#0a6cff; }
.ColorScheme-ButtonBackground { color:#fbfcfe; }
</style>"""


def nine(prefix, r, ox, oy, piece, c=24):
    """Lay out nine pieces at (ox, oy); piece(x, y, w, h, kind) returns shapes."""
    xs, ws = [0, r, r + c], [r, c, r]
    names = [["topleft", "top", "topright"], ["left", "center", "right"],
             ["bottomleft", "bottom", "bottomright"]]
    out = []
    for j in range(3):
        for i in range(3):
            out.append(f'<g id="{prefix}{names[j][i]}">'
                       + piece(ox + xs[i], oy + xs[j], ws[i], ws[j], names[j][i])
                       + "</g>")
    return "\n".join(out)


def corner_path(x, y, r, kind, inset=0.0):
    """Quarter disc of radius r - inset sharing the frame corner's center."""
    q = r - inset
    cx = x + r if "left" in kind else x
    cy = y + r if "top" in kind else y
    sx = -1 if "left" in kind else 1
    sy = -1 if "top" in kind else 1
    sweep = 1 if sx * sy > 0 else 0
    return (f"M{cx} {cy} L{cx + sx * q} {cy} "
            f"A{q} {q} 0 0 {sweep} {cx} {cy + sy * q} Z")


def glass(fill_cls, fill_op, line_op, r):
    """Translucent fill plus a lighter 1px rim, like light on a glass edge."""
    def piece(x, y, w, h, kind):
        fill = f'class="{fill_cls}" fill="currentColor" fill-opacity="{fill_op}"'
        rim = f'class="ColorScheme-ButtonBackground" fill="currentColor" fill-opacity="{line_op}"'
        if kind == "center":
            return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" {fill}/>'
        if kind in ("top", "bottom", "left", "right"):
            s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" {fill}/>'
            rx, ry, rw, rh = x, y, w, h
            if kind == "top":
                rh = 1
            elif kind == "bottom":
                ry, rh = y + h - 1, 1
            elif kind == "left":
                rw = 1
            else:
                rx, rw = x + w - 1, 1
            return s + f'<rect x="{rx}" y="{ry}" width="{rw}" height="{rh}" {rim}/>'
        outer, inner = corner_path(x, y, r, kind), corner_path(x, y, r, kind, 1)
        return (f'<path d="{outer}" {fill}/>'
                f'<path d="{outer} {inner}" fill-rule="evenodd" {rim}/>')
    return piece


def solid_mask(r):
    def piece(x, y, w, h, kind):
        if "left" in kind and kind != "left" or "right" in kind and kind != "right":
            return f'<path d="{corner_path(x, y, r, kind)}" fill="#000"/>'
        return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#000"/>'
    return piece


def hints(prefix, m, x, y):
    out = []
    for i, side in enumerate(("top", "bottom", "left", "right")):
        w, h = (4, m) if side in ("top", "bottom") else (m, 4)
        out.append(f'<rect id="{prefix}hint-{side}-margin" x="{x + i * 20}" y="{y}" '
                   f'width="{w}" height="{h}" fill="#f0f" fill-opacity="0"/>')
    return "\n".join(out)


def svg(body, w=400, h=400):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
            f'viewBox="0 0 {w} {h}">\n<defs>{STYLE}</defs>\n{body}\n</svg>\n')


STRETCH = '<rect id="hint-stretch-borders" x="390" y="390" width="4" height="4" fill-opacity="0"/>'


def frame_svg(r, fill_op, line_op, margin):
    return svg("\n".join([
        nine("", r, 0, 0, glass("ColorScheme-Background", fill_op, line_op, r)),
        nine("mask-", r, 100, 0, solid_mask(r)),
        hints("", margin, 0, 120), STRETCH]))


def panel_svg(fill_op):
    """Taskbar: edge to edge, square, hairline highlight on its top edge only."""
    def piece(x, y, w, h, kind):
        s = (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" '
             f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{fill_op}"/>')
        if "top" in kind:
            s += f'<rect x="{x}" y="{y}" width="{w}" height="1" class="ColorScheme-ButtonBackground" fill="currentColor" fill-opacity="0.45"/>'
        return s

    def mask(x, y, w, h, kind):
        return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#000"/>'
    return svg("\n".join([nine("", 4, 0, 0, piece), nine("mask-", 4, 100, 0, mask),
                          hints("", 3, 0, 120), STRETCH]))


def tasks_svg():
    """Rounded hover plates with a short accent bar under running apps."""
    r, body = 6, []
    states = {"normal": (0.0, 0.35, "ColorScheme-Text"),
              "minimized": (0.0, 0.25, "ColorScheme-Text"),
              "focus": (0.60, 1.0, "ColorScheme-ButtonFocus"),
              "hover": (0.45, 0.5, "ColorScheme-ButtonFocus"),
              "attention": (0.60, 1.0, "ColorScheme-ButtonFocus")}
    plate = 'class="ColorScheme-ButtonBackground" fill="currentColor"'
    for n, (state, (op, bar, cls)) in enumerate(states.items()):
        def piece(x, y, w, h, kind, op=op, bar=bar, cls=cls):
            if kind in ("topleft", "topright", "bottomleft", "bottomright"):
                return f'<path d="{corner_path(x, y, r, kind)}" {plate} fill-opacity="{op}"/>'
            s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" {plate} fill-opacity="{op}"/>'
            if kind == "bottom":
                s += (f'<rect x="{x + 5}" y="{y + h - 3}" width="{w - 10}" height="3" rx="1.5" '
                      f'class="{cls}" fill="currentColor" fill-opacity="{bar}"/>')
            return s
        y = n * 60
        body.append(nine(f"{state}-", r, 0, y, piece))
        body.append(hints(f"{state}-", 4, 60, y))
    body.append(STRETCH)
    return svg("\n".join(body))


def tabbar_svg():
    """Plate behind a taskbar widget while its popup is open (4px inset)."""
    r, gap, body = 10, 4, []

    def piece(x, y, w, h, kind):
        s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill-opacity="0"/>'
        plate = 'class="ColorScheme-ButtonBackground" fill="currentColor" fill-opacity="0.6"'
        if kind in ("topleft", "topright", "bottomleft", "bottomright"):
            return s + f'<path d="{corner_path(x, y, r, kind, gap)}" {plate}/>'
        if kind == "top":
            y, h = y + gap, h - gap
        elif kind == "bottom":
            h -= gap
        elif kind == "left":
            x, w = x + gap, w - gap
        elif kind == "right":
            w -= gap
        return s + f'<rect x="{x}" y="{y}" width="{w}" height="{h}" {plate}/>'
    for n, side in enumerate(("", "north-", "south-", "east-", "west-")):
        body.append(nine(f"{side}active-tab-", r, 0, n * 60, piece))
        body.append(hints(f"{side}active-tab-", 4, 60, n * 60))
    body.append(STRETCH)
    return svg("\n".join(body))


def plasma_style():
    # Popups open over other windows, so their opacity is set by the worst case:
    # text stays at 4.5:1 or better over a black window in light mode and over a
    # white one in dark mode, which needs denser glass. The taskbar only ever
    # covers the wallpaper, so it can be clearer.
    for name, title, panel, popup in (("spirit-glass", "Spirit Glass", 0.50, 0.74),
                                      ("spirit-glass-dark", "Spirit Glass Dark", 0.60, 0.86)):
        base = SHARE / "plasma/desktoptheme" / name
        write(base / "metadata.json", f"""{{
    "KPlugin": {{
        "Authors": [{{ "Name": "Spirit OS" }}],
        "Description": "Frosted glass Plasma style",
        "Id": "{name}",
        "License": "GPL-3.0-or-later",
        "Name": "{title}",
        "Version": "1.1"
    }},
    "X-Plasma-API": "5.0"
}}
""")
        write(base / "plasmarc", """[ContrastEffect]
enabled=false

[BlurBehindEffect]
enabled=true

[AdaptiveTransparency]
enabled=false
""")
        # "translucent/" is used while the blur compositor is on; the base files
        # are more opaque so text stays readable if blur is ever unavailable.
        for sub, panel_op, pop_op in (("", 0.85, 0.94), ("translucent/", panel, popup)):
            write(base / f"{sub}widgets/panel-background.svg", panel_svg(panel_op))
            write(base / f"{sub}dialogs/background.svg", frame_svg(12, pop_op, 0.55, 8))
            write(base / f"{sub}widgets/background.svg", frame_svg(10, pop_op, 0.5, 8))
            write(base / f"{sub}widgets/tooltip.svg", frame_svg(8, pop_op, 0.5, 6))
        write(base / "widgets/tasks.svg", tasks_svg())
        write(base / "widgets/tabbar.svg", tabbar_svg())

# --- window decoration ------------------------------------------------------
def decoration():
    r = 10

    def deco(prefix, ox, op, rim):
        return nine(prefix, r, ox, 0, glass("ColorScheme-Background", op, rim, r))

    def flat(prefix, oy, op):
        return nine(prefix, 1, 0, oy, lambda x, y, w, h, k: (
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" '
            f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{op}"/>'))
    # Aurorae does not recolor its SVGs, so light and dark are separate themes.
    for name, bg, fg, dim, rim, op in (("SpiritGlass", "#f3f6fb", "#1b1b1f", "#42454d", 0.55, 0.74),
                                       ("SpiritGlassDark", "#1d2027", "#f5f5f7", "#b4b8c0", 0.18, 0.84)):
        base = SHARE / f"aurorae/themes/{name}"
        body = "\n".join([deco("decoration-", 0, op, rim),
                          deco("decoration-inactive-", 100, op, rim * 0.6),
                          nine("mask-", r, 200, 0, solid_mask(r)),
                          flat("decoration-maximized-", 100, op),
                          flat("decoration-maximized-inactive-", 140, op),
                          STRETCH])
        write(base / "decoration.svg", svg(
            body.replace('class="ColorScheme-Background" fill="currentColor"', f'fill="{bg}"')
                .replace('class="ColorScheme-ButtonBackground" fill="currentColor"', 'fill="#ffffff"')))
        glyphs = {
            "minimize": '<path d="M18.5 16.5h9" {s}/>',
            "maximize": '<rect x="18.5" y="11.5" width="9" height="9" rx="1.5" {s}/>',
            "restore": '<rect x="18.5" y="13.5" width="7" height="7" rx="1.5" {s}/><path d="M20.5 11.5h5a2 2 0 0 1 2 2v5" {s}/>',
            "close": '<path d="M18.5 11.5l9 9M27.5 11.5l-9 9" {s}/>',
        }
        for btn, glyph in glyphs.items():
            parts = []
            for n, (state, plate, pop, stroke) in enumerate([
                    ("active", fg, 0, fg), ("inactive", fg, 0, dim),
                    ("hover", "#c42b1c" if btn == "close" else fg, 1 if btn == "close" else 0.09,
                     "#ffffff" if btn == "close" else fg),
                    ("pressed", "#b2281a" if btn == "close" else fg, 0.9 if btn == "close" else 0.06,
                     "#ffffff" if btn == "close" else fg),
                    ("deactivated", fg, 0, "#8a8d94")]):
                s = f'fill="none" stroke="{stroke}" stroke-width="1" stroke-linecap="round"'
                # The close button sits in the corner: same arc as the window.
                shape = "M0 0H37A9 10 0 0 1 46 10V32H0Z" if btn == "close" else "M0 0H46V32H0Z"
                parts.append(f'<g id="{state}-center" transform="translate(0 {n * 40})">'
                             f'<rect width="46" height="32" fill-opacity="0"/>'
                             f'<path d="{shape}" fill="{plate}" fill-opacity="{pop}"/>'
                             + glyph.format(s=s) + "</g>")
            write(base / f"{btn}.svg", svg("\n".join(parts), 46, 200))
        rgb = lambda h: ",".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5))
        write(base / f"{name}rc", f"""[General]
ActiveTextColor={rgb(fg)},255
InactiveTextColor={rgb(dim)},255
Animation=120
TitleAlignment=Left
TitleVerticalAlignment=Center
UseTextShadow=false
Shadow=true
DecorationPosition=0

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=10
TitleEdgeRight=1
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=10
TitleEdgeRightMaximized=0
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=32
ButtonWidth=46
ButtonHeight=32
ButtonSpacing=0
ButtonMarginTop=0
ExplicitButtonSpacer=8
PaddingTop=0
PaddingBottom=0
PaddingLeft=0
PaddingRight=0
""")
        write(base / "metadata.desktop", f"""[Desktop Entry]
Name={name}
Comment=Frosted glass title bars
X-KDE-PluginInfo-Author=Spirit OS
X-KDE-PluginInfo-License=GPL-3.0-or-later
X-KDE-PluginInfo-Name={name}
X-KDE-PluginInfo-Version=1.0
""")


# --- logo -------------------------------------------------------------------
def logo():
    """A rising wisp: the Spirit OS mark and Start button."""
    write(SHARE / "icons/hicolor/scalable/apps/spirit-os.svg",
          """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="48" height="48">
<defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5fd0ff"/><stop offset="1" stop-color="#0a6cff"/></linearGradient>
<linearGradient id="b" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9be7ff"/><stop offset="1" stop-color="#3a6bff"/></linearGradient></defs>
<path d="M27 3c2 8-3 11-8 16s-9 10-6 17c3 6 9 9 15 8-6-2-10-7-9-12 1-6 7-8 10-14 3-5 2-11-2-15z" fill="url(#a)"/>
<path d="M33 17c1 6-3 9-6 13s-3 9 2 13c6-1 10-5 10-11 0-6-4-9-6-15z" fill="url(#b)" fill-opacity=".85"/>
</svg>
""")


# --- wallpapers -------------------------------------------------------------
def wallpaper(name, top, bottom, ribbons, seed):
    w, h = 3840, 2160
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    t = np.clip(0.75 * v + 0.25 * u, 0, 1)[..., None]
    img = np.array(top, np.float32) * (1 - t) + np.array(bottom, np.float32) * t
    rng = np.random.default_rng(seed)
    for i, color in enumerate(ribbons):
        f, p = 0.7 + 0.5 * rng.random(), rng.random() * 6.28
        center = 0.30 + 0.085 * i + 0.16 * np.sin(6.28 * f * u + p) * (0.4 + u)
        width = 0.05 + 0.10 * (0.5 + 0.5 * np.sin(3.1 * u + p * 1.7))
        d = (v - center) / width
        # sheet of glass: crisp bright upper edge, soft fade below
        body = np.where(d > 0, np.exp(-d * 1.1), 0.0)
        edge = np.exp(-(d / 0.03) ** 2)
        a = (0.42 * body)[..., None]
        img = img * (1 - a) + np.array(color, np.float32) * a
        img += (edge * 46)[..., None]
    img += rng.normal(0, 1.2, (h, w, 1)).astype(np.float32)  # avoid banding
    out = SHARE / f"wallpapers/{name}/contents/images"
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(
        out / "3840x2160.jpg", quality=92)
    write(out.parent.parent / "metadata.json", f"""{{
    "KPlugin": {{
        "Authors": [{{ "Name": "Spirit OS" }}],
        "Id": "{name}",
        "License": "CC-BY-SA-4.0",
        "Name": "{name}"
    }}
}}
""")


# --- color schemes ----------------------------------------------------------
EFFECTS = """[ColorEffects:Disabled]
Color=56,56,56
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color=112,111,110
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0
"""
LIGHT = dict(window="243,246,251", alt="236,240,247", view="255,255,255", button="251,252,254",
             fg="27,27,31", dim="66,69,77", accent="10,108,255", link="0,90,220",
             visited="112,74,186", negative="190,38,24", neutral="150,82,0", positive="14,112,58",
             select="10,108,255")
DARK = dict(window="29,32,39", alt="33,36,43", view="36,39,47", button="58,63,74",
            fg="245,245,247", dim="180,184,192", accent="76,160,255", link="110,178,255",
            visited="190,160,255", negative="255,130,120", neutral="255,185,90",
            positive="100,210,140", select="31,102,196")


def scheme(name, title, c):
    def group(g, c, bg):
        return f"""[Colors:{g}]
BackgroundNormal={bg}
BackgroundAlternate={c["alt"]}
ForegroundNormal={c["fg"]}
ForegroundInactive={c["dim"]}
ForegroundActive={c["link"]}
ForegroundLink={c["link"]}
ForegroundVisited={c["visited"]}
ForegroundNegative={c["negative"]}
ForegroundNeutral={c["neutral"]}
ForegroundPositive={c["positive"]}
DecorationFocus={c["accent"]}
DecorationHover={c["accent"]}
"""
    groups = [EFFECTS] + [group(g, c, c[bg]) for g, bg in (
        ("View", "view"), ("Window", "window"), ("Button", "button"), ("Tooltip", "window"),
        ("Header", "window"), ("Header][Inactive", "window"))]
    # Text drawn straight on the wallpaper (lock screen, sign-out) is always light on dark.
    groups.append(group("Complementary", DARK, DARK["window"]))
    groups.append(f"""[Colors:Selection]
BackgroundNormal={c["select"]}
BackgroundAlternate={c["select"]}
ForegroundNormal=255,255,255
ForegroundInactive=225,235,255
ForegroundActive=255,255,255
ForegroundLink=255,255,255
ForegroundVisited=225,235,255
ForegroundNegative=255,200,195
ForegroundNeutral=255,225,180
ForegroundPositive=200,255,220
DecorationFocus={c["accent"]}
DecorationHover={c["accent"]}
""")
    write(SHARE / f"color-schemes/{name}.colors", "\n".join(groups) + f"""
[General]
ColorScheme={name}
Name={title}
shadeSortColumn=true

[KDE]
contrast=3

[WM]
activeBackground={c["window"]}
activeForeground={c["fg"]}
activeBlend={c["window"]}
inactiveBackground={c["window"]}
inactiveForeground={c["dim"]}
inactiveBlend={c["window"]}
""")

plasma_style()
decoration()
logo()
wallpaper("SpiritDay", (196, 224, 255), (92, 150, 245),
          [(240, 250, 255), (140, 200, 255), (90, 160, 255), (150, 140, 255), (70, 110, 240)], 11)
wallpaper("SpiritNight", (16, 22, 48), (8, 10, 24),
          [(40, 90, 200), (70, 60, 190), (20, 120, 200), (110, 60, 190), (20, 50, 140)], 11)
scheme("SpiritLight", "Spirit Light", LIGHT)
scheme("SpiritDark", "Spirit Dark", DARK)
print("ok")

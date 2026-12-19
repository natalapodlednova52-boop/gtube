"""Generate the gtube iOS app icon set (AppIcon.appiconset).

Run from the project root:
    python scripts/make_icons.py

Design (1024x1024 master, opaque, no rounded corners — iOS masks it):
    * calm sage-to-deep-green diagonal gradient  #3E5949 -> #263B31
    * soft translucent "liquid glass" highlight in the upper-left area
    * large soft white Play triangle (#F5F8F3) with rounded corners
    * small muted red dot (#CC0000) near the lower-right edge of the triangle

Only Pillow is required (pip install pillow).
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

# --------------------------------------------------------------------------
# Paths
# --------------------------------------------------------------------------
ROOT = Path(__file__).resolve().parent.parent
XCASSETS = ROOT / "ios" / "App" / "Assets.xcassets"
APPICON = XCASSETS / "AppIcon.appiconset"

# --------------------------------------------------------------------------
# Master canvas (logical units are 1024x1024; rendered at supersampled size)
# --------------------------------------------------------------------------
MASTER = 1024
SS = 4  # supersampling factor
S = MASTER * SS

# Palette
BG_TOP_LEFT = (0x3E, 0x59, 0x49)   # #3E5949
BG_BOTTOM_RIGHT = (0x26, 0x3B, 0x31)  # #263B31
BG_MID = (
    (BG_TOP_LEFT[0] + BG_BOTTOM_RIGHT[0]) // 2,
    (BG_TOP_LEFT[1] + BG_BOTTOM_RIGHT[1]) // 2,
    (BG_TOP_LEFT[2] + BG_BOTTOM_RIGHT[2]) // 2,
)
PLAY_WHITE = (0xF5, 0xF8, 0xF3)    # #F5F8F3
ACCENT_RED = (0xCC, 0x00, 0x00)    # #CC0000
SHADOW = (9, 18, 14)

# Geometry (in 1024 logical units)
TRI_VERTS = [(392.0, 270.0), (392.0, 754.0), (792.0, 512.0)]
TRI_RADIUS = 58.0
DOT_CENTER = (648.0, 666.0)
DOT_RADIUS = 38.0

GLASS_ALPHA = 0.12
GLASS_SECONDARY_ALPHA = 0.055


def sc(v: float) -> float:
    """Scale a logical (1024-space) coordinate to the supersampled canvas."""
    return v * SS


# --------------------------------------------------------------------------
# Geometry helpers
# --------------------------------------------------------------------------
def _unit(vx: float, vy: float) -> tuple[float, float]:
    length = math.hypot(vx, vy)
    return (vx / length, vy / length) if length else (0.0, 0.0)


def rounded_polygon_points(
    verts: list[tuple[float, float]], radius: float, steps: int = 40
) -> list[tuple[float, float]]:
    """Return the outline of a convex polygon with circular rounded corners."""
    n = len(verts)
    out: list[tuple[float, float]] = []
    for i in range(n):
        px, py = verts[i]
        ax, ay = verts[i - 1]
        bx, by = verts[(i + 1) % n]
        u1 = _unit(ax - px, ay - py)
        u2 = _unit(bx - px, by - py)
        # Half of the interior angle at this vertex
        dot = max(-1.0, min(1.0, u1[0] * u2[0] + u1[1] * u2[1]))
        half = math.acos(dot) / 2.0
        tan_half = math.tan(half)
        # Offset from the vertex to arc tangent points and to the arc centre
        t = radius / tan_half
        dist_centre = radius / math.sin(half)
        bx_dir = _unit(u1[0] + u2[0], u1[1] + u2[1])
        ox = px + bx_dir[0] * dist_centre
        oy = py + bx_dir[1] * dist_centre

        t1 = (px + u1[0] * t, py + u1[1] * t)
        a1 = math.atan2(t1[1] - oy, t1[0] - ox)
        # Direction from arc centre toward the vertex (middle of the arc)
        a_mid = math.atan2(py - oy, px - ox)
        # Arc spans from a1 to a symmetric endpoint around a_mid
        # Endpoint angle on the other edge (mirror of a1 about a_mid)
        a2 = 2.0 * a_mid - a1
        # Normalise the sweep to the short way round
        delta = a2 - a1
        while delta > math.pi:
            delta -= 2.0 * math.pi
        while delta < -math.pi:
            delta += 2.0 * math.pi
        for k in range(steps + 1):
            ang = a1 + delta * (k / steps)
            out.append((ox + radius * math.cos(ang), oy + radius * math.sin(ang)))
    return out


def rotated_ellipse_points(
    cx: float, cy: float, rx: float, ry: float, angle_deg: float, steps: int = 220
) -> list[tuple[float, float]]:
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    pts = []
    for k in range(steps):
        th = 2.0 * math.pi * k / steps
        ex, ey = rx * math.cos(th), ry * math.sin(th)
        pts.append((cx + ex * ca - ey * sa, cy + ex * sa + ey * ca))
    return pts


# --------------------------------------------------------------------------
# Layer builders
# --------------------------------------------------------------------------
def make_gradient(size: int) -> Image.Image:
    """Diagonal two-stop gradient built from a 2x2 bilinear seed."""
    seed = Image.new("RGB", (2, 2))
    seed.putpixel((0, 0), BG_TOP_LEFT)
    seed.putpixel((1, 0), BG_MID)
    seed.putpixel((0, 1), BG_MID)
    seed.putpixel((1, 1), BG_BOTTOM_RIGHT)
    return seed.resize((size, size), Image.BICUBIC)


def apply_vignette(base: Image.Image, strength: float = 0.16) -> Image.Image:
    """Very soft radial darkening toward the corners for depth."""
    w, h = base.size
    rad = Image.radial_gradient("L").resize((w, h), Image.BICUBIC)
    rad = rad.point(lambda v: int(v * strength))
    dark = Image.new("RGB", base.size, (10, 20, 16))
    return Image.composite(dark, base, rad)


def blurred_layer(
    size: int,
    draw_fn,
    blur: float,
) -> Image.Image:
    """Draw white-on-black mask, blur it, return an 'L' mask."""
    mask = Image.new("L", (size, size), 0)
    dr = ImageDraw.Draw(mask)
    draw_fn(dr)
    if blur > 0:
        mask = mask.filter(ImageFilter.GaussianBlur(blur))
    return mask


def composite_alpha(base: Image.Image, mask: Image.Image, color, opacity: float) -> Image.Image:
    """Composite a solid color through an 'L' mask scaled by opacity (RGBA base)."""
    alpha = mask.point(lambda v: int(round(v * opacity)))
    layer = Image.new("RGBA", base.size, color + (0,))
    layer.putalpha(alpha)
    return Image.alpha_composite(base, layer)


def render_master() -> Image.Image:
    size = S

    # 1. Background gradient + subtle vignette
    bg = apply_vignette(make_gradient(size), strength=0.14)
    canvas = bg.convert("RGBA")

    # 2. Soft glass highlight in the upper-left area -----------------------
    #    Wide, rotated, heavily blurred oval with gentle falloff.
    def draw_main_glow(dr: ImageDraw.ImageDraw) -> None:
        pts = rotated_ellipse_points(
            sc(150.0), sc(-40.0), sc(620.0), sc(300.0), -16.0
        )
        dr.polygon([(sc_pt(p[0]), sc_pt(p[1])) for p in pts], fill=255)

    main_mask = blurred_layer(size, draw_main_glow, blur=sc(115.0))
    canvas = composite_alpha(canvas, main_mask, (255, 255, 255), GLASS_ALPHA)

    # Secondary, tighter specular streak higher up-left
    def draw_specular(dr: ImageDraw.ImageDraw) -> None:
        pts = rotated_ellipse_points(
            sc(235.0), sc(120.0), sc(330.0), sc(95.0), -22.0
        )
        dr.polygon([(sc_pt(p[0]), sc_pt(p[1])) for p in pts], fill=255)

    spec_mask = blurred_layer(size, draw_specular, blur=sc(70.0))
    canvas = composite_alpha(canvas, spec_mask, (255, 255, 255), GLASS_SECONDARY_ALPHA)

    # 3. Play triangle ------------------------------------------------------
    tri_logical = rounded_polygon_points(TRI_VERTS, TRI_RADIUS, steps=48)
    tri = [(sc(x), sc(y)) for x, y in tri_logical]

    # Soft drop shadow under the triangle
    def draw_tri_shadow(dr: ImageDraw.ImageDraw) -> None:
        shift_y = sc(16.0)
        dr.polygon([(x, y + shift_y) for x, y in tri], fill=255)

    shadow_mask = blurred_layer(size, draw_tri_shadow, blur=sc(34.0))
    canvas = composite_alpha(canvas, shadow_mask, SHADOW, 0.22)

    # Triangle fill (#F5F8F3) — draw on its own RGBA layer at full resolution
    tri_layer = Image.new("L", (size, size), 0)
    ImageDraw.Draw(tri_layer).polygon(tri, fill=255)
    tri_rgba = Image.new("RGBA", (size, size), PLAY_WHITE + (0,))
    tri_rgba.putalpha(tri_layer)
    canvas = Image.alpha_composite(canvas, tri_rgba)

    # 4. Red accent dot near the lower-right edge of the triangle -----------
    r = sc(DOT_RADIUS)
    cx, cy = sc(DOT_CENTER[0]), sc(DOT_CENTER[1])

    def draw_dot_shadow(dr: ImageDraw.ImageDraw) -> None:
        dr.ellipse(
            [cx - r, cy - r + sc(8.0), cx + r, cy + r + sc(8.0)], fill=255
        )

    dot_shadow = blurred_layer(size, draw_dot_shadow, blur=sc(16.0))
    canvas = composite_alpha(canvas, dot_shadow, SHADOW, 0.30)

    dot_layer = Image.new("L", (size, size), 0)
    ImageDraw.Draw(dot_layer).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    dot_rgba = Image.new("RGBA", (size, size), ACCENT_RED + (0,))
    dot_rgba.putalpha(dot_layer)
    canvas = Image.alpha_composite(canvas, dot_rgba)

    # 5. Downsample to the 1024 master and flatten to opaque RGB
    master = canvas.convert("RGB").resize((MASTER, MASTER), Image.LANCZOS)
    return master


def sc_pt(v: float) -> float:
    """Logical coordinate -> supersampled pixel coordinate."""
    return v * SS


# --------------------------------------------------------------------------
# Icon sizes and Contents.json
# --------------------------------------------------------------------------
# (filename, pixel size, size string, scale)
ICON_SPECS = [
    ("AppIcon-1024.png", 1024, None, None),          # ios-marketing
    ("Icon-20@2x.png", 40, "20x20", "2x"),
    ("Icon-20@3x.png", 60, "20x20", "3x"),
    ("Icon-29@2x.png", 58, "29x29", "2x"),
    ("Icon-29@3x.png", 87, "29x29", "3x"),
    ("Icon-40@2x.png", 80, "40x40", "2x"),
    ("Icon-40@3x.png", 120, "40x40", "3x"),
    ("Icon-60@2x.png", 120, "60x60", "2x"),
    ("Icon-60@3x.png", 180, "60x60", "3x"),
]


def build_contents() -> dict:
    images = [
        {
            "filename": "AppIcon-1024.png",
            "idiom": "ios-marketing",
            "scale": "1x",
            "size": "1024x1024",
        }
    ]
    for filename, _px, size_str, scale in ICON_SPECS[1:]:
        images.append(
            {
                "filename": filename,
                "idiom": "iphone",
                "scale": scale,
                "size": size_str,
            }
        )
    return {"images": images, "info": {"author": "xcode", "version": 1}}


def main() -> None:
    APPICON.mkdir(parents=True, exist_ok=True)

    master = render_master()
    assert master.size == (MASTER, MASTER)
    assert master.mode == "RGB"

    for filename, px, _size, _scale in ICON_SPECS:
        if px == MASTER:
            img = master
        else:
            img = master.resize((px, px), Image.LANCZOS)
        # Always save opaque RGB (no alpha channel, no rounded corners)
        img.convert("RGB").save(APPICON / filename, format="PNG", optimize=True)
        print(f"  {filename:<20} {px}x{px}")

    with open(APPICON / "Contents.json", "w", encoding="utf-8") as fh:
        json.dump(build_contents(), fh, indent=2, ensure_ascii=False)
        fh.write("\n")

    with open(XCASSETS / "Contents.json", "w", encoding="utf-8") as fh:
        json.dump({"info": {"author": "xcode", "version": 1}}, fh, indent=2)
        fh.write("\n")

    print(f"Icons written to: {APPICON}")


if __name__ == "__main__":
    main()

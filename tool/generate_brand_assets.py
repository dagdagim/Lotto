"""Renders the Nati Lotto launcher icon and splash images into assets/branding/.

The mark matches lib/core/widgets/nati_brand_mark.dart: an ink tile with an
italic Instrument Serif "N" (78% of the tile, aligned (-0.08, 0.12)) and a
vermilion dot (15% wide, 20% in from the top-right corner).

    python tool/generate_brand_assets.py
    dart run flutter_launcher_icons
    dart run flutter_native_splash:create
    python tool/generate_brand_assets.py --favicon   # after flutter_launcher_icons
    python tool/generate_brand_assets.py --admin     # admin web tab and home-screen icons

The first command also writes the Android notification icon (drawable-*/ic_stat_nati.png).

flutter_launcher_icons writes a 16x16 web/favicon.png, which is blurry on
high-density screens; --favicon replaces it with a 64x64 one.
"""

import sys

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "assets" / "fonts" / "InstrumentSerif-Italic.ttf"
OUT = ROOT / "assets" / "branding"

INK = (0x17, 0x15, 0x0F, 255)  # NatiColors.light.inkDark
PAPER = (0xF6, 0xF2, 0xEA, 255)  # NatiColors.light.onInkDark
VERMILION = (0xC8, 0x46, 0x2A, 255)  # NatiColors.light.accent
SUPERSAMPLE = 4


def draw_mark(
    canvas: Image.Image, tile: float, cx: float, cy: float, *, with_tile: bool, radius: float = 0.26, glyph=PAPER, dot=VERMILION
) -> None:
    """Draws the mark for a tile of side `tile` centred at (cx, cy)."""
    draw = ImageDraw.Draw(canvas)
    left, top = cx - tile / 2, cy - tile / 2
    if with_tile:
        draw.rounded_rectangle([left, top, left + tile, top + tile], radius=tile * radius, fill=INK)

    font_size = tile * 0.78
    font = ImageFont.truetype(str(FONT), round(font_size))
    ascent, descent = font.getmetrics()
    text_w = font.getlength("N")
    text_h = font_size  # Flutter `height: 1.0`
    # Flutter Align: offset = (1 + a) / 2 * (free space).
    box_left = left + (1 - 0.08) / 2 * (tile - text_w)
    box_top = top + (1 + 0.12) / 2 * (tile - text_h)
    baseline = box_top + text_h * ascent / (ascent + descent)
    draw.text((box_left, baseline), "N", font=font, fill=glyph, anchor="ls")

    size = tile * 0.15
    dot_right, dot_top = left + tile - tile * 0.2, top + tile * 0.2
    draw.ellipse([dot_right - size, dot_top, dot_right, dot_top + size], fill=dot)


def render_to(path: Path, size: int, *, background, tile_fraction: float, with_tile: bool, radius: float = 0.26) -> None:
    big = size * SUPERSAMPLE
    canvas = Image.new("RGBA", (big, big), background)
    draw_mark(canvas, big * tile_fraction, big / 2, big / 2, with_tile=with_tile, radius=radius)
    canvas.resize((size, size), Image.LANCZOS).save(path)
    print(f"wrote {path.relative_to(ROOT).as_posix()} ({size}x{size})")


def render(name: str, size: int, **kwargs) -> None:
    render_to(OUT / name, size, **kwargs)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    transparent = (0, 0, 0, 0)
    # iOS, legacy Android, web, Windows: full-bleed ink square; each platform applies its own corner mask.
    render("app_icon.png", 1024, background=INK, tile_fraction=1.0, with_tile=False)
    # Android adaptive icon foreground: the glyph inside the 66 dp safe circle of a 108 dp layer.
    render("app_icon_foreground.png", 1024, background=transparent, tile_fraction=0.70, with_tile=False)
    # Launch splash (treated as 4x): matches the in-app splash's 76 dp mark on the ink background.
    render("splash_logo.png", 400, background=transparent, tile_fraction=0.76, with_tile=False)
    # Android 12+ splash icon: 288 dp at 4x, content kept inside the 192 dp visible circle.
    render("splash_android12.png", 1152, background=transparent, tile_fraction=0.46, with_tile=False)
    # Rounded tile for README / store listing previews.
    render("brand_mark.png", 512, background=transparent, tile_fraction=1.0, with_tile=True)
    notification_icons()


def notification_icons() -> None:
    """Android status-bar icon: white silhouette on transparent (Android only uses alpha)."""
    white = (255, 255, 255, 255)
    for density, size in {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}.items():
        big = size * SUPERSAMPLE
        canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        draw_mark(canvas, big * 1.05, big / 2, big / 2, with_tile=False, glyph=white, dot=white)
        folder = ROOT / "android" / "app" / "src" / "main" / "res" / f"drawable-{density}"
        folder.mkdir(parents=True, exist_ok=True)
        render_path = folder / "ic_stat_nati.png"
        canvas.resize((size, size), Image.LANCZOS).save(render_path)
        print(f"wrote {render_path.relative_to(ROOT).as_posix()} ({size}x{size})")


def admin_icons() -> None:
    """Next.js admin (admin/src/app): tab favicon, PNG icon, and iOS home-screen icon."""
    app = ROOT / "admin" / "src" / "app"
    transparent = (0, 0, 0, 0)
    big = 256 * SUPERSAMPLE
    canvas = Image.new("RGBA", (big, big), transparent)
    draw_mark(canvas, big, big / 2, big / 2, with_tile=True, radius=0.22)
    tile = canvas.resize((256, 256), Image.LANCZOS)
    tile.save(app / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64)])
    print("wrote admin/src/app/favicon.ico (16-64)")
    render_to(app / "icon.png", 512, background=transparent, tile_fraction=1.0, with_tile=True, radius=0.22)
    # iOS rounds the corners itself and shows transparency as black: full-bleed ink.
    render_to(app / "apple-icon.png", 180, background=INK, tile_fraction=1.0, with_tile=False)


def favicon() -> None:
    render_to(ROOT / "web" / "favicon.png", 64, background=INK, tile_fraction=1.0, with_tile=False)


if __name__ == "__main__":
    if "--admin" in sys.argv:
        admin_icons()
    elif "--favicon" in sys.argv:
        favicon()
    else:
        main()

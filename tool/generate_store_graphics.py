"""Renders the store-listing graphics into store-listing/upload/.

- app_icon_512.png: the launcher icon at 512x512.
- feature_graphic_1024x500.png: promo banner in the app's ink/paper/vermilion style,
  with the home and auction-detail screenshots on the right.
- screenshots/: the eight phone captures, numbered in listing order.

Run `flutter test test/golden/capture_screenshots_test.dart` with
NATI_SCREENSHOT_DIR=store-listing/screenshots first.
"""
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
SHOTS = ROOT / "store-listing" / "screenshots"
OUT = ROOT / "store-listing" / "upload"

INK = (0x17, 0x15, 0x0F)
PAPER = (0xF6, 0xF2, 0xEA)
VERMILION = (0xC8, 0x46, 0x2A)
MUTED = (0xB9, 0xB2, 0xA4)

ORDER = [
    "03_home", "05_auction_detail", "06_bid_checkout", "07_bid_success",
    "04_auctions", "08_my_bids", "09_winners", "01_onboarding",
]


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *img.size), radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def phone(shot: str, height: int) -> Image.Image:
    img = Image.open(SHOTS / f"{shot}.png").convert("RGB")
    width = round(img.width * height / img.height)
    img = img.resize((width, height), Image.LANCZOS)
    bezel = 7
    frame = Image.new("RGB", (width + 2 * bezel, height + 2 * bezel), (0x2A, 0x27, 0x21))
    frame = rounded(frame, 30)
    frame.alpha_composite(rounded(img, 24), (bezel, bezel))
    return frame


def feature_graphic() -> None:
    w, h = 1024, 500
    scale = 2  # draw at 2x, then downsample for smooth text
    canvas = Image.new("RGBA", (w * scale, h * scale), INK + (255,))
    d = ImageDraw.Draw(canvas)
    s = lambda v: round(v * scale)

    # Brand mark tile + wordmark.
    d.rounded_rectangle((s(56), s(56), s(104), s(104)), s(12), fill=PAPER)
    d.text((s(80), s(81)), "N", font=font("InstrumentSerif-Italic.ttf", s(40)), fill=INK, anchor="mm")
    d.ellipse((s(92), s(88), s(99), s(95)), fill=VERMILION)
    d.text((s(118), s(80)), "Nati Lotto", font=font("Outfit-SemiBold.ttf", s(24)), fill=PAPER, anchor="lm")

    # Headline.
    serif = font("InstrumentSerif-Regular.ttf", s(62))
    serif_it = font("InstrumentSerif-Italic.ttf", s(62))
    d.text((s(56), s(150)), "One ticket,", font=serif, fill=PAPER)
    d.text((s(56), s(214)), "one bid.", font=serif_it, fill=VERMILION)
    body = font("Outfit-Regular.ttf", s(19))
    for i, line in enumerate(["Pick the lowest number nobody else picks", "and win cars, phones and more."]):
        d.text((s(58), s(312 + i * 28)), line, font=body, fill=MUTED)
    chip = font("Outfit-Medium.ttf", s(15))
    x = s(58)
    for label in ["Telebirr", "CBE Birr", "Chapa"]:
        tw = d.textlength(label, font=chip)
        d.rounded_rectangle((x, s(392), x + tw + s(28), s(424)), s(16), outline=(0x4A, 0x45, 0x3B), width=s(1.5))
        d.text((x + s(14), s(408)), label, font=chip, fill=PAPER, anchor="lm")
        x += tw + s(38)

    # Two phones on the right, the back one tilted.
    back = phone("05_auction_detail", s(430)).rotate(8, resample=Image.BICUBIC, expand=True)
    front = phone("03_home", s(460))
    for img, pos in [(back, (s(800), s(40))), (front, (s(600), s(60)))]:
        shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        shadow.putalpha(img.getchannel("A").point(lambda a: a * 0.55))
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(s(14))), (pos[0] + s(6), pos[1] + s(12)))
        canvas.alpha_composite(img, pos)

    canvas.convert("RGB").resize((w, h), Image.LANCZOS).save(OUT / "feature_graphic_1024x500.png", optimize=True)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    Image.open(ROOT / "assets" / "branding" / "app_icon.png").convert("RGBA").resize((512, 512), Image.LANCZOS).save(OUT / "app_icon_512.png", optimize=True)
    feature_graphic()
    dest = OUT / "screenshots"
    dest.mkdir(exist_ok=True)
    for i, shot in enumerate(ORDER, 1):
        shutil.copyfile(SHOTS / f"{shot}.png", dest / f"{i:02d}_{shot.split('_', 1)[1]}.png")


if __name__ == "__main__":
    main()

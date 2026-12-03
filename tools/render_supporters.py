"""Vyrenderuje content/supporters.txt do assets/supporters.bmp (ziariaci text na tmavom pozadi).

Pouzitie:  python tools/render_supporters.py
Potrebuje: pip install pillow
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "content" / "supporters.txt"
OUT = ROOT / "assets" / "supporters.bmp"
FONT_BOLD = str(ROOT / "assets" / "fonts" / "Poppins-Bold.ttf")
FONT_MED = str(ROOT / "assets" / "fonts" / "Poppins-Medium.ttf")

S = 2                      # supersampling
W = 640                    # vysledna sirka v px
BG = (12, 10, 24)
GOLD = (255, 214, 102)
GOLD_GLOW = (255, 140, 20)
HERO = (255, 244, 200)
HERO_GLOW = (255, 170, 40)
NOTE = (255, 196, 120)


def parse():
    hero, rest = [], []
    for line in SRC.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        is_hero = line.startswith("*")
        line = line.lstrip("*").strip()
        name, _, note = (p.strip() for p in line.partition("|"))
        (hero if is_hero else rest).append((name, note))
    return hero, rest


def glow_layer(size, draw_fn, color, radius, strength):
    mask = Image.new("L", size, 0)
    draw_fn(ImageDraw.Draw(mask))
    blurred = mask.filter(ImageFilter.GaussianBlur(radius))
    for _ in range(strength - 1):
        blurred = Image.eval(blurred, lambda v: min(255, int(v * 1.6)))
    layer = Image.new("RGB", size, color)
    return layer, blurred


def main():
    hero, rest = parse()
    w = W * S
    pad = 22 * S
    f_hero = ImageFont.truetype(FONT_BOLD, 34 * S)
    f_hero_note = ImageFont.truetype(FONT_MED, 15 * S)
    f_name = ImageFont.truetype(FONT_BOLD, 17 * S)
    f_note = ImageFont.truetype(FONT_MED, 12 * S)

    hero_h = len(hero) * (44 + 24) * S
    cols = 2
    rows = (len(rest) + cols - 1) // cols
    row_h = 30 * S
    h = pad + hero_h + (10 * S if hero else 0) + rows * row_h + pad

    items = []  # (xy, text, font, color, glow, anchor)
    y = pad
    for name, note in hero:
        items.append(((w // 2, y), name, f_hero, HERO, HERO_GLOW, "mt", 3))
        y += 44 * S
        if note:
            items.append(((w // 2, y), note, f_hero_note, NOTE, GOLD_GLOW, "mt", 1))
        y += 24 * S
    if hero:
        y += 10 * S
    col_w = (w - 2 * pad) // cols
    for i, (name, note) in enumerate(rest):
        c, r = i % cols, i // cols
        x = pad + c * col_w + col_w // 2
        if len(rest) % cols and i == len(rest) - 1:
            x = w // 2  # posledne meno v neuplnom riadku na stred
        yy = y + r * row_h
        text = f"{name}  –  {note}" if note else name
        # meno zvyraznene, poznamka jemnejsie
        nb = f_name.getbbox(name)
        full_w = nb[2] + (f_note.getbbox(f"  –  {note}")[2] if note else 0)
        x0 = x - full_w // 2
        items.append(((x0, yy), name, f_name, GOLD, GOLD_GLOW, "lt", 2))
        if note:
            items.append(((x0 + nb[2], yy + 5 * S), f"  –  {note}", f_note, NOTE, GOLD_GLOW, "lt", 1))

    img = Image.new("RGB", (w, h), BG)
    # jemny vignette/gradient
    grad = Image.new("L", (w, h), 0)
    gd = ImageDraw.Draw(grad)
    gd.ellipse((-w * 0.1, -h * 0.4, w * 1.1, h * 1.2), fill=70)
    grad = grad.filter(ImageFilter.GaussianBlur(60 * S))
    img.paste(Image.new("RGB", (w, h), (60, 30, 70)), (0, 0), grad)

    for xy, text, font, color, glow, anchor, strength in items:
        def drawer(d, xy=xy, text=text, font=font, anchor=anchor):
            d.text(xy, text, font=font, fill=255, anchor=anchor)
        for radius, st in ((14 * S, strength), (5 * S, strength)):
            layer, mask = glow_layer((w, h), drawer, glow, radius, st)
            img.paste(layer, (0, 0), mask)
        ImageDraw.Draw(img).text(xy, text, font=font, fill=color, anchor=anchor)

    # tenky zlaty ramik
    ImageDraw.Draw(img).rectangle((S, S, w - S - 1, h - S - 1), outline=(120, 80, 30), width=S)

    img = img.resize((W, h // S), Image.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT, "BMP")
    img.save(ROOT / "assets" / "supporters-preview.png")
    print(f"{OUT} {img.size}")


if __name__ == "__main__":
    main()

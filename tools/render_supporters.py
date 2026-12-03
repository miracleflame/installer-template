"""Vyrenderuje content/supporters.txt do assets/supporters.png
(ziariaci text na PRIEHLADNOM pozadi, aby splynul s instalatorom v svetlom aj tmavom rezime).

Pouzitie:  python tools/render_supporters.py
Potrebuje: pip install pillow
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "content" / "supporters.txt"
OUT = ROOT / "assets" / "supporters.png"
PREVIEW = ROOT / "assets" / "supporters-preview.png"
FONT_BOLD = str(ROOT / "assets" / "fonts" / "Poppins-Bold.ttf")
FONT_MED = str(ROOT / "assets" / "fonts" / "Poppins-Medium.ttf")

S = 2            # supersampling pri kresleni
SCALE = 2        # vysledok je 2x (ostry aj pri 200 % DPI, instalator ho zmensi)
W = 640          # logicka sirka v px
GLOW = (255, 150, 20)
TOP = (255, 236, 150)      # gradient pisma - hore
BOTTOM = (240, 150, 20)    # gradient pisma - dole
STROKE = (90, 40, 0)
NOTE_TOP = (255, 214, 150)
NOTE_BOTTOM = (220, 130, 40)
DASH = "–"


def parse():
    hero, rest = [], []
    for line in SRC.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        is_hero = line.startswith("*")
        name, _, note = (p.strip() for p in line.lstrip("*").strip().partition("|"))
        (hero if is_hero else rest).append((name, note))
    return hero, rest


def gradient_text(canvas, xy, text, font, anchor, top, bottom, stroke_w):
    """Text s vertikalnym gradientom, tmavym obrysom a ziarou."""
    w, h = canvas.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text(xy, text, font=font, anchor=anchor, fill=255)
    smask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(smask).text(xy, text, font=font, anchor=anchor, fill=255,
                               stroke_width=stroke_w, stroke_fill=255)
    bbox = smask.getbbox()
    if not bbox:
        return
    for radius, gain in ((12 * S, 1.3), (4 * S, 1.6)):
        g = smask.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: min(255, int(v * gain)))
        layer = Image.new("RGBA", (w, h), GLOW + (0,))
        layer.putalpha(g)
        canvas.alpha_composite(layer)
    stroke = Image.new("RGBA", (w, h), STROKE + (0,))
    stroke.putalpha(smask)
    canvas.alpha_composite(stroke)
    x0, y0, x1, y1 = bbox
    grad = Image.new("RGBA", (w, h), top + (0,))
    gd = ImageDraw.Draw(grad)
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        gd.line([(x0, y), (x1, y)], fill=c + (255,))
    fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fill.paste(grad, (0, 0), mask)
    canvas.alpha_composite(fill)


def main():
    hero, rest = parse()
    k = S * SCALE
    w = W * k
    pad = 18 * k
    f_hero = ImageFont.truetype(FONT_BOLD, 36 * k)
    f_hero_note = ImageFont.truetype(FONT_MED, 15 * k)
    f_name = ImageFont.truetype(FONT_BOLD, 17 * k)
    f_note = ImageFont.truetype(FONT_MED, 13 * k)

    cols = 2
    rows = (len(rest) + cols - 1) // cols
    row_h = 29 * k
    hero_block = (46 + 26) * k
    h = pad + len(hero) * hero_block + (8 * k if hero else 0) + rows * row_h + pad

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y = pad
    for name, note in hero:
        gradient_text(img, (w // 2, y + 36 * k), name, f_hero, "ms", TOP, BOTTOM, 2 * k)
        y += 46 * k
        if note:
            gradient_text(img, (w // 2, y + 16 * k), note, f_hero_note, "ms", NOTE_TOP, NOTE_BOTTOM, 1 * k)
        y += 26 * k
    if hero:
        y += 8 * k

    # Dva stlpce plnene zhora nadol. V kazdom stlpci su pomlcky presne pod sebou:
    # meno zarovnane doprava k pomlcke, poznamka zacina za nou.
    col_w = (w - 2 * pad) // cols
    gap = 7 * k
    columns = [rest[i * rows:(i + 1) * rows] for i in range(cols)]
    for c, items in enumerate(columns):
        if not items:
            continue
        name_w = max(f_name.getlength(n) for n, _ in items)
        notes = [f_note.getlength(f"{DASH} {t}") for _, t in items if t]
        block_w = name_w + gap + (max(notes) if notes else 0)
        axis = pad + c * col_w + (col_w - block_w) / 2 + name_w
        for r, (name, note) in enumerate(items):
            base = y + r * row_h + 21 * k
            gradient_text(img, (axis, base), name, f_name, "rs", TOP, BOTTOM, 1 * k)
            if note:
                gradient_text(img, (axis + gap, base), f"{DASH} {note}", f_note, "ls", NOTE_TOP, NOTE_BOTTOM, 1 * k)

    out = img.resize((W * SCALE, h // S), Image.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT, optimize=True)

    # nahlad na svetlom aj tmavom pozadi (pre README)
    half = out.resize((W, out.height // SCALE), Image.LANCZOS)
    prev = Image.new("RGBA", (W, half.height * 2), (255, 255, 255, 255))
    prev.paste((32, 32, 32, 255), (0, half.height, W, half.height * 2))
    prev.alpha_composite(half, (0, 0))
    prev.alpha_composite(half, (0, half.height))
    prev.convert("RGB").save(PREVIEW, optimize=True)
    print(f"{OUT} {out.size}")


if __name__ == "__main__":
    main()

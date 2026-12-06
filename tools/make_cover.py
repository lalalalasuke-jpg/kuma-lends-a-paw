"""投稿ページ用の表紙（630x500）を docs/store/images/cover_ja.png・cover_en.png に作る。
使い方（kuma-ranch で）: uv run --with pillow python tools/make_cover.py"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 630, 500
FONT = "fonts/NotoSansJP-Subset.ttf"  # ゲームと同じフォント
INK = (90, 70, 54)

bg = Image.open("art/pic/ranch_friends.jpg").convert("RGB")
s = max(W / bg.width, H / bg.height)
bg = bg.resize((int(bg.width * s), int(bg.height * s)), Image.LANCZOS)
bg = bg.crop(((bg.width - W) // 2, bg.height - H, (bg.width - W) // 2 + W, bg.height)).filter(ImageFilter.GaussianBlur(1.0))
kuma = Image.open("art/ch/kuma.png").convert("RGBA")
kuma = kuma.resize((int(kuma.width * 300 / kuma.height), 300), Image.LANCZOS)
uma = Image.open("art/ch/uma.png").convert("RGBA")
uma = uma.resize((int(uma.width * 290 / uma.height), 290), Image.LANCZOS)

for lang, lines, size in [("ja", ["くま紳士の", "牧場おてつだい"], 50), ("en", ["The Bear Gentleman", "Lends a Paw"], 40)]:
    im = bg.copy().convert("RGBA")
    im.alpha_composite(uma, (W - uma.width - 12, H - uma.height - 6))
    im.alpha_composite(kuma, (W - uma.width - kuma.width + 30, H - kuma.height - 2))
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, size)
    tw = max(d.textlength(l, font=f) for l in lines)
    d.rounded_rectangle((22, 26, 22 + tw + 44, 26 + 40 + len(lines) * (size + 16)), 22, fill=(255, 248, 236, 235), outline=(160, 82, 45), width=4)
    y = 46
    for l in lines:
        d.text((42, y), l, font=f, fill=INK)
        y += size + 16
    im.convert("RGB").save(f"docs/store/images/cover_{lang}.png")
print("ok")

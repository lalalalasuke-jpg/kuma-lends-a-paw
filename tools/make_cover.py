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

# note の見出し画像（1280x670）: docs/store/images/note-header.png
NW, NH = 1280, 670
nb = Image.open("art/pic/ranch_friends.jpg").convert("RGB")
s = max(NW / nb.width, NH / nb.height)
nb = nb.resize((int(nb.width * s), int(nb.height * s)), Image.LANCZOS)
nb = nb.crop(((nb.width - NW) // 2, (nb.height - NH) // 2, (nb.width - NW) // 2 + NW, (nb.height - NH) // 2 + NH)).filter(ImageFilter.GaussianBlur(1.2))
im = nb.convert("RGBA")
k2 = Image.open("art/ch/kuma.png").convert("RGBA")
k2 = k2.resize((int(k2.width * 520 / k2.height), 520), Image.LANCZOS)
u2 = Image.open("art/ch/uma.png").convert("RGBA")
u2 = u2.resize((int(u2.width * 500 / u2.height), 500), Image.LANCZOS)
im.alpha_composite(u2, (NW - u2.width - 30, NH - u2.height - 6))
im.alpha_composite(k2, (NW - u2.width - k2.width + 60, NH - k2.height))
d = ImageDraw.Draw(im)
fs = ImageFont.truetype(FONT, 34)
fb = ImageFont.truetype(FONT, 76)
lines = [("週末1本チャレンジ 5本目", fs), ("くま紳士の", fb), ("牧場おてつだい", fb), ("動物のお世話 × 出荷 × お話", fs)]
tw = max(d.textlength(t, font=f) for t, f in lines)
d.rounded_rectangle((50, 80, 50 + tw + 70, 80 + 400), 30, fill=(255, 248, 236, 238), outline=(160, 82, 45), width=5)
y = 112
for t, f in lines:
    d.text((85, y), t, font=f, fill=INK)
    y += (f.size + 26)
im.convert("RGB").save("docs/store/images/note-header.png")
print("note ok")

"""Uygulama simgesini üretir: Android mipmap'leri ve Play için 512 px simge.

Çalıştır: python -I tool/ikon.py  (proje kökünden)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

N = 1024
KOK = Path(__file__).resolve().parent.parent
FONT = "C:/Windows/Fonts/segoeuib.ttf"


def ciz() -> Image.Image:
    # Koyu çivitten açık çivite dikey geçiş (uygulamanın Colors.indigo temasıyla aynı aile).
    ust, alt = (40, 53, 147), (92, 107, 192)
    img = Image.new("RGB", (N, N))
    d = ImageDraw.Draw(img)
    for y in range(N):
        t = y / (N - 1)
        d.line([(0, y), (N, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(ust, alt)))

    # Ortada büyük beyaz soru işareti.
    f = ImageFont.truetype(FONT, 720)
    d.text((N / 2, N / 2 + 20), "?", font=f, fill="white", anchor="mm")

    # Sağ üstte "günün" vurgusu: kehribar daire içinde 10.
    # Daire maskeli başlatıcılarda kırpılmasın diye merkezden en fazla ~460 px uzakta kalır.
    cx, cy, r = 740, 290, 140
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 193, 7))
    d.text((cx, cy + 6), "10", font=ImageFont.truetype(FONT, 160), fill=(40, 53, 147), anchor="mm")
    return img


def profil() -> Image.Image:
    """Instagram profil fotoğrafı: daire kırpmada rozet kesilmesin diye her şey merkeze yakın."""
    img = Image.new("RGB", (N, N))
    d = ImageDraw.Draw(img)
    ust, alt = (40, 53, 147), (92, 107, 192)
    for y in range(N):  # simgeyle aynı zemin; ögeler küçültülüp merkeze toplandı
        t = y / (N - 1)
        d.line([(0, y), (N, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(ust, alt)))
    d.text((N / 2 - 40, N / 2 + 30), "?", font=ImageFont.truetype(FONT, 600), fill="white", anchor="mm")
    cx, cy, r = 650, 330, 115  # merkezden ~330 px: 512 px yarıçaplı dairenin içinde
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 193, 7))
    d.text((cx, cy + 5), "10", font=ImageFont.truetype(FONT, 130), fill=(40, 53, 147), anchor="mm")
    return img


def main() -> None:
    img = ciz()
    boyut = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for ad, px in boyut.items():
        hedef = KOK / f"android/app/src/main/res/mipmap-{ad}/ic_launcher.png"
        img.resize((px, px), Image.LANCZOS).save(hedef)
    # Durum çubuğu simgesi: Android yalnızca saydamlığı kullanır, bu yüzden saydam zemin üzerine beyaz "?".
    bildirim = {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}
    for ad, px in bildirim.items():
        b = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        ImageDraw.Draw(b).text((px / 2, px / 2), "?", font=ImageFont.truetype(FONT, round(px * 0.95)),
                               fill="white", anchor="mm")
        hedef = KOK / f"android/app/src/main/res/drawable-{ad}/ic_bildirim.png"
        hedef.parent.mkdir(exist_ok=True)
        b.save(hedef)
    magaza = KOK / "store"
    magaza.mkdir(exist_ok=True)
    img.resize((512, 512), Image.LANCZOS).save(magaza / "ikon-512.png")
    profil().resize((1080, 1080), Image.LANCZOS).save(magaza / "instagram-profil.png")
    # Kontrol için daire maskeli önizleme (Instagram'ın göstereceği hali).
    p = profil().resize((320, 320), Image.LANCZOS)
    maske = Image.new("L", p.size, 0)
    ImageDraw.Draw(maske).ellipse([0, 0, 319, 319], fill=255)
    onizleme = Image.new("RGB", p.size, "white")
    onizleme.paste(p, mask=maske)
    onizleme.save(magaza / "instagram-profil-onizleme.png")
    print("simge yazıldı:", ", ".join(boyut), "+ store/ikon-512.png")


if __name__ == "__main__":
    main()

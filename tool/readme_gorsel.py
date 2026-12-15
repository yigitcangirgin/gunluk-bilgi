"""README görselleri: kapak (1280x640, GitHub paylaşım önizlemesi ölçüsü) ve ekran görüntüleri.

Önce ekranları çek:  flutter test test/ekranlar_test.dart  (build/ekranlar/*.png)
Sonra:               python tool/readme_gorsel.py           (docs/img/*.png)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

KOK = Path(__file__).resolve().parent.parent
EKRAN = KOK / "build" / "ekranlar"
CIKTI = KOK / "docs" / "img"
KALIN = "C:/Windows/Fonts/segoeuib.ttf"
NORMAL = "C:/Windows/Fonts/segoeui.ttf"
KOYU, ACIK, AMBER = (40, 53, 147), (92, 107, 192), (255, 193, 7)


def zemin(w: int, h: int) -> Image.Image:
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(KOYU, ACIK)))
    return img


def telefon(ad: str, yukseklik: int) -> Image.Image:
    """Ekran görüntüsünü yuvarlak köşeli, koyu çerçeveli bir telefona yerleştirir (gölgesiyle)."""
    ekran = Image.open(EKRAN / f"{ad}.png").convert("RGB")
    cerceve, r = 10, 34
    eh = yukseklik - 2 * cerceve
    ekran = ekran.resize((round(ekran.width * eh / ekran.height), eh), Image.LANCZOS)
    w, h = ekran.width + 2 * cerceve, yukseklik
    golge_pay = 30
    tuval = Image.new("RGBA", (w + 2 * golge_pay, h + 2 * golge_pay), (0, 0, 0, 0))
    golge = Image.new("L", tuval.size, 0)
    ImageDraw.Draw(golge).rounded_rectangle(
        [golge_pay, golge_pay + 12, golge_pay + w, golge_pay + h + 12], r, fill=110)
    tuval.putalpha(golge.filter(ImageFilter.GaussianBlur(14)))
    tuval = Image.composite(Image.new("RGBA", tuval.size, (10, 14, 60, 255)), tuval, tuval)
    govde = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(govde).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=(18, 22, 70, 255))
    maske = Image.new("L", ekran.size, 0)
    ImageDraw.Draw(maske).rounded_rectangle([0, 0, ekran.width - 1, ekran.height - 1], r - cerceve, fill=255)
    govde.paste(ekran, (cerceve, cerceve), maske)
    tuval.alpha_composite(govde, (golge_pay, golge_pay))
    return tuval


def kapak() -> Image.Image:
    w, h = 1280, 640
    img = zemin(w, h).convert("RGBA")
    d = ImageDraw.Draw(img)

    ikon = Image.open(KOK / "store" / "ikon-512.png").convert("RGBA").resize((112, 112), Image.LANCZOS)
    m = Image.new("L", ikon.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, 111, 111], 26, fill=255)
    img.paste(ikon, (80, 150), m)
    d.text((80, 290), "Günlük Bilgi", font=ImageFont.truetype(KALIN, 72), fill="white")
    d.text((82, 385), "Her gün 10 soru. Her soruya 15 saniye.", font=ImageFont.truetype(NORMAL, 30), fill=(230, 233, 255))
    d.text((82, 425), "Serini koru, sonucunu paylaş.", font=ImageFont.truetype(NORMAL, 30), fill=(230, 233, 255))

    # Yarı saydam etiketler ayrı katmanda: RGBA üzerine doğrudan çizim saydamlığı karıştırmaz.
    katman = Image.new("RGBA", img.size, (0, 0, 0, 0))
    k = ImageDraw.Draw(katman)
    f = ImageFont.truetype(KALIN, 22)
    x = 82
    for etiket in ["Flutter", "Android", "Türkçe"]:
        tw = d.textlength(etiket, font=f)
        k.rounded_rectangle([x, 498, x + tw + 36, 540], 21, fill=(255, 255, 255, 40), outline=(255, 255, 255, 110))
        x += tw + 50
    img.alpha_composite(katman)
    x = 82
    for etiket in ["Flutter", "Android", "Türkçe"]:
        d.text((x + 18, 519), etiket, font=f, fill="white", anchor="lm")
        x += d.textlength(etiket, font=f) + 50

    # Üç telefon: ortadaki öne ve yukarı.
    yan, orta = 440, 500
    for ad, cx, ust in [("ana_once", 800, 140), ("oyun_dogru", 1110, 140)]:
        t = telefon(ad, yan)
        img.alpha_composite(t, (cx - t.width // 2, ust))
    t = telefon("oyun_kritik", orta)
    img.alpha_composite(t, (955 - t.width // 2, 50))
    return img.convert("RGB")


def main() -> None:
    CIKTI.mkdir(parents=True, exist_ok=True)
    kapak().save(CIKTI / "kapak.png", optimize=True)
    # README tablosu için ekranlar: 360 px genişlik, dosya boyutu küçük kalsın.
    for ad in ["ana_once", "oyun_soru", "oyun_kritik", "oyun_dogru", "ana_sonra", "cevaplar"]:
        e = Image.open(EKRAN / f"{ad}.png").convert("RGB")
        e.resize((360, round(e.height * 360 / e.width)), Image.LANCZOS).save(CIKTI / f"{ad}.png", optimize=True)
    print("yazıldı:", ", ".join(sorted(p.name for p in CIKTI.glob("*.png"))))


if __name__ == "__main__":
    main()

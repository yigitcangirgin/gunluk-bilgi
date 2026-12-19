"""Uygulamanın kısa ses efektlerini (assets/sesler/*.wav) sentezler.

Sesler kayıt değil, buradaki formüllerle üretilir: lisans sorunu yok, boyut küçük
(her biri birkaç KB). Değiştirmek için parametreleri düzenleyip yeniden çalıştırın:

    python tool/sesler.py
"""

import wave
from pathlib import Path

import numpy as np

ORNEK = 22050  # Hz
TEPE = 0.45  # en yüksek genlik; telefon hoparlöründe yüksek gelmesin
KLASOR = Path(__file__).resolve().parent.parent / "assets" / "sesler"


def nota(frekans: float, sure: float, sonum: float = 18.0, harmonik: float = 0.25) -> np.ndarray:
    """Hızlı yükselen, üstel sönen yumuşak bir nota (temel + bir oktav üst)."""
    t = np.arange(int(ORNEK * sure)) / ORNEK
    dalga = np.sin(2 * np.pi * frekans * t) + harmonik * np.sin(4 * np.pi * frekans * t)
    zarf = np.exp(-sonum * t) * np.minimum(1, t / 0.004)  # 4 ms atak: tıkırtı olmasın
    return dalga * zarf


def kaydir(frekans1: float, frekans2: float, sure: float) -> np.ndarray:
    """Frekansı süre boyunca kaydıran, yumuşatılmış kare dalga (yanlış cevap)."""
    n = int(ORNEK * sure)
    f = np.linspace(frekans1, frekans2, n)
    faz = 2 * np.pi * np.cumsum(f) / ORNEK
    dalga = np.tanh(3 * np.sin(faz)) * 0.6
    t = np.arange(n) / ORNEK
    return dalga * np.exp(-6 * t) * np.minimum(1, t / 0.005)


def ard(*parcalar: np.ndarray, bosluk: float = 0.0) -> np.ndarray:
    ara = np.zeros(int(ORNEK * bosluk))
    sonuc = []
    for p in parcalar:
        sonuc += [p, ara]
    return np.concatenate(sonuc[:-1])


def yaz(ad: str, ses: np.ndarray) -> None:
    ses = ses / np.max(np.abs(ses)) * TEPE
    veri = (ses * 32767).astype(np.int16)
    KLASOR.mkdir(parents=True, exist_ok=True)
    with wave.open(str(KLASOR / f"{ad}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(ORNEK)
        w.writeframes(veri.tobytes())


def main() -> None:
    yaz("dogru", ard(nota(1046.5, 0.09), nota(1318.5, 0.22, sonum=12)))  # Do6 → Mi6
    yaz("yanlis", kaydir(220, 165, 0.28))
    yaz("tik", nota(1600, 0.05, sonum=60, harmonik=0))
    yaz("kutu_dogru", nota(880, 0.09, sonum=40))
    yaz("kutu_yanlis", nota(330, 0.11, sonum=35))
    yaz("kutlama", ard(nota(523.3, 0.09), nota(659.3, 0.09), nota(784.0, 0.09), nota(1046.5, 0.45, sonum=6)))
    for p in sorted(KLASOR.glob("*.wav")):
        print(f"{p.name}: {p.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()

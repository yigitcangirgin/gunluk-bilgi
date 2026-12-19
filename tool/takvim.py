"""Günlük soru takvimini (assets/takvim.json) üretir ve günceller.

Takvim, soru kimliklerinin herkes için aynı ve kalıcı sırasıdır: g. gün takvimin
g. 10'luk dilimini oynar. Bu araç mevcut sırayı asla değiştirmez; bankaya eklenen
yeni soruları karıştırıp yalnızca sona ekler. Böylece yayımlanmış günler sabit kalır.

Uygulama takvim biterse başa sarar ve sarma, takvim uzunluğuna bağlıdır: o noktadan
sonra soru eklemek yayımlanmış günleri kaydırır. Bu yüzden araç takvimi her zaman
bugünden en az ILERI_GUN gün ileriyi kapsayacak kadar, bankanın yeniden karıştırılmış
turlarıyla açıkça uzatır. Her sürümden önce çalıştırılmalı (test bunu denetler).

Kullanım:
    python tool/takvim.py            # yeni soruları sona ekle (takvim yoksa oluştur)
    python tool/takvim.py --kontrol  # takvimde olup bankada olmayan kimlikleri listele
"""

import json
import random
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
BANKA = KOK / "assets" / "sorular.json"
TAKVIM = KOK / "assets" / "takvim.json"
TOHUM = 20261215  # 1. gün; her eklemede aynı tohum, yeni kimliklerin sırası kararlı
BASLANGIC = date(2026, 12, 15)  # 1. gün (lib/gunluk.dart ile aynı)
ILERI_GUN = 180  # test 120 günü şart koşar; arada pay var
SORU_SAYISI = 10


def bugun_gun() -> int:
    tr = datetime.now(timezone.utc) + timedelta(hours=3)
    return (tr.date() - BASLANGIC).days + 1


def main() -> int:
    banka = [s["id"] for s in json.loads(BANKA.read_text(encoding="utf-8"))]
    # Takvim soruları kimlikle seçer: aynı kimlik iki soruda olursa biri hiç çıkmaz.
    # Silinen bir sorunun kimliği de başka soruya verilmemeli: eski günler değişir.
    yinelenen = sorted({i for i in banka if banka.count(i) > 1})
    if yinelenen:
        print("Bankada birden fazla kez geçen kimlikler: " + ", ".join(yinelenen))
        return 1
    takvim = json.loads(TAKVIM.read_text(encoding="utf-8")) if TAKVIM.exists() else []

    if "--kontrol" in sys.argv:
        eksik = sorted(set(takvim) - set(banka))
        print("\n".join(eksik) if eksik else "Takvimdeki tüm kimlikler bankada.")
        return 0

    eski_uzunluk = len(takvim)
    bilinen = set(takvim)
    yeni = sorted(i for i in banka if i not in bilinen)
    random.Random(TOHUM + len(takvim)).shuffle(yeni)
    takvim += yeni

    # Takvimi bugünden ILERI_GUN gün ileriye kadar bankanın yeni turlarıyla uzat.
    hedef = (bugun_gun() + ILERI_GUN) * SORU_SAYISI
    tur = 0
    while len(takvim) < hedef:
        tekrar = sorted(set(banka))
        random.Random(TOHUM + len(takvim)).shuffle(tekrar)
        takvim += tekrar
        tur += 1

    if len(takvim) == eski_uzunluk:
        print(f"Değişiklik yok: {eski_uzunluk} kayıt.")
        return 0
    TAKVIM.write_text(json.dumps(takvim, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(yeni)} yeni kimlik, {tur} tekrar turu eklendi; toplam {len(takvim)} kayıt.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Günlük soru takvimini (assets/takvim.json) üretir ve günceller.

Takvim, soru kimliklerinin herkes için aynı ve kalıcı sırasıdır: g. gün takvimin
g. 10'luk dilimini oynar. Bu araç mevcut sırayı asla değiştirmez; bankaya eklenen
yeni soruları karıştırıp yalnızca sona ekler. Böylece yayımlanmış günler sabit kalır.

Kullanım:
    python tool/takvim.py            # yeni soruları sona ekle (takvim yoksa oluştur)
    python tool/takvim.py --kontrol  # takvimde olup bankada olmayan kimlikleri listele
"""

import json
import random
import sys
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
BANKA = KOK / "assets" / "sorular.json"
TAKVIM = KOK / "assets" / "takvim.json"
TOHUM = 20261215  # 1. gün; her eklemede aynı tohum, yeni kimliklerin sırası kararlı


def main() -> int:
    banka = [s["id"] for s in json.loads(BANKA.read_text(encoding="utf-8"))]
    takvim = json.loads(TAKVIM.read_text(encoding="utf-8")) if TAKVIM.exists() else []

    if "--kontrol" in sys.argv:
        eksik = sorted(set(takvim) - set(banka))
        print("\n".join(eksik) if eksik else "Takvimdeki tüm kimlikler bankada.")
        return 0

    bilinen = set(takvim)
    yeni = sorted(i for i in banka if i not in bilinen)
    random.Random(TOHUM + len(takvim)).shuffle(yeni)
    if not yeni:
        print(f"Değişiklik yok: {len(takvim)} kimlik.")
        return 0
    TAKVIM.write_text(json.dumps(takvim + yeni, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(yeni)} yeni kimlik eklendi, toplam {len(takvim) + len(yeni)}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

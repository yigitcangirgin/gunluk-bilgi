# Yol haritası

Hedef: Ocak 2027'nin ilk yarısında Google Play'de yayında olmak.

Kısaltılamayan tek süre, kişisel geliştirici hesapları için zorunlu **14 günlük kapalı test**. Bu yüzden kapalı test olabildiğince erken başlıyor ve geliştirme test sürerken devam ediyor. Google'ın üretim incelemesi genellikle 7 gün veya daha kısa sürüyor.

| Dönem | Aşama | Durum |
|---|---|---|
| 14 Ara | Proje iskeleti, ilk oynanabilir sürüm: günlük 10 soru, seri, paylaşım, soruyu bildir | ✅ |
| 15 Ara | Simge, imzalı sürüm (`.aab`), günlük hatırlatma, cevap açıklamaları, resimli paylaşım kartı | ✅ |
| 15 Ara | Soru başına 15 sn süre, yeni arayüz, 300 soru, kişiye özel soru sırası | ✅ |
| Ara (3. hafta) | Play Console hesabı, gizlilik politikası ve KVKK aydınlatma metni, 15–20 testçi | ⏳ |
| ~20 Ara | **Kapalı test başlar** (14 gün). Veri güvenliği, içerik derecelendirmesi ve hedef kitle formları | |
| 20 Ara – 3 Oca | Test sürerken: ilk açılış tanıtımı, istatistikler, ödüllü reklamlar (test birimleri), mağaza metinleri ve ekran görüntüleri | |
| ~3 Oca | **Üretim başvurusu** | |
| ~10 Oca | **Yayın**, gerçek reklam birimleri, sosyal medya tanıtımı | |

## Tasarım kararları

- **Hesap yok, sunucu yok:** Sorular uygulamanın içinde, seri ve sonuçlar telefonda tutuluyor. Sunucuya ancak soruları uzaktan güncellemek veya liderlik tablosu eklemek gerektiğinde geçilecek.
- **Kişiye özel soru sırası:** Her kurulum kendi rastgele tohumunu üretir. Herkes farklı sorular görür; aynı kişi gün boyu aynı 10 soruyu görür ve havuz bitene kadar tekrar görmez.
- **Kapalı test erken başlıyor:** Yeni özellikler test sürerken güncelleme olarak çıkar.
- **"Milyoner" formatından uzak durmak:** Para merdiveni ve joker yok.

## Bilinen kısıtlar

- "Soruyu bildir" şimdilik yalnızca cihazda kaydediyor; kapalı testten önce bir forma ya da sunucuya bağlanacak.
- Havuza soru eklendiğinde kişinin karışık sırası değişir; daha önce görülen birkaç soru tekrar çıkabilir. Görülen soruların kaydı tutularak çözülecek.
- Flutter'ın test aracı, yolunda kesme işareti (`'`) olan klasörlerde çalışmıyor. Böyle bir klasörde test ve derleme, kesme işareti içermeyen bir kısayol (junction) üzerinden çalıştırılmalı.

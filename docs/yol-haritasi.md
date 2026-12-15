# Günlük Bilgi: hızlandırılmış yol haritası

Hedef: yaklaşık **10 Ocak 2027**'de Google Play'de yayında olmak (ilk plan Şubat ortasıydı).

Kısaltılamayan tek süre, kişisel hesaplar için zorunlu **14 günlük kapalı test**. Plan bu yüzden kapalı testi olabildiğince erken başlatıyor; geliştirme test sürerken devam ediyor. Google'ın üretim incelemesi de "genellikle 7 gün veya daha kısa" sürüyor.

| Tarih | Yapılacak | Kim |
|---|---|---|
| ✅ 14 Ara | Flutter, Android SDK, proje iskeleti, ilk çalışan sürüm (10 soru, süre, seri, paylaşım kartı, soruyu bildir), 30 soru | Claude |
| 15–16 Ara | **Play geliştirici hesabı** aç (25 $, kimlik doğrulaması günler sürebilir). **APK'yı telefonda dene.** Uygulama adını TÜRKPATENT'te kontrol et. | Sen |
| 15–18 Ara | Soru bankasını 300+ soruya çıkar (LLM taslağı + kaynak linki), sen kontrol et. Simge, gizlilik politikası, KVKK aydınlatma metni. Yükleme anahtarı (keystore) ve imzalı `.aab`. | Claude + sen |
| 16–19 Ara | 15–20 testçi topla: aile, arkadaşlar, üniversite grupları, kanal izleyicileri. Her birinin Gmail adresi ve Android telefonu olmalı. | Sen |
| **~20 Ara** | **Kapalı testi başlat** (14 gün sayacı başlar). Play Console formları: veri güvenliği, içerik derecelendirmesi, hedef kitle. | Sen (Claude adım adım yönlendirir) |
| 20 Ara–3 Oca | Testçiler her gün oynar. En az 2 güncelleme: "arkadaşına meydan oku" ve haftalık lig. AdMob test reklamları. Mağaza metinleri ve ekran görüntüleri (`app-store-screenshots`). | Claude + sen |
| **~3 Oca** | **Üretim başvurusu** (inceleme ≤7 gün). | Sen |
| **~10 Oca** | **Yayın.** Kanalda "günün sorusu" Shorts'ları. Gerçek AdMob reklamları. | Sen |
| Ödeme eşiğine yaklaşınca | 20/B istisna belgesi. Önce mali müşavire danış: belge Bağ-Kur primini başlatıyor. | Sen |

## Hız için alınan kararlar

- **Hesap yok, sunucu yok:** sorular uygulamanın içinde, seri telefonda tutuluyor. Firestore'a ancak günlük soruları uzaktan güncellemek gerektiğinde geçilecek.
- **Kapalı test erken başlıyor:** 300 soru ve 2 güncelleme test sürerken yetişecek.
- **"Milyoner" formatından uzak:** para merdiveni yok, 50:50 / seyirci / telefon jokeri yok.

## Bilinen kısayollar

- "Soruyu bildir" şimdilik yalnızca telefonda kaydediyor; kapalı testten önce bir Google Form'a ya da sunucuya bağlanacak.
- 30 soruluk banka 3 günde biter ve başa döner; yayından önce en az 300 soru olmalı.
- Flutter'ın test aracı yoldaki kesme işaretini (`Mert's`) bozuyor. Test ve derleme `C:\dev\bilgi` kısayolundan (aynı klasör) çalıştırılıyor.

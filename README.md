<p align="center">
  <img src="docs/img/kapak.png" alt="Günlük Bilgi" width="100%">
</p>

# Günlük Bilgi

Her gün 10 soruluk bir Türkçe bilgi yarışması. Her soruya 15 saniye var, seri günden güne birikiyor ve sonuç tek dokunuşla resim olarak paylaşılıyor. Flutter ile yazıldı, Android için Google Play'e hazırlanıyor.

![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white)
![Sürüm](https://img.shields.io/badge/s%C3%BCr%C3%BCm-0.6.0-283593)

## Ekran görüntüleri

| Ana sayfa | Soru | Son 5 saniye |
|:---:|:---:|:---:|
| <img src="docs/img/ana_once.png" width="240"> | <img src="docs/img/oyun_soru.png" width="240"> | <img src="docs/img/oyun_kritik.png" width="240"> |
| **Doğru cevap** | **Günün sonucu** | **Cevaplar** |
| <img src="docs/img/oyun_dogru.png" width="240"> | <img src="docs/img/ana_sonra.png" width="240"> | <img src="docs/img/cevaplar.png" width="240"> |

## Özellikler

- **Günde 10 soru:** Bilim, tarih, coğrafya, matematik, edebiyat, sanat ve spordan 998 soruluk bir havuz.
- **Soru başına 15 saniye:** Halka sayaç yeşilden sarıya döner. Son 5 saniyede kırmızıya geçer, her saniye atar, ekran kenarları kızarır ve telefon hafifçe titrer.
- **Herkese farklı sorular:** Her kurulumun kendi soru sırası var. Aynı kişi gün boyu aynı 10 soruyu görür, havuz bitene kadar hiçbir soruyu tekrar görmez.
- **Seri ve seri dondurma:** Arka arkaya oynanan günler sayılır. Her 7 günlük seride bir dondurma kazanılır (en fazla 2); kaçırılan günü kapatır. 7, 30, 100 gibi eşiklerde kutlama gösterilir.
- **Resimli paylaşım kartı:** 1080×1920 boyutunda, Instagram hikâyesine ve WhatsApp'a uygun bir sonuç görseli.
- **Cevaplar ve kaynaklar:** Oyun bitince her sorunun doğru cevabı ve Vikipedi kaynağı gösterilir.
- **Günlük hatırlatma:** Saat 10:00'da bildirim gelir. O gün oynandıysa gelmez, seri varsa mesajda yazar.
- **İstatistikler:** Oyun sayısı, doğru oranı, en uzun seri, 0–10 doğru dağılımı ve kategori başarısı.
- **Ayarlar:** Hatırlatmayı açıp kapatma, hatırlatma saati, titreşim, gizlilik bilgisi. Kurallar ilk açılışta bir kez gösterilir.
- **Soruyu bildir:** Hatalı görünen bir soru, oyun sırasında bayrak simgesiyle işaretlenir.

## Nasıl çalışır

**Günün soruları.** Havuz, kurulumda üretilen rastgele bir tohumla bir kez karıştırılır. Her gün bu sıradan sıradaki 10'luk dilim alınır. Gün numarası Türkiye saatine (UTC+3) göre hesaplanır, yani yeni sorular gece yarısı gelir. Seçim cihazda yapılır, sunucu gerekmez; aynı gün için hep aynı sonucu verir.

**Süre.** Her soru 15 saniyelik bir `AnimationController` ile akar. Sayıdaki saniye, halkanın dolu kısmı ve son saniyelerdeki atış aynı animasyondan hesaplanır. Ayrı bir zamanlayıcı olmadığı için sayı ile halka birbirinden hiç kaymaz.

**Hatırlatmalar.** Her açılışta önümüzdeki 7 günün bildirimleri yeniden kurulur. Böylece kullanıcı birkaç gün uygulamayı açmasa da hatırlatmalar gelmeye devam eder. Telefon yeniden başlatılınca da korunurlar.

**Veri.** Hesap ve sunucu yok. Seri, son oynanan gün ve cevaplar `shared_preferences` ile cihazda tutulur.

## Teknolojiler

| Alan | Kullanılan |
|---|---|
| Uygulama | Flutter 3.50, Dart 3.14, Material 3 |
| Bildirim | `flutter_local_notifications`, `timezone` |
| Paylaşım | `share_plus`, `dart:ui` ile çizilen paylaşım kartı |
| Depolama | `shared_preferences` |
| Bağlantılar | `url_launcher` |
| Görseller | Python ve Pillow ile üretilen simge ve README görselleri |

## Proje yapısı

```
lib/
  main.dart              Ekranlar: ana sayfa, oyun, cevaplar
  gunluk.dart            Oyun mantığı: gün numarası, günün soruları, seri, hatırlatma zamanları
  hatirlatma.dart        Bildirim izni ve zamanlama
  paylasim_karti.dart    1080×1920 sonuç kartı
assets/
  sorular.json           Soru havuzu (998 soru, her biri kaynak linkli)
test/
  gunluk_test.dart       Oyun mantığı testleri
  paylasim_karti_test.dart
  ekranlar_test.dart     Gerçek ekranları PNG olarak çeker
tool/
  ikon.py                Uygulama simgesi, mağaza simgesi, profil görseli
  readme_gorsel.py       README kapağı ve ekran görüntüleri
docs/
  yol-haritasi.md        Yayın planı ve tasarım kararları
```

## Geliştirme

Gerekenler: Flutter 3.50+, Android SDK (platform 37), JDK 17.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

**İmzalı sürüm.** Yükleme anahtarı depoda yoktur. `android/key.properties` dosyası `storeFile`, `storePassword`, `keyAlias` ve `keyPassword` alanlarıyla oluşturulmalıdır (bu dosya `.gitignore` içindedir). Ardından:

```bash
flutter build appbundle --release    # Google Play için .aab
flutter build apk --release --split-per-abi
```

**Görselleri yeniden üretmek.** Ekran görüntüleri gerçek widget'lardan test sırasında çekilir:

```bash
flutter test test/ekranlar_test.dart  # build/ekranlar/*.png
python tool/readme_gorsel.py          # docs/img/*.png
python tool/ikon.py                   # Android simgeleri, store/ görselleri
```

## Soru havuzu

Sorular `assets/sorular.json` dosyasındadır. Her sorunun dört şıkkı, tek doğru cevabı ve cevabı doğrulayan bir Türkçe Vikipedi bağlantısı vardır. Doğru cevaplar dört şıkka eşit dağıtılır. Güncel rekorlar ve tartışmalı bilgiler gibi zamanla değişebilecek sorular havuza alınmaz.

```json
{
  "id": "c002",
  "kategori": "Coğrafya",
  "metin": "Tamamı Türkiye sınırları içinde kalan en uzun nehir hangisidir?",
  "secenekler": ["Fırat", "Sakarya", "Yeşilırmak", "Kızılırmak"],
  "dogru": 3,
  "kaynak": "https://tr.wikipedia.org/wiki/K%C4%B1z%C4%B1l%C4%B1rmak"
}
```

## Yol haritası

Yayın planı ve tasarım kararları [docs/yol-haritasi.md](docs/yol-haritasi.md) dosyasında. Sıradaki başlıklar: ilk açılış tanıtımı, istatistik ekranı, ödüllü reklamlar ve "Soruyu bildir"in bir sunucuya bağlanması.

## Lisans

Tüm hakları saklıdır. Kod ve soru havuzu izinsiz kopyalanamaz ve dağıtılamaz.

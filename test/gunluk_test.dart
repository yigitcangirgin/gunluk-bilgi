import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/gunluk.dart';

List<Soru> _banka(int n) => [
      for (var i = 0; i < n; i++)
        Soru(id: 's$i', metin: 'q$i', secenekler: const ['a', 'b'], dogru: 0, kategori: 'k', kaynak: 'x'),
    ];

void main() {
  test('soru bankasında her kimlik bir kez geçer (takvim kimlikle seçer)', () {
    final ids = [for (final s in jsonDecode(File('assets/sorular.json').readAsStringSync()) as List) s['id'] as String];
    final tekrar = [for (final id in ids.toSet()) if (ids.where((x) => x == id).length > 1) id];
    expect(tekrar, isEmpty);
  });

  test('gün numarası Türkiye gece yarısında değişir', () {
    // 14 Aralık 20:59 UTC = 23:59 TR -> hâlâ 0. gün; 21:00 UTC = 00:00 TR -> 1. gün
    expect(gunNumarasi(DateTime.utc(2026, 12, 14, 20, 59)), 0);
    expect(gunNumarasi(DateTime.utc(2026, 12, 14, 21, 0)), 1);
    expect(gunNumarasi(DateTime.utc(2026, 12, 16, 12)), 2);
  });

  List<String> ids(List<Soru> s) => s.map((s) => s.id).toList();

  test('herkese aynı gün aynı sorular, takvim sırasıyla', () {
    final banka = _banka(30);
    final takvim = [for (var i = 29; i >= 0; i--) 's$i'];
    expect(ids(gununSorulari(banka, 1, takvim: takvim)), [for (var i = 29; i >= 20; i--) 's$i']);
    expect(ids(gununSorulari(banka, 2, takvim: takvim)), [for (var i = 19; i >= 10; i--) 's$i']);
    // 30 kimlik 3 günde biter, 4. gün başa döner
    expect(ids(gununSorulari(banka, 4, takvim: takvim)), ids(gununSorulari(banka, 1, takvim: takvim)));
  });

  test('cikarilan soru diger gunleri kaydirmaz', () {
    final takvim = [for (var i = 0; i < 30; i++) 's$i'];
    final eksik = _banka(30)..removeWhere((s) => s.id == 's3');
    expect(gununSorulari(eksik, 1, takvim: takvim).length, 9);
    expect(ids(gununSorulari(eksik, 2, takvim: takvim)), [for (var i = 10; i < 20; i++) 's$i']);
  });

  test('bankaya yeni soru eklemek mevcut günleri değiştirmez', () {
    final takvim = [for (var i = 0; i < 30; i++) 's$i'];
    expect(ids(gununSorulari(_banka(40), 2, takvim: takvim)), ids(gununSorulari(_banka(30), 2, takvim: takvim)));
  });

  test('seri: dün oynadıysa artar, gün kaçarsa sıfırlanır, aynı gün sabit', () {
    int s(int? son, int seri, int bugun) => seriGuncelle(sonGun: son, seri: seri, dondurma: 0, bugun: bugun).seri;
    expect(s(null, 0, 5), 1);
    expect(s(4, 3, 5), 4);
    expect(s(5, 4, 5), 4);
    expect(s(2, 9, 5), 1);
  });

  test('seri dondurma: kaçan gün dondurmayla kapanır, 7. günde kazanılır, en fazla 2', () {
    // 1 gün kaçtı, 1 dondurma var: seri sürer, dondurma harcanır.
    var r = seriGuncelle(sonGun: 3, seri: 4, dondurma: 1, bugun: 5);
    expect((r.seri, r.dondurma, r.kullanilan), (5, 0, 1));
    // 2 gün kaçtı, 1 dondurma yetmez.
    r = seriGuncelle(sonGun: 2, seri: 4, dondurma: 1, bugun: 5);
    expect((r.seri, r.dondurma, r.kullanilan), (1, 1, 0));
    // 7. gün: dondurma kazanılır.
    r = seriGuncelle(sonGun: 4, seri: 6, dondurma: 0, bugun: 5);
    expect((r.seri, r.dondurma, r.kazanildi), (7, 1, true));
    // Elde 2 varken 14. gün: kazanılmaz.
    r = seriGuncelle(sonGun: 4, seri: 13, dondurma: 2, bugun: 5);
    expect((r.seri, r.dondurma, r.kazanildi), (14, 2, false));
    // Oynamadan önce: kaçan gün dondurmayla kapanıyorsa seri canlı görünür.
    expect(canliSeri(sonGun: 3, seri: 4, dondurma: 1, bugun: 5), 4);
    expect(canliSeri(sonGun: 3, seri: 4, dondurma: 0, bugun: 5), 0);
    expect(canliSeri(sonGun: 4, seri: 4, dondurma: 0, bugun: 5), 4);
    expect(canliSeri(sonGun: null, seri: 0, dondurma: 0, bugun: 5), 0);
  });

  group('hatırlatmalar', () {
    // 15 Aralık 06:00 UTC = 09:00 TR, hatırlatma saatinden önce
    final sabah = DateTime.utc(2026, 12, 15, 6);

    test('oynanmadıysa bugün 10:00 TR (07:00 UTC) dahil, 7 gün', () {
      final h = hatirlatmalar(sabah, bugunOynadi: false, seri: 3);
      expect(h.length, 7);
      expect(h.first.$1, DateTime.utc(2026, 12, 15, 7));
      expect(h.last.$1, DateTime.utc(2026, 12, 21, 7));
      expect(h.first.$2, contains('Serin 3 gün'));
      expect(h[1].$2, isNot(contains('Serin')));
    });

    test('ayarlanan saat Türkiye saatidir; gece yarısından sonrası önceki günün UTC akşamıdır', () {
      final h = hatirlatmalar(sabah, bugunOynadi: false, seri: 0, saat: 20, dakika: 30);
      expect(h.first.$1, DateTime.utc(2026, 12, 15, 17, 30));
      final gece = hatirlatmalar(sabah, bugunOynadi: true, seri: 0, saat: 1);
      expect(gece.first.$1, DateTime.utc(2026, 12, 15, 22)); // 16 Aralık 01:00 TR
    });

    test('bugün oynandıysa yarından başlar', () {
      final h = hatirlatmalar(sabah, bugunOynadi: true, seri: 4);
      expect(h.first.$1, DateTime.utc(2026, 12, 16, 7));
      expect(h.length, 7);
    });

    test('saat geçtiyse bugünkü atlanır; seri 0 ise seri mesajı yok', () {
      final aksam = DateTime.utc(2026, 12, 15, 18); // 21:00 TR
      final h = hatirlatmalar(aksam, bugunOynadi: false, seri: 0);
      expect(h.first.$1, DateTime.utc(2026, 12, 16, 7));
      expect(h.first.$2, isNot(contains('Serin')));
    });
  });

  test('yeni sorulara kalan süre: TR gece yarısına kadar', () {
    // 23:59:30 TR = 20:59:30 UTC -> 30 sn kaldı.
    expect(yeniSorulara(DateTime.utc(2026, 12, 20, 20, 59, 30)), const Duration(seconds: 30));
    // 00:00 TR tam -> tam 24 saat.
    expect(yeniSorulara(DateTime.utc(2026, 12, 20, 21)), const Duration(hours: 24));
    // 01:00 UTC = 04:00 TR -> 20 saat.
    expect(yeniSorulara(DateTime.utc(2026, 12, 31, 1)), const Duration(hours: 20));
  });

  test('sonuç kartı', () {
    expect(
      sonucKarti(gun: 7, cevaplar: [true, false, true], seri: 2),
      'Günlük Bilgi #7  2/3\n🟩🟥🟩\n🔥 2 günlük seri\nSen kaç yaparsın? $magazaLinki',
    );
  });

  test('istatistik: dağılım, kategori, en uzun seri ve JSON gidiş-dönüş', () {
    Soru s(String id, String kat) =>
        Soru(id: id, metin: id, secenekler: const ['a', 'b', 'c', 'd'], dogru: 0, kategori: kat, kaynak: '');
    final sorular = [s('1', 'Tarih'), s('2', 'Tarih'), s('3', 'Spor')];
    var ist = const Istatistik();
    expect(ist.basariYuzde, 0);
    ist = ist.ekle(sorular: sorular, secimler: [0, 1, null], seri: 3);
    ist = ist.ekle(sorular: sorular, secimler: [0, 0, 0], seri: 1);
    expect(ist.oyun, 2);
    expect(ist.enUzunSeri, 3);
    expect(ist.dagilim[1], 1);
    expect(ist.dagilim[3], 1);
    expect(ist.dogru, 4);
    expect(ist.basariYuzde, 67); // 4/6
    expect(ist.kategoriler['Tarih'], (3, 4));
    expect(ist.kategoriler['Spor'], (1, 2));
    final geri = Istatistik.fromJson(ist.toJson());
    expect(geri.oyun, 2);
    expect(geri.dagilim, ist.dagilim);
    expect(geri.kategoriler, ist.kategoriler);
    expect(Istatistik.fromJson('bozuk').oyun, 0);
    expect(Istatistik.fromJson(null).oyun, 0);
  });

  test('widget güncelleme zamanları: sonraki 7 Türkiye gece yarısı (UTC 21:00)', () {
    final z = geceYarilari(DateTime.utc(2026, 12, 18, 22, 30)); // TR 19 Aralık 01:30
    expect(z.length, 7);
    expect(z.first, DateTime.utc(2026, 12, 19, 21));
    expect(z.last, DateTime.utc(2026, 12, 25, 21));
  });

  group('alışkanlık gücü', () {
    test('ilk oyun ~%5, 13 gün üst üste tam %50', () {
      expect(gucGuncelle(guc: 0, sonGun: null, bugun: 1), closeTo(0.0519, 1e-4));
      var g = 0.0;
      for (var gun = 1; gun <= 13; gun++) {
        g = gucGuncelle(guc: g, sonGun: gun == 1 ? null : gun - 1, bugun: gun);
      }
      expect(g, closeTo(0.5, 1e-9));
    });

    test('13 gün kaçırınca yarıya iner, seri gibi sıfırlanmaz', () {
      expect(canliGuc(guc: 0.5, sonGun: 10, bugun: 24), closeTo(0.25, 1e-9));
      expect(canliGuc(guc: 0.5, sonGun: 10, bugun: 11), 0.5); // dün oynadı: azalmaz
      expect(canliGuc(guc: 0.5, sonGun: null, bugun: 11), 0);
    });

    test('aynı gün ikinci kez değişmez; eski kullanıcının başlangıcı seriden gelir', () {
      expect(gucGuncelle(guc: 0.3, sonGun: 5, bugun: 5), 0.3);
      expect(baslangicGucu(13), closeTo(0.5, 1e-9));
      expect(baslangicGucu(0), 0);
    });
  });

  group('aralıklı tekrar', () {
    final banka = [
      for (var i = 1; i <= 6; i++)
        Soru(id: 's$i', metin: 'q$i', secenekler: const ['a', 'b', 'c', 'd'], dogru: 0, kategori: 'k', kaynak: 'x'),
    ];

    test('yanlış ve süresi dolan soru ertesi gün 0. kutuda gelir', () {
      final d = tekrarKaydet({}, sorular: banka.sublist(0, 3), secimler: [0, 1, null], bugun: 10);
      expect(d, {'s2': (kutu: 0, gun: 11), 's3': (kutu: 0, gun: 11)});
    });

    test('doğru cevap kutuyu ilerletir, son kutudan sonra soru silinir', () {
      var d = <String, ({int kutu, int gun})>{'s1': (kutu: 0, gun: 11)};
      d = tekrarKaydet(d, sorular: [banka[0]], secimler: [0], bugun: 11);
      expect(d['s1'], (kutu: 1, gun: 14));
      d = tekrarKaydet({'s1': (kutu: 3, gun: 30)}, sorular: [banka[0]], secimler: [0], bugun: 30);
      expect(d.containsKey('s1'), isFalse);
    });

    test('tekrarda yanlış yapılan soru 0. kutuya döner', () {
      final d = tekrarKaydet({'s1': (kutu: 2, gun: 20)}, sorular: [banka[0]], secimler: [3], bugun: 20);
      expect(d['s1'], (kutu: 0, gun: 21));
    });

    test('zamanı gelenler gün ve kimliğe göre sıralı, en fazla 5, bankada olmayan atlanır', () {
      final d = {
        for (var i = 1; i <= 6; i++) 's$i': (kutu: 0, gun: i == 6 ? 99 : 5 - (i % 2)),
        'silinmis': (kutu: 0, gun: 1),
      };
      expect(tekrarSorulari(banka, d, 5).map((s) => s.id), ['s1', 's3', 's5', 's2', 's4']);
    });

    test('JSON gidiş-dönüş; bozuk kayıt boş sayılır', () {
      final d = {'s1': (kutu: 2, gun: 14)};
      expect(tekrarFromJson(tekrarJson(d)), d);
      expect(tekrarFromJson('{bozuk'), isEmpty);
      expect(tekrarFromJson(null), isEmpty);
    });
  });

  test('seri paylaşım metni seriyi ve mağaza linkini içerir', () {
    expect(seriPaylasimMetni(30), "Günlük Bilgi'de 30 günlük seri! 🔥\nSen de her gün 10 soruyla dene: $magazaLinki");
  });

  test('puanlama isteği: 3. oyundan sonra iyi bir günde, ömür boyu bir kez', () {
    expect(puanlamaZamani(oyun: 2, puan: 10, soruldu: false), isFalse);
    expect(puanlamaZamani(oyun: 3, puan: 6, soruldu: false), isFalse);
    expect(puanlamaZamani(oyun: 3, puan: 7, soruldu: false), isTrue);
    expect(puanlamaZamani(oyun: 5, puan: 9, soruldu: true), isFalse);
  });

  test('takvim bugünden en az 120 gün ileriyi kapsar (başa sarma yayımlanmış günleri kaydırır)', () {
    final takvim = jsonDecode(File('assets/takvim.json').readAsStringSync()) as List;
    expect(takvim.length, greaterThanOrEqualTo((gunNumarasi(DateTime.now()) + 120) * soruSayisi));
  });

  test('bugünün seçimleri yalnızca aynı soru setine aitse geçerli', () {
    final sorular = _banka(3);
    expect(gecerliSecimler(secimler: ['0', '-1', '1'], kayitliIdler: ['s0', 's1', 's2'], sorular: sorular), [0, null, 1]);
    // eski sürümden kalan kayıt: soru kimlikleri yok
    expect(gecerliSecimler(secimler: ['0', '-1', '1'], kayitliIdler: null, sorular: sorular), isNull);
    // başka sette oynanmış (güncelleme ya da çıkarılan soru)
    expect(gecerliSecimler(secimler: ['0', '-1', '1'], kayitliIdler: ['s0', 's9', 's2'], sorular: sorular), isNull);
    expect(gecerliSecimler(secimler: null, kayitliIdler: ['s0', 's1', 's2'], sorular: sorular), isNull);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/gunluk.dart';

List<Soru> _banka(int n) => [
      for (var i = 0; i < n; i++)
        Soru(id: 's$i', metin: 'q$i', secenekler: const ['a', 'b'], dogru: 0, kategori: 'k', kaynak: 'x'),
    ];

void main() {
  test('gün numarası Türkiye gece yarısında değişir', () {
    // 14 Aralık 20:59 UTC = 23:59 TR -> hâlâ 0. gün; 21:00 UTC = 00:00 TR -> 1. gün
    expect(gunNumarasi(DateTime.utc(2026, 12, 14, 20, 59)), 0);
    expect(gunNumarasi(DateTime.utc(2026, 12, 14, 21, 0)), 1);
    expect(gunNumarasi(DateTime.utc(2026, 12, 16, 12)), 2);
  });

  test('aynı gün herkese aynı sorular, ardışık günler çakışmaz', () {
    final banka = _banka(30);
    final g1 = gununSorulari(banka, 1).map((s) => s.id).toList();
    final g2 = gununSorulari(banka, 2).map((s) => s.id).toList();
    expect(gununSorulari(banka, 1).map((s) => s.id), g1);
    expect(g1.length, 10);
    expect(g1.toSet().intersection(g2.toSet()), isEmpty);
    // 30 soruluk banka 3 günde biter, 4. gün başa döner
    expect(gununSorulari(banka, 4).map((s) => s.id), g1);
  });

  test('seri: dün oynadıysa artar, gün kaçarsa sıfırlanır, aynı gün sabit', () {
    expect(yeniSeri(sonGun: null, seri: 0, bugun: 5), 1);
    expect(yeniSeri(sonGun: 4, seri: 3, bugun: 5), 4);
    expect(yeniSeri(sonGun: 5, seri: 4, bugun: 5), 4);
    expect(yeniSeri(sonGun: 2, seri: 9, bugun: 5), 1);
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

  test('sonuç kartı', () {
    expect(
      sonucKarti(gun: 7, cevaplar: [true, false, true], seri: 2),
      'Günlük Bilgi #7  2/3\n🟩🟥🟩\n🔥 2 günlük seri',
    );
  });
}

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

  test('aynı kişiye gün boyu aynı sorular, ardışık günler çakışmaz', () {
    final banka = _banka(30);
    List<String> gun(int g, [int tohum = 7]) => gununSorulari(banka, g, tohum: tohum).map((s) => s.id).toList();
    final g1 = gun(1);
    final g2 = gun(2);
    expect(gun(1), g1);
    expect(g1.length, 10);
    expect(g1.toSet().intersection(g2.toSet()), isEmpty);
    // 30 soruluk banka 3 günde biter, 4. gün başa döner
    expect(gun(4), g1);
  });

  test('farklı kişilere farklı sorular', () {
    final banka = _banka(300);
    final a = gununSorulari(banka, 1, tohum: 1).map((s) => s.id).toSet();
    final b = gununSorulari(banka, 1, tohum: 2).map((s) => s.id).toSet();
    expect(a, isNot(b));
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
      'Günlük Bilgi #7  2/3\n🟩🟥🟩\n🔥 2 günlük seri',
    );
  });
}

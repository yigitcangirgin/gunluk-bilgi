import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/ses.dart';

void main() {
  late List<Ses> calinan;
  Sesler yap({bool acik = true, bool sessiz = false}) => Sesler(
        acik: () => acik,
        sessizMod: () async => sessiz,
        calici: (s) async => calinan.add(s),
      );

  setUp(() => calinan = []);

  test('ayar açık ve telefon sessizde değilse çalar', () async {
    await yap().cal(Ses.dogru);
    expect(calinan, [Ses.dogru]);
  });

  test('ayarlardan kapatılınca çalmaz', () async {
    await yap(acik: false).cal(Ses.dogru);
    expect(calinan, isEmpty);
  });

  test('telefon sessiz ya da titreşimdeyse çalmaz', () async {
    await yap(sessiz: true).cal(Ses.yanlis);
    expect(calinan, isEmpty);
  });

  test('çalma hatası oyunu durdurmaz', () async {
    final s = Sesler(acik: () => true, sessizMod: () async => false, calici: (_) async => throw Exception('yok'));
    await s.cal(Ses.tik); // fırlatmamalı
  });

  test('her ses için bir dosya adı var', () {
    expect({for (final s in Ses.values) s.dosya}, hasLength(Ses.values.length));
    expect(Ses.kutuDogru.dosya, 'sesler/kutu_dogru.wav');
  });
}

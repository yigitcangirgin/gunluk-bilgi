// Uygulamanın gerçek ekranlarını PNG olarak build/ekranlar/ altına çeker
// (tanıtım videosu, README ve mağaza görselleri için). Windows fontları yoksa atlanır.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/gunluk.dart';
import 'package:gunluk_bilgi/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fontlar = 'C:/Windows/Fonts';
const _tohum = 7;

Future<void> _fontYukle(String aile, List<String> dosyalar) async {
  final l = FontLoader(aile);
  for (final d in dosyalar) {
    l.addFont(Future.value(ByteData.sublistView(File(d).readAsBytesSync())));
  }
  await l.load();
}

/// Telefon boyutu, gerçek gölgeler ve Android'deki Roboto yerine Segoe.
Future<void> _hazirla(WidgetTester tester) async {
  await _fontYukle('Roboto', ['$_fontlar/segoeui.ttf', '$_fontlar/seguisb.ttf', '$_fontlar/segoeuib.ttf']);
  await _fontYukle('MaterialIcons', ['C:/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  debugDisableShadows = false; // test gölgeleri düz siyah çizer; gerçek görünüm için aç
  addTearDown(() => debugDisableShadows = true);
  addTearDown(tester.view.reset);
}

// 50 KB üstü dosyayı Flutter ayrı isolate'te okur; sahte saatte bitmez, gerçek saatte oku.
Future<List<Soru>> _banka(WidgetTester tester) async {
  final json = (await tester.runAsync(() => rootBundle.loadString('assets/sorular.json')))!;
  return [for (final s in jsonDecode(json) as List) Soru.fromJson(s as Map<String, dynamic>)];
}

Widget _uygulama(GlobalKey anahtar, Widget ekran) => RepaintBoundary(
      key: anahtar,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: tema, home: ekran),
    );

Future<void> _cek(WidgetTester tester, GlobalKey anahtar, String ad) async {
  await tester.runAsync(() async {
    final sinir = anahtar.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final resim = await sinir.toImage(pixelRatio: 2.625);
    final png = await resim.toByteData(format: ui.ImageByteFormat.png);
    File('build/ekranlar/$ad.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// Ana sayfa bankayı ve simgeyi gerçek saatte yükler; bitene kadar bekler.
Future<void> _anaSayfayiAc(WidgetTester tester, GlobalKey anahtar) async {
  await tester.pumpWidget(_uygulama(anahtar, const AnaSayfa()));
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await tester.pump();
  final context = tester.element(find.byType(AnaSayfa));
  await tester.runAsync(() => precacheImage(const AssetImage('assets/ikon.png'), context));
  await tester.pump();
}

/// Bugünün sorularında 7/10 yapan seçimler: 3., 6. ve 9. soru yanlış.
List<int?> _secimler(List<Soru> sorular) =>
    [for (var i = 0; i < sorular.length; i++) i % 3 == 2 ? (sorular[i].dogru + 1) % 4 : sorular[i].dogru];

void main() {
  final fontVar = File('$_fontlar/segoeui.ttf').existsSync();
  final bugun = gunNumarasi(DateTime.now());

  testWidgets('oyun ekranı: soru, son saniyeler ve doğru cevap', (tester) async {
    await _hazirla(tester);
    final soru = (await _banka(tester)).firstWhere((s) => s.id == 'c002');
    final anahtar = GlobalKey();
    await tester.pumpWidget(_uygulama(anahtar, OyunEkrani(sorular: List.filled(10, soru))));
    await tester.pump(const Duration(seconds: 3)); // süre 12'ye insin
    await _cek(tester, anahtar, 'oyun_soru');

    await tester.pump(const Duration(milliseconds: 7100)); // kalan 5 sn: kırmızı, atışın tepesi
    await _cek(tester, anahtar, 'oyun_kritik');

    await tester.tap(find.text(soru.secenekler[soru.dogru]));
    await tester.pump(const Duration(milliseconds: 250));
    await _cek(tester, anahtar, 'oyun_dogru');

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox()); // animasyonu kapat
  }, skip: !fontVar);

  testWidgets('ana sayfa: oynamadan önce', (tester) async {
    await _hazirla(tester);
    SharedPreferences.setMockInitialValues({'tohum': _tohum, 'seri': 4, 'sonGun': bugun - 1});
    final anahtar = GlobalKey();
    await _anaSayfayiAc(tester, anahtar);
    expect(find.text('Başla'), findsOneWidget);
    await _cek(tester, anahtar, 'ana_once');
    await tester.pumpWidget(const SizedBox()); // geri sayım zamanlayıcısını kapat
  }, skip: !fontVar);

  testWidgets('ana sayfa: oynadıktan sonra ve cevaplar', (tester) async {
    await _hazirla(tester);
    final sorular = gununSorulari(await _banka(tester), bugun, tohum: _tohum);
    final secimler = _secimler(sorular);
    final cevaplar = [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru];
    SharedPreferences.setMockInitialValues({
      'tohum': _tohum,
      'seri': 5,
      'sonGun': bugun,
      'kart': sonucKarti(gun: bugun, cevaplar: cevaplar, seri: 5),
      'secimler': [for (final s in secimler) '$s'],
    });
    final anahtar = GlobalKey();
    await _anaSayfayiAc(tester, anahtar);
    expect(find.text('7/10'), findsOneWidget);
    await _cek(tester, anahtar, 'ana_sonra');

    await tester.pumpWidget(_uygulama(anahtar, SonucEkrani(sorular: sorular, secimler: secimler)));
    await tester.pump();
    await _cek(tester, anahtar, 'cevaplar');
    await tester.pumpWidget(const SizedBox());
  }, skip: !fontVar);
}

// Uygulamanın gerçek ekranlarını PNG olarak build/ekranlar/ altına çeker
// (tanıtım videosu ve mağaza görselleri için). Windows fontları yoksa atlanır.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/gunluk.dart';
import 'package:gunluk_bilgi/main.dart';
import 'package:material_ui/material_ui.dart';

const _fontlar = 'C:/Windows/Fonts';

Future<void> _fontYukle(String aile, List<String> dosyalar) async {
  final l = FontLoader(aile);
  for (final d in dosyalar) {
    l.addFont(Future.value(ByteData.sublistView(File(d).readAsBytesSync())));
  }
  await l.load();
}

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

void main() {
  final fontVar = File('$_fontlar/segoeui.ttf').existsSync();

  testWidgets('oyun ekranı: soru ve doğru cevap', (tester) async {
    await _fontYukle('Roboto', ['$_fontlar/segoeui.ttf', '$_fontlar/seguisb.ttf', '$_fontlar/segoeuib.ttf']);
    await _fontYukle('MaterialIcons', ['C:/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    debugDisableShadows = false; // test gölgeleri düz siyah çizer; gerçek görünüm için aç
    addTearDown(() => debugDisableShadows = true);
    addTearDown(tester.view.reset);

    // 50 KB üstü dosyayı Flutter ayrı isolate'te okur; sahte saatte bitmez, gerçek saatte oku.
    final banka = (await tester.runAsync(() => rootBundle.loadString('assets/sorular.json')))!;
    final soru = Soru.fromJson(
      (jsonDecode(banka) as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == 'c002'),
    );
    final anahtar = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: anahtar,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tema,
        home: OyunEkrani(sorular: List.filled(10, soru)),
      ),
    ));
    await tester.pump(); // görseller (ikon) yüklensin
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
}

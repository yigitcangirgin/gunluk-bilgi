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
import 'package:gunluk_bilgi/ses.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fontlar = 'C:/Windows/Fonts';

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

// Diskten okunur: rootBundle önbelleği önceki testin sahte saatinde kalan yüklemeyi
// döndürüp testi kilitleyebiliyor.
Future<List<String>> _takvim(WidgetTester tester) async =>
    List<String>.from(jsonDecode(File('assets/takvim.json').readAsStringSync()) as List);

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
    SharedPreferences.setMockInitialValues({'seri': 4, 'sonGun': bugun - 1, 'dondurma': 1});
    final anahtar = GlobalKey();
    await _anaSayfayiAc(tester, anahtar);
    expect(find.text('Başla'), findsOneWidget);
    await _cek(tester, anahtar, 'ana_once');
    await tester.pumpWidget(const SizedBox()); // geri sayım zamanlayıcısını kapat
  }, skip: !fontVar);

  testWidgets('ana sayfa: oynadıktan sonra ve cevaplar', (tester) async {
    await _hazirla(tester);
    final sorular = gununSorulari(await _banka(tester), bugun, takvim: await _takvim(tester));
    final secimler = _secimler(sorular);
    final cevaplar = [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru];
    SharedPreferences.setMockInitialValues({
      'seri': 5,
      'sonGun': bugun,
      'kart': sonucKarti(gun: bugun, cevaplar: cevaplar, seri: 5),
      'secimler': [for (final s in secimler) '$s'],
      'bugunSorular': [for (final s in sorular) s.id],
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
  testWidgets('ayarlar, istatistikler ve ilk açılış tanıtımı', (tester) async {
    await _hazirla(tester);
    SharedPreferences.setMockInitialValues({});
    final anahtar = GlobalKey();
    await _anaSayfayiAc(tester, anahtar);
    await tester.pump(const Duration(milliseconds: 400)); // pencere açılış animasyonu
    expect(find.text('Anladım'), findsOneWidget); // ilk açılışta kendiliğinden
    await _cek(tester, anahtar, 'tanitim');
    await tester.tap(find.text('Anladım'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ayarlar'));
    await tester.pumpAndSettle();
    expect(find.text('Hatırlatma saati'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    await _cek(tester, anahtar, 'ayarlar');
    await tester.tap(find.text('Titreşim'));
    await tester.pumpAndSettle();
    final kayit = await tester.runAsync(SharedPreferences.getInstance);
    expect(kayit!.titresim, isFalse);

    final banka = await _banka(tester);
    final sorular = gununSorulari(banka, bugun, takvim: await _takvim(tester));
    var ist = const Istatistik();
    for (final (i, seri) in [(0, 1), (1, 2), (2, 3), (3, 1), (4, 2)]) {
      final s = gununSorulari(banka, bugun - 10 + i, takvim: await _takvim(tester));
      ist = ist.ekle(sorular: s, secimler: [for (var j = 0; j < s.length; j++) j < 5 + i ? s[j].dogru : null], seri: seri);
    }
    ist = ist.ekle(sorular: sorular, secimler: _secimler(sorular), seri: 3);
    // Yeni anahtar: aynı MaterialApp yerinde kalırsa açık Ayarlar sayfası üstte kalır.
    final anahtar2 = GlobalKey();
    await tester.pumpWidget(_uygulama(anahtar2, IstatistikEkrani(istatistik: ist, seri: 3, gucYuzde: 64, bugunkuPuan: 7)));
    await tester.pump();
    await _cek(tester, anahtar2, 'istatistik');
    expect(find.text('6'), findsWidgets); // oyun sayısı
    expect(find.text('Alışkanlık gücü'), findsOneWidget);
    expect(find.text('%64'), findsWidgets); // bir kategorinin yüzdesi de tesadüfen %64 olabilir
    await tester.pumpWidget(const SizedBox());
  }, skip: !fontVar);
  testWidgets('seri kutlaması: dondurma serini korudu ve yenisi kazanıldı', (tester) async {
    await _hazirla(tester);
    final anahtar = GlobalKey();
    await tester.pumpWidget(_uygulama(
      anahtar,
      Builder(
        builder: (context) => Zemin(
          child: Center(
            child: TextButton(
              onPressed: () => seriKutlamasi(context, seri: 7, dondurma: 1, kazanildi: true, kullanilan: 1, paylas: () {}),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pump(); // açılış animasyonu bu karede başlar
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('7 günlük seri!'), findsOneWidget);
    await _cek(tester, anahtar, 'seri_kutlama');
  }, skip: !fontVar);

  testWidgets('seri bozulunca ana sayfa alışkanlık gücünü gösterir', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    // 4 gün kaçtı, dondurma yok: seri 0; güç 0,6 · çarpan⁴ ≈ %48.
    SharedPreferences.setMockInitialValues({'seri': 20, 'sonGun': bugun - 5, 'dondurma': 0, 'guc': 0.6});
    await _anaSayfayiAc(tester, GlobalKey());
    expect(find.text('Alışkanlığın %48 güçlü, kaldığın yerden devam'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('eski kullanıcının ilk oyunu: alışkanlık gücü eski seriden hesaplanır', (tester) async {
    await _hazirla(tester); // sonuç ekranı açılır; test fontuyla başlık taşar
    // Yeni sürüm: 'guc' yok. 40 günlük seri, 3 gün kaçtı, dondurma yok: oynayınca seri 1'e döner.
    SharedPreferences.setMockInitialValues({'seri': 40, 'sonGun': bugun - 4, 'dondurma': 0, 'tanitim': true});
    await _anaSayfayiAc(tester, GlobalKey());
    await tester.tap(find.text('Başla'));
    await tester.pump(); // oyun ekranı açılır, sayaç ilk karede başlar
    // Hiç cevap verilmez: her soruda süre dolar. Sayaç karelerle aktığı için saniye saniye ilerlenir.
    for (var i = 0; i < soruSayisi * (soruSuresi + 3); i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    final k = await SharedPreferences.getInstance();
    expect(k.getInt('seri'), 1);
    final beklenen = gucGuncelle(guc: baslangicGucu(40), sonGun: bugun - 4, bugun: bugun);
    expect(k.getDouble('guc'), closeTo(beklenen, 1e-9));
    await tester.pump(const Duration(seconds: 2)); // sonuç kareleri açılırken bekleyen süre
    await tester.pumpWidget(const SizedBox());
  }, skip: !fontVar);

  group('tekrar düğmesi', () {
    // Font gerekmez: yalnızca telefon boyutu, yazılar test fontuyla çizilir.
    Future<void> oynanmisGun(WidgetTester tester, {int? tekrarGun}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final banka = await _banka(tester);
      final sorular = gununSorulari(banka, bugun, takvim: await _takvim(tester));
      final secimler = _secimler(sorular);
      SharedPreferences.setMockInitialValues({
        'seri': 5,
        'sonGun': bugun,
        'kart': 'kart',
        'secimler': [for (final s in secimler) '$s'],
        'bugunSorular': [for (final s in sorular) s.id],
        'tekrar': tekrarJson({banka[0].id: (kutu: 0, gun: bugun), banka[1].id: (kutu: 1, gun: bugun - 2)}),
        'tekrarGun': ?tekrarGun,
      });
      await _anaSayfayiAc(tester, GlobalKey());
    }

    testWidgets('zamanı gelen yanlışlar sayıyla görünür', (tester) async {
      await oynanmisGun(tester);
      expect(find.text('Yanlışlarını tekrar et (2)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('bugün tekrar yapıldıysa görünmez', (tester) async {
      await oynanmisGun(tester, tekrarGun: bugun);
      expect(find.textContaining('Yanlışlarını tekrar et'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  Future<void> pencereAc(WidgetTester tester, Future<void> Function(BuildContext) ac) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => TextButton(onPressed: () => ac(context), child: const Text('aç'))),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
  }

  testWidgets('seri kilometre taşında Paylaş var, yalnız dondurma kazanınca yok', (tester) async {
    var paylasildi = 0;
    await pencereAc(tester, (c) => seriKutlamasi(c, seri: 7, dondurma: 1, kazanildi: true, kullanilan: 0, paylas: () => paylasildi++));
    expect(find.text('Paylaş'), findsOneWidget);
    await tester.tap(find.text('Paylaş'));
    await tester.pumpAndSettle();
    expect(paylasildi, 1);

    await pencereAc(tester, (c) => seriKutlamasi(c, seri: 8, dondurma: 1, kazanildi: true, kullanilan: 0, paylas: () {}));
    expect(find.text('Paylaş'), findsNothing);
  });

  testWidgets('10/10 kutlaması paylaşım geri çağrısını bir kez çalıştırır', (tester) async {
    var paylasildi = 0;
    await pencereAc(tester, (c) => tamPuanKutlamasi(c, soruSayisi: 10, paylas: () => paylasildi++));
    expect(find.text('10/10! Kusursuz gün'), findsOneWidget);
    await tester.tap(find.text('Paylaş'));
    await tester.pumpAndSettle();
    expect(paylasildi, 1);
    expect(find.text('10/10! Kusursuz gün'), findsNothing);
  });

  testWidgets('9 soruluk bir günde tam puan 9/9 diye kutlanır', (tester) async {
    await pencereAc(tester, (c) => tamPuanKutlamasi(c, soruSayisi: 9, paylas: () {}));
    expect(find.text('9/9! Kusursuz gün'), findsOneWidget);
    expect(find.text('10/10! Kusursuz gün'), findsNothing);
  });

  testWidgets('paylaşım başarısız olursa çökmez, kısa bir uyarı gösterir', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => guvenliPaylas(context, () async => throw Exception('paylaşım yok')),
            child: const Text('paylaş'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('paylaş'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Paylaşılamadı, tekrar dene.'), findsOneWidget);
  });

  testWidgets('kilometre taşında alev büyür ve kutlama sesi çalar; yalnız dondurmada sessiz', (tester) async {
    final calinan = <Ses>[];
    final sesler = Sesler(acik: () => true, sessizMod: () async => false, calici: (s) async => calinan.add(s));
    await pencereAc(tester,
        (c) => seriKutlamasi(c, seri: 30, dondurma: 1, kazanildi: false, kullanilan: 0, paylas: () {}, sesler: sesler));
    expect(find.byType(BuyuyenAlev), findsOneWidget);
    expect(calinan, [Ses.kutlama]);
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();

    calinan.clear();
    await pencereAc(tester,
        (c) => seriKutlamasi(c, seri: 8, dondurma: 1, kazanildi: true, kullanilan: 0, paylas: () {}, sesler: sesler));
    expect(find.byType(BuyuyenAlev), findsNothing);
    expect(calinan, isEmpty);
  });

  testWidgets('10/10 kutlamasında konfeti yağar ve kutlama sesi çalar', (tester) async {
    final calinan = <Ses>[];
    final sesler = Sesler(acik: () => true, sessizMod: () async => false, calici: (s) async => calinan.add(s));
    await pencereAc(tester, (c) => tamPuanKutlamasi(c, soruSayisi: 10, paylas: () {}, sesler: sesler));
    expect(find.byType(Konfeti), findsOneWidget);
    expect(calinan, [Ses.kutlama]);
  });

  testWidgets('yanlış şık sarsılır ve sesi çalar, doğru şık doğru sesini çalar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // telefon boyutu
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final calinan = <Ses>[];
    final sesler = Sesler(acik: () => true, sessizMod: () async => false, calici: (s) async => calinan.add(s));
    const soru = Soru(id: 'x', metin: 'Soru?', secenekler: ['Bir', 'İki', 'Üç', 'Dört'], dogru: 0, kategori: 'Bilim', kaynak: '');
    await tester.pumpWidget(MaterialApp(home: OyunEkrani(sorular: const [soru, soru], titresim: false, sesler: sesler)));
    // İki şık da seçilince aynı oranda büyür; sarsıntı ikisinin hizasını bozar.
    double kayma() => tester.getTopLeft(find.text('İki')).dx - tester.getTopLeft(find.text('Bir')).dx;
    await tester.tap(find.text('İki'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 60));
    expect(kayma().abs(), greaterThan(1)); // sarsılıyor
    await tester.pump(const Duration(milliseconds: 400));
    expect(kayma(), closeTo(0, 0.01)); // yerine döndü
    expect(calinan, [Ses.yanlis]);

    await tester.pump(const Duration(seconds: 1)); // sonraki soru
    await tester.tap(find.text('Bir'));
    await tester.pump();
    expect(calinan, [Ses.yanlis, Ses.dogru]);
    await tester.pump(const Duration(seconds: 1));
  });

  group('sonucun açılışı', () {
    final sorular = [
      for (var i = 0; i < 10; i++)
        Soru(id: 'q$i', metin: 'q', secenekler: const ['a', 'b'], dogru: 0, kategori: 'k', kaynak: ''),
    ];
    final secimler = [for (var i = 0; i < 10; i++) i % 3 == 2 ? 1 : 0]; // 7/10

    testWidgets('kutular sırayla açılır, puan sayar, her kutu sesini çalar', (tester) async {
      final calinan = <Ses>[];
      final sesler = Sesler(acik: () => true, sessizMod: () async => false, calici: (s) async => calinan.add(s));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SonucOzeti(sorular: sorular, secimler: secimler, acilis: true, sesler: sesler)),
      ));
      expect(find.text('0/10'), findsOneWidget);
      await tester.pump(SonucOzeti.acilisSuresi(10) ~/ 2);
      expect(find.text('7/10'), findsNothing);
      await tester.pump(SonucOzeti.acilisSuresi(10));
      expect(find.text('7/10'), findsOneWidget);
      expect(calinan, [for (var i = 0; i < 10; i++) i % 3 == 2 ? Ses.kutuYanlis : Ses.kutuDogru]);
    });

    testWidgets('açılış yoksa sonuç hemen ve sessiz görünür', (tester) async {
      final calinan = <Ses>[];
      final sesler = Sesler(acik: () => true, sessizMod: () async => false, calici: (s) async => calinan.add(s));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SonucOzeti(sorular: sorular, secimler: secimler, sesler: sesler)),
      ));
      expect(find.text('7/10'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(calinan, isEmpty);
    });
  });
}

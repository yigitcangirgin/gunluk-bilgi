import 'dart:typed_data';
import 'dart:ui' as ui;

import 'gunluk.dart' show uygulamaAdi;

/// Instagram hikâyesi boyutu.
const kartGenislik = 1080.0;
const kartYukseklik = 1920.0;

/// Kartın altında görünür; hesap açılınca doldurulacak (ör. '@gunlukbilgi').
const instagramHesabi = '';

const _ust = ui.Color(0xFF283593); // simgeyle aynı çivit geçişi
const _alt = ui.Color(0xFF5C6BC0);
const _kehribar = ui.Color(0xFFFFC107);
const _yesil = ui.Color(0xFF66BB6A);
const _kirmizi = ui.Color(0xFFEF5350);
const _beyaz = ui.Color(0xFFFFFFFF);

/// Sonuç kartını PNG olarak çizer. Emoji yerine kareler çizilir: emoji fontu
/// telefona göre değişiyor, çizilen kare her yerde aynı görünür.
Future<Uint8List> kartResmi({required int gun, required List<bool> cevaplar, required int seri}) async {
  final kayit = ui.PictureRecorder();
  final c = ui.Canvas(kayit);
  const w = kartGenislik, h = kartYukseklik;

  c.drawRect(
    const ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()..shader = ui.Gradient.linear(ui.Offset.zero, const ui.Offset(0, h), [_ust, _alt]),
  );

  _yazi(c, uygulamaAdi, 300, 96, _beyaz);
  _yazi(c, '#$gun', 430, 72, _kehribar);

  final dogru = cevaplar.where((d) => d).length;
  _yazi(c, '$dogru/${cevaplar.length}', 620, 260, _beyaz);

  // Kareler 5'li satırlar halinde, ortalanmış.
  const kare = 130.0, bosluk = 26.0, satirda = 5;
  const satirGenislik = satirda * kare + (satirda - 1) * bosluk;
  for (var i = 0; i < cevaplar.length; i++) {
    final x = (w - satirGenislik) / 2 + (i % satirda) * (kare + bosluk);
    final y = 1000 + (i ~/ satirda) * (kare + bosluk);
    c.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, kare, kare), const ui.Radius.circular(24)),
      ui.Paint()..color = cevaplar[i] ? _yesil : _kirmizi,
    );
  }

  _yazi(c, 'Seri: $seri gün', 1380, 72, _kehribar);
  _yazi(c, 'Sen de oyna!', 1600, 64, _beyaz);
  _yazi(c, instagramHesabi.isEmpty ? "Google Play'de: Günlük Bilgi" : instagramHesabi, 1690, 52,
      _beyaz.withValues(alpha: 0.85));

  final resim = await kayit.endRecording().toImage(w.toInt(), h.toInt());
  final png = await resim.toByteData(format: ui.ImageByteFormat.png);
  resim.dispose();
  return png!.buffer.asUint8List();
}

void _yazi(ui.Canvas c, String metin, double y, double boyut, ui.Color renk) {
  final b = ui.ParagraphBuilder(ui.ParagraphStyle(
    textAlign: ui.TextAlign.center,
    // Android'in sistem fontu; önizleme testinde yerine başka font yükleniyor.
    fontFamily: 'Roboto',
    fontSize: boyut,
    fontWeight: ui.FontWeight.bold,
  ))
    ..pushStyle(ui.TextStyle(color: renk))
    ..addText(metin);
  final p = b.build()..layout(const ui.ParagraphConstraints(width: kartGenislik));
  c.drawParagraph(p, ui.Offset(0, y - p.height / 2));
}

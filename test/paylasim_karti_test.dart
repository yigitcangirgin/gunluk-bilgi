import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk_bilgi/paylasim_karti.dart';

int _u32(Uint8List b, int i) => ByteData.sublistView(b).getUint32(i);

void main() {
  test('kart 1080x1920 PNG üretir', () async {
    final png = await kartResmi(gun: 12, cevaplar: [true, false, true, true, false, true, true, true, false, true], seri: 5);
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    expect(_u32(png, 16), 1080); // IHDR genişlik
    expect(_u32(png, 20), 1920); // IHDR yükseklik

    // Önizleme: testteki varsayılan font kutu çizer, varsa gerçek bir font yükle.
    final font = File('C:/Windows/Fonts/segoeuib.ttf');
    if (font.existsSync()) {
      await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())))).load();
      final onizleme = await kartResmi(gun: 12, cevaplar: [true, false, true, true, false, true, true, true, false, true], seri: 5);
      Directory('build').createSync(recursive: true);
      File('build/kart_onizleme.png').writeAsBytesSync(onizleme);
    }
  });
}

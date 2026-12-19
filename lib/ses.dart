import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Uygulamanın kısa ses efektleri. Dosyalar `tool/sesler.py` ile üretilir.
enum Ses {
  dogru('dogru'),
  yanlis('yanlis'),
  tik('tik'),
  kutuDogru('kutu_dogru'),
  kutuYanlis('kutu_yanlis'),
  kutlama('kutlama');

  const Ses(this._ad);
  final String _ad;

  /// AssetSource yolu (`assets/` öneki audioplayers tarafından eklenir).
  String get dosya => 'sesler/$_ad.wav';
}

/// Ses efektlerini çalar. Ayarlardan kapalıysa ya da telefon sessiz/titreşim
/// modundaysa çalmaz. Hata (eklenti yok, dosya açılamadı) oyunu hiç etkilemez.
class Sesler {
  Sesler({required this.acik, Future<bool> Function()? sessizMod, Future<void> Function(Ses)? calici})
      : _sessizMod = sessizMod ?? _telefonSessizMi,
        _calici = calici ?? _havuzdanCal;

  /// Ayarlardaki "Ses" anahtarı.
  final bool Function() acik;
  final Future<bool> Function() _sessizMod;
  final Future<void> Function(Ses) _calici;

  Future<void> cal(Ses ses) async {
    try {
      if (!acik() || await _sessizMod()) return;
      await _calici(ses);
    } on Object catch (e) {
      debugPrint('ses çalınamadı: $e');
    }
  }

  static const _kanal = MethodChannel('gunluk_bilgi/ses');

  /// Android'de medya sesi zil sessizdeyken de çalar; o yüzden zil modu sorulur.
  static Future<bool> _telefonSessizMi() async => await _kanal.invokeMethod<bool>('sessizMi') ?? false;

  /// Sesler kullanıcının müziğini durdurmaz (ses odağı alınmaz) ve oyun sesi olarak çalar.
  static final _baglam = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  static final _havuzlar = <Ses, Future<AudioPool>>{};

  static Future<void> _havuzdanCal(Ses ses) async {
    final yukleme = _havuzlar[ses] ??=
        AudioPool.create(source: AssetSource(ses.dosya), maxPlayers: 2, audioContext: _baglam);
    try {
      await (await yukleme).start();
    } on Object {
      _havuzlar.remove(ses); // geçici bir hata kalıcı sessizliğe dönmesin
      rethrow;
    }
  }
}

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'gunluk.dart';

final _eklenti = FlutterLocalNotificationsPlugin();
var _hazir = false;

const _ayrinti = NotificationDetails(
  android: AndroidNotificationDetails(
    'gunluk',
    'Günlük hatırlatma',
    channelDescription: 'Günün soruları hazır olduğunda bir kez hatırlatır.',
  ),
);

/// Bildirim izni ister (Android 13+). İlk oyun bitince çağrılır, açılışta değil.
Future<void> izinIste() async {
  await _baslat();
  await _eklenti
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
}

/// Bekleyen hatırlatmaları silip önümüzdeki 7 günü yeniden kurar; [acik] false ise
/// yalnızca siler. Her açılışta, her oyun sonunda ve ayar değişince çağrılır.
Future<void> hatirlatmalariKur({
  required bool bugunOynadi,
  required int seri,
  required bool acik,
  required int saat,
  required int dakika,
}) async {
  await _baslat();
  await _eklenti.cancelAll();
  if (!acik) return;
  final liste = hatirlatmalar(DateTime.now(), bugunOynadi: bugunOynadi, seri: seri, saat: saat, dakika: dakika);
  for (final (i, (zaman, mesaj)) in liste.indexed) {
    await _eklenti.zonedSchedule(
      id: i,
      // Zamanlar zaten UTC hesaplanıyor; saat dilimi veritabanına gerek yok.
      scheduledDate: tz.TZDateTime.from(zaman, tz.UTC),
      notificationDetails: _ayrinti,
      // Tam saat gerekmiyor; inexact mod ek izin istemiyor.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Günlük Bilgi',
      body: mesaj,
    );
  }
}

Future<void> _baslat() async {
  if (_hazir) return;
  await _eklenti.initialize(
    settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_bildirim')),
  );
  _hazir = true;
}

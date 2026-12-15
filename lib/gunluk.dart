import 'dart:math';

/// Günün sorusu sayısı. Herkes aynı gün aynı 10 soruyu görür.
const soruSayisi = 10;

/// 1. gün. Gün numarası buradan sayılır ("Günlük Bilgi #12").
final _baslangic = DateTime.utc(2026, 12, 15);

class Soru {
  const Soru({
    required this.id,
    required this.metin,
    required this.secenekler,
    required this.dogru,
    required this.kategori,
    required this.kaynak,
  });

  final String id;
  final String metin;
  final List<String> secenekler;
  final int dogru; // secenekler içindeki doğru cevabın sırası
  final String kategori;
  final String kaynak; // cevabı doğrulayan link; soruyu bildir/kontrol için

  factory Soru.fromJson(Map<String, dynamic> j) => Soru(
        id: j['id'] as String,
        metin: j['metin'] as String,
        secenekler: List<String>.from(j['secenekler'] as List),
        dogru: j['dogru'] as int,
        kategori: j['kategori'] as String,
        kaynak: j['kaynak'] as String,
      );
}

/// Türkiye saatine (UTC+3, yaz saati yok) göre bugünün gün numarası.
int gunNumarasi(DateTime simdi) {
  final tr = simdi.toUtc().add(const Duration(hours: 3));
  final gun = DateTime.utc(tr.year, tr.month, tr.day);
  return gun.difference(_baslangic).inDays + 1;
}

/// Günün 10 sorusu. Banka sabit tohumla bir kez karıştırılır, her gün sıradaki
/// 10'luk dilim alınır; banka bitince başa döner. Herkeste aynı sonucu verir.
List<Soru> gununSorulari(List<Soru> banka, int gun) {
  final karisik = [...banka]..shuffle(Random(2026));
  final n = karisik.length;
  final bas = ((gun - 1) * soruSayisi) % n;
  return [for (var i = 0; i < min(soruSayisi, n); i++) karisik[(bas + i) % n]];
}

/// Oyun bittiğinde yeni seri. Dün oynadıysa artar, bugün zaten oynadıysa
/// aynı kalır, arada gün kaçtıysa 1'den başlar.
int yeniSeri({required int? sonGun, required int seri, required int bugun}) {
  if (sonGun == bugun) return seri;
  if (sonGun == bugun - 1) return seri + 1;
  return 1;
}

/// Hatırlatma saati, Türkiye saatiyle.
const hatirlatmaSaati = 10;

/// Önümüzdeki [gunSayisi] günün hatırlatmaları: (UTC zaman, mesaj).
/// Bugün oynandıysa ya da saat geçtiyse bugünkü atlanır. Seri mesajı yalnızca
/// ilk hatırlatmada: ondan sonrası zaten seri bozulmuş demektir.
List<(DateTime, String)> hatirlatmalar(DateTime simdi,
    {required bool bugunOynadi, required int seri, int gunSayisi = 7}) {
  final utc = simdi.toUtc();
  final tr = utc.add(const Duration(hours: 3));
  // TR 10:00 = UTC 07:00 (Türkiye'de yaz saati yok).
  final bugunUtc = DateTime.utc(tr.year, tr.month, tr.day, hatirlatmaSaati - 3);
  final sonuc = <(DateTime, String)>[];
  for (var i = 0; sonuc.length < gunSayisi; i++) {
    final z = bugunUtc.add(Duration(days: i));
    if (i == 0 && (bugunOynadi || !z.isAfter(utc))) continue;
    final mesaj = sonuc.isEmpty && seri > 0
        ? 'Serin $seri gün, bozma! 🔥 Bugünün 10 sorusu hazır.'
        : 'Bugünün 10 sorusu hazır. 60 saniyen var!';
    sonuc.add((z, mesaj));
  }
  return sonuc;
}

/// WhatsApp'ta paylaşılacak sonuç kartı. Cevap vermeden doğru/yanlış dizisi.
String sonucKarti({required int gun, required List<bool> cevaplar, required int seri}) {
  final dogru = cevaplar.where((c) => c).length;
  final kutular = cevaplar.map((c) => c ? '🟩' : '🟥').join();
  return 'Günlük Bilgi #$gun  $dogru/${cevaplar.length}\n$kutular\n🔥 $seri günlük seri';
}

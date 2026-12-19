import 'dart:convert';
import 'dart:math';

/// Günün sorusu sayısı.
const soruSayisi = 10;

/// Her soru için süre (saniye). Rakip oyunlarda 15-20 sn; kolay sorular için 15.
const soruSuresi = 15;

/// Son bu kadar saniyede sayaç kırmızıya döner ve atar.
const kritikSure = 5;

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

/// Günün 10 sorusu, herkes için aynı. [takvim] soru kimliklerinin kalıcı sırasıdır
/// (`assets/takvim.json`, `tool/takvim.py` yalnızca sona ekler): g. gün takvimin
/// g. 10'luk dilimini alır, takvim bitince başa döner. Bankadan çıkarılmış kimlikler
/// atlanır; böylece soru eklemek ya da çıkarmak diğer günlerin setini kaydırmaz.
List<Soru> gununSorulari(List<Soru> banka, int gun, {required List<String> takvim}) {
  if (takvim.isEmpty) return const [];
  final idIle = {for (final s in banka) s.id: s};
  final n = takvim.length;
  final bas = ((gun - 1) * soruSayisi) % n;
  return [
    for (var i = 0; i < min(soruSayisi, n); i++) ?idIle[takvim[(bas + i) % n]],
  ];
}

/// Kayıtlı bugünkü seçimler, yalnızca o seçimlerin yapıldığı soru seti bugünkü setle
/// aynıysa (kimlik kimlik) geçerlidir. Eski sürümden kalan ya da başka sette oynanmış
/// kayıtta null döner; ekran o zaman yalnızca kayıtlı paylaşım metnini kullanır.
List<int?>? gecerliSecimler(
    {required List<String>? secimler, required List<String>? kayitliIdler, required List<Soru> sorular}) {
  if (secimler == null || kayitliIdler == null || secimler.length != sorular.length) return null;
  if (kayitliIdler.length != sorular.length) return null;
  for (var i = 0; i < sorular.length; i++) {
    if (kayitliIdler[i] != sorular[i].id) return null;
  }
  return [for (final s in secimler) s == '-1' ? null : int.tryParse(s)];
}

/// Aynı anda en fazla bu kadar seri dondurma birikir.
const enFazlaDondurma = 2;

/// Serinin her bu kadar gününde bir dondurma kazanılır.
const dondurmaAraligi = 7;

/// Bu seri günlerine ulaşınca kutlama gösterilir.
const seriKutlamalari = {7, 30, 50, 100, 200, 365};

/// Bugün henüz oynamadan geçerli seri. Kaçırılan günler eldeki dondurmayla
/// kapanabiliyorsa seri yaşıyor sayılır; dondurma ancak oynayınca harcanır.
int canliSeri({required int? sonGun, required int seri, required int dondurma, required int bugun}) {
  if (sonGun == null) return 0;
  final kacan = bugun - sonGun - 1;
  return kacan <= dondurma ? seri : 0;
}

/// Oyun bittiğinde seri ve dondurma. Kaçırılan günler dondurmayla kapanırsa
/// seri artar ve o kadar dondurma harcanır; kapanmazsa seri 1'den başlar.
/// Seri [dondurmaAraligi]'nin katına ulaşınca bir dondurma kazanılır.
({int seri, int dondurma, int kullanilan, bool kazanildi}) seriGuncelle(
    {required int? sonGun, required int seri, required int dondurma, required int bugun}) {
  if (sonGun == bugun) return (seri: seri, dondurma: dondurma, kullanilan: 0, kazanildi: false);
  final kacan = sonGun == null ? null : bugun - sonGun - 1;
  final korundu = kacan != null && kacan <= dondurma;
  final yeniSeri = korundu ? seri + 1 : 1;
  final kullanilan = korundu ? kacan : 0;
  var kalan = dondurma - kullanilan;
  final kazanildi = yeniSeri % dondurmaAraligi == 0 && kalan < enFazlaDondurma;
  if (kazanildi) kalan++;
  return (seri: yeniSeri, dondurma: kalan, kullanilan: kullanilan, kazanildi: kazanildi);
}

/// Varsayılan hatırlatma saati, Türkiye saatiyle. Kullanıcı ayarlardan değiştirebilir.
const hatirlatmaSaati = 10;

/// Önümüzdeki [gunSayisi] günün hatırlatmaları: (UTC zaman, mesaj). [saat] ve
/// [dakika] Türkiye saatidir. Bugün oynandıysa ya da saat geçtiyse bugünkü atlanır.
/// Seri mesajı yalnızca ilk hatırlatmada: ondan sonrası zaten seri bozulmuş demektir.
List<(DateTime, String)> hatirlatmalar(DateTime simdi,
    {required bool bugunOynadi,
    required int seri,
    int saat = hatirlatmaSaati,
    int dakika = 0,
    int gunSayisi = 7}) {
  final utc = simdi.toUtc();
  final tr = utc.add(const Duration(hours: 3));
  // TR saati - 3 = UTC (Türkiye'de yaz saati yok). 02:00 TR önceki günün UTC 23:00'ıdır.
  final bugunUtc = DateTime.utc(tr.year, tr.month, tr.day, saat, dakika).subtract(const Duration(hours: 3));
  final sonuc = <(DateTime, String)>[];
  for (var i = 0; sonuc.length < gunSayisi; i++) {
    final z = bugunUtc.add(Duration(days: i));
    if (i == 0 && (bugunOynadi || !z.isAfter(utc))) continue;
    final mesaj = sonuc.isEmpty && seri > 0
        ? 'Serin $seri gün, bozma! 🔥 Bugünün 10 sorusu hazır.'
        : 'Bugünün 10 sorusu hazır. Her soruya $soruSuresi saniye!';
    sonuc.add((z, mesaj));
  }
  return sonuc;
}

/// Yeni sorulara kalan süre: Türkiye saatiyle bir sonraki gece yarısına.
Duration yeniSorulara(DateTime simdi) {
  final utc = simdi.toUtc();
  final tr = utc.add(const Duration(hours: 3));
  // TR 00:00 = önceki günün UTC 21:00'ı.
  final yarin = DateTime.utc(tr.year, tr.month, tr.day + 1).subtract(const Duration(hours: 3));
  return yarin.difference(utc);
}

/// Sonraki [gunSayisi] Türkiye gece yarısı (UTC). Ana ekran widget'ı bu anlarda yenilenir.
List<DateTime> geceYarilari(DateTime simdi, {int gunSayisi = 7}) {
  final ilk = simdi.toUtc().add(yeniSorulara(simdi));
  return [for (var i = 0; i < gunSayisi; i++) ilk.add(Duration(days: i))];
}

/// Tüm oyunların özeti. Cihazda JSON olarak tutulur, her oyun sonunda güncellenir.
class Istatistik {
  const Istatistik({
    this.oyun = 0,
    this.enUzunSeri = 0,
    this.dagilim = const [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    this.kategoriler = const {},
  });

  final int oyun;
  final int enUzunSeri;

  /// dagilim[n]: n doğruyla biten oyun sayısı (0..10).
  final List<int> dagilim;

  /// Kategori adı -> (doğru, toplam).
  final Map<String, (int, int)> kategoriler;

  int get dogru => kategoriler.values.fold(0, (a, k) => a + k.$1);
  int get toplam => kategoriler.values.fold(0, (a, k) => a + k.$2);

  /// Doğru oranı yüzde olarak; hiç soru yoksa 0.
  int get basariYuzde => toplam == 0 ? 0 : (dogru * 100 / toplam).round();

  Istatistik ekle({required List<Soru> sorular, required List<int?> secimler, required int seri}) {
    final yeniKat = {...kategoriler};
    var puan = 0;
    for (var i = 0; i < sorular.length; i++) {
      final dogruMu = secimler[i] == sorular[i].dogru;
      if (dogruMu) puan++;
      final (d, t) = yeniKat[sorular[i].kategori] ?? (0, 0);
      yeniKat[sorular[i].kategori] = (d + (dogruMu ? 1 : 0), t + 1);
    }
    return Istatistik(
      oyun: oyun + 1,
      enUzunSeri: max(enUzunSeri, seri),
      dagilim: [for (var n = 0; n < dagilim.length; n++) dagilim[n] + (n == puan ? 1 : 0)],
      kategoriler: yeniKat,
    );
  }

  String toJson() => jsonEncode({
        'oyun': oyun,
        'enUzunSeri': enUzunSeri,
        'dagilim': dagilim,
        'kategoriler': {for (final e in kategoriler.entries) e.key: [e.value.$1, e.value.$2]},
      });

  /// Bozuk ya da eski biçimli kayıt istatistikleri sıfırlar; oyunu durdurmaz.
  factory Istatistik.fromJson(String? s) {
    if (s == null) return const Istatistik();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return Istatistik(
        oyun: j['oyun'] as int,
        enUzunSeri: j['enUzunSeri'] as int,
        dagilim: List<int>.from(j['dagilim'] as List),
        kategoriler: {
          for (final e in (j['kategoriler'] as Map<String, dynamic>).entries)
            e.key: ((e.value as List)[0] as int, (e.value as List)[1] as int),
        },
      );
    } on Object {
      return const Istatistik();
    }
  }
}

/// Alışkanlık gücü (Loop Habit Tracker'ın skoru): oynanan gün artırır, kaçırılan gün
/// yavaşça azaltır, seri gibi sıfırlanmaz. Günlük alışkanlıkta yarılanma süresi 13 gün.
final gucCarpani = pow(0.5, 1 / 13).toDouble();

/// Oyun bitince yeni güç. Kaçırılan günler önce azaltır, bugünkü oyun ekler.
double gucGuncelle({required double guc, required int? sonGun, required int bugun}) {
  if (sonGun == bugun) return guc;
  final kacan = sonGun == null ? 0 : max(0, bugun - sonGun - 1);
  final kalan = guc * pow(gucCarpani, kacan);
  return kalan * gucCarpani + (1 - gucCarpani);
}

/// Gösterilecek güç: bugün henüz bitmediği için yalnızca tam kaçırılmış günler azaltır.
double canliGuc({required double guc, required int? sonGun, required int bugun}) {
  if (sonGun == null) return 0;
  return guc * pow(gucCarpani, max(0, bugun - sonGun - 1));
}

/// Yeni sürüme geçen kullanıcının gücü: [seri] gün üst üste oynamış gibi.
double baslangicGucu(int seri) => 1 - pow(gucCarpani, seri).toDouble();

/// Yanlış cevapların aralıklı tekrarı (Anki'deki Leitner kutuları). Kutu i'deki
/// soru [tekrarAraliklari][i] gün sonra geri gelir; son kutuyu da bilen soru öğrenilmiş sayılır.
const tekrarAraliklari = [1, 3, 7, 21];

/// Bir tekrar turunda en fazla bu kadar soru.
const enFazlaTekrar = 5;

/// Soru kimliği -> (kutu, geleceği gün numarası).
typedef TekrarDurumu = Map<String, ({int kutu, int gun})>;

/// Bir turun (günlük oyun ya da tekrar) cevaplarını tekrar durumuna işler. Yanlış ya da
/// süresi dolan soru yarın 0. kutuda gelir; tekrardaki doğru cevap kutuyu ilerletir.
TekrarDurumu tekrarKaydet(TekrarDurumu durum,
    {required List<Soru> sorular, required List<int?> secimler, required int bugun}) {
  final yeni = {...durum};
  for (var i = 0; i < sorular.length; i++) {
    final id = sorular[i].id;
    if (secimler[i] != sorular[i].dogru) {
      yeni[id] = (kutu: 0, gun: bugun + tekrarAraliklari[0]);
    } else if (yeni[id] case final eski?) {
      final kutu = eski.kutu + 1;
      if (kutu >= tekrarAraliklari.length) {
        yeni.remove(id);
      } else {
        yeni[id] = (kutu: kutu, gun: bugun + tekrarAraliklari[kutu]);
      }
    }
  }
  return yeni;
}

/// Bugün zamanı gelen tekrar soruları: önce en eskiler, en fazla [enFazlaTekrar].
/// Bankadan çıkarılmış sorular atlanır.
List<Soru> tekrarSorulari(List<Soru> banka, TekrarDurumu durum, int bugun) {
  final idIle = {for (final s in banka) s.id: s};
  final gelenler = durum.entries.where((e) => e.value.gun <= bugun && idIle.containsKey(e.key)).toList()
    ..sort((a, b) => a.value.gun != b.value.gun ? a.value.gun.compareTo(b.value.gun) : a.key.compareTo(b.key));
  return [for (final e in gelenler.take(enFazlaTekrar)) idIle[e.key]!];
}

String tekrarJson(TekrarDurumu durum) =>
    jsonEncode({for (final e in durum.entries) e.key: [e.value.kutu, e.value.gun]});

/// Bozuk kayıt tekrar durumunu boşaltır; oyunu durdurmaz.
TekrarDurumu tekrarFromJson(String? s) {
  if (s == null) return {};
  try {
    return {
      for (final e in (jsonDecode(s) as Map<String, dynamic>).entries)
        e.key: (kutu: (e.value as List)[0] as int, gun: (e.value as List)[1] as int),
    };
  } on Object {
    return {};
  }
}

/// Play puanlama isteği zamanı: en az 3 oyun oynanmış, bugün en az 7/10 yapılmış ve
/// daha önce hiç sorulmamış. Ödülsüz ve koşulsuz; sonuç ne olursa olsun bir daha sorulmaz.
bool puanlamaZamani({required int oyun, required int puan, required bool soruldu}) =>
    !soruldu && oyun >= 3 && puan >= 7;

/// Uygulamanın görünen adı; ekranda ve paylaşım metinlerinde tek kaynak.
const uygulamaAdi = 'Günlük Bilgi';

/// Paylaşılan metindeki mağaza bağlantısı. utm_source, Play Console'da
/// paylaşımlardan gelen kurulumları ayrı gösterir.
const magazaLinki =
    'https://play.google.com/store/apps/details?id=com.mertgirgin.gunluk_bilgi&referrer=utm_source%3Dpaylasim';

/// WhatsApp'ta paylaşılacak sonuç kartı. Cevap vermeden doğru/yanlış dizisi.
String sonucKarti({required int gun, required List<bool> cevaplar, required int seri}) {
  final dogru = cevaplar.where((c) => c).length;
  final kutular = cevaplar.map((c) => c ? '🟩' : '🟥').join();
  return '$uygulamaAdi #$gun  $dogru/${cevaplar.length}\n$kutular\n🔥 $seri günlük seri\nSen kaç yaparsın? $magazaLinki';
}

/// Seri kilometre taşında paylaşılacak metin. Bir günün skoruna bağlı değil, düz mağaza linki taşır.
String seriPaylasimMetni(int seri) => "$uygulamaAdi'de $seri günlük seri! 🔥\nSen de her gün 10 soruyla dene: $magazaLinki";

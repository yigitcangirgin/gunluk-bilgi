import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gunluk.dart';
import 'hatirlatma.dart';
import 'paylasim_karti.dart';
import 'ses.dart';

part 'ek_ekranlar.dart';

// Marka renkleri: simge, paylaşım kartı ve tanıtım videosuyla aynı.
const _koyu = Color(0xFF283593);
const _acik = Color(0xFF5C6BC0);
const _amber = Color(0xFFFFC107);
const _yesil = Color(0xFF43A047);
const _kirmizi = Color(0xFFE53935);

void main() => runApp(const Uygulama());

class Uygulama extends StatelessWidget {
  const Uygulama({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Günlük Bilgi',
        debugShowCheckedModeBanner: false,
        theme: tema,
        home: const AnaSayfa(),
      );
}

final tema = ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true);

/// Tüm ekranların lacivert-çivit zemini; durum çubuğu yazıları beyaz.
class Zemin extends StatelessWidget {
  const Zemin({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_koyu, _acik]),
          ),
          child: child,
        ),
      );
}

const _beyaz = Colors.white;

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  List<Soru>? _banka;
  List<String> _takvim = const [];
  SharedPreferences? _kayit;
  final _bugun = gunNumarasi(DateTime.now());
  Timer? _geriSayim; // oynandıysa "yeni sorulara" sayacını her saniye yeniler
  late final _sesler = Sesler(acik: () => _kayit?.ses ?? true);
  bool _acilis = false; // oyun yeni bitti: sonuç kareleri açılarak gösterilir

  @override
  void initState() {
    super.initState();
    _yukle();
    _geriSayim = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_bugunkuKart != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _geriSayim?.cancel();
    super.dispose();
  }

  Future<void> _yukle() async {
    final json = jsonDecode(await rootBundle.loadString('assets/sorular.json')) as List;
    // Küçük dosya; önbelleksiz okunur (testlerde önbellekteki yükleme önceki testin saatinde kalıyor).
    final takvim = jsonDecode(await rootBundle.loadString('assets/takvim.json', cache: false)) as List;
    final kayit = await SharedPreferences.getInstance();
    setState(() {
      _banka = json.map((e) => Soru.fromJson(e as Map<String, dynamic>)).toList();
      _takvim = List<String>.from(takvim);
      _kayit = kayit;
    });
    _hatirlat();
    _widgetiYenile();
    // Kurallar ilk açılışta bir kez gösterilir; önceki sürümde oynamış olana gösterilmez.
    if (kayit.getBool('tanitim') != true && kayit.getInt('sonGun') == null && mounted) {
      await kayit.setBool('tanitim', true);
      if (mounted) await nasilOynanir(context);
    }
  }

  void _hatirlat() {
    // Bildirim kurulamazsa oyun etkilenmesin; hata yalnızca hatırlatmayı kaçırır.
    final k = _kayit!;
    hatirlatmalariKur(
      bugunOynadi: k.getInt('sonGun') == _bugun,
      seri: _seri,
      acik: k.hatirlatmaAcik,
      saat: k.hatirlatmaDakikasi ~/ 60,
      dakika: k.hatirlatmaDakikasi % 60,
    ).catchError((Object e) => debugPrint('hatırlatma kurulamadı: $e'));
  }

  void _widgetiYenile() => widgetiYenile(_kayit!).catchError((Object e) => debugPrint('widget yenilenemedi: $e'));

  List<Soru> get _bugununSorulari => gununSorulari(_banka!, _bugun, takvim: _takvim);

  /// Bugün verilen cevaplar; -1 süre dolduğu için boş kalan soru.
  List<int?>? get _bugununSecimleri {
    if (_kayit?.getInt('sonGun') != _bugun) return null;
    return gecerliSecimler(
      secimler: _kayit?.getStringList('secimler'),
      kayitliIdler: _kayit?.getStringList('bugunSorular'),
      sorular: _bugununSorulari,
    );
  }

  Future<void> _paylas(String kartMetni) async {
    final secimler = _bugununSecimleri;
    // Eski sürümden kalan kayıtta seçimler yok; o zaman yalnızca metin paylaşılır.
    if (secimler == null) return SharePlus.instance.share(ShareParams(text: kartMetni)).then((_) {});
    final sorular = _bugununSorulari;
    final png = await kartResmi(
      gun: _bugun,
      cevaplar: [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru],
      seri: _seri,
    );
    await SharePlus.instance.share(ShareParams(
      text: kartMetni,
      files: [XFile.fromData(png, mimeType: 'image/png', name: 'gunluk-bilgi-$_bugun.png')],
    ));
  }

  void _yuklenemedi() => ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Bugünün soruları yüklenemedi. Uygulamayı güncellemeyi dene.')));

  Future<void> _cevaplariGoster(List<int?> secimler) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SonucEkrani(sorular: _bugununSorulari, secimler: secimler)),
      );

  int get _seri => canliSeri(
        sonGun: _kayit?.getInt('sonGun'),
        seri: _kayit?.getInt('seri') ?? 0,
        dondurma: _kayit?.dondurma ?? 0,
        bugun: _bugun,
      );

  /// Gösterilecek alışkanlık gücü, yüzde.
  int get _gucYuzde =>
      (canliGuc(guc: _kayit?.guc ?? 0, sonGun: _kayit?.getInt('sonGun'), bugun: _bugun) * 100).round();

  String? get _bugunkuKart => _kayit?.getInt('sonGun') == _bugun ? _kayit?.getString('kart') : null;

  Future<void> _basla() async {
    final sorular = _bugununSorulari;
    if (sorular.isEmpty) return _yuklenemedi(); // boş günde "tam puan" sayılmasın, oyun ekranı çökmesin
    final secimler = await Navigator.of(context).push<List<int?>>(
      MaterialPageRoute(builder: (_) => OyunEkrani(sorular: sorular, titresim: _kayit!.titresim, sesler: _sesler)),
    );
    if (secimler == null) return;
    final k = _kayit!;
    final ilkOyun = k.getInt('sonGun') == null;
    final s = seriGuncelle(sonGun: k.getInt('sonGun'), seri: k.getInt('seri') ?? 0, dondurma: k.dondurma, bugun: _bugun);
    final seri = s.seri;
    final cevaplar = [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru];
    final kart = sonucKarti(gun: _bugun, cevaplar: cevaplar, seri: seri);
    // Güç eski kayıtlardan hesaplanır: 'guc' yoksa eski seriden türetilir, o yüzden seri yazılmadan önce.
    final guc = gucGuncelle(guc: k.guc, sonGun: k.getInt('sonGun'), bugun: _bugun);
    await k.setInt('seri', seri);
    await k.setInt('dondurma', s.dondurma);
    await k.setDouble('guc', guc);
    await k.setInt('sonGun', _bugun);
    await k.setString('kart', kart);
    await k.setStringList('secimler', [for (final s in secimler) '${s ?? -1}']);
    await k.setStringList('bugunSorular', [for (final s in sorular) s.id]);
    final istatistik = k.istatistik.ekle(sorular: sorular, secimler: secimler, seri: seri);
    await k.setString('istatistik', istatistik.toJson());
    await k.setString('tekrar', tekrarJson(tekrarKaydet(k.tekrar, sorular: sorular, secimler: secimler, bugun: _bugun)));
    setState(() => _acilis = true);
    // Kutlamalar ve cevaplar, sonuç kareleri açıldıktan sonra gelir.
    if (mounted && !MediaQuery.disableAnimationsOf(context)) {
      await Future<void>.delayed(SonucOzeti.acilisSuresi(sorular.length) + const Duration(milliseconds: 400));
    }
    _acilis = false; // sonraki çizimler sonucu sabit gösterir (açılış tekrarlanmaz)
    // İzin, oyunu bitirmiş birine sorulur: "yarın hatırlatalım mı" o an anlamlı.
    if (ilkOyun) await izinIste().catchError((Object e) => debugPrint('izin: $e'));
    _hatirlat();
    _widgetiYenile();
    if (mounted && (seriKutlamalari.contains(seri) || s.kazanildi || s.kullanilan > 0)) {
      await seriKutlamasi(context,
          seri: seri,
          dondurma: s.dondurma,
          kazanildi: s.kazanildi,
          kullanilan: s.kullanilan,
          paylas: () => guvenliPaylas(context, () => SharePlus.instance.share(ShareParams(text: seriPaylasimMetni(seri)))),
          sesler: _sesler);
    }
    if (mounted && cevaplar.every((c) => c)) {
      await tamPuanKutlamasi(context,
          soruSayisi: sorular.length, paylas: () => guvenliPaylas(context, () => _paylas(kart)), sesler: _sesler);
    }
    if (mounted) await _cevaplariGoster(secimler);
    await _puanlamaIste(oyun: istatistik.oyun, puan: cevaplar.where((c) => c).length);
  }

  /// Play puanlama penceresi, uygun bir günde ömür boyu bir kez. Hata oyunu etkilemez.
  Future<void> _puanlamaIste({required int oyun, required int puan}) async {
    final k = _kayit!;
    if (!puanlamaZamani(oyun: oyun, puan: puan, soruldu: k.getBool('puanlamaSoruldu') ?? false)) return;
    await k.setBool('puanlamaSoruldu', true);
    try {
      final inceleme = InAppReview.instance;
      if (await inceleme.isAvailable()) await inceleme.requestReview();
    } on Object catch (e) {
      debugPrint('puanlama istenemedi: $e');
    }
  }

  /// Bugün zamanı gelen yanlışlar; bugün tekrar turu oynandıysa boş.
  List<Soru> get _bugununTekrarlari =>
      _kayit!.getInt('tekrarGun') == _bugun ? const [] : tekrarSorulari(_banka!, _kayit!.tekrar, _bugun);

  /// Yanlışların tekrar turu. Seriyi, istatistiği ve paylaşım kartını değiştirmez.
  Future<void> _tekrarEt() async {
    final tekrarlar = _bugununTekrarlari;
    if (tekrarlar.isEmpty) return _yuklenemedi();
    final secimler = await Navigator.of(context).push<List<int?>>(
      MaterialPageRoute(builder: (_) => OyunEkrani(sorular: tekrarlar, titresim: _kayit!.titresim, sesler: _sesler)),
    );
    if (secimler == null) return;
    final k = _kayit!;
    await k.setString('tekrar', tekrarJson(tekrarKaydet(k.tekrar, sorular: tekrarlar, secimler: secimler, bugun: _bugun)));
    await k.setInt('tekrarGun', _bugun);
    setState(() {});
    if (mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SonucEkrani(sorular: tekrarlar, secimler: secimler)),
      );
    }
  }

  Future<void> _ayarlar() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AyarlarEkrani(kayit: _kayit!)));
    _hatirlat(); // hatırlatma açılıp kapanmış ya da saati değişmiş olabilir
  }

  void _istatistikler() {
    final secimler = _bugununSecimleri;
    final sorular = _bugununSorulari;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => IstatistikEkrani(
        istatistik: _kayit!.istatistik,
        seri: _seri,
        gucYuzde: _gucYuzde,
        bugunkuPuan: secimler == null ? null : [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru].where((d) => d).length,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kart = _bugunkuKart;
    final secimler = _bugununSecimleri;
    return Scaffold(
      body: Zemin(
        child: SafeArea(
          child: _banka == null
              ? const Center(child: CircularProgressIndicator(color: _beyaz))
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        IconButton(
                          tooltip: 'Nasıl oynanır',
                          color: _beyaz,
                          icon: const Icon(Icons.help_outline_rounded),
                          onPressed: () => nasilOynanir(context),
                        ),
                        IconButton(
                          tooltip: 'İstatistikler',
                          color: _beyaz,
                          icon: const Icon(Icons.bar_chart_rounded),
                          onPressed: _istatistikler,
                        ),
                        IconButton(
                          tooltip: 'Ayarlar',
                          color: _beyaz,
                          icon: const Icon(Icons.settings_rounded),
                          onPressed: _ayarlar,
                        ),
                      ]),
                      const Spacer(),
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Image.asset('assets/ikon.png', width: 112, height: 112),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(uygulamaAdi,
                          textAlign: TextAlign.center,
                          style: t.displaySmall?.copyWith(color: _beyaz, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Center(child: _Etiket(metin: 'Gün #$_bugun')),
                      const SizedBox(height: 24),
                      _SeriKarti(seri: _seri, dondurma: _kayit!.dondurma, gucYuzde: _gucYuzde),
                      const Spacer(),
                      if (kart == null) ...[
                        Text('Bugünün $soruSayisi sorusu hazır',
                            textAlign: TextAlign.center,
                            style: t.titleLarge?.copyWith(color: _beyaz, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text('Her soruya $soruSuresi saniye. Hızlı ol!',
                            textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: Colors.white70)),
                        const SizedBox(height: 20),
                        _AnaDugme(metin: 'Başla', ikon: Icons.play_arrow_rounded, onPressed: _basla),
                      ] else ...[
                        if (secimler != null) SonucOzeti(sorular: _bugununSorulari, secimler: secimler, acilis: _acilis, sesler: _sesler),
                        const SizedBox(height: 20),
                        _AnaDugme(metin: 'Sonucunu paylaş', ikon: Icons.share_rounded, onPressed: () => guvenliPaylas(context, () => _paylas(kart))),
                        if (secimler != null) ...[
                          const SizedBox(height: 10),
                          _IkincilDugme(metin: 'Cevapları gör', onPressed: () => _cevaplariGoster(secimler)),
                        ],
                        if (_bugununTekrarlari case final t when t.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _IkincilDugme(
                            metin: 'Yanlışlarını tekrar et (${t.length})',
                            ikon: Icons.replay_rounded,
                            onPressed: _tekrarEt,
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text('Yeni sorulara ${_sureYazisi(yeniSorulara(DateTime.now()))}',
                            textAlign: TextAlign.center, style: t.titleMedium?.copyWith(color: Colors.white70)),
                      ],
                      const Spacer(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

const _widgetSinifi = 'com.mertgirgin.gunluk_bilgi.BugunWidget';

/// Ana ekran widget'ına son oyunu yazar. Widget bugünün durumunu bu değerlerden kendisi
/// hesaplar (ağ yok); gece yarıları yeniden çizilsin diye güncelleme zamanları da kurulur.
Future<void> widgetiYenile(SharedPreferences k) async {
  await HomeWidget.saveWidgetData<int>('sonGun', k.getInt('sonGun') ?? -1);
  await HomeWidget.saveWidgetData<int>('seri', k.getInt('seri') ?? 0);
  await HomeWidget.saveWidgetData<int>('dondurma', k.dondurma);
  await HomeWidget.updateWidget(qualifiedAndroidName: _widgetSinifi);
  await HomeWidget.scheduleWidgetUpdates(geceYarilari(DateTime.now()), qualifiedAndroidName: _widgetSinifi);
}

String _sureYazisi(Duration d) {
  String iki(int n) => n.toString().padLeft(2, '0');
  return '${iki(d.inHours)}:${iki(d.inMinutes % 60)}:${iki(d.inSeconds % 60)}';
}

class _Etiket extends StatelessWidget {
  const _Etiket({required this.metin, this.ikon});
  final String metin;
  final IconData? ikon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (ikon != null) ...[Icon(ikon, size: 18, color: _beyaz), const SizedBox(width: 6)],
          Text(metin, style: const TextStyle(color: _beyaz, fontWeight: FontWeight.w600, fontSize: 15)),
        ]),
      );
}

class _SeriKarti extends StatelessWidget {
  const _SeriKarti({required this.seri, required this.dondurma, required this.gucYuzde});
  final int seri;
  final int dondurma;
  final int gucYuzde;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(children: [
          Icon(Icons.local_fire_department_rounded, size: 40, color: seri > 0 ? _amber : Colors.white38),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$seri günlük seri',
                  style: const TextStyle(color: _beyaz, fontSize: 20, fontWeight: FontWeight.w800)),
              Text(
                  seri > 0
                      ? 'Her gün oyna, seriyi bozma'
                      : gucYuzde >= 10
                          ? 'Alışkanlığın %$gucYuzde güçlü, kaldığın yerden devam'
                          : 'Bugün oyna, serini başlat',
                  style: const TextStyle(color: Colors.white70, fontSize: 14)),
            ]),
          ),
          // Seri dondurmaları: dolu olanlar beyaz, boş yuvalar soluk.
          Tooltip(
            message: 'Seri dondurma: $dondurma/$enFazlaDondurma',
            child: Row(children: [
              for (var i = 0; i < enFazlaDondurma; i++)
                Icon(Icons.ac_unit_rounded, size: 22, color: i < dondurma ? Colors.lightBlue.shade100 : Colors.white24),
            ]),
          ),
        ]),
      );
}

class _AnaDugme extends StatelessWidget {
  const _AnaDugme({required this.metin, required this.ikon, required this.onPressed});
  final String metin;
  final IconData ikon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: _amber,
          foregroundColor: _koyu,
          minimumSize: const Size.fromHeight(60),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        onPressed: onPressed,
        icon: Icon(ikon, size: 28),
        label: Text(metin),
      );
}

/// Ana düğmenin altındaki çerçeveli beyaz düğme.
class _IkincilDugme extends StatelessWidget {
  const _IkincilDugme({required this.metin, required this.onPressed, this.ikon});
  final String metin;
  final IconData? ikon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      foregroundColor: _beyaz,
      side: const BorderSide(color: Colors.white54),
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    final yazi = Text(metin, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600));
    return ikon == null
        ? OutlinedButton(style: style, onPressed: onPressed, child: yazi)
        : OutlinedButton.icon(style: style, onPressed: onPressed, icon: Icon(ikon), label: yazi);
  }
}

/// Ana sayfadaki bugünkü sonuç: puan ve renkli kareler. [acilis] doğruysa (oyun yeni
/// bittiyse) kareler sırayla dönerek açılır, puan sayar ve her kare kısa bir ses çalar.
class SonucOzeti extends StatefulWidget {
  const SonucOzeti({super.key, required this.sorular, required this.secimler, this.acilis = false, this.sesler});
  final List<Soru> sorular;
  final List<int?> secimler;
  final bool acilis;
  final Sesler? sesler;

  static const _aralik = Duration(milliseconds: 130); // kareler arası
  static const _donus = Duration(milliseconds: 260); // bir karenin dönüşü

  /// [n] karenin tamamen açılma süresi; ana sayfa kutlamaları bundan sonra gösterir.
  static Duration acilisSuresi(int n) => _aralik * (n - 1) + _donus;

  @override
  State<SonucOzeti> createState() => _SonucOzetiState();
}

class _SonucOzetiState extends State<SonucOzeti> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: SonucOzeti.acilisSuresi(widget.sorular.length),
    value: widget.acilis ? 0 : 1,
  )..addListener(_sesCal);
  int _calinan = 0; // sesi çalınmış kare sayısı

  List<bool> get _dogru => [for (var i = 0; i < widget.sorular.length; i++) widget.secimler[i] == widget.sorular[i].dogru];

  /// i. karenin dönüş ilerlemesi (0..1).
  double _donus(int i) {
    final gecen = _a.value * _a.duration!.inMicroseconds - SonucOzeti._aralik.inMicroseconds * i;
    return (gecen / SonucOzeti._donus.inMicroseconds).clamp(0, 1).toDouble();
  }

  void _sesCal() {
    // Kare yarı yolda (kenarı görünürken) rengini alır; ses de o an çalar.
    while (_calinan < widget.sorular.length && _donus(_calinan) >= 0.5) {
      widget.sesler?.cal(_dogru[_calinan] ? Ses.kutuDogru : Ses.kutuYanlis);
      _calinan++;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.acilis) {
      _calinan = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          _a.value = 1;
          _calinan = widget.sorular.length;
        } else {
          _a.forward();
        }
      });
    } else {
      _calinan = widget.sorular.length;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dogru = _dogru;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, _) {
        final acilan = [for (var i = 0; i < dogru.length; i++) _donus(i) >= 0.5];
        final puan = [for (var i = 0; i < dogru.length; i++) acilan[i] && dogru[i]].where((d) => d).length;
        return Column(children: [
          Text('$puan/${dogru.length}', style: const TextStyle(color: _beyaz, fontSize: 56, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < dogru.length; i++)
                Transform(
                  alignment: Alignment.center,
                  // 0→0,5: yüzü dönerek kaybolur; 0,5→1: renkli yüzü geri döner.
                  transform: Matrix4.identity()..rotateX(pi * (_donus(i) < 0.5 ? _donus(i) : 1 - _donus(i))),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: !acilan[i] ? Colors.white24 : (dogru[i] ? _yesil : _kirmizi),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
            ],
          ),
        ]);
      },
    );
  }
}

const _kategoriIkonu = {
  'Bilim': Icons.science_rounded,
  'Tarih': Icons.account_balance_rounded,
  'Coğrafya': Icons.public_rounded,
  'Matematik': Icons.calculate_rounded,
  'Edebiyat': Icons.menu_book_rounded,
  'Sanat': Icons.palette_rounded,
  'Spor': Icons.sports_soccer_rounded,
};

class OyunEkrani extends StatefulWidget {
  const OyunEkrani({super.key, required this.sorular, this.titresim = true, this.sesler})
      : assert(sorular.length > 0, 'oyun en az bir soruyla açılır');
  final List<Soru> sorular;
  final bool titresim;
  final Sesler? sesler; // null: sessiz (testler)

  @override
  State<OyunEkrani> createState() => _OyunEkraniState();
}

class _OyunEkraniState extends State<OyunEkrani> with SingleTickerProviderStateMixin {
  final _cevaplar = <int?>[]; // her sorunun seçimi; null: süre doldu
  bool _cevaplandi = false; // doğru/yanlış gösteriliyor, dokunma kapalı
  int? _secilen;
  int _sonTik = soruSuresi; // kritik bölgede her saniye bir titreşim için

  // Süre zaman damgasıyla değil animasyonla akar: arka plana alınınca da doğru durur.
  late final AnimationController _saat = AnimationController(
    vsync: this,
    duration: const Duration(seconds: soruSuresi),
  )
    ..addListener(_tik)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _ilerle(null);
    });

  double get _gecen => _saat.value * soruSuresi;
  int get _kalan => (soruSuresi - _gecen).ceil();
  bool get _kritik => !_cevaplandi && _kalan <= kritikSure;

  @override
  void initState() {
    super.initState();
    _saat.forward();
  }

  @override
  void dispose() {
    _saat.dispose();
    super.dispose();
  }

  void _tik() {
    if (_kritik && _kalan < _sonTik) {
      _sonTik = _kalan;
      if (widget.titresim) HapticFeedback.selectionClick();
      widget.sesler?.cal(Ses.tik);
    }
  }

  /// Bir soruyu kapatır: seçim null ise süre dolmuştur. Doğruyu bir an gösterip geçer.
  Future<void> _ilerle(int? secim) async {
    if (_cevaplandi) return;
    _saat.stop();
    setState(() {
      _cevaplandi = true;
      _secilen = secim;
    });
    final soru = widget.sorular[_cevaplar.length];
    widget.sesler?.cal(secim == soru.dogru ? Ses.dogru : Ses.yanlis);
    if (widget.titresim) {
      if (secim == soru.dogru) {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    }
    await Future<void>.delayed(Duration(milliseconds: secim == null ? 1400 : 900));
    if (!mounted) return;
    _cevaplar.add(secim);
    if (_cevaplar.length == widget.sorular.length) {
      Navigator.of(context).pop(List<int?>.of(_cevaplar));
      return;
    }
    setState(() {
      _cevaplandi = false;
      _secilen = null;
      _sonTik = soruSuresi;
    });
    _saat.forward(from: 0);
  }

  Future<void> _bildir(Soru s) async {
    // shortcut: bildirimler cihazda tutuluyor; testte sunucuya/forma taşınacak.
    final k = await SharedPreferences.getInstance();
    await k.setStringList('bildirilen', [...?k.getStringList('bildirilen'), s.id]);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teşekkürler, soru incelenecek.')));
  }

  @override
  Widget build(BuildContext context) {
    final sira = _cevaplar.length;
    final soru = widget.sorular[sira];
    return PopScope(
      canPop: false, // oyundan geri tuşuyla çıkıp aynı günü tekrar oynamak engellenir
      child: Scaffold(
        body: Zemin(
          child: AnimatedBuilder(
            animation: _saat,
            builder: (context, _) => Stack(children: [
              // Son saniyelerde ekran kenarından kırmızı bir parıltı içeri yayılır.
              if (_kritik)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 1.1,
                          colors: [
                            Colors.transparent,
                            _kirmizi.withValues(alpha: 0.15 + 0.35 * (1 - (soruSuresi - _gecen) / kritikSure)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        _Etiket(metin: 'Soru ${sira + 1}/${widget.sorular.length}'),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Soruyu bildir',
                          color: Colors.white70,
                          icon: const Icon(Icons.flag_outlined),
                          onPressed: () => _bildir(soru),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      _Ilerleme(sorular: widget.sorular, cevaplar: _cevaplar),
                      const SizedBox(height: 24),
                      Center(child: _Sayac(gecen: _gecen, kritik: _kritik)),
                      const SizedBox(height: 20),
                      Center(child: _Etiket(metin: soru.kategori, ikon: _kategoriIkonu[soru.kategori])),
                      const SizedBox(height: 14),
                      Text(
                        soru.metin,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _beyaz, fontSize: 24, fontWeight: FontWeight.w700, height: 1.3),
                      ),
                      const Spacer(),
                      if (_cevaplandi && _secilen == null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text('Süre doldu!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _amber, fontSize: 20, fontWeight: FontWeight.w800)),
                        ),
                      for (var i = 0; i < soru.secenekler.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _Secenek(
                            harf: String.fromCharCode(65 + i),
                            metin: soru.secenekler[i],
                            durum: !_cevaplandi
                                ? _Durum.bekliyor
                                : i == soru.dogru
                                    ? _Durum.dogru
                                    : i == _secilen
                                        ? _Durum.yanlis
                                        : _Durum.soluk,
                            onTap: () => _ilerle(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Üstteki 10 parçalı şerit: geçilen sorular yeşil/kırmızı, sıradaki beyaz.
class _Ilerleme extends StatelessWidget {
  const _Ilerleme({required this.sorular, required this.cevaplar});
  final List<Soru> sorular;
  final List<int?> cevaplar;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < sorular.length; i++)
          Expanded(
            child: Container(
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: i < cevaplar.length
                    ? (cevaplar[i] == sorular[i].dogru ? _yesil : _kirmizi)
                    : i == cevaplar.length
                        ? _beyaz
                        : Colors.white24,
              ),
            ),
          ),
      ]);
}

/// Halka sayaç. Yeşilden sarıya akar; son [kritikSure] saniyede kırmızı olur ve
/// her saniyenin başında atar. Soru cevaplanınca [kritik] false olur, atış durur.
class _Sayac extends StatelessWidget {
  const _Sayac({required this.gecen, required this.kritik});
  final double gecen;
  final bool kritik;

  @override
  Widget build(BuildContext context) {
    final oran = 1 - gecen / soruSuresi;
    final renk = kritik ? _kirmizi : Color.lerp(_amber, _yesil, ((oran * soruSuresi - kritikSure) / (soruSuresi - kritikSure)).clamp(0, 1))!;
    final saniyeIci = gecen - gecen.floor(); // 0 saniyenin başı, 1 sonu
    final atis = kritik ? 1 + 0.18 * pow(1 - saniyeIci, 3) : 1.0;
    return Transform.scale(
      scale: atis.toDouble(),
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: oran,
            strokeWidth: 8,
            strokeCap: StrokeCap.round,
            color: renk,
            backgroundColor: Colors.white24,
          ),
          Center(
            child: Text(
              '${(soruSuresi - gecen).ceil()}',
              style: TextStyle(color: kritik ? _kirmizi : _beyaz, fontSize: 36, fontWeight: FontWeight.w900),
            ),
          ),
        ]),
      ),
    );
  }
}

enum _Durum { bekliyor, dogru, yanlis, soluk }

class _Secenek extends StatelessWidget {
  const _Secenek({required this.harf, required this.metin, required this.durum, required this.onTap});
  final String harf;
  final String metin;
  final _Durum durum;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (zemin, yazi, rozet) = switch (durum) {
      _Durum.dogru => (_yesil, _beyaz, Colors.white24),
      _Durum.yanlis => (_kirmizi, _beyaz, Colors.white24),
      _Durum.soluk => (Colors.white.withValues(alpha: 0.55), _koyu.withValues(alpha: 0.6), _koyu.withValues(alpha: 0.08)),
      _Durum.bekliyor => (_beyaz, _koyu, _koyu.withValues(alpha: 0.1)),
    };
    final kutu = AnimatedScale(
      scale: durum == _Durum.dogru || durum == _Durum.yanlis ? 1.03 : 1,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: zemin,
        borderRadius: BorderRadius.circular(18),
        elevation: durum == _Durum.bekliyor ? 3 : 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: durum == _Durum.bekliyor ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: rozet, shape: BoxShape.circle),
                child: switch (durum) {
                  _Durum.dogru => const Icon(Icons.check_rounded, color: _beyaz, size: 22),
                  _Durum.yanlis => const Icon(Icons.close_rounded, color: _beyaz, size: 22),
                  _ => Text(harf, style: TextStyle(color: yazi, fontWeight: FontWeight.w800, fontSize: 16)),
                },
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(metin, style: TextStyle(color: yazi, fontSize: 18, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ),
    );
    // Yanlış seçilen şık bir kez "hayır" der gibi sarsılır; animasyonları kapatan kullanıcıda sabit kalır.
    if (durum != _Durum.yanlis || MediaQuery.disableAnimationsOf(context)) return kutu;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(10 * sin(t * pi * 6) * (1 - t), 0),
        child: child,
      ),
      child: kutu,
    );
  }
}

class SonucEkrani extends StatelessWidget {
  const SonucEkrani({super.key, required this.sorular, required this.secimler});
  final List<Soru> sorular;
  final List<int?> secimler; // null: süre dolduğu için boş

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dogru = [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru];
    return Scaffold(
      body: Zemin(
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              const BackButton(color: _beyaz),
              Text('Cevaplar', style: t.titleLarge?.copyWith(color: _beyaz, fontWeight: FontWeight.w700)),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: _Etiket(metin: '${dogru.where((d) => d).length}/${sorular.length} doğru'),
              ),
            ]),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: sorular.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final s = sorular[i];
                  final secim = secimler[i];
                  return Card(
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(dogru[i] ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                color: dogru[i] ? _yesil : _kirmizi, size: 22),
                            const SizedBox(width: 8),
                            Text('${i + 1}. ${s.kategori}', style: t.labelLarge),
                          ]),
                          const SizedBox(height: 8),
                          Text(s.metin, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          if (!dogru[i])
                            Text('Senin cevabın: ${secim == null ? 'süre doldu' : s.secenekler[secim]}',
                                style: t.bodyMedium?.copyWith(color: _kirmizi)),
                          Text('Doğru cevap: ${s.secenekler[s.dogru]}',
                              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.bold, color: _yesil)),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero),
                              onPressed: () => launchUrl(Uri.parse(s.kaynak), mode: LaunchMode.externalApplication),
                              icon: const Icon(Icons.open_in_new, size: 16),
                              label: const Text('Kaynak'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gunluk.dart';
import 'hatirlatma.dart';
import 'paylasim_karti.dart';

const _sureSn = 60;

void main() => runApp(const Uygulama());

class Uygulama extends StatelessWidget {
  const Uygulama({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Günlük Bilgi',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const AnaSayfa(),
      );
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  List<Soru>? _banka;
  SharedPreferences? _kayit;
  final _bugun = gunNumarasi(DateTime.now());

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final json = jsonDecode(await rootBundle.loadString('assets/sorular.json')) as List;
    final kayit = await SharedPreferences.getInstance();
    setState(() {
      _banka = json.map((e) => Soru.fromJson(e as Map<String, dynamic>)).toList();
      _kayit = kayit;
    });
    _hatirlat();
  }

  void _hatirlat() {
    // Bildirim kurulamazsa oyun etkilenmesin; hata yalnızca hatırlatmayı kaçırır.
    hatirlatmalariKur(bugunOynadi: _kayit?.getInt('sonGun') == _bugun, seri: _seri)
        .catchError((Object e) => debugPrint('hatırlatma kurulamadı: $e'));
  }

  List<Soru> get _bugununSorulari => gununSorulari(_banka!, _bugun);

  /// Bugün verilen cevaplar; -1 süre dolduğu için boş kalan soru.
  List<int?>? get _bugununSecimleri {
    if (_kayit?.getInt('sonGun') != _bugun) return null;
    final s = _kayit?.getStringList('secimler');
    return s?.map((e) => e == '-1' ? null : int.parse(e)).toList();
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

  void _cevaplariGoster(List<int?> secimler) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SonucEkrani(sorular: _bugununSorulari, secimler: secimler)),
      );

  int get _seri {
    final son = _kayit?.getInt('sonGun');
    final seri = _kayit?.getInt('seri') ?? 0;
    // Dün ya da bugün oynamadıysa seri bozulmuştur.
    return (son == _bugun || son == _bugun - 1) ? seri : 0;
  }

  String? get _bugunkuKart => _kayit?.getInt('sonGun') == _bugun ? _kayit?.getString('kart') : null;

  Future<void> _basla() async {
    final sorular = _bugununSorulari;
    final secimler = await Navigator.of(context).push<List<int?>>(
      MaterialPageRoute(builder: (_) => OyunEkrani(sorular: sorular)),
    );
    if (secimler == null) return;
    final k = _kayit!;
    final ilkOyun = k.getInt('sonGun') == null;
    final seri = yeniSeri(sonGun: k.getInt('sonGun'), seri: k.getInt('seri') ?? 0, bugun: _bugun);
    final cevaplar = [for (var i = 0; i < sorular.length; i++) secimler[i] == sorular[i].dogru];
    final kart = sonucKarti(gun: _bugun, cevaplar: cevaplar, seri: seri);
    await k.setInt('seri', seri);
    await k.setInt('sonGun', _bugun);
    await k.setString('kart', kart);
    await k.setStringList('secimler', [for (final s in secimler) '${s ?? -1}']);
    setState(() {});
    // İzin, oyunu bitirmiş birine sorulur: "yarın hatırlatalım mı" o an anlamlı.
    if (ilkOyun) await izinIste().catchError((Object e) => debugPrint('izin: $e'));
    _hatirlat();
    if (mounted) _cevaplariGoster(secimler);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kart = _bugunkuKart;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _banka == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Text('Günlük Bilgi', style: t.displaySmall, textAlign: TextAlign.center),
                    Text('#$_bugun', style: t.titleLarge, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    Text('🔥 $_seri günlük seri', style: t.titleMedium, textAlign: TextAlign.center),
                    const Spacer(),
                    if (kart == null) ...[
                      Text('Bugünün 10 sorusu hazır. Süre $_sureSn saniye.', textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: _basla, child: const Text('Başla')),
                    ] else ...[
                      Text(kart, style: t.titleMedium, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _paylas(kart),
                        icon: const Icon(Icons.share),
                        label: const Text('Paylaş'),
                      ),
                      if (_bugununSecimleri case final secimler?) ...[
                        const SizedBox(height: 8),
                        OutlinedButton(onPressed: () => _cevaplariGoster(secimler), child: const Text('Cevapları gör')),
                      ],
                      const SizedBox(height: 8),
                      const Text('Yeni sorular gece yarısı.', textAlign: TextAlign.center),
                    ],
                    const Spacer(),
                  ],
                ),
        ),
      ),
    );
  }
}

class OyunEkrani extends StatefulWidget {
  const OyunEkrani({super.key, required this.sorular});
  final List<Soru> sorular;

  @override
  State<OyunEkrani> createState() => _OyunEkraniState();
}

class _OyunEkraniState extends State<OyunEkrani> {
  final _cevaplar = <int>[]; // seçilen şıkların sırası
  int? _secilen;
  int _kalan = _sureSn;
  late final Timer _saat;

  @override
  void initState() {
    super.initState();
    _saat = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _kalan--);
      if (_kalan <= 0) _bitir();
    });
  }

  @override
  void dispose() {
    _saat.cancel();
    super.dispose();
  }

  void _bitir() {
    _saat.cancel();
    // Süre biterse cevaplanmayan sorular boş (null) döner ve yanlış sayılır.
    final sonuc = <int?>[..._cevaplar, for (var i = _cevaplar.length; i < widget.sorular.length; i++) null];
    Navigator.of(context).pop(sonuc);
  }

  Future<void> _sec(int i) async {
    if (_secilen != null) return;
    setState(() => _secilen = i);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted || !_saat.isActive) return; // bekleme sırasında süre dolduysa oyun zaten bitti
    _cevaplar.add(i);
    if (_cevaplar.length == widget.sorular.length) return _bitir();
    setState(() => _secilen = null);
  }

  Future<void> _bildir(Soru s) async {
    // shortcut: bildirimler cihazda tutuluyor; testte sunucuya/forma taşınacak.
    final k = await SharedPreferences.getInstance();
    await k.setStringList('bildirilen', [...?k.getStringList('bildirilen'), s.id]);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teşekkürler, soru incelenecek.')));
  }

  @override
  Widget build(BuildContext context) {
    final soru = widget.sorular[_cevaplar.length];
    final t = Theme.of(context).textTheme;
    final renk = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false, // oyundan geri tuşuyla çıkıp aynı günü tekrar oynamak engellenir
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('${_cevaplar.length + 1} / ${widget.sorular.length}'),
          actions: [
            const Icon(Icons.timer_outlined, size: 20),
            const SizedBox(width: 4),
            Center(child: Text('$_kalan', style: t.titleMedium)),
            IconButton(tooltip: 'Soruyu bildir', icon: const Icon(Icons.flag_outlined), onPressed: () => _bildir(soru)),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: _kalan / _sureSn),
              const SizedBox(height: 24),
              Text(soru.kategori, style: t.labelLarge),
              const SizedBox(height: 8),
              Text(soru.metin, style: t.headlineSmall),
              const SizedBox(height: 24),
              for (var i = 0; i < soru.secenekler.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: _secilen == null
                          ? null
                          : i == soru.dogru
                              ? Colors.green.shade300
                              : i == _secilen
                                  ? renk.errorContainer
                                  : null,
                    ),
                    onPressed: () => _sec(i),
                    child: Text(soru.secenekler[i], style: t.titleMedium),
                  ),
                ),
            ],
          ),
        ),
      ),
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
      appBar: AppBar(title: Text('Cevaplar  ${dogru.where((d) => d).length}/${sorular.length}')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sorular.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final s = sorular[i];
          final secim = secimler[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${dogru[i] ? '🟩' : '🟥'}  ${i + 1}. ${s.kategori}', style: t.labelLarge),
                  const SizedBox(height: 6),
                  Text(s.metin, style: t.titleMedium),
                  const SizedBox(height: 8),
                  if (!dogru[i])
                    Text('Senin cevabın: ${secim == null ? 'süre doldu' : s.secenekler[secim]}',
                        style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                  Text('Doğru cevap: ${s.secenekler[s.dogru]}', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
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
    );
  }
}

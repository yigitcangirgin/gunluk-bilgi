part of 'main.dart';

/// Kullanıcı ayarları. Değerler cihazda; varsayılanlar ilk açılışta geçerli.
extension Ayarlar on SharedPreferences {
  bool get hatirlatmaAcik => getBool('hatirlatma') ?? true;
  int get hatirlatmaDakikasi => getInt('hatirlatmaDakikasi') ?? hatirlatmaSaati * 60;
  bool get titresim => getBool('titresim') ?? true;
  bool get ses => getBool('ses') ?? true;
  int get dondurma => getInt('dondurma') ?? 0;
  Istatistik get istatistik => Istatistik.fromJson(getString('istatistik'));
  double get guc => getDouble('guc') ?? baslangicGucu(getInt('seri') ?? 0);
  TekrarDurumu get tekrar => tekrarFromJson(getString('tekrar'));
}

/// Ayarlar ve istatistik ekranlarının ortak iskeleti: zemin, geri tuşu, başlık.
class _AltSayfa extends StatelessWidget {
  const _AltSayfa({required this.baslik, required this.children});
  final String baslik;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Zemin(
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const BackButton(color: _beyaz),
                Text(baslik,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: _beyaz, fontWeight: FontWeight.w700)),
              ]),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: children),
              ),
            ]),
          ),
        ),
      );
}

class _Kart extends StatelessWidget {
  const _Kart({required this.child, this.baslik});
  final Widget child;
  final String? baslik;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, baslik == null ? 4 : 16, 0, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (baslik != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(baslik!, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
            child,
          ]),
        ),
      );
}

class AyarlarEkrani extends StatefulWidget {
  const AyarlarEkrani({super.key, required this.kayit});
  final SharedPreferences kayit;

  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  SharedPreferences get _k => widget.kayit;

  Future<void> _hatirlatmaDegisti(bool acik) async {
    await _k.setBool('hatirlatma', acik);
    setState(() {});
    if (acik) await izinIste().catchError((Object e) => debugPrint('izin: $e'));
  }

  Future<void> _saatSec() async {
    final d = _k.hatirlatmaDakikasi;
    final secilen = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: d ~/ 60, minute: d % 60),
      helpText: 'Hatırlatma saati',
    );
    if (secilen == null) return;
    await _k.setInt('hatirlatmaDakikasi', secilen.hour * 60 + secilen.minute);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = _k.hatirlatmaDakikasi;
    final saat = '${(d ~/ 60).toString().padLeft(2, '0')}:${(d % 60).toString().padLeft(2, '0')}';
    return _AltSayfa(baslik: 'Ayarlar', children: [
      _Kart(
        child: Column(children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_rounded),
            title: const Text('Günlük hatırlatma'),
            subtitle: const Text('O gün oynamadıysan bir kez hatırlatır'),
            value: _k.hatirlatmaAcik,
            onChanged: _hatirlatmaDegisti,
          ),
          ListTile(
            enabled: _k.hatirlatmaAcik,
            leading: const Icon(Icons.schedule_rounded),
            title: const Text('Hatırlatma saati'),
            trailing: Text(saat, style: Theme.of(context).textTheme.titleMedium),
            onTap: _saatSec,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_rounded),
            title: const Text('Ses'),
            subtitle: const Text('Ses efektleri; telefon sessizdeyken çalmaz'),
            value: _k.ses,
            onChanged: (v) async {
              await _k.setBool('ses', v);
              setState(() {});
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration_rounded),
            title: const Text('Titreşim'),
            subtitle: const Text('Cevaplarda ve son saniyelerde'),
            value: _k.titresim,
            onChanged: (v) async {
              await _k.setBool('titresim', v);
              setState(() {});
            },
          ),
        ]),
      ),
      _Kart(
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.help_outline_rounded),
            title: const Text('Nasıl oynanır'),
            onTap: () => nasilOynanir(context),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Gizlilik'),
            onTap: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Gizlilik'),
                content: const Text(
                  'Günlük Bilgi hesap istemez ve kişisel veri toplamaz. Serin, sonuçların, '
                  'istatistiklerin ve ayarların yalnızca bu telefonda saklanır; hiçbir sunucuya '
                  'gönderilmez. Uygulamayı silince hepsi silinir.',
                ),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam'))],
              ),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// Kuralları anlatan pencere. İlk açılışta kendiliğinden, sonra ayarlardan açılır.
Future<void> nasilOynanir(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) {
        Widget satir(IconData ikon, String metin) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(ikon, color: _koyu),
                const SizedBox(width: 12),
                Expanded(child: Text(metin, style: const TextStyle(fontSize: 16, height: 1.35))),
              ]),
            );
        return AlertDialog(
          title: const Text('Nasıl oynanır'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            satir(Icons.today_rounded, 'Her gün $soruSayisi yeni soru. Yeni sorular gece yarısı gelir.'),
            satir(Icons.timer_rounded, 'Her soruya $soruSuresi saniye. Süre dolarsa soru boş geçer.'),
            satir(Icons.local_fire_department_rounded, 'Her gün oyna, serin büyüsün. Bir gün kaçırırsan seri sıfırlanır.'),
            satir(Icons.ac_unit_rounded,
                'Her $dondurmaAraligi günlük seride bir seri dondurma kazanırsın (en fazla $enFazlaDondurma). Kaçırdığın günü kapatır.'),
            satir(Icons.share_rounded, 'Bitirince sonucunu paylaş, cevapları ve kaynaklarını gör.'),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Anladım'))],
        );
      },
    );

class IstatistikEkrani extends StatelessWidget {
  const IstatistikEkrani(
      {super.key, required this.istatistik, required this.seri, required this.gucYuzde, this.bugunkuPuan});
  final Istatistik istatistik;
  final int seri;
  final int gucYuzde;
  final int? bugunkuPuan; // dağılımda bugünün çubuğu vurgulanır

  @override
  Widget build(BuildContext context) {
    final ist = istatistik;
    final t = Theme.of(context).textTheme;
    if (ist.oyun == 0) {
      return _AltSayfa(baslik: 'İstatistikler', children: [
        _Kart(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('İlk oyununu bitirince istatistiklerin burada görünecek.',
                textAlign: TextAlign.center, style: t.titleMedium),
          ),
        ),
      ]);
    }
    final enCok = ist.dagilim.reduce(max);
    final kategoriler = ist.kategoriler.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return _AltSayfa(baslik: 'İstatistikler', children: [
      _Kart(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            _Sayi(deger: '${ist.oyun}', etiket: 'Oyun'),
            _Sayi(deger: '%${ist.basariYuzde}', etiket: 'Doğru'),
            _Sayi(deger: '$seri', etiket: 'Seri'),
            _Sayi(deger: '${max(ist.enUzunSeri, seri)}', etiket: 'En uzun seri'),
          ]),
        ),
      ),
      _Kart(
        baslik: 'Alışkanlık gücü',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: gucYuzde / 100, minHeight: 10),
                ),
              ),
              const SizedBox(width: 12),
              Text('%$gucYuzde', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            Text('Her oynadığın gün artar, kaçırdığın gün yavaşça azalır. Seri bozulsa da sıfırlanmaz.',
                style: t.bodySmall),
          ]),
        ),
      ),
      _Kart(
        baslik: 'Doğru sayısı dağılımı',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(children: [
            for (var n = ist.dagilim.length - 1; n >= 0; n--)
              _Cubuk(
                etiket: '$n',
                oran: enCok == 0 ? 0 : ist.dagilim[n] / enCok,
                deger: '${ist.dagilim[n]}',
                renk: n == bugunkuPuan ? _yesil : _acik,
              ),
          ]),
        ),
      ),
      _Kart(
        baslik: 'Kategoriler',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(children: [
            for (final e in kategoriler)
              _Cubuk(
                etiket: e.key,
                ikon: _kategoriIkonu[e.key],
                etiketGenislik: 120,
                oran: e.value.$1 / e.value.$2,
                deger: '%${(e.value.$1 * 100 / e.value.$2).round()}',
                renk: _acik,
              ),
          ]),
        ),
      ),
    ]);
  }
}

class _Sayi extends StatelessWidget {
  const _Sayi({required this.deger, required this.etiket});
  final String deger;
  final String etiket;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(deger, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _koyu)),
          Text(etiket, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );
}

/// Yatay çubuk: solda etiket, çubuğun ucunda değer. Değer yazısı hep koyu mürekkep.
class _Cubuk extends StatelessWidget {
  const _Cubuk({
    required this.etiket,
    required this.oran,
    required this.deger,
    required this.renk,
    this.ikon,
    this.etiketGenislik = 24,
  });
  final String etiket;
  final double oran;
  final String deger;
  final Color renk;
  final IconData? ikon;
  final double etiketGenislik;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(
            width: etiketGenislik,
            child: Row(children: [
              if (ikon != null) ...[Icon(ikon, size: 18, color: _koyu), const SizedBox(width: 6)],
              Flexible(child: Text(etiket, overflow: TextOverflow.ellipsis)),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Row(children: [
                Container(
                  // Sıfır olan çubuk da ince bir çizgi olarak görünsün.
                  width: max(4, (c.maxWidth - 44) * oran),
                  height: 18,
                  decoration: BoxDecoration(
                    color: renk,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                  ),
                ),
                const SizedBox(width: 6),
                Text(deger, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ]),
      );
}

/// Seri kilometre taşı, dondurma kazanımı ya da dondurmanın seriyi kurtarması.
Future<void> seriKutlamasi(BuildContext context,
        {required int seri,
        required int dondurma,
        required bool kazanildi,
        required int kullanilan,
        required VoidCallback paylas,
        Sesler? sesler}) {
  final kilometreTasi = seriKutlamalari.contains(seri);
  // Büyük kutlama yalnızca kilometre taşlarına saklanır; her gün olursa sıradanlaşır.
  if (kilometreTasi) sesler?.cal(Ses.kutlama);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: kilometreTasi
          ? const BuyuyenAlev()
          : const Icon(Icons.local_fire_department_rounded, color: _amber, size: 56),
        title: Text('$seri günlük seri!', textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (kullanilan > 0)
            Text(
              kullanilan == 1
                  ? 'Bir günü kaçırdın ama seri dondurman serini korudu.'
                  : '$kullanilan günü kaçırdın ama seri dondurmaların serini korudu.',
              textAlign: TextAlign.center,
            ),
          if (kazanildi) ...[
            if (kullanilan > 0) const SizedBox(height: 8),
            Text('Bir seri dondurma kazandın. Elinde $dondurma/$enFazlaDondurma var.', textAlign: TextAlign.center),
          ],
          if (kullanilan == 0 && !kazanildi) const Text('Harika gidiyorsun, yarın da gel!', textAlign: TextAlign.center),
        ]),
        actions: [
          // Paylaşım çağrısı yalnızca kilometre taşlarında; dondurma bildirimi tek başına çağırmaz.
          if (kilometreTasi)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                paylas();
              },
              child: const Text('Paylaş'),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Devam')),
        ],
      ),
    );
}

/// Tam puan yapılan gün (çoğunlukla 10/10; bankadan çıkarılan soru günü kısaltabilir).
/// Paylaş, günün skorunu (meydan okumayı) paylaşır.
Future<void> tamPuanKutlamasi(BuildContext context,
    {required int soruSayisi, required VoidCallback paylas, Sesler? sesler}) {
  sesler?.cal(Ses.kutlama);
  return showDialog<void>(
    context: context,
    builder: (context) => Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: IgnorePointer(child: Konfeti())),
      AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded, color: _amber, size: 56),
        title: Text('$soruSayisi/$soruSayisi! Kusursuz gün', textAlign: TextAlign.center),
        content: const Text('Bugünün bütün sorularını bildin. Arkadaşların kaç yapacak?', textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Devam')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              paylas();
            },
            child: const Text('Paylaş'),
          ),
        ],
      ),
    ]),
  );
}

/// Paylaşım penceresini açar; açılamazsa (eklenti yok, görsel üretilemedi) oyunu
/// durdurmaz, kısa bir uyarı gösterir.
Future<void> guvenliPaylas(BuildContext context, Future<void> Function() paylas) async {
  final mesajci = ScaffoldMessenger.maybeOf(context);
  try {
    await paylas();
  } on Object catch (e) {
    debugPrint('paylaşım: $e');
    mesajci?.showSnackBar(const SnackBar(content: Text('Paylaşılamadı, tekrar dene.')));
  }
}

/// Kilometre taşı alevi: küçükten yaylanarak büyür, bir an sallanıp durur.
/// Sonsuz döngü yok; animasyonları kapatan kullanıcıda sabit simgedir.
class BuyuyenAlev extends StatelessWidget {
  const BuyuyenAlev({super.key});

  @override
  Widget build(BuildContext context) {
    const alev = Icon(Icons.local_fire_department_rounded, color: _amber, size: 72);
    if (MediaQuery.disableAnimationsOf(context)) return alev;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (context, t, child) => Transform.rotate(
        angle: 0.12 * sin(t * pi * 5) * (1 - t),
        child: Transform.scale(scale: 0.25 + 0.75 * Curves.elasticOut.transform(t), child: child),
      ),
      child: alev,
    );
  }
}

/// 10/10 kutlamasında ekranın üstünden bir kez yağan konfeti.
class Konfeti extends StatefulWidget {
  const Konfeti({super.key});

  @override
  State<Konfeti> createState() => _KonfetiState();
}

class _KonfetiState extends State<Konfeti> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  final _parcalar = _KonfetiParcasi.uret(70);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_a.isAnimating && _a.value == 0) _a.forward();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return CustomPaint(painter: _KonfetiBoyaci(_a, _parcalar));
  }
}

class _KonfetiParcasi {
  _KonfetiParcasi(this.x, this.gecikme, this.hiz, this.salinim, this.donus, this.renk);
  final double x, gecikme, hiz, salinim, donus; // x: 0..1 genişlik; hiz: ekran/süre
  final Color renk;

  static const _renkler = [_amber, _yesil, Color(0xFF42A5F5), Color(0xFFEC407A), _beyaz];

  static List<_KonfetiParcasi> uret(int n) {
    final r = Random(7);
    return [
      for (var i = 0; i < n; i++)
        _KonfetiParcasi(
          r.nextDouble(),
          r.nextDouble() * 0.35,
          0.9 + r.nextDouble() * 0.7,
          r.nextDouble() * 2 * pi,
          (r.nextDouble() - 0.5) * 14,
          _renkler[i % _renkler.length],
        ),
    ];
  }
}

class _KonfetiBoyaci extends CustomPainter {
  _KonfetiBoyaci(this.a, this.parcalar) : super(repaint: a);
  final Animation<double> a;
  final List<_KonfetiParcasi> parcalar;

  @override
  void paint(Canvas canvas, Size size) {
    final boya = Paint();
    for (final p in parcalar) {
      final t = ((a.value - p.gecikme) / (1 - p.gecikme)).clamp(0.0, 1.0);
      if (t == 0 || t == 1) continue;
      final y = -20 + (size.height + 40) * t * t * p.hiz; // yerçekimiyle hızlanır
      final x = p.x * size.width + 18 * sin(p.salinim + t * 9);
      boya.color = p.renk.withValues(alpha: t > 0.8 ? (1 - t) * 5 : 1);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.donus * t)
        ..drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), boya)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_KonfetiBoyaci eski) => false;
}

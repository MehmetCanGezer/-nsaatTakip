import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'package:intl/intl.dart';
import 'pdf_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStorage.init();
  runApp(const OnerUygulamasi());
}

// ═══════════════════════════════════════════════════════
// LOCAL STORAGE SERVİSİ
// ═══════════════════════════════════════════════════════
class LocalStorage {
  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static Future<void> projeleriKaydet(List<Proje> projeler) async {
    try {
      final data = projeler.map((p) => p.toJson()).toList();
      await _prefs!.setString('projeler', json.encode(data));
    } catch (e) {
      debugPrint('LocalStorage kayıt hatası: $e');
    }
  }

  static Future<List<Proje>> projeleriYukle() async {
    try {
      final str = _prefs!.getString('projeler');
      if (str == null || str.isEmpty) return [];
      final list = json.decode(str) as List<dynamic>;
      return list
          .map((j) => Proje.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('LocalStorage yükleme hatası: $e');
      return [];
    }
  }
}

// ═══════════════════════════════════════════════════════
// TEMA
// ═══════════════════════════════════════════════════════
class AppColors {
  final bool dark;
  const AppColors(this.dark);
  
  // Dark mode: Gelişmiş, göz yormayan derin mavi/lacivert tonları (Premium his)
  Color get bg => dark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get surface => dark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
  Color get card => dark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
  Color get sidebar => dark ? const Color(0xFF0B1120) : const Color(0xFFFFFFFF);
  Color get border => dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get text => dark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get textSub => dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get textMut => dark ? const Color(0xFF475569) : const Color(0xFF94A3B8);
  Color get hoverRow => dark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : const Color(0xFFF1F5F9);
  Color get inputFill => dark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  
  // Hafif renkler (Bildirimler, rozetler vb.)
  Color get greenLight => dark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5);
  Color get redLight => dark ? const Color(0xFF7F1D1D) : const Color(0xFFFEE2E2);
  Color get purpleLight => dark ? const Color(0xFF4C1D95) : const Color(0xFFEDE9FE);
  Color get amberLight => dark ? const Color(0xFF78350F) : const Color(0xFFFEF3C7);
  Color get cyanLight => dark ? const Color(0xFF164E63) : const Color(0xFFECFEFF);
  
  // Canlı, profesyonel marka renkleri
  static const Color primary = Color(0xFF2563EB); // Royal Blue
  static const Color purple = Color(0xFF8B5CF6);
  static const Color green = Color(0xFF10B981);
  static const Color red = Color(0xFFEF4444);
  static const Color amber = Color(0xFFF59E0B);
  static const Color blue = Color(0xFF3B82F6);
  static const Color orange = Color(0xFFF97316);
  static const Color pink = Color(0xFFEC4899);
  static const Color cyan = Color(0xFF06B6D4);
}

class ThemeProvider extends InheritedWidget {
  final AppColors colors;
  final VoidCallback toggleDark;
  const ThemeProvider({
    super.key,
    required this.colors,
    required this.toggleDark,
    required super.child,
  });
  static ThemeProvider of(BuildContext ctx) =>
      ctx.dependOnInheritedWidgetOfExactType<ThemeProvider>()!;
  @override
  bool updateShouldNotify(ThemeProvider old) => old.colors.dark != colors.dark;
}

// ═══════════════════════════════════════════════════════
// TOAST
// ═══════════════════════════════════════════════════════
enum ToastTip { basari, hata, bilgi, uyari }

void showToast(
  BuildContext context,
  String msg, {
  ToastTip tip = ToastTip.basari,
}) {
  final colors = {
    ToastTip.basari: AppColors.green,
    ToastTip.hata: AppColors.red,
    ToastTip.bilgi: AppColors.blue,
    ToastTip.uyari: AppColors.amber,
  }[tip]!;
  final icons = {
    ToastTip.basari: Icons.check_circle_rounded,
    ToastTip.hata: Icons.error_rounded,
    ToastTip.bilgi: Icons.info_rounded,
    ToastTip.uyari: Icons.warning_rounded,
  }[tip]!;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ToastW(
      msg: msg,
      renk: colors,
      icon: icons,
      onDone: () {
        try {
          entry.remove();
        } catch (_) {}
      },
    ),
  );
  Overlay.of(context).insert(entry);
}

class _ToastW extends StatefulWidget {
  final String msg;
  final Color renk;
  final IconData icon;
  final VoidCallback onDone;
  const _ToastW({
    required this.msg,
    required this.renk,
    required this.icon,
    required this.onDone,
  });
  @override
  State<_ToastW> createState() => _ToastWState();
}

class _ToastWState extends State<_ToastW> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _s, _o;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _s = Tween<double>(
      begin: 30,
      end: 0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));
    _o = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));
    _c.forward();
    Future.delayed(const Duration(milliseconds: 2800), () async {
      if (mounted) {
        await _c.reverse();
        if (mounted) widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    top: 24,
    right: 24,
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Opacity(
        opacity: _o.value,
        child: Transform.translate(offset: Offset(0, -_s.value), child: child),
      ),
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: widget.renk,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: widget.renk.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, color: Colors.white, size: 18),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  widget.msg,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ═══════════════════════════════════════════════════════
// ONAY DİALOGU
// ═══════════════════════════════════════════════════════
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Onayla',
  Color confirmColor = AppColors.red,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    pageBuilder: (ctx, a1, a2) => _ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      confirmColor: confirmColor,
    ),
    transitionBuilder: (ctx, a1, a2, child) => ScaleTransition(
      scale: Tween(
        begin: 0.88,
        end: 1.0,
      ).animate(CurvedAnimation(parent: a1, curve: Curves.easeOutBack)),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: a1, curve: Curves.easeOut),
        child: child,
      ),
    ),
    transitionDuration: const Duration(milliseconds: 220),
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black54,
  );
  return result ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  final String title, message, confirmLabel;
  final Color confirmColor;
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmColor,
  });
  @override
  Widget build(BuildContext context) {
    final colors = ThemeProvider.of(context).colors;
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      child: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: confirmColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.help_outline_rounded,
                  color: confirmColor,
                  size: 26,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: colors.text,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(fontSize: 13, color: colors.textSub),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Vazgeç',
                        style: TextStyle(color: colors.textSub),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: confirmColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PARA FORMATTER
// ═══════════════════════════════════════════════════════
class CurrencyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldVal,
    TextEditingValue newVal,
  ) {
    final raw = newVal.text.replaceAll('.', '');
    if (raw.isEmpty) {
      return newVal.copyWith(text: '');
    }
    final n = int.tryParse(raw);
    if (n == null) {
      return oldVal;
    }
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    final formatted = buf.toString();
    return newVal.copyWith(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

double parsePara(String s) => double.tryParse(s.replaceAll('.', '')) ?? 0;
String formatPara(double v) {
  final a = v.abs();
  if (a >= 1000000) return '${(a / 1000000).toStringAsFixed(1)}M₺';
  if (a >= 1000) return '${(a / 1000).toStringAsFixed(0)}K₺';
  return '${a.toStringAsFixed(0)}₺';
}

String formatTam(num v) {
  final p = v.abs().toStringAsFixed(2).split('.');
  final i = p[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]}.',
  );
  return '$i,${p[1]} ₺';
}

String formatSayi(num v) {
  final s = v.abs().toInt().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

// ═══════════════════════════════════════════════════════
// MODELLER
// ═══════════════════════════════════════════════════════
enum GorevOncelik { dusuk, normal, yuksek }

class GelirTaksit {
  final String id;
  double miktar;
  DateTime vadeTarihi;
  bool odendiMi;
  GelirTaksit({
    required this.id,
    required this.miktar,
    required this.vadeTarihi,
    this.odendiMi = false,
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'miktar': miktar,
    'vadeTarihi': vadeTarihi.millisecondsSinceEpoch,
    'odendiMi': odendiMi,
  };
  factory GelirTaksit.fromJson(Map<String, dynamic> j) => GelirTaksit(
    id: j['id'] as String,
    miktar: (j['miktar'] as num).toDouble(),
    vadeTarihi: DateTime.fromMillisecondsSinceEpoch(j['vadeTarihi'] as int),
    odendiMi: (j['odendiMi'] as bool?) ?? false,
  );
}


class GiderKalem {
  final String id;
  String tur, aciklama, kategori, notlar;
  double miktar, birimFiyat;
  DateTime tarih;
  String? faturaNo;
  DateTime? faturaTarih;
  double? sozlesmeTutari;

  GiderKalem({
    required this.id,
    required this.tur,
    this.aciklama = '',
    required this.kategori,
    required this.miktar,
    required this.birimFiyat,
    required this.tarih,
    this.notlar = '',
    this.faturaNo,
    this.faturaTarih,
    this.sozlesmeTutari,
  });
  double get toplam => miktar * birimFiyat;
  Map<String, dynamic> toJson() => {
    'id': id,
    'tur': tur,
    'aciklama': aciklama,
    'kategori': kategori,
    'miktar': miktar,
    'birimFiyat': birimFiyat,
    'notlar': notlar,
    'tarih': tarih.millisecondsSinceEpoch,
    'faturaNo': faturaNo,
    'faturaTarih': faturaTarih?.millisecondsSinceEpoch,
    'sozlesmeTutari': sozlesmeTutari,
  };
  factory GiderKalem.fromJson(Map<String, dynamic> j) => GiderKalem(
    id: j['id'] as String,
    tur: j['tur'] as String,
    aciklama: (j['aciklama'] as String?) ?? '',
    kategori: j['kategori'] as String,
    miktar: (j['miktar'] as num).toDouble(),
    birimFiyat: (j['birimFiyat'] as num).toDouble(),
    notlar: (j['notlar'] as String?) ?? '',
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    faturaNo: j['faturaNo'] as String?,
    faturaTarih: j['faturaTarih'] != null ? DateTime.fromMillisecondsSinceEpoch(j['faturaTarih'] as int) : null,
    sozlesmeTutari: j['sozlesmeTutari'] != null ? (j['sozlesmeTutari'] as num).toDouble() : null,
  );
}

class GelirKalem {
  final String id;
  String tur, aciklama, kategori, notlar;
  double miktar, birimFiyat;
  DateTime tarih;
  String? faturaNo;
  DateTime? faturaTarih;
  List<GelirTaksit>? taksitler;
  double? pesinat;
  double? sozlesmeTutari;

  GelirKalem({
    required this.id,
    required this.tur,
    this.aciklama = '',
    required this.kategori,
    required this.miktar,
    required this.birimFiyat,
    required this.tarih,
    this.notlar = '',
    this.faturaNo,
    this.faturaTarih,
    this.taksitler,
    this.pesinat,
    this.sozlesmeTutari,
  });
  double get toplam => miktar * birimFiyat;
  Map<String, dynamic> toJson() => {
    'id': id,
    'tur': tur,
    'aciklama': aciklama,
    'kategori': kategori,
    'miktar': miktar,
    'birimFiyat': birimFiyat,
    'notlar': notlar,
    'tarih': tarih.millisecondsSinceEpoch,
    'faturaNo': faturaNo,
    'faturaTarih': faturaTarih?.millisecondsSinceEpoch,
    'taksitler': taksitler?.map((t) => t.toJson()).toList(),
    'pesinat': pesinat,
    'sozlesmeTutari': sozlesmeTutari,
  };
  factory GelirKalem.fromJson(Map<String, dynamic> j) => GelirKalem(
    id: j['id'] as String,
    tur: j['tur'] as String,
    aciklama: (j['aciklama'] as String?) ?? '',
    kategori: j['kategori'] as String,
    miktar: (j['miktar'] as num).toDouble(),
    birimFiyat: (j['birimFiyat'] as num).toDouble(),
    notlar: (j['notlar'] as String?) ?? '',
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    faturaNo: j['faturaNo'] as String?,
    faturaTarih: j['faturaTarih'] != null ? DateTime.fromMillisecondsSinceEpoch(j['faturaTarih'] as int) : null,
    taksitler: (j['taksitler'] as List<dynamic>?)
        ?.map((t) => GelirTaksit.fromJson(t as Map<String, dynamic>))
        .toList(),
    pesinat: j['pesinat'] != null ? (j['pesinat'] as num).toDouble() : null,
    sozlesmeTutari: j['sozlesmeTutari'] != null ? (j['sozlesmeTutari'] as num).toDouble() : null,
  );
}

class IsciOdeme {
  final String id;
  String adSoyad, gorevi, notlar;
  List<GelirTaksit> odemeler;
  bool odendiMi;
  DateTime tarih;
  IsciOdeme({
    required this.id,
    required this.adSoyad,
    required this.gorevi,
    required this.odemeler,
    required this.tarih,
    this.odendiMi = false,
    this.notlar = '',
  });
  double get toplam => odemeler.fold(0.0, (s, k) => s + k.miktar);
  Map<String, dynamic> toJson() => {
    'id': id,
    'adSoyad': adSoyad,
    'gorevi': gorevi,
    'odemeler': odemeler.map((o) => o.toJson()).toList(),
    'odendiMi': odendiMi,
    'notlar': notlar,
    'tarih': tarih.millisecondsSinceEpoch,
  };
  factory IsciOdeme.fromJson(Map<String, dynamic> j) => IsciOdeme(
    id: j['id'] as String,
    adSoyad: j['adSoyad'] as String,
    gorevi: j['gorevi'] as String,
    odemeler: (j['odemeler'] as List<dynamic>?)
        ?.map((o) => GelirTaksit.fromJson(o as Map<String, dynamic>))
        .toList() ?? [],
    odendiMi: (j['odendiMi'] as bool?) ?? false,
    notlar: (j['notlar'] as String?) ?? '',
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
  );
}

class Aktivite {
  final String tip, tur, projeAdi;
  final double miktar;
  final DateTime zaman;
  final bool gelirMi;
  Aktivite({
    required this.tip,
    required this.tur,
    required this.projeAdi,
    required this.miktar,
    required this.zaman,
    required this.gelirMi,
  });
  Map<String, dynamic> toJson() => {
    'tip': tip,
    'tur': tur,
    'projeAdi': projeAdi,
    'miktar': miktar,
    'zaman': zaman.millisecondsSinceEpoch,
    'gelirMi': gelirMi,
  };
  factory Aktivite.fromJson(Map<String, dynamic> j) => Aktivite(
    tip: j['tip'] as String,
    tur: j['tur'] as String,
    projeAdi: j['projeAdi'] as String,
    miktar: (j['miktar'] as num).toDouble(),
    zaman: DateTime.fromMillisecondsSinceEpoch(j['zaman'] as int),
    gelirMi: (j['gelirMi'] as bool?) ?? false,
  );
}

class Gorev {
  final String id;
  String baslik, aciklama;
  bool tamamlandi;
  GorevOncelik oncelik;
  DateTime? bitisTarihi;
  final DateTime olusturma;
  Gorev({
    required this.id,
    required this.baslik,
    this.aciklama = '',
    this.tamamlandi = false,
    this.oncelik = GorevOncelik.normal,
    required this.olusturma,
    this.bitisTarihi,
  });
}

class Not {
  final String id;
  String icerik;
  final DateTime olusturma;
  Not({required this.id, required this.icerik, required this.olusturma});
}

class Musteri {
  final String id;
  String ad, telefon, email, proje, durum;
  Musteri({
    required this.id,
    required this.ad,
    required this.telefon,
    required this.email,
    required this.proje,
    required this.durum,
  });
}

class Profil {
  String ad, soyad, unvan, telefon, email, adres;
  Profil({
    this.ad = 'Yönetici',
    this.soyad = '',
    this.unvan = 'Proje Müdürü',
    this.telefon = '',
    this.email = '',
    this.adres = '',
  });
}

class SilinmisProje {
  final Proje proje;
  final DateTime silinmeZamani;
  SilinmisProje({required this.proje, required this.silinmeZamani});
  bool get otomatikSilSaati =>
      DateTime.now().difference(silinmeZamani).inHours >= 24;
  Duration get kalanSure =>
      const Duration(hours: 24) - DateTime.now().difference(silinmeZamani);
}

class Proje {
  final String ad;
  final int colorIndex;
  String durum;
  final DateTime baslangicTarihi;
  DateTime? bitisTarihi;
  List<GiderKalem> giderler;
  List<GelirKalem> gelirler;
  List<IsciOdeme> isciOdemeleri;
  List<Aktivite> aktiviteler;
  Proje({
    required this.ad,
    required this.colorIndex,
    String? durum,
    DateTime? baslangicTarihi,
    this.bitisTarihi,
    List<GiderKalem>? giderler,
    List<GelirKalem>? gelirler,
    List<IsciOdeme>? isciOdemeleri,
    List<Aktivite>? aktiviteler,
  }) : durum = durum ?? _dd(colorIndex),
       baslangicTarihi =
           baslangicTarihi ??
           DateTime(2024, 1 + colorIndex % 11, (colorIndex * 3 % 28) + 1),
       giderler = giderler ?? [],
       gelirler = gelirler ?? [],
       isciOdemeleri = isciOdemeleri ?? [],
       aktiviteler = aktiviteler ?? [];
  static String _dd(int i) {
    const d = [
      'Devam Ediyor',
      'Tamamlandı',
      'Devam Ediyor',
      'Planlama',
      'Devam Ediyor',
      'Tamamlandı',
      'Planlama',
      'Devam Ediyor',
    ];
    return d[i % d.length];
  }

  bool get bitisTarihiGerekli => durum == 'Tamamlandı' || durum == 'Durduruldu';
  double get toplamInsaatGider => giderler.fold(0, (s, k) => s + k.toplam);
  double get toplamIsciOdeme => isciOdemeleri.fold(0, (s, k) => s + k.toplam);
  double get odenenIsci =>
      isciOdemeleri.where((i) => i.odendiMi).fold(0, (s, k) => s + k.toplam);
  double get odenecekBakiye => toplamIsciOdeme - odenenIsci;
  double get toplamGider => toplamInsaatGider + toplamIsciOdeme;
  double get toplamGelir => gelirler.fold(0, (s, k) => s + k.toplam);
  double get karZarar => toplamGelir - toplamGider;
  Map<String, dynamic> toJson() => {
    'ad': ad,
    'colorIndex': colorIndex,
    'durum': durum,
    'baslangicTarihi': baslangicTarihi.millisecondsSinceEpoch,
    'bitisTarihi': bitisTarihi?.millisecondsSinceEpoch,
    'giderler': giderler.map((g) => g.toJson()).toList(),
    'gelirler': gelirler.map((g) => g.toJson()).toList(),
    'isciOdemeleri': isciOdemeleri.map((i) => i.toJson()).toList(),
    'aktiviteler': aktiviteler.map((a) => a.toJson()).toList(),
  };
  factory Proje.fromJson(Map<String, dynamic> j) => Proje(
    ad: j['ad'] as String,
    colorIndex: j['colorIndex'] as int,
    durum: j['durum'] as String?,
    baslangicTarihi: DateTime.fromMillisecondsSinceEpoch(
      j['baslangicTarihi'] as int,
    ),
    bitisTarihi: j['bitisTarihi'] != null
        ? DateTime.fromMillisecondsSinceEpoch(j['bitisTarihi'] as int)
        : null,
    giderler:
        (j['giderler'] as List<dynamic>?)
            ?.map((g) => GiderKalem.fromJson(g as Map<String, dynamic>))
            .toList() ??
        [],
    gelirler:
        (j['gelirler'] as List<dynamic>?)
            ?.map((g) => GelirKalem.fromJson(g as Map<String, dynamic>))
            .toList() ??
        [],
    isciOdemeleri:
        (j['isciOdemeleri'] as List<dynamic>?)
            ?.map((i) => IsciOdeme.fromJson(i as Map<String, dynamic>))
            .toList() ??
        [],
    aktiviteler:
        (j['aktiviteler'] as List<dynamic>?)
            ?.map((a) => Aktivite.fromJson(a as Map<String, dynamic>))
            .toList() ??
        [],
  );
}

// ═══════════════════════════════════════════════════════
// SABİTLER
// ═══════════════════════════════════════════════════════
const List<Color> kRenkler = [
  Color(0xFF2563EB), // Premium Blue
  Color(0xFF059669), // Emerald
  Color(0xFFD97706), // Amber
  Color(0xFF7C3AED), // Violet
  Color(0xFFDC2626), // Red
  Color(0xFF0891B2), // Cyan
  Color(0xFF4F46E5), // Indigo
  Color(0xFFDB2777), // Pink
];
const List<Color> kLightL = [
  Color(0xFFEFF6FF),
  Color(0xFFECFDF5),
  Color(0xFFFFFBEB),
  Color(0xFFF5F3FF),
  Color(0xFFFEF2F2),
  Color(0xFFECFEFF),
  Color(0xFFEEF2FF),
  Color(0xFFFDF2F8),
];
const List<Color> kLightD = [
  Color(0xFF1E3A8A),
  Color(0xFF064E3B),
  Color(0xFF78350F),
  Color(0xFF4C1D95),
  Color(0xFF7F1D1D),
  Color(0xFF164E63),
  Color(0xFF312E81),
  Color(0xFF831843),
];
const List<String> kDurumlar = [
  'Devam Ediyor',
  'Tamamlandı',
  'Planlama',
  'Durduruldu',
];
const List<String> kAylarTam = [
  '',
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];
const List<String> kAylar = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];
const List<String> kGunler = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];
// İnşaat gider türleri
const List<String> kGiderTurleri = [
  'Hazır Beton',
  'Çimento (50 kg çuval)',
  'Demir Donatı',
  'Tuğla / Blok',
  'Kum / Çakıl',
  'Kireç / Alçı',
  'Sıva Malzemesi',
  'Seramik / Fayans',
  'Mermer / Granit',
  'Ahşap Malzeme',
  'Doğrama (Kapı-Pencere)',
  'Cam',
  'Isı Yalıtımı',
  'Su Yalıtımı',
  'Çatı Malzemesi',
  'Metal Profil / Çelik',
  'Elektrik Malzemesi',
  'Kablo & Tesisat',
  'Aydınlatma',
  'Priz / Şalter',
  'Su Tesisatı Borusu',
  'Sıhhi Tesisat',
  'Kombi / Kazan',
  'Isıtma Sistemi',
  'Klima',
  'Asansör',
  'Yangın Tesisatı',
  'Kepçe / Dozer Kiralama',
  'Vinç Kiralama',
  'Beton Mikser Kiralama',
  'Jeneratör Kiralama',
  'Kalıp / İskele Kiralama',
  'El Aletleri',
  'Araç Kiralama',
  'Malzeme Nakliyesi',
  'Hafriyat Nakli',
  'Beton Pompası',
  'Kamyon Kiralama',
  'Hafriyat',
  'Temel Betonu',
  'Zemin Etüdü',
  'Kazıklama',
  'İksa / Perde Duvar',
  'Proje & Müşavirlik',
  'Ruhsat & İzin',
  'Şantiye Sigortası',
  'Güvenlik',
  'Genel Gider',
  'Diğer',
];
const List<String> kGiderKategoriler = [
  'Yapı Malzemesi',
  'Mekanik-Elektrik',
  'İş Makinesi',
  'Nakliye',
  'Zemin-Temel',
  'Diğer',
];

const List<String> kGelirTurleri = [
  'Hakediş Ödemesi',
  'Daire Satışı',
  'Dükkan Satışı',
  'Sermaye Artırımı',
  'Kredi Kullanımı',
  'Diğer Gelir',
];
const List<String> kGelirKategoriler = [
  'Resmi Hakediş',
  'Özel Satış',
  'Finansman',
  'Yatırım',
];

class AyData {
  final String label;
  final double gider;
  final double isci;
  final double gelir;
  AyData({
    required this.label,
    required this.gider,
    required this.isci,
    required this.gelir,
  });
}

List<AyData> getAylikData(Proje p) {
  final now = DateTime.now();
  return List.generate(6, (i) {
    int m = now.month - (5 - i);
    int y = now.year;
    while (m <= 0) {
      m += 12;
      y--;
    }
    final g = p.giderler
        .where((k) => k.tarih.year == y && k.tarih.month == m)
        .fold(0.0, (s, k) => s + k.toplam);
    final ic = p.isciOdemeleri
        .where((k) => k.tarih.year == y && k.tarih.month == m)
        .fold(0.0, (s, k) => s + k.toplam);
    final gel = p.gelirler
        .where((k) => k.tarih.year == y && k.tarih.month == m)
        .fold(0.0, (s, k) => s + k.toplam);
    return AyData(
      label: kAylar[m - 1],
      gider: g,
      isci: ic,
      gelir: gel,
    );
  });
}

String generateCSV(List<Proje> projeler) {
  final sb = StringBuffer();
  sb.writeln('Sayfa,Proje,Tarih,Açıklama,Kategori,Miktar,Birim Fiyat,Toplam');
  for (final p in projeler) {
    for (final k in p.giderler) {
      sb.writeln(
        '"İnşaat Gider","${p.ad}","${k.tarih.day}.${k.tarih.month}.${k.tarih.year}","${k.tur}","${k.aciklama}","${k.kategori}",${k.miktar},${k.birimFiyat},${k.toplam}',
      );
    }
    for (final g in p.gelirler) {
      sb.writeln(
        '"Gelir","${p.ad}","${g.tarih.day}.${g.tarih.month}.${g.tarih.year}","${g.tur}","${g.aciklama}","${g.kategori}",${g.miktar},${g.birimFiyat},${g.toplam}',
      );
    }
    for (final k in p.isciOdemeleri) {
      sb.writeln(
        '"İşçi Ödeme","${p.ad}","${k.tarih.day}.${k.tarih.month}.${k.tarih.year}","${k.adSoyad}","${k.gorevi}",0,0,${k.toplam}',
      );
    }
  }
  return sb.toString();
}

// ═══════════════════════════════════════════════════════
// UYGULAMA
// ═══════════════════════════════════════════════════════
class OnerUygulamasi extends StatefulWidget {
  const OnerUygulamasi({super.key});
  @override
  State<OnerUygulamasi> createState() => _OnerUygulamasiState();
}

class _OnerUygulamasiState extends State<OnerUygulamasi> {
  bool _dark = false;
  @override
  Widget build(BuildContext context) {
    final c = AppColors(_dark);
    return ThemeProvider(
      colors: c,
      toggleDark: () => setState(() => _dark = !_dark),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Dallas İnşaat',
        theme: ThemeData(
          brightness: _dark ? Brightness.dark : Brightness.light,
          scaffoldBackgroundColor: c.bg,
          fontFamily: 'Roboto', // Modern native font approximation
          colorScheme: ColorScheme(
            brightness: _dark ? Brightness.dark : Brightness.light,
            primary: AppColors.primary,
            onPrimary: Colors.white,
            secondary: AppColors.primary,
            onSecondary: Colors.white,
            error: AppColors.red,
            onError: Colors.white,
            surface: c.surface,
            onSurface: c.text,
          ),
          appBarTheme: AppBarTheme(
            backgroundColor: c.surface,
            elevation: 0,
            iconTheme: IconThemeData(color: c.text),
            titleTextStyle: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          cardTheme: CardThemeData(
            color: c.card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: c.border, width: 1),
            ),
          ),
          useMaterial3: true,
        ),
        home: const AnaSayfa(),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ANA SAYFA
// ═══════════════════════════════════════════════════════
class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  // 0=dashboard, 1=proje, 2=profil
  int _sayfa = 0, _proje = 0;
  String _arama = '';
  bool _collapsed = false; // Daima açık
  final Profil profil = Profil();
  final List<Not> notlar = [];
  final List<Gorev> gorevler = [
    Gorev(
      id: 'g1',
      baslik: 'Beton dökümü izni al',
      oncelik: GorevOncelik.yuksek,
      olusturma: DateTime.now(),
      bitisTarihi: DateTime.now().add(const Duration(days: 3)),
    ),
    Gorev(
      id: 'g2',
      baslik: 'Hafriyat sözleşmesi imzala',
      tamamlandi: true,
      olusturma: DateTime.now(),
    ),
    Gorev(
      id: 'g3',
      baslik: 'Şantiye güvenlik toplantısı',
      olusturma: DateTime.now(),
      bitisTarihi: DateTime.now().add(const Duration(days: 1)),
    ),
  ];
  final List<Musteri> musteriler = [
    Musteri(
      id: 'm1', 
      ad: 'Ahmet Yılmaz',
      telefon: '0532 111 2233',
      email: 'ahmet@mail.com',
      proje: 'Önsa 1',
      durum: 'Aktif',
    ),
    Musteri(
      id: 'm2',
      ad: 'Fatma Demir',
      telefon: '0541 222 3344',
      email: 'fatma@mail.com',
      proje: 'Önsa 2',
      durum: 'Aktif',
    ),
  ];
  final List<Proje> projeler = [];
  final List<SilinmisProje> silinmisProjeler =
      []; // 24 saatlik geri dönüşüm kutusu

  bool _yukleniyor = true;

  @override
  void initState() {
    super.initState();
    _veriYukle();
  }

  Future<void> _veriYukle() async {
    try {
      final list = await LocalStorage.projeleriYukle();
      if (mounted) {
        setState(() {
          projeler.addAll(list);
          _yukleniyor = false;
        });
      }
    } catch (e) {
      debugPrint('Veri yükleme hatası: $e');
      if (mounted) {
        setState(() {
          _yukleniyor = false;
        });
      }
    }
  }

  Future<void> _kaydet() async {
    await LocalStorage.projeleriKaydet(projeler);
  }

  List<Aktivite> get tumAktiviteler {
    final all = <Aktivite>[];
    for (final p in projeler) {
      all.addAll(p.aktiviteler);
    }
    all.sort((a, b) => b.zaman.compareTo(a.zaman));
    return all.take(20).toList();
  }

  void _yeniProjeEkle(BuildContext context) {
    showAnimatedDialog(
      context: context,
      dialog: _ProjeEkleDialog(
        mevcutRenkIndexler: projeler.map((p) => p.colorIndex).toList(),
        onKaydet: (proje) {
          setState(() {
            projeler.add(proje);
            _proje = projeler.length - 1;
            _sayfa = 1;
          });
          _kaydet();
          showToast(
            context,
            '${proje.ad} projesi oluşturuldu',
            tip: ToastTip.basari,
          );
          showSuccessAnimation(context, msg: 'Proje Oluşturuldu!');
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ThemeProvider.of(context).colors;
    final accent = _sayfa == 1
        ? kRenkler[projeler[_proje].colorIndex % kRenkler.length]
        : AppColors.primary;
    final accentL = _sayfa == 1
        ? (colors.dark ? kLightD : kLightL)[projeler[_proje].colorIndex %
              kLightL.length]
        : colors.purpleLight;

    Widget content;
    if (_yukleniyor) {
      content = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Shimmer(height: 40, width: 250),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: _Shimmer(height: 120, radius: 16)),
                const SizedBox(width: 16),
                Expanded(child: _Shimmer(height: 120, radius: 16)),
                const SizedBox(width: 16),
                Expanded(child: _Shimmer(height: 120, radius: 16)),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(child: _Shimmer(radius: 20)),
          ],
        ),
      );
    } else if (_sayfa == 1) {
      content = _ProjeSayfasi(
        key: ValueKey('p$_proje'),
        proje: projeler[_proje],
        accent: accent,
        accentLight: accentL,
        onGuncelle: () {
          setState(() {});
          _kaydet();
        },
        onProjeySil: (p) async {
          final ok = await showConfirm(
            context,
            title: 'Projeyi Çöpe At',
            message:
                '"${p.ad}" projesi 24 saat çöp kutusunda bekleyecek. Geri alabilirsiniz.',
            confirmLabel: 'Çöpe At',
            confirmColor: AppColors.red,
          );
          if (ok && context.mounted) {
            setState(() {
              projeler.remove(p);
              silinmisProjeler.insert(
                0,
                SilinmisProje(proje: p, silinmeZamani: DateTime.now()),
              );
              _sayfa = 0;
            });
            _kaydet();
            showToast(
              context,
              '${p.ad} çöpe atıldı — 24 saat içinde geri alabilirsiniz',
              tip: ToastTip.uyari,
            );
          }
        },
      );
    } else if (_sayfa == 2) {
      content = _ProfilSayfasi(
        key: const ValueKey('profil'),
        profil: profil,
        onGuncelle: () => setState(() {}),
      );
    } else if (_sayfa == 3) {
      content = _TamamlananProjelerSayfasi(
        key: const ValueKey('arsiv'),
        projeler: projeler
            .where((p) => p.durum == 'Tamamlandı' || p.durum == 'Durduruldu')
            .toList(),
        silinmisProjeler: silinmisProjeler,
        onProjeAc: (p) {
          final i = projeler.indexOf(p);
          if (i != -1) {
            setState(() {
              _proje = i;
              _sayfa = 1;
            });
          }
        },
        onGeriAl: (sp) {
          setState(() {
            silinmisProjeler.remove(sp);
            projeler.add(sp.proje);
            _proje = projeler.length - 1;
            _sayfa = 1;
          });
          _kaydet();
          showToast(
            context,
            '${sp.proje.ad} geri alındı',
            tip: ToastTip.basari,
          );
          showSuccessAnimation(context, msg: 'Proje Geri Alındı!');
        },
        onKaliciSil: (sp) {
          setState(() {
            silinmisProjeler.remove(sp);
          });
          _kaydet();
          showToast(
            context,
            '${sp.proje.ad} kalıcı silindi',
            tip: ToastTip.uyari,
          );
        },
      );
    } else {
      content = _DashboardSayfasi(
        key: const ValueKey('dash'),
        projeler: projeler,
        musteriler: musteriler,
        gorevler: gorevler,
        notlar: notlar,
        tumAktiviteler: tumAktiviteler,
        onGorevGuncelle: () => setState(() {}),
        onProjeAc: (i) {
          setState(() {
            _proje = i;
            _sayfa = 1;
          });
        },
        onNotlarGuncelle: () => setState(() {}),
        onYeniProje: () => _yeniProjeEkle(context),
      );
    }

    return Scaffold(
      backgroundColor: colors.bg,
      body: Row(
        children: [
          SizedBox(
            width: 232,
            child: ClipRect(
              child: _Sidebar(
                projeler: projeler,
                sayfa: _sayfa,
                secilenProje: _proje,
                arama: _arama,
                collapsed: _collapsed,
                accent: accent,
                onArama: (v) => setState(() => _arama = v),
                onDashboard: () => setState(() => _sayfa = 0),
                onProjeSecim: (i) => setState(() {
                  _proje = i;
                  _sayfa = 1;
                }),
                onProfil: () => setState(() => _sayfa = 2),
                onArsiv: () => setState(() => _sayfa = 3),
                onToggle: () {},
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.02, 0),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showAnimatedDialog({
  required BuildContext context,
  required Widget dialog,
}) => showGeneralDialog(
  context: context,
  pageBuilder: (ctx, a1, a2) => dialog,
  transitionBuilder: (ctx, a1, a2, child) => ScaleTransition(
    scale: Tween(
      begin: 0.88,
      end: 1.0,
    ).animate(CurvedAnimation(parent: a1, curve: Curves.easeOutBack)),
    child: FadeTransition(
      opacity: CurvedAnimation(parent: a1, curve: Curves.easeOut),
      child: child,
    ),
  ),
  transitionDuration: const Duration(milliseconds: 230),
  barrierDismissible: true,
  barrierLabel: '',
  barrierColor: Colors.black54,
);

// ═══════════════════════════════════════════════════════
// SIDEBAR — ClipRect ile overflow fix
// ═══════════════════════════════════════════════════════
class _Sidebar extends StatelessWidget {
  final List<Proje> projeler;
  final int sayfa, secilenProje;
  final String arama;
  final bool collapsed;
  final Color accent;
  final ValueChanged<String> onArama;
  final VoidCallback onDashboard, onProfil, onArsiv, onToggle;
  final ValueChanged<int> onProjeSecim;
  const _Sidebar({
    required this.projeler,
    required this.sayfa,
    required this.secilenProje,
    required this.arama,
    required this.collapsed,
    required this.accent,
    required this.onArama,
    required this.onDashboard,
    required this.onProjeSecim,
    required this.onProfil,
    required this.onArsiv,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ThemeProvider.of(context).colors;
    final toggle = ThemeProvider.of(context).toggleDark;
    final filtered = projeler
        .asMap()
        .entries
        .where((e) => e.value.ad.toLowerCase().contains(arama.toLowerCase()))
        .toList();
    // FIX: SizedBox ile genişliği kısıtla, overflow önlenir
    return SizedBox(
      width: collapsed ? 64 : 232,
      child: Container(
        height: double.infinity,
        decoration: BoxDecoration(
          color: colors.sidebar.withValues(alpha: colors.dark ? 0.75 : 0.85),
          border: Border(right: BorderSide(color: colors.border.withValues(alpha: 0.5))),
        ),
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Column(
              children: [
            // Logo
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 10, 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [accent, accent.withValues(alpha: 0.7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        'D',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dallas İnşaat',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: colors.text,
                            letterSpacing: -0.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'İnşaat Takip',
                          style: TextStyle(
                            fontSize: 9,
                            color: colors.textMut,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                child: SizedBox(
                  height: 42, // Taller for better touch target
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.inputFill,
                      borderRadius: BorderRadius.circular(12), // Rounder
                      border: Border.all(color: colors.border.withValues(alpha: 0.5)),
                    ),
                    child: TextField(
                      onChanged: onArama,
                      style: TextStyle(fontSize: 13, color: colors.text, fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'Projelerde Ara...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: colors.textMut,
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: colors.textMut,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                        isDense: true,
                      ),
                    ),
                  ),
                ),
              ),
            // Menü
            _SMenuItem(
              icon: Icons.dashboard_rounded,
              label: 'Dashboard',
              secili: sayfa == 0,
              collapsed: collapsed,
              accent: AppColors.primary,
              onTap: onDashboard,
            ),
            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                child: Text(
                  'PROJELER',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: colors.textMut,
                    letterSpacing: 1,
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                children: filtered
                    .map(
                      (e) => _SProjeItem(
                        proje: e.value,
                        index: e.key,
                        secili: sayfa == 1 && e.key == secilenProje,
                        collapsed: collapsed,
                        onTap: () => onProjeSecim(e.key),
                      ),
                    )
                    .toList(),
              ),
            ),
            Container(
              height: 1,
              color: colors.border,
              margin: const EdgeInsets.symmetric(horizontal: 10),
            ),
            _SMenuItem(
              icon: Icons.archive_rounded,
              label: 'Arşiv / Bitmiş',
              secili: sayfa == 3,
              collapsed: collapsed,
              accent: AppColors.green,
              onTap: onArsiv,
            ),
            _SMenuItem(
              icon: Icons.person_rounded,
              label: 'Profilim',
              secili: sayfa == 2,
              collapsed: collapsed,
              accent: AppColors.blue,
              onTap: onProfil,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 14),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        'D',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dallas İnşaat',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Yönetici',
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _IBtn(
                    icon: colors.dark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    color: colors.textMut,
                    onTap: toggle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
  }
}

class _SMenuItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool secili, collapsed;
  final Color accent;
  final VoidCallback onTap;
  const _SMenuItem({
    required this.icon,
    required this.label,
    required this.secili,
    required this.collapsed,
    required this.accent,
    required this.onTap,
  });
  @override
  State<_SMenuItem> createState() => _SMenuItemState();
}

class _SMenuItemState extends State<_SMenuItem> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      cursor: SystemMouseCursors.click,
      child: Tooltip(
        message: widget.collapsed ? widget.label : '',
        preferBelow: false,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: EdgeInsets.symmetric(
              horizontal: widget.collapsed ? 6 : 10,
              vertical: 2,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: widget.collapsed ? 12 : 16,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: widget.secili
                  ? widget.accent.withValues(alpha: 0.12)
                  : (_h ? c.border.withValues(alpha: 0.5) : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
              border: widget.secili 
                ? Border.all(color: widget.accent.withValues(alpha: 0.2), width: 1.5)
                : null,
            ),
            child: Row(
              children: [
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [widget.accent, widget.accent.withValues(alpha: 0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 12),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: widget.secili
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: widget.secili ? widget.accent : c.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SProjeItem extends StatefulWidget {
  final Proje proje;
  final int index;
  final bool secili, collapsed;
  final VoidCallback onTap;
  const _SProjeItem({
    required this.proje,
    required this.index,
    required this.secili,
    required this.collapsed,
    required this.onTap,
  });
  @override
  State<_SProjeItem> createState() => _SProjeItemState();
}

class _SProjeItemState extends State<_SProjeItem> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final p = widget.proje;
    final renk = kRenkler[p.colorIndex % kRenkler.length];
    final lightR = (c.dark ? kLightD : kLightL)[p.colorIndex % kLightL.length];
    final hasData = p.giderler.isNotEmpty || p.isciOdemeleri.isNotEmpty;
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      cursor: SystemMouseCursors.click,
      child: Tooltip(
        message: widget.collapsed ? p.ad : '',
        preferBelow: false,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: EdgeInsets.symmetric(
              horizontal: widget.collapsed ? 6 : 10,
              vertical: 2,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: widget.collapsed ? 8 : 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: widget.secili
                  ? lightR
                  : (_h ? c.border.withValues(alpha: 0.5) : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: widget.secili
                            ? renk
                            : renk.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          p.ad.split(' ').last,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: widget.secili ? Colors.white : renk,
                          ),
                        ),
                      ),
                    ),
                    // ignore: curly_braces_in_flow_control_structures
                    if (!widget.collapsed) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          p.ad,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: widget.secili
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: widget.secili ? renk : c.text,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasData)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.red.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            formatPara(p.toplamGider),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.red,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IBtn extends StatefulWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _IBtn({required this.icon, required this.color, required this.onTap});
  @override
  State<_IBtn> createState() => _IBtnState();
}

class _IBtnState extends State<_IBtn> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _h = true),
    onExit: (_) => setState(() => _h = false),
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: _h ? widget.color.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(widget.icon, size: 16, color: widget.color),
      ),
    ),
  );
}

// ═══════════════════════════════════════════════════════



// ═══════════════════════════════════════════════════════
// DÖVİZ KURLARI (Canlı - TCMB)
// ═══════════════════════════════════════════════════════
class _DovizKurlariWidget extends StatefulWidget {
  const _DovizKurlariWidget();
  @override
  State<_DovizKurlariWidget> createState() => _DovizKurlariWidgetState();
}

class _DovizKurlariWidgetState extends State<_DovizKurlariWidget> {
  final Map<String, _KurData> _kurlar = {};
  bool _yukleniyor = true;
  bool _hata = false;
  DateTime? _sonGuncelleme;

  // Önceki değerler (değişim oranı için)
  final Map<String, double> _oncekiKurlar = <String, double>{};

  @override
  void initState() {
    super.initState();
    _kurlariYukle();
  }

  /// open.er-api.com — ücretsiz, kayıt gerektirmez
  /// Base: USD → tüm kurları çeker, TRY üzerinden hesaplar
  Future<void> _kurlariYukle() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _yukleniyor = true;
      _hata = false;
    });

    try {
      // exchangerate-api.com/v4 — ücretsiz, kayıt gerektirmez, CORS ✓
      // Response: { "base":"USD", "rates":{"TRY":34.5,"EUR":0.92,...} }
      // Birden fazla API dene — biri CORS'a izin veriyordur
      http.Response? res;
      for (final url in [
        'https://api.frankfurter.app/latest?from=USD',
        'https://api.exchangerate-api.com/v4/latest/USD',
        'https://open.er-api.com/v6/latest/USD',
      ]) {
        try {
          res = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 8));
          if (res.statusCode == 200) {
            break;
          }
        } catch (_) {
          res = null;
        }
      }
      if (res == null) {
        throw Exception("Tüm API'ler başarısız");
      }

      if (res.statusCode == 200) {
        final body = res.body;

        // Manuel JSON parse — rates objesinden değerleri çek
        double getRate(String key) {
          final m = RegExp('"$key"\\s*:\\s*([\\d.]+)').firstMatch(body);
          return m != null ? double.tryParse(m.group(1)!) ?? 0.0 : 0.0;
        }

        final tryRate = getRate('TRY'); // 1 USD = X TRY
        final eurRate = getRate('EUR');
        final gbpRate = getRate('GBP');
        final chfRate = getRate('CHF');
        final jpyRate = getRate('JPY');
        final sarRate = getRate('SAR');

        if (tryRate > 0 && mounted) {
          // 1 birim = tryRate / birimRate (TRY cinsinden)
          final Map<String, double> newKurlar = {
            'USD': tryRate,
            'EUR': eurRate > 0 ? tryRate / eurRate : 0.0,
            'GBP': gbpRate > 0 ? tryRate / gbpRate : 0.0,
            'CHF': chfRate > 0 ? tryRate / chfRate : 0.0,
            'JPY (100)': jpyRate > 0 ? tryRate / jpyRate * 100.0 : 0.0,
            'SAR': sarRate > 0 ? tryRate / sarRate : 0.0,
          };

          // Altın (troy ons fiyatı × kur / 31.1035 = gram ₺)
          double goldGram = 0.0;
          try {
            final goldRes = await http
                .get(Uri.parse('https://api.metals.live/v1/spot/gold'))
                .timeout(const Duration(seconds: 8));
            if (goldRes.statusCode == 200) {
              // Response: [{"gold":2300.5}] veya {"price":2300.5}
              final allNums = RegExp(r'\d{3,}\.?\d*').allMatches(goldRes.body);
              for (final m in allNums) {
                final v = double.tryParse(m.group(0)!) ?? 0.0;
                if (v > 1000 && v < 10000) {
                  // Makul ons aralığı
                  goldGram = v / 31.1035 * tryRate;
                  break;
                }
              }
            }
          } catch (_) {}

          if (mounted) {
            setState(() {
              _kurlar.clear();
              for (final MapEntry<String, double> e in newKurlar.entries) {
                if (e.value <= 0) {
                  continue;
                }
                final double prev = _oncekiKurlar[e.key] ?? 0.0;
                final double change = prev > 0.0
                    ? (((e.value - prev) / prev) * 100.0).toDouble()
                    : 0.0;
                _kurlar[e.key] = _KurData(deger: e.value, degisim: change);
                _oncekiKurlar[e.key] = e.value;
              }
              if (goldGram > 0.0) {
                final double prevG = _oncekiKurlar['Altın (gr)'] ?? 0.0;
                final double changeG = prevG > 0.0
                    ? (((goldGram - prevG) / prevG) * 100.0).toDouble()
                    : 0.0;
                _kurlar['Altın (gr)'] = _KurData(
                  deger: goldGram,
                  degisim: changeG,
                );
                _oncekiKurlar['Altın (gr)'] = goldGram;
                final double ceyrek = goldGram * 1.75;
                _kurlar['Altın (çeyrek)'] = _KurData(
                  deger: ceyrek,
                  degisim: changeG,
                );
              }
              _yukleniyor = false;
              _hata = false;
              _sonGuncelleme = DateTime.now();
            });
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('Döviz API hatası: $e');
    }

    if (mounted) {
      setState(() {
        _yukleniyor = false;
        _hata = true;
        _sonGuncelleme = DateTime.now();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return _Kart(
      baslik: 'Döviz & Altın Kurları',
      icon: Icons.currency_exchange_rounded,
      iconRenk: AppColors.amber,
      headerExtra: Row(
        children: [
          // ignore: curly_braces_in_flow_control_structures
          if (_sonGuncelleme != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                '${_sonGuncelleme!.hour.toString().padLeft(2, '0')}:${_sonGuncelleme!.minute.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 10,
                  color: _hata ? AppColors.amber : AppColors.green,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

          _IBtn(
            icon: Icons.refresh_rounded,
            color: AppColors.amber,
            onTap: _kurlariYukle,
          ),
        ],
      ),
      child: _yukleniyor
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.amber,
                ),
              ),
            )
          : _hata && _kurlar.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    size: 32,
                    color: AppColors.amber.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bağlantı kurulamadı',
                    style: TextStyle(
                      fontSize: 13,
                      color: c.textSub,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'İnternet bağlantınızı kontrol edin',
                    style: TextStyle(fontSize: 11, color: c.textMut),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _kurlariYukle,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Tekrar Dene'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.amber,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // ignore: curly_braces_in_flow_control_structures
                if (_hata)
                  Container(
                    margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          size: 13,
                          color: AppColors.amber,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Önbellek — gerçek zamanlı değil',
                          style: TextStyle(fontSize: 11, color: c.textMut),
                        ),
                      ],
                    ),
                  ),

                ..._kurlar.entries.map(
                  (e) => _KurSatiri(birim: e.key, data: e.value),
                ),
              ],
            ),
    );
  }
}

class _KurData {
  final double deger;
  final double degisim;
  _KurData({required this.deger, required num degisim})
    : degisim = degisim.toDouble();
}

class _KurSatiri extends StatefulWidget {
  final String birim;
  final _KurData data;
  const _KurSatiri({required this.birim, required this.data});
  @override
  State<_KurSatiri> createState() => _KurSatiriState();
}

class _KurSatiriState extends State<_KurSatiri> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final isAltin = widget.birim.contains('Altın');
    final renk = isAltin ? AppColors.amber : AppColors.blue;
    final icon = isAltin ? Icons.circle_outlined : Icons.attach_money_rounded;
    final degerStr = widget.data.deger > 0
        ? '${widget.data.deger >= 1000 ? widget.data.deger.toStringAsFixed(2).replaceAll('.', ',') : widget.data.deger.toStringAsFixed(4).replaceAll('.', ',')} ₺'
        : '—';
    final degisim = widget.data.degisim;
    final degisimRenk = degisim > 0
        ? AppColors.green
        : degisim < 0
        ? AppColors.red
        : c.textMut;
    final degisimStr = degisim == 0
        ? ''
        : '${degisim > 0 ? '+' : ''}${degisim.toStringAsFixed(2)}%';

    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _h ? c.hoverRow : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: renk.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 13, color: renk),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.birim,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
            ),
            // ignore: curly_braces_in_flow_control_structures
            if (degisimStr.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: degisimRenk.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      degisim > 0
                          ? Icons.arrow_drop_up_rounded
                          : Icons.arrow_drop_down_rounded,
                      size: 14,
                      color: degisimRenk,
                    ),
                    Text(
                      degisimStr,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: degisimRenk,
                      ),
                    ),
                  ],
                ),
              ),

            Text(
              degerStr,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: renk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// YENİ PROJE EKLEME DİALOGU
// ═══════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════
// ARŞİV — TAMAMLANAN PROJELER
// ═══════════════════════════════════════════════════════
class _TamamlananProjelerSayfasi extends StatefulWidget {
  final List<Proje> projeler;
  final List<SilinmisProje> silinmisProjeler;
  final ValueChanged<Proje> onProjeAc;
  final ValueChanged<SilinmisProje> onGeriAl;
  final ValueChanged<SilinmisProje> onKaliciSil;
  const _TamamlananProjelerSayfasi({
    super.key,
    required this.projeler,
    required this.silinmisProjeler,
    required this.onProjeAc,
    required this.onGeriAl,
    required this.onKaliciSil,
  });
  @override
  State<_TamamlananProjelerSayfasi> createState() =>
      _TamamlananProjelerSayfasiState();
}

class _TamamlananProjelerSayfasiState
    extends State<_TamamlananProjelerSayfasi> {
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final tamamlanan = widget.projeler;
    final silinen = widget.silinmisProjeler;
    return Column(
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.archive_rounded,
                  color: AppColors.green,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Arşiv',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  Text(
                    '${tamamlanan.length} tamamlanan · ${silinen.length} çöpte',
                    style: TextStyle(fontSize: 11, color: c.textMut),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─ Çöp Kutusu ─
                if (silinen.isNotEmpty) ...[
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Çöp Kutusu — 24 saat içinde kalıcı silinir',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.red,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${silinen.length} proje',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...silinen.map(
                    (sp) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.red.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.red,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sp.proje.ad,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                Builder(
                                  builder: (ctx) {
                                    final kalan = sp.kalanSure;
                                    final s = kalan.isNegative
                                        ? 'Süresi doldu'
                                        : '${kalan.inHours}s ${kalan.inMinutes % 60}dk kaldı';
                                    return Text(
                                      s,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: kalan.isNegative
                                            ? AppColors.red
                                            : c.textSub,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.restore_rounded, size: 15),
                            label: const Text('Geri Al'),
                            onPressed: () => widget.onGeriAl(sp),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.green,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          TextButton.icon(
                            icon: const Icon(
                              Icons.delete_forever_rounded,
                              size: 15,
                            ),
                            label: const Text('Kalıcı Sil'),
                            onPressed: () async {
                              final ok = await showConfirm(
                                context,
                                title: 'Kalıcı Sil',
                                message:
                                    '"${sp.proje.ad}" kalıcı olarak silinecek. Bu işlem geri alınamaz!',
                                confirmLabel: 'Kalıcı Sil',
                              );
                              if (ok && context.mounted) widget.onKaliciSil(sp);
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.red,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: 1,
                    color: c.border,
                    margin: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ],
                // ─ Tamamlanan Projeler ─
                if (tamamlanan.isNotEmpty) ...[
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Tamamlanan / Durdurulan Projeler',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...List.generate(
                    tamamlanan.length,
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ArsivProjeKarti(
                        proje: tamamlanan[i],
                        onAc: () => widget.onProjeAc(tamamlanan[i]),
                      ),
                    ),
                  ),
                ] else if (silinen.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inbox_rounded,
                            size: 56,
                            color: c.textMut.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Henüz tamamlanan proje yok',
                            style: TextStyle(fontSize: 15, color: c.textSub),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ArsivProjeKarti extends StatefulWidget {
  final Proje proje;
  final VoidCallback onAc;
  const _ArsivProjeKarti({required this.proje, required this.onAc});
  @override
  State<_ArsivProjeKarti> createState() => _ArsivProjeKartiState();
}

class _ArsivProjeKartiState extends State<_ArsivProjeKarti> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final p = widget.proje;
    final renk = kRenkler[p.colorIndex % kRenkler.length];
    final durumRenk = p.durum == 'Tamamlandı' ? AppColors.green : AppColors.red;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Proje başlık satırı
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: renk,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        p.ad.split(' ').last,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.ad,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: durumRenk,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              p.durum,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: durumRenk,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 11,
                              color: c.textMut,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${p.baslangicTarihi.day}.${p.baslangicTarihi.month}.${p.baslangicTarihi.year}',
                              style: TextStyle(fontSize: 11, color: c.textSub),
                            ),
                            if (p.bitisTarihi != null) ...[
                              Text(
                                ' → ',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.textMut,
                                ),
                              ),
                              Text(
                                '${p.bitisTarihi!.day}.${p.bitisTarihi!.month}.${p.bitisTarihi!.year}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Mali özet
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Toplam Maliyet',
                        style: TextStyle(fontSize: 10, color: c.textMut),
                      ),
                      Text(
                        formatTam(p.toplamGider),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppColors.red,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: c.textMut,
                  ),
                ],
              ),
            ),
          ),
          // Özet rakamlar (her zaman görünür)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: Row(
              children: [
                _ArsivChip(
                  label: 'İnşaat',
                  deger: formatPara(p.toplamInsaatGider),
                  renk: AppColors.orange,
                ),
                const SizedBox(width: 8),
                _ArsivChip(
                  label: 'İşçi Ödemesi',
                  deger: formatPara(p.toplamIsciOdeme),
                  renk: AppColors.blue,
                ),
                const SizedBox(width: 8),
                _ArsivChip(
                  label: 'Ödenmemiş',
                  deger: formatPara(p.odenecekBakiye),
                  renk: AppColors.red,
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: widget.onAc,
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: const Text('Detay'),
                  style: TextButton.styleFrom(
                    foregroundColor: renk,
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Detay (expand edilince)
          if (_expanded) ...[
            Container(height: 1, color: c.border),
            // Gider kalemleri
            if (p.giderler.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                child: Text(
                  'İNŞAAT GİDERLERİ',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: c.textMut,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              ...p.giderler.map(
                (k) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${k.tarih.day}.${k.tarih.month}.${k.tarih.year}',
                        style: TextStyle(
                          fontSize: 11,
                          color: c.textMut,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          k.tur,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.text,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (k.aciklama.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          '(${k.aciklama})',
                          style: TextStyle(fontSize: 11, color: c.textSub),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(width: 10),
                      Text(
                        '${formatSayi(k.miktar)} adet × ${formatTam(k.birimFiyat)}',
                        style: TextStyle(fontSize: 11, color: c.textSub),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        formatTam(k.toplam),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            // İşçi ödemeleri
            if (p.isciOdemeleri.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: Text(
                  'İŞÇİ ÖDEMELERİ',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: c.textMut,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              ...p.isciOdemeleri.map(
                (k) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: AppColors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${k.tarih.day}.${k.tarih.month}.${k.tarih.year}',
                        style: TextStyle(
                          fontSize: 11,
                          color: c.textMut,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          k.adSoyad,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.text,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        k.gorevi,
                        style: TextStyle(fontSize: 11, color: c.textSub),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        formatTam(k.toplam),
                        style: TextStyle(fontSize: 11, color: c.textSub, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (k.odendiMi ? AppColors.green : AppColors.red)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          k.odendiMi ? 'Ödendi' : 'Ödenmedi',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: k.odendiMi ? AppColors.green : AppColors.red,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        formatTam(k.toplam),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _ArsivChip extends StatelessWidget {
  final String label, deger;
  final Color renk;
  const _ArsivChip({
    required this.label,
    required this.deger,
    required this.renk,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: renk.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: renk.withValues(alpha: 0.2)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: renk,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          deger,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: renk,
          ),
        ),
      ],
    ),
  );
}

class _ProjeEkleDialog extends StatefulWidget {
  final List<int> mevcutRenkIndexler;
  final ValueChanged<Proje> onKaydet;
  const _ProjeEkleDialog({
    required this.mevcutRenkIndexler,
    required this.onKaydet,
  });
  @override
  State<_ProjeEkleDialog> createState() => _ProjeEkleDialogState();
}

class _ProjeEkleDialogState extends State<_ProjeEkleDialog> {
  final adCtrl = TextEditingController();
  DateTime baslangicTarihi = DateTime.now();
  DateTime? bitisTarihi;
  String durum = 'Devam Ediyor';
  int secilenRenkIndex = 0;

  @override
  void initState() {
    super.initState();
    // İlk müsait renk indexini seç
    for (int i = 0; i < kRenkler.length; i++) {
      if (!widget.mevcutRenkIndexler.contains(i)) {
        secilenRenkIndex = i;
        break;
      }
    }
  }

  @override
  void dispose() {
    adCtrl.dispose();
    super.dispose();
  }

  bool get bitisTarihiGerekli => durum == 'Tamamlandı' || durum == 'Durduruldu';

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 0,
      child: SizedBox(
        width: 460,
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Başlık
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.add_business_rounded,
                      color: AppColors.orange,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yeni Proje Oluştur',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          'Proje bilgilerini girin',
                          style: TextStyle(fontSize: 11, color: c.textSub),
                        ),
                      ],
                    ),
                  ),
                  _IBtn(
                    icon: Icons.close_rounded,
                    color: c.textMut,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Container(height: 1, color: c.border),
              const SizedBox(height: 20),

              // Proje Adı
              TextField(
                controller: adCtrl,
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Proje Adı *',
                  labelStyle: TextStyle(color: c.textSub, fontSize: 13),
                  filled: true,
                  fillColor: c.inputFill,
                  prefixIcon: Icon(
                    Icons.business_rounded,
                    size: 17,
                    color: c.textSub,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Durum seçimi
              Text(
                'Proje Durumu',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.textSub,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kDurumlar.map((d) {
                  final sec = durum == d;
                  final renkD = d == 'Tamamlandı'
                      ? AppColors.green
                      : d == 'Planlama'
                      ? AppColors.amber
                      : d == 'Durduruldu'
                      ? AppColors.red
                      : AppColors.primary;
                  return GestureDetector(
                    onTap: () => setState(() {
                      durum = d;
                      if (!bitisTarihiGerekli) {
                        bitisTarihi = null;
                      }
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: sec ? renkD : renkD.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: renkD.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: sec ? Colors.white : renkD,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            d,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: sec ? Colors.white : renkD,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Proje rengi seçimi
              Text(
                'Proje Rengi',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.textSub,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: List.generate(kRenkler.length, (i) {
                  final sec = secilenRenkIndex == i;
                  return GestureDetector(
                    onTap: () => setState(() => secilenRenkIndex = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: kRenkler[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sec ? Colors.white : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: sec
                            ? [
                                BoxShadow(
                                  color: kRenkler[i].withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : [],
                      ),
                      child: sec
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 16,
                            )
                          : null,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),

              // Başlangıç Tarihi
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: baslangicTarihi,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2030),
                    helpText: 'Başlangıç Tarihi',
                  );
                  if (p != null) {
                    setState(() => baslangicTarihi = p);
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.inputFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: c.textSub,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Başlangıç Tarihi',
                            style: TextStyle(
                              fontSize: 10,
                              color: c.textMut,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${baslangicTarihi.day.toString().padLeft(2, '0')}.${baslangicTarihi.month.toString().padLeft(2, '0')}.${baslangicTarihi.year}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.green,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Icon(
                        Icons.edit_calendar_rounded,
                        size: 14,
                        color: c.textSub,
                      ),
                    ],
                  ),
                ),
              ),

              // Bitiş Tarihi (sadece Tamamlandı veya Durduruldu ise)
              // ignore: curly_braces_in_flow_control_structures
              if (bitisTarihiGerekli) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: context,
                      initialDate: bitisTarihi ?? DateTime.now(),
                      firstDate: baslangicTarihi,
                      lastDate: DateTime(2030),
                      helpText: 'Bitiş Tarihi',
                    );
                    if (p != null) {
                      setState(() => bitisTarihi = p);
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.inputFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: bitisTarihi == null
                            ? AppColors.red.withValues(alpha: 0.5)
                            : c.border,
                        width: bitisTarihi == null ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_rounded,
                          size: 16,
                          color: bitisTarihi == null
                              ? AppColors.red
                              : c.textSub,
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bitiş Tarihi ${bitisTarihi == null ? "(Gerekli!)" : ""}',
                              style: TextStyle(
                                fontSize: 10,
                                color: bitisTarihi == null
                                    ? AppColors.red
                                    : c.textMut,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              bitisTarihi != null
                                  ? '${bitisTarihi!.day.toString().padLeft(2, '0')}.${bitisTarihi!.month.toString().padLeft(2, '0')}.${bitisTarihi!.year}'
                                  : 'Tarih seçin',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: bitisTarihi != null
                                    ? AppColors.red
                                    : c.textMut,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Icon(
                          Icons.edit_calendar_rounded,
                          size: 14,
                          color: c.textSub,
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.border),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _kaydet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Projeyi Oluştur',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _kaydet() {
    if (adCtrl.text.trim().isEmpty) {
      showToast(context, 'Proje adı boş olamaz', tip: ToastTip.hata);
      return;
    }
    if (bitisTarihiGerekli && bitisTarihi == null) {
      showToast(
        context,
        '"$durum" durumu için bitiş tarihi gereklidir',
        tip: ToastTip.hata,
      );
      return;
    }
    widget.onKaydet(
      Proje(
        ad: adCtrl.text.trim(),
        colorIndex: secilenRenkIndex,
        durum: durum,
        baslangicTarihi: baslangicTarihi,
        bitisTarihi: bitisTarihi,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// DASHBOARD
// ═══════════════════════════════════════════════════════
class _DashboardSayfasi extends StatefulWidget {
  final List<Proje> projeler;
  final List<Musteri> musteriler;
  final List<Gorev> gorevler;
  final List<Not> notlar;
  final List<Aktivite> tumAktiviteler;
  final VoidCallback onGorevGuncelle, onNotlarGuncelle, onYeniProje;
  final ValueChanged<int> onProjeAc;
  const _DashboardSayfasi({
    super.key,
    required this.projeler,
    required this.musteriler,
    required this.gorevler,
    required this.notlar,
    required this.tumAktiviteler,
    required this.onGorevGuncelle,
    required this.onNotlarGuncelle,
    required this.onProjeAc,
    required this.onYeniProje,
  });
  @override
  State<_DashboardSayfasi> createState() => _DashboardSayfasiState();
}

class _DashboardSayfasiState extends State<_DashboardSayfasi> {
  DateTime _takvimAy = DateTime(DateTime.now().year, DateTime.now().month, 1);
  double get toplamGider =>
      widget.projeler.fold(0, (s, p) => s + p.toplamGider);
  double get toplamInsaat =>
      widget.projeler.fold(0, (s, p) => s + p.toplamInsaatGider);
  double get toplamIsci =>
      widget.projeler.fold(0, (s, p) => s + p.toplamIsciOdeme);
  double get toplamGelir =>
      widget.projeler.fold(0, (s, p) => s + p.toplamGelir);
  double get netKar => toplamGelir - toplamGider;
  int get aktifProje =>
      widget.projeler.where((p) => p.durum == 'Devam Ediyor').length;

  @override
  Widget build(BuildContext context) {
    final colors = ThemeProvider.of(context).colors;
    final now = DateTime.now();
    final saat = now.hour < 12
        ? 'Günaydın'
        : now.hour < 18
        ? 'İyi öğleden sonralar'
        : 'İyi akşamlar';
    return Column(
      children: [
        Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(bottom: BorderSide(color: colors.border.withValues(alpha: 0.5))),
          ),
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saat,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Merhaba, ',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: colors.text,
                          ),
                        ),
                        TextSpan(
                          text: 'Dallas İnşaat!',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              _HBtn(
                label: 'Dışa Aktar',
                icon: Icons.ios_share_rounded,
                renk: AppColors.green,
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(text: generateCSV(widget.projeler)),
                  );
                  showToast(context, 'Veriler Kopyalandı', tip: ToastTip.basari);
                },
              ),
              const SizedBox(width: 12),
              _HBtn(
                label: 'Yeni Proje',
                icon: Icons.add_rounded,
                renk: AppColors.primary,
                onTap: widget.onYeniProje,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Özet kartları
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isMobile = constraints.maxWidth < 800;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        _WCard(
                          constraints,
                          baslik: 'Toplam Gelir',
                          deger: toplamGelir,
                          renk: AppColors.green,
                          lightRenk: colors.greenLight,
                          icon: Icons.account_balance_wallet_rounded,
                          altyazi: 'Tüm projeler',
                        ),
                        _WCard(
                          constraints,
                          baslik: 'Toplam Gider',
                          deger: toplamGider,
                          renk: AppColors.red,
                          lightRenk: colors.redLight,
                          icon: Icons.receipt_long_rounded,
                          altyazi: 'İnşaat + İşçi',
                        ),
                        _WCard(
                          constraints,
                          baslik: 'Net Kâr / Zarar',
                          deger: netKar,
                          renk: netKar >= 0 ? AppColors.primary : AppColors.red,
                          lightRenk: netKar >= 0 ? colors.purpleLight : colors.redLight,
                          icon: netKar >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                          altyazi: 'Genel Durum',
                        ),
                        _WCard(
                          constraints,
                          baslik: 'İnşaat Gideri',
                          deger: toplamInsaat,
                          renk: AppColors.amber,
                          lightRenk: colors.amberLight,
                          icon: Icons.domain_rounded,
                          altyazi: '${widget.projeler.fold(0, (s, p) => s + p.giderler.length)} kalem',
                        ),
                        _WCard(
                          constraints,
                          baslik: 'İşçi Ödemesi',
                          deger: toplamIsci,
                          renk: AppColors.blue,
                          lightRenk: colors.purpleLight,
                          icon: Icons.people_rounded,
                          altyazi: '${widget.projeler.fold(0, (s, p) => s + p.isciOdemeleri.length)} personel',
                        ),
                        _WCard(
                          constraints,
                          baslik: 'Aktif Proje',
                          deger: aktifProje.toDouble(),
                          renk: AppColors.cyan,
                          lightRenk: colors.cyanLight,
                          icon: Icons.construction_rounded,
                          altyazi: '${widget.projeler.length} toplam',
                          formatSayi: true,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          _ProjeMaliyetGrafik(
                            projeler: widget.projeler,
                            onProjeAc: widget.onProjeAc,
                          ),
                          const SizedBox(height: 16),
                          _ProjeListeKarti(
                            projeler: widget.projeler
                                .where(
                                  (p) =>
                                      p.durum != 'Tamamlandı' &&
                                      p.durum != 'Durduruldu',
                                )
                                .toList(),
                            onProjeAc: widget.onProjeAc,
                          ),
                          const SizedBox(height: 16),
                          _AktiviteFeedKarti(
                            aktiviteler: widget.tumAktiviteler,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: Column(
                        children: [
                          const _DovizKurlariWidget(),
                          const SizedBox(height: 16),
                          _TakvimKarti(
                            ayBaslangici: _takvimAy,
                            onAyDegisti: (ay) => setState(() => _takvimAy = ay),
                          ),
                          const SizedBox(height: 16),
                          _GorevKarti(
                            gorevler: widget.gorevler,
                            onGuncelle: () {
                              setState(() {});
                              widget.onGorevGuncelle();
                            },
                          ),
                          const SizedBox(height: 16),
                          _NotlarKarti(
                            notlar: widget.notlar,
                            onGuncelle: () {
                              setState(() {});
                              widget.onNotlarGuncelle();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Proje Maliyet Grafiği
class _ProjeMaliyetGrafik extends StatefulWidget {
  final List<Proje> projeler;
  final ValueChanged<int> onProjeAc;
  const _ProjeMaliyetGrafik({required this.projeler, required this.onProjeAc});

  @override
  State<_ProjeMaliyetGrafik> createState() => _ProjeMaliyetGrafikState();
}

class _ProjeMaliyetGrafikState extends State<_ProjeMaliyetGrafik> {
  Offset? _hoverPos;

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final hasData = widget.projeler.any((p) => p.toplamGider > 0);
    return _Kart(
      baslik: 'Proje Maliyet Karşılaştırması',
      icon: Icons.bar_chart_rounded,
      iconRenk: AppColors.primary,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: !hasData
            ? _EmptyChartPlaceholder()
            : Column(
                children: [
                  MouseRegion(
                    onHover: (e) => setState(() => _hoverPos = e.localPosition),
                    onExit: (_) => setState(() => _hoverPos = null),
                    child: SizedBox(
                      height: 200,
                      child: CustomPaint(
                        painter: _ProjeMaliyetPainter(
                          projeler: widget.projeler,
                          dark: c.dark,
                          hoverPos: _hoverPos,
                        ),
                        size: const Size(double.infinity, 200),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Proje isimleri altta - tıklanabilir
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < widget.projeler.length; i++)
                        GestureDetector(
                          onTap: () => widget.onProjeAc(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  kRenkler[widget.projeler[i].colorIndex %
                                          kRenkler.length]
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    kRenkler[widget.projeler[i].colorIndex %
                                            kRenkler.length]
                                        .withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color:
                                        kRenkler[widget.projeler[i].colorIndex %
                                            kRenkler.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  widget.projeler[i].ad,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        kRenkler[widget.projeler[i].colorIndex %
                                            kRenkler.length],
                                  ),
                                ),
                                if (widget.projeler[i].toplamGider > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    formatPara(widget.projeler[i].toplamGider),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: c.textSub,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _EmptyChartPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.border.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.bar_chart_rounded,
              size: 44,
              color: c.textMut.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Henüz karşılaştırılacak proje bulunamadı',
            style: TextStyle(
              fontSize: 13,
              color: c.textMut,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjeMaliyetPainter extends CustomPainter {
  final List<Proje> projeler;
  final bool dark;
  final Offset? hoverPos;
  _ProjeMaliyetPainter({
    required this.projeler,
    required this.dark,
    this.hoverPos,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final aktif = projeler.where((p) => p.toplamGider > 0).toList();
    if (aktif.isEmpty) {
      return;
    }

    const lp = 62.0, rp = 8.0, tp = 8.0, bp = 24.0;
    final cw = size.width - lp - rp;
    final ch = size.height - tp - bp;
    final maxV = aktif
        .map((p) => p.toplamGider)
        .reduce((a, b) => a > b ? a : b);
    if (maxV == 0) {
      return;
    }

    final gridC = dark ? const Color(0xFF2A3447) : const Color(0xFFEEF0F4);
    final labelC = dark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF);

    // Grid lines
    for (int j = 0; j <= 4; j++) {
      final y = tp + ch * (1 - j / 4);
      canvas.drawLine(
        Offset(lp, y),
        Offset(lp + cw, y),
        Paint()
          ..color = gridC.withValues(alpha: 0.5)
          ..strokeWidth = 0.5,
      );
      _drawLabel(
        canvas,
        formatPara(maxV * j / 4),
        Offset(0, y - 7),
        labelC,
        lp - 4,
        TextAlign.right,
      );
    }

    // Bars - one per project
    final barW = (cw / projeler.length) - 8;
    for (int i = 0; i < projeler.length; i++) {
      final p = projeler[i];
      final renk = kRenkler[p.colorIndex % kRenkler.length];
      final x = lp + i * (cw / projeler.length) + 4;

      // Total gider bar
      if (p.toplamGider > 0) {
        final bh = (p.toplamGider / maxV) * ch;
        final rect = Rect.fromLTWH(x, tp + ch - bh, barW * 0.55, bh);
        
        // 3D Side Shadow effect
        canvas.drawRect(
          Rect.fromLTWH(x + barW * 0.55, tp + ch - bh + 4, 3, bh - 4),
          Paint()..color = renk.withValues(alpha: 0.3),
        );

        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(6)),
          Paint()
            ..shader = LinearGradient(
              colors: [renk, renk.withValues(alpha: 0.7)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(rect),
        );

        // Tooltip on Hover
        if (hoverPos != null && rect.inflate(4).contains(hoverPos!)) {
           _drawTooltip(canvas, formatPara(p.toplamGider), Offset(x, tp + ch - bh - 24), renk);
        }
      }

      // Isci odeme bar (stacked lighter)
      if (p.toplamIsciOdeme > 0) {
        final bh = (p.toplamIsciOdeme / maxV) * ch;
        final rect = Rect.fromLTWH(
          x + barW * 0.58,
          tp + ch - bh,
          barW * 0.38,
          bh,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          Paint()
            ..shader = LinearGradient(
              colors: [renk.withValues(alpha: 0.5), renk.withValues(alpha: 0.2)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(rect),
        );
      }
    }
  }

  void _drawTooltip(Canvas canvas, String text, Offset pos, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    
    final rect = Rect.fromLTWH(pos.dx - 4, pos.dy - 2, tp.width + 8, tp.height + 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = color,
    );
    tp.paint(canvas, Offset(pos.dx, pos.dy));
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset pos,
    Color color,
    double maxW,
    TextAlign align,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 8, letterSpacing: -0.3),
      ),
      textDirection: ui.TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: maxW);
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(_ProjeMaliyetPainter old) => true;
}

// Dashboard kartları
class _HBtn extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color renk;
  final VoidCallback onTap;
  const _HBtn({
    required this.label,
    required this.icon,
    required this.renk,
    required this.onTap,
  });
  @override
  State<_HBtn> createState() => _HBtnState();
}

class _HBtnState extends State<_HBtn> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _h = true),
    onExit: (_) => setState(() => _h = false),
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: widget.renk,
          borderRadius: BorderRadius.circular(12),
          boxShadow: _h
              ? [
                  BoxShadow(
                    color: widget.renk.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: widget.renk.withValues(alpha: 0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _WCard(
  BoxConstraints c, {
  required String baslik,
  required double deger,
  required Color renk,
  required Color lightRenk,
  required IconData icon,
  required String altyazi,
  bool formatSayi = false,
}) {
  // Genişliğe göre 1, 2 veya 3 kolon (Bootstrap benzeri mantık)
  double w;
  if (c.maxWidth > 900) {
    w = (c.maxWidth - 28) / 3; // 3 Kart
  } else if (c.maxWidth > 600) {
    w = (c.maxWidth - 14) / 2; // 2 Kart
  } else {
    w = c.maxWidth; // Tek Kart
  }
  return SizedBox(
    width: w,
    child: _DKart(
      baslik: baslik,
      deger: deger,
      renk: renk,
      lightRenk: lightRenk,
      icon: icon,
      altyazi: altyazi,
      formatSayi: formatSayi,
    ),
  );
}

class _DKart extends StatefulWidget {
  final String baslik;
  final double deger;
  final Color renk, lightRenk;
  final IconData icon;
  final String altyazi;
  final bool formatSayi;
  const _DKart({
    required this.baslik,
    required this.deger,
    required this.renk,
    required this.lightRenk,
    required this.icon,
    required this.altyazi,
    this.formatSayi = false,
  });
  @override
  State<_DKart> createState() => _DKartState();
}

class _DKartState extends State<_DKart> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _h ? widget.renk.withValues(alpha: 0.4) : c.border.withValues(alpha: 0.5),
            width: _h ? 1.5 : 1,
          ),
          boxShadow: [
            // Layered soft shadows
            BoxShadow(
              color: Colors.black.withValues(alpha: _h ? 0.08 : 0.03),
              blurRadius: _h ? 24 : 12,
              offset: const Offset(0, 8),
            ),
            if (_h)
              BoxShadow(
                color: widget.renk.withValues(alpha: 0.15),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [widget.renk, widget.renk.withValues(alpha: 0.7)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: widget.renk.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(widget.icon, color: Colors.white, size: 24),
                ),
                const Spacer(),
                if (_h)
                  Icon(
                    Icons.trending_up_rounded,
                    size: 16,
                    color: widget.renk,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              widget.baslik.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                color: c.textSub,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            _CountUp(
              value: widget.deger,
              formatter: widget.formatSayi ? (v) => formatSayi(v) : formatTam,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: c.text,
                letterSpacing: -0.8,
              ),
            ),
            if (widget.altyazi.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.lightRenk.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.altyazi,
                  style: TextStyle(
                    fontSize: 10, 
                    color: widget.renk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjeListeKarti extends StatelessWidget {
  final List<Proje> projeler;
  final ValueChanged<int> onProjeAc;
  const _ProjeListeKarti({required this.projeler, required this.onProjeAc});
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return _Kart(
      baslik: 'Projeler (${projeler.length})',
      icon: Icons.folder_rounded,
      iconRenk: AppColors.orange,
      child: projeler.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 40,
                      color: c.textMut.withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Henüz proje eklenmedi',
                      style: TextStyle(fontSize: 13, color: c.textMut),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sağ üstteki "+ Yeni Proje" butonunu kullanın',
                      style: TextStyle(
                        fontSize: 11,
                        color: c.textMut.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                for (int i = 0; i < projeler.length; i++) ...[
                  if (i > 0)
                    Container(
                      height: 1,
                      color: c.border.withValues(alpha: 0.5),
                    ),
                  _ProjeListeSatir(
                    proje: projeler[i],
                    index: i,
                    onTap: () => onProjeAc(i),
                  ),
                ],
              ],
            ),
    );
  }
}

class _ProjeListeSatir extends StatefulWidget {
  final Proje proje;
  final int index;
  final VoidCallback onTap;
  const _ProjeListeSatir({
    required this.proje,
    required this.index,
    required this.onTap,
  });
  @override
  State<_ProjeListeSatir> createState() => _ProjeListeSatirState();
}

class _ProjeListeSatirState extends State<_ProjeListeSatir> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final p = widget.proje;
    final renk = kRenkler[p.colorIndex % kRenkler.length];
    final drk = p.durum == 'Tamamlandı'
        ? AppColors.green
        : p.durum == 'Planlama'
        ? AppColors.amber
        : AppColors.primary;
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          color: _h ? c.hoverRow : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: renk.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Center(
                  child: Text(
                    p.ad.split(' ').last,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: renk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.ad,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: drk.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  p.durum,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: drk,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatTam(p.toplamGider),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.red,
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 15, color: c.textMut),
            ],
          ),
        ),
      ),
    );
  }
}

class _AktiviteFeedKarti extends StatelessWidget {
  final List<Aktivite> aktiviteler;
  const _AktiviteFeedKarti({required this.aktiviteler});
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final top = aktiviteler.take(6).toList();
    return _Kart(
      baslik: 'Son Aktivite',
      icon: Icons.history_rounded,
      iconRenk: AppColors.amber,
      child: top.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Henüz aktivite yok',
                  style: TextStyle(fontSize: 12, color: c.textMut),
                ),
              ),
            )
          : Column(
              children: [
                for (final a in top) ...[
                  _AktiviteSatir(a: a),
                  if (a != top.last)
                    Container(
                      height: 1,
                      color: c.border.withValues(alpha: 0.5),
                    ),
                ],
              ],
            ),
    );
  }
}

class _AktiviteSatir extends StatelessWidget {
  final Aktivite a;
  const _AktiviteSatir({required this.a});
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final eklendi = a.tip == 'eklendi';
    final renk = a.gelirMi ? AppColors.green : AppColors.red;
    final diff = DateTime.now().difference(a.zaman);
    final zs = diff.inMinutes < 1
        ? 'Az önce'
        : diff.inMinutes < 60
        ? '${diff.inMinutes}dk'
        : diff.inHours < 24
        ? '${diff.inHours}s'
        : '${diff.inDays}g';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: renk.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              eklendi ? Icons.add_rounded : Icons.remove_rounded,
              size: 12,
              color: renk,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${a.projeAdi} · ${a.tur}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(zs, style: TextStyle(fontSize: 10, color: c.textMut)),
              ],
            ),
          ),
          Text(
            formatPara(a.miktar),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: eklendi ? renk : c.textMut,
            ),
          ),
        ],
      ),
    );
  }
}

// Takvim
class _TakvimKarti extends StatelessWidget {
  final DateTime ayBaslangici;
  final ValueChanged<DateTime> onAyDegisti;
  const _TakvimKarti({required this.ayBaslangici, required this.onAyDegisti});
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final now = DateTime.now();
    final y = ayBaslangici.year;
    final ay = ayBaslangici.month;
    final onceki = (DateTime(y, ay, 1).weekday - 1) % 7;
    final sonGun = DateTime(y, ay + 1, 0).day;
    return _Kart(
      baslik: '${kAylarTam[ay]} $y',
      icon: Icons.calendar_month_rounded,
      iconRenk: AppColors.blue,
      headerExtra: Row(
        children: [
          _IBtn(
            icon: Icons.chevron_left_rounded,
            color: c.textSub,
            onTap: () => onAyDegisti(DateTime(y, ay - 1, 1)),
          ),
          _IBtn(
            icon: Icons.chevron_right_rounded,
            color: c.textSub,
            onTap: () => onAyDegisti(DateTime(y, ay + 1, 1)),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: kGunler
                  .map(
                    (g) => SizedBox(
                      width: 26,
                      child: Center(
                        child: Text(
                          g,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: c.textMut,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 4),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                childAspectRatio: 1,
              ),
              itemCount: onceki + sonGun,
              itemBuilder: (ctx, i) {
                if (i < onceki) {
                  return const SizedBox.shrink();
                }
                final gun = i - onceki + 1;
                final isBugun =
                    gun == now.day && ay == now.month && y == now.year;
                return Container(
                  decoration: BoxDecoration(
                    color: isBugun ? AppColors.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$gun',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isBugun ? FontWeight.w800 : FontWeight.w400,
                        color: isBugun ? Colors.white : c.text,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Görevler
class _GorevKarti extends StatefulWidget {
  final List<Gorev> gorevler;
  final VoidCallback onGuncelle;
  const _GorevKarti({required this.gorevler, required this.onGuncelle});
  @override
  State<_GorevKarti> createState() => _GorevKartiState();
}

class _GorevKartiState extends State<_GorevKarti> {
  @override
  Widget build(BuildContext context) {
    final bekleyen = widget.gorevler.where((g) => !g.tamamlandi).length;
    return _Kart(
      baslik: 'Yapılacaklar',
      icon: Icons.checklist_rounded,
      iconRenk: AppColors.green,
      badge: bekleyen > 0 ? '$bekleyen' : null,
      badgeRenk: AppColors.amber,
      headerExtra: _IBtn(
        icon: Icons.add_rounded,
        color: AppColors.green,
        onTap: () => _ekleDialog(context),
      ),
      child: Column(
        children: [
          for (final g in widget.gorevler.take(6))
            _GorevSatiri(
              gorev: g,
              onToggle: () async {
                setState(() {
                  g.tamamlandi = !g.tamamlandi;
                });
                widget.onGuncelle();
                showToast(
                  context,
                  g.tamamlandi ? 'Görev tamamlandı ✓' : 'Görev yeniden açıldı',
                  tip: g.tamamlandi ? ToastTip.basari : ToastTip.bilgi,
                );
              },
              onSil: () async {
                final ok = await showConfirm(
                  context,
                  title: 'Görevi Sil',
                  message:
                      '"${g.baslik}" görevini silmek istediğinize emin misiniz?',
                );
                if (ok && context.mounted) {
                  setState(() {
                    widget.gorevler.remove(g);
                  });
                  widget.onGuncelle();
                  showToast(context, 'Görev silindi', tip: ToastTip.uyari);
                }
              },
            ),
        ],
      ),
    );
  }

  void _ekleDialog(BuildContext context) {
    showAnimatedDialog(
      context: context,
      dialog: _GorevEkleDialog(
        onKaydet: (g) {
          setState(() {
            widget.gorevler.insert(0, g);
          });
          widget.onGuncelle();
          Navigator.pop(context);
          showToast(context, 'Görev eklendi', tip: ToastTip.basari);
        },
      ),
    );
  }
}

class _GorevSatiri extends StatefulWidget {
  final Gorev gorev;
  final VoidCallback onToggle, onSil;
  const _GorevSatiri({
    required this.gorev,
    required this.onToggle,
    required this.onSil,
  });
  @override
  State<_GorevSatiri> createState() => _GorevSatiriState();
}

class _GorevSatiriState extends State<_GorevSatiri> {
  bool _h = false;
  static Color oncelikRenk(GorevOncelik o) => o == GorevOncelik.yuksek
      ? AppColors.red
      : o == GorevOncelik.normal
      ? AppColors.primary
      : AppColors.blue;
  static IconData oncelikIcon(GorevOncelik o) => o == GorevOncelik.yuksek
      ? Icons.priority_high_rounded
      : o == GorevOncelik.normal
      ? Icons.remove_rounded
      : Icons.low_priority_rounded;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final g = widget.gorev;
    final gecti =
        g.bitisTarihi != null &&
        g.bitisTarihi!.isBefore(DateTime.now()) &&
        !g.tamamlandi;
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _h ? c.hoverRow : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            GestureDetector(
              onTap: widget.onToggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: g.tamamlandi ? AppColors.green : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: g.tamamlandi ? AppColors.green : c.border,
                    width: 2,
                  ),
                ),
                child: g.tamamlandi
                    ? const Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              oncelikIcon(g.oncelik),
              size: 12,
              color: oncelikRenk(g.oncelik),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    g.baslik,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: g.tamamlandi ? c.textMut : c.text,
                      decoration: g.tamamlandi
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (g.aciklama.isNotEmpty)
                    Text(
                      g.aciklama,
                      style: TextStyle(fontSize: 10, color: c.textMut),
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (g.bitisTarihi != null)
                    Text(
                      '${g.bitisTarihi!.day} ${kAylarTam[g.bitisTarihi!.month]}',
                      style: TextStyle(
                        fontSize: 10,
                        color: gecti ? AppColors.red : c.textMut,
                      ),
                    ),
                ],
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _h ? 1 : 0,
              child: GestureDetector(
                onTap: widget.onSil,
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: AppColors.red,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Görev Ekle Dialog — detaylı
class _GorevEkleDialog extends StatefulWidget {
  final ValueChanged<Gorev> onKaydet;
  const _GorevEkleDialog({required this.onKaydet});
  @override
  State<_GorevEkleDialog> createState() => _GorevEkleDialogState();
}

class _GorevEkleDialogState extends State<_GorevEkleDialog> {
  final baslikCtrl = TextEditingController();
  final aciklamaCtrl = TextEditingController();
  GorevOncelik oncelik = GorevOncelik.normal;
  DateTime? bitisTarihi;
  @override
  void dispose() {
    baslikCtrl.dispose();
    aciklamaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 0,
      child: SizedBox(
        width: 420,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.checklist_rounded,
                      color: AppColors.green,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Yeni Görev',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  ),
                  _IBtn(
                    icon: Icons.close_rounded,
                    color: c.textMut,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: c.border),
              const SizedBox(height: 16),
              _tf(baslikCtrl, 'Görev Başlığı *', Icons.title_rounded, c),
              const SizedBox(height: 10),
              _tf(
                aciklamaCtrl,
                'Açıklama (opsiyonel)',
                Icons.notes_rounded,
                c,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              // Öncelik
              Row(
                children: [
                  Text(
                    'Öncelik:',
                    style: TextStyle(fontSize: 13, color: c.textSub),
                  ),
                  const SizedBox(width: 10),
                  ...GorevOncelik.values.map((o) {
                    final labels = {
                      GorevOncelik.dusuk: 'Düşük',
                      GorevOncelik.normal: 'Normal',
                      GorevOncelik.yuksek: 'Yüksek',
                    };
                    final renkler = {
                      GorevOncelik.dusuk: AppColors.blue,
                      GorevOncelik.normal: AppColors.primary,
                      GorevOncelik.yuksek: AppColors.red,
                    };
                    final renk = renkler[o]!;
                    final sec = oncelik == o;
                    return GestureDetector(
                      onTap: () => setState(() => oncelik = o),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: sec ? renk : renk.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          labels[o]!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: sec ? Colors.white : renk,
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 12),
              // Bitiş tarihi
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: bitisTarihi ?? DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (p != null) setState(() => bitisTarihi = p);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.inputFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: c.textSub,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        bitisTarihi == null
                            ? 'Bitiş tarihi seç (opsiyonel)'
                            : '${bitisTarihi!.day} ${kAylarTam[bitisTarihi!.month]} ${bitisTarihi!.year}',
                        style: TextStyle(
                          fontSize: 13,
                          color: bitisTarihi == null ? c.textMut : c.text,
                        ),
                      ),
                      const Spacer(),
                      if (bitisTarihi != null)
                        GestureDetector(
                          onTap: () => setState(() => bitisTarihi = null),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: c.textMut,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _kaydet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Görev Ekle',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tf(
    TextEditingController ctrl,
    String label,
    IconData icon,
    AppColors c, {
    int maxLines = 1,
  }) => TextField(
    controller: ctrl,
    maxLines: maxLines,
    style: TextStyle(color: c.text, fontSize: 14),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: c.textSub, fontSize: 13),
      filled: true,
      fillColor: c.inputFill,
      prefixIcon: Icon(icon, size: 17, color: c.textSub),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
    ),
  );
  void _kaydet() {
    if (baslikCtrl.text.trim().isEmpty) {
      showToast(context, 'Başlık boş olamaz', tip: ToastTip.hata);
      return;
    }
    widget.onKaydet(
      Gorev(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        baslik: baslikCtrl.text.trim(),
        aciklama: aciklamaCtrl.text.trim(),
        oncelik: oncelik,
        bitisTarihi: bitisTarihi,
        olusturma: DateTime.now(),
      ),
    );
  }
}

// Notlarım
class _NotlarKarti extends StatefulWidget {
  final List<Not> notlar;
  final VoidCallback onGuncelle;
  const _NotlarKarti({required this.notlar, required this.onGuncelle});
  @override
  State<_NotlarKarti> createState() => _NotlarKartiState();
}

class _NotlarKartiState extends State<_NotlarKarti> {
  bool _yaziyor = false;
  final ctrl = TextEditingController();
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return _Kart(
      baslik: 'Notlarım',
      icon: Icons.sticky_note_2_rounded,
      iconRenk: AppColors.purple,
      badge: widget.notlar.isNotEmpty ? '${widget.notlar.length}' : null,
      badgeRenk: AppColors.purple,
      headerExtra: _IBtn(
        icon: Icons.add_rounded,
        color: AppColors.purple,
        onTap: () => setState(() => _yaziyor = true),
      ),
      child: Column(
        children: [
          if (_yaziyor)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Column(
                children: [
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    style: TextStyle(fontSize: 13, color: c.text),
                    decoration: InputDecoration(
                      hintText: 'Notunuzu yazın...',
                      hintStyle: TextStyle(fontSize: 13, color: c.textMut),
                      filled: true,
                      fillColor: c.inputFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: c.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: c.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.purple,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _yaziyor = false;
                            ctrl.clear();
                          }),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: c.border),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'İptal',
                            style: TextStyle(color: c.textSub, fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            if (ctrl.text.trim().isEmpty) return;
                            setState(() {
                              widget.notlar.insert(
                                0,
                                Not(
                                  id: DateTime.now().millisecondsSinceEpoch
                                      .toString(),
                                  icerik: ctrl.text.trim(),
                                  olusturma: DateTime.now(),
                                ),
                              );
                              _yaziyor = false;
                              ctrl.clear();
                            });
                            widget.onGuncelle();
                            showToast(
                              context,
                              'Not kaydedildi',
                              tip: ToastTip.basari,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.purple,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Kaydet',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (widget.notlar.isEmpty && !_yaziyor)
            Padding(
              padding: const EdgeInsets.all(18),
              child: Center(
                child: Text(
                  'Henüz not eklenmedi',
                  style: TextStyle(fontSize: 12, color: c.textMut),
                ),
              ),
            ),
          for (final n in widget.notlar.take(5))
            _NotSatiri(
              not: n,
              onSil: () async {
                final ok = await showConfirm(
                  context,
                  title: 'Notu Sil',
                  message: 'Bu notu silmek istediğinize emin misiniz?',
                );
                if (ok && context.mounted) {
                  setState(() {
                    widget.notlar.remove(n);
                  });
                  widget.onGuncelle();
                }
              },
            ),
        ],
      ),
    );
  }
}

class _NotSatiri extends StatefulWidget {
  final Not not;
  final VoidCallback onSil;
  const _NotSatiri({required this.not, required this.onSil});
  @override
  State<_NotSatiri> createState() => _NotSatiriState();
}

class _NotSatiriState extends State<_NotSatiri> {
  bool _h = false, _expanded = false, _editing = false;
  late TextEditingController _editCtrl;
  @override
  void initState() {
    super.initState();
    _editCtrl = TextEditingController(text: widget.not.icerik);
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final n = widget.not;
    final diff = DateTime.now().difference(n.olusturma);
    final zs = diff.inMinutes < 1
        ? 'Az önce'
        : diff.inMinutes < 60
        ? '${diff.inMinutes}dk önce'
        : diff.inHours < 24
        ? '${diff.inHours}s önce'
        : '${diff.inDays}g önce';
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: GestureDetector(
        onTap: _editing ? null : () => setState(() => _expanded = !_expanded),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          color: _h ? c.hoverRow : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: AppColors.purple.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    height: _expanded ? null : 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _editing
                        ? TextField(
                            controller: _editCtrl,
                            maxLines: null,
                            autofocus: true,
                            style: TextStyle(fontSize: 13, color: c.text),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: c.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AppColors.purple,
                                  width: 1.5,
                                ),
                              ),
                              filled: true,
                              fillColor: c.inputFill,
                              contentPadding: const EdgeInsets.all(10),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.icerik,
                                style: TextStyle(fontSize: 13, color: c.text),
                                maxLines: _expanded ? null : 2,
                                overflow: _expanded
                                    ? TextOverflow.visible
                                    : TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                zs,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.textMut,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedOpacity(
                    opacity: _h || _expanded || _editing ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_editing) ...[
                          _IBtn(
                            icon: Icons.check_rounded,
                            color: AppColors.green,
                            onTap: () {
                              if (_editCtrl.text.trim().isNotEmpty) {
                                setState(() {
                                  n.icerik = _editCtrl.text.trim();
                                  _editing = false;
                                });
                              } else {
                                setState(() => _editing = false);
                              }
                            },
                          ),
                          _IBtn(
                            icon: Icons.close_rounded,
                            color: c.textMut,
                            onTap: () {
                              setState(() {
                                _editing = false;
                                _editCtrl.text = n.icerik;
                              });
                            },
                          ),
                        ] else ...[
                          _IBtn(
                            icon: Icons.edit_rounded,
                            color: AppColors.blue,
                            onTap: () => setState(() => _editing = true),
                          ),
                          _IBtn(
                            icon: Icons.delete_outline_rounded,
                            color: AppColors.red,
                            onTap: widget.onSil,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              // ignore: curly_braces_in_flow_control_structures
              if (_expanded && !_editing)
                Padding(
                  padding: const EdgeInsets.only(left: 13, top: 4),
                  child: TextButton(
                    onPressed: () => setState(() => _expanded = false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      foregroundColor: AppColors.purple,
                      textStyle: const TextStyle(fontSize: 11),
                    ),
                    child: const Text('Daralt ▲'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfilSayfasi extends StatefulWidget {
  final Profil profil;
  final VoidCallback onGuncelle;
  const _ProfilSayfasi({
    super.key,
    required this.profil,
    required this.onGuncelle,
  });
  @override
  State<_ProfilSayfasi> createState() => _ProfilSayfasiState();
}

class _ProfilSayfasiState extends State<_ProfilSayfasi> {
  late TextEditingController adCtrl,
      soyadCtrl,
      unvanCtrl,
      telCtrl,
      mailCtrl,
      adresCtrl;
  bool _duzenleniyor = false;
  @override
  void initState() {
    super.initState();
    final p = widget.profil;
    adCtrl = TextEditingController(text: p.ad);
    soyadCtrl = TextEditingController(text: p.soyad);
    unvanCtrl = TextEditingController(text: p.unvan);
    telCtrl = TextEditingController(text: p.telefon);
    mailCtrl = TextEditingController(text: p.email);
    adresCtrl = TextEditingController(text: p.adres);
  }

  @override
  void dispose() {
    adCtrl.dispose();
    soyadCtrl.dispose();
    unvanCtrl.dispose();
    telCtrl.dispose();
    mailCtrl.dispose();
    adresCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Column(
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              Text(
                'Profilim',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: c.text,
                ),
              ),
              const Spacer(),
                _HBtn(
                  label: 'Düzenle',
                  icon: Icons.edit_rounded,
                  renk: AppColors.primary,
                  onTap: () => setState(() => _duzenleniyor = true),
                ),
              if (_duzenleniyor) ...[
                OutlinedButton(
                  onPressed: () => setState(() => _duzenleniyor = false),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                ),
                const SizedBox(width: 10),
                _HBtn(
                  label: 'Kaydet',
                  icon: Icons.check_rounded,
                  renk: AppColors.green,
                  onTap: _kaydet,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar + isim
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Stack(
                        children: [
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.7)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.3),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                widget.profil.ad.isNotEmpty
                                    ? widget.profil.ad[0].toUpperCase()
                                    : 'Ç',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          if (_duzenleniyor)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.profil.ad} ${widget.profil.soyad}'
                                      .trim()
                                      .isEmpty
                                  ? 'Dallas İnşaat'
                                  : '${widget.profil.ad} ${widget.profil.soyad}'
                                        .trim(),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.profil.unvan,
                              style: TextStyle(fontSize: 14, color: c.textSub),
                            ),
                            const SizedBox(height: 8),
                            Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Yönetici',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kişisel Bilgiler',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _pf('Ad', adCtrl, Icons.person_rounded, c),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _pf(
                              'Soyad',
                              soyadCtrl,
                              Icons.person_outline_rounded,
                              c,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _pf('Unvan / Görev', unvanCtrl, Icons.work_rounded, c),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _pf(
                              'Telefon',
                              telCtrl,
                              Icons.phone_rounded,
                              c,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _pf(
                              'E-posta',
                              mailCtrl,
                              Icons.email_rounded,
                              c,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _pf('Adres', adresCtrl, Icons.location_on_rounded, c),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pf(
    String label,
    TextEditingController ctrl,
    IconData icon,
    AppColors c,
  ) => TextField(
    controller: ctrl,
    enabled: _duzenleniyor,
    style: TextStyle(color: c.text, fontSize: 14),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: c.textSub, fontSize: 13),
      filled: true,
      fillColor: _duzenleniyor ? c.inputFill : Colors.transparent,
      prefixIcon: Icon(icon, size: 17, color: c.textSub),
      border: _duzenleniyor
          ? OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: c.border),
            )
          : InputBorder.none,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      disabledBorder: InputBorder.none,
    ),
  );
  void _kaydet() {
    widget.profil.ad = adCtrl.text.trim();
    widget.profil.soyad = soyadCtrl.text.trim();
    widget.profil.unvan = unvanCtrl.text.trim();
    widget.profil.telefon = telCtrl.text.trim();
    widget.profil.email = mailCtrl.text.trim();
    widget.profil.adres = adresCtrl.text.trim();
    setState(() => _duzenleniyor = false);
    widget.onGuncelle();
    showToast(context, 'Profil güncellendi', tip: ToastTip.basari);
  }
}

// ═══════════════════════════════════════════════════════
// PROJE SAYFASI — 3 sekme: Gider Takip | İşçi Ödemeleri | Genel Özet
// ═══════════════════════════════════════════════════════
class _ProjeSayfasi extends StatefulWidget {
  final Proje proje;
  final Color accent, accentLight;
  final VoidCallback onGuncelle;
  final ValueChanged<Proje>? onProjeySil;
  const _ProjeSayfasi({
    super.key,
    required this.proje,
    required this.accent,
    required this.accentLight,
    required this.onGuncelle,
    this.onProjeySil,
  });
  @override
  State<_ProjeSayfasi> createState() => _ProjeSayfasiState();
}

class _ProjeSayfasiState extends State<_ProjeSayfasi>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  Proje get p => widget.proje;
  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final bas =
        '${p.baslangicTarihi.day} ${kAylarTam[p.baslangicTarihi.month]} ${p.baslangicTarihi.year}';
    return Column(
      children: [
        // Header
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      widget.accent,
                      widget.accent.withValues(alpha: 0.6),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: widget.accent.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    p.ad.split(' ').last,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.ad,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  Text(
                    'Dallas İnşaat',
                    style: TextStyle(fontSize: 10, color: c.textMut),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              _DurumBadge(
                durum: p.durum,
                onDegisti: (d) async {
                  if ((d == 'Tamamlandı' || d == 'Durduruldu')) {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: p.bitisTarihi ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                      helpText: 'Bitiş Tarihi Seç',
                    );
                    if (context.mounted) {
                      if (picked != null) {
                        setState(() {
                          p.durum = d;
                          p.bitisTarihi = picked;
                        });
                        widget.onGuncelle();
                        showToast(
                          context,
                          'Durum "$d" — Bitiş: ${picked.day}.${picked.month}.${picked.year}',
                          tip: ToastTip.basari,
                        );
                      } else {
                        showToast(
                          context,
                          'Bitiş tarihi gerekli',
                          tip: ToastTip.uyari,
                        );
                      }
                    }
                  } else {
                    setState(() {
                      p.durum = d;
                      p.bitisTarihi = null;
                    });
                    widget.onGuncelle();
                    showToast(
                      context,
                      'Durum "$d" olarak güncellendi',
                      tip: ToastTip.basari,
                    );
                  }
                },
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: c.textSub,
                    ),
                    const SizedBox(width: 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Başlangıç: $bas',
                          style: TextStyle(
                            fontSize: 10,
                            color: c.textSub,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (p.bitisTarihi != null)
                          Text(
                            'Bitiş: ${p.bitisTarihi!.day}.${p.bitisTarihi!.month}.${p.bitisTarihi!.year}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          Text(
                            'Devam Ediyor',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _HBtn(
                label: 'Dışa Aktar',
                icon: Icons.download_rounded,
                renk: widget.accent,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: generateCSV([p])));
                  showToast(
                    context,
                    'CSV panoya kopyalandı',
                    tip: ToastTip.basari,
                  );
                },
              ),
              const SizedBox(width: 6),
              // ignore: curly_braces_in_flow_control_structures
              if (widget.onProjeySil != null)
                _HBtn(
                  label: 'Sil',
                  icon: Icons.delete_outline_rounded,
                  renk: AppColors.red,
                  onTap: () => widget.onProjeySil!(p),
                ),
            ],
          ),
        ),
        // Tab bar
        Container(
          color: c.surface,
          child: TabBar(
            controller: _tab,
            labelColor: widget.accent,
            unselectedLabelColor: c.textSub,
            indicatorColor: widget.accent,
            indicatorWeight: 3,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            tabs: [
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_long_rounded, size: 16),
                    const SizedBox(width: 6),
                    Text('İnşaat Giderleri (${p.giderler.length})'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.account_balance_wallet_rounded, size: 16),
                    const SizedBox(width: 6),
                    Text('Gelirler (${p.gelirler.length})'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.people_rounded, size: 16),
                    const SizedBox(width: 6),
                    Text('İşçi Ödemeleri (${p.isciOdemeleri.length})'),
                  ],
                ),
              ),
              const Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.summarize_rounded, size: 16),
                    SizedBox(width: 6),
                    Text('Genel Özet'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(height: 1, color: c.border),
        // Tab içerik
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              _GiderTakipTab(
                proje: p,
                accent: widget.accent,
                accentLight: widget.accentLight,
                onGuncelle: () {
                  setState(() {});
                  widget.onGuncelle();
                },
              ),
              _GelirTakipTab(
                proje: p,
                accent: widget.accent,
                accentLight: widget.accentLight,
                onGuncelle: () {
                  setState(() {});
                  widget.onGuncelle();
                },
              ),
              _IsciOdemelerTab(
                proje: p,
                accent: widget.accent,
                accentLight: widget.accentLight,
                onGuncelle: () {
                  setState(() {});
                  widget.onGuncelle();
                },
              ),
              _GenelOzetTab(proje: p),
            ],
          ),
        ),
      ],
    );
  }
}

class _DurumBadge extends StatefulWidget {
  final String durum;
  final ValueChanged<String> onDegisti;
  const _DurumBadge({required this.durum, required this.onDegisti});
  @override
  State<_DurumBadge> createState() => _DurumBadgeState();
}

class _DurumBadgeState extends State<_DurumBadge> {
  bool _h = false;
  static Color dr(String d) {
    switch (d) {
      case 'Tamamlandı':
        return AppColors.green;
      case 'Planlama':
        return AppColors.amber;
      case 'Durduruldu':
        return AppColors.red;
      default:
        return AppColors.primary;
    }
  }

  static Color dl(String d) {
    switch (d) {
      case 'Tamamlandı':
        return const Color(0xFFDCFCE7);
      case 'Planlama':
        return const Color(0xFFFFFBEB);
      case 'Durduruldu':
        return const Color(0xFFFFEEEE);
      default:
        return const Color(0xFFFFF7ED);
    }
  }

  @override
  Widget build(BuildContext context) {
    final renk = dr(widget.durum);
    final light = dl(widget.durum);
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      cursor: SystemMouseCursors.click,
      child: PopupMenuButton<String>(
        onSelected: widget.onDegisti,
        tooltip: 'Durum değiştir',
        itemBuilder: (_) => kDurumlar
            .map(
              (d) => PopupMenuItem(
                value: d,
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dr(d),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      d,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: d == widget.durum
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: light,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: renk.withValues(alpha: 0.35)),
            boxShadow: _h
                ? [BoxShadow(color: renk.withValues(alpha: 0.2), blurRadius: 6)]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: renk, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                widget.durum,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: renk,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down_rounded, size: 13, color: renk),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// GİDER TAKİP SEKMESİ (Excel görünümü)
// ═══════════════════════════════════════════════════════
class _GiderTakipTab extends StatefulWidget {
  final Proje proje;
  final Color accent, accentLight;
  final VoidCallback onGuncelle;
  const _GiderTakipTab({
    required this.proje,
    required this.accent,
    required this.accentLight,
    required this.onGuncelle,
  });
  @override
  State<_GiderTakipTab> createState() => _GiderTakipTabState();
}

class _GiderTakipTabState extends State<_GiderTakipTab> {
  Proje get p => widget.proje;
  String _aramaMetni = '';

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    
    // Filtreleme mantığı
    final list = p.giderler.where((g) {
      final q = _aramaMetni.toLowerCase();
      return g.tur.toLowerCase().contains(q) ||
             g.aciklama.toLowerCase().contains(q) ||
             g.kategori.toLowerCase().contains(q) ||
             g.notlar.toLowerCase().contains(q);
    }).toList();

    final toplam = list.fold(0.0, (s, k) => s + k.toplam);
    
    return Column(
      children: [
        // Başlık + ekle butonu
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      widget.accent,
                      widget.accent.withValues(alpha: 0.6),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DALLAS İNŞAAT - İNŞAAT GİDER TAKİP',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    Text(
                      '${list.length} kalem · ${formatTam(toplam)}',
                      style: TextStyle(fontSize: 11, color: c.textSub),
                    ),
                  ],
                ),
              ),
              // Arama Kutusu
              Container(
                width: 200,
                height: 34,
                margin: const EdgeInsets.only(right: 12),
                child: TextField(
                  onChanged: (v) => setState(() => _aramaMetni = v),
                  style: TextStyle(fontSize: 12, color: c.text),
                  decoration: InputDecoration(
                    hintText: 'Gider ara...',
                    hintStyle: TextStyle(fontSize: 11, color: c.textSub),
                    prefixIcon: Icon(Icons.search_rounded, size: 16, color: c.textSub),
                    filled: true,
                    fillColor: c.inputFill,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: widget.accent),
                    ),
                  ),
                ),
              ),
              _HBtn(
                label: '+ Gider Ekle',
                icon: Icons.add_rounded,
                renk: widget.accent,
                onTap: () => _ekleDialog(context),
              ),
            ],
          ),
        ),
        Container(height: 1, color: c.border),
        // Tablo başlık
        Container(
          color: widget.accent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const SizedBox(
                width: 32,
                child: Text(
                  '#',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(
                width: 80,
                child: Text(
                  'Tarih',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Expanded(
                flex: 3,
                child: Text(
                  'Tür / Açıklama',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(
                width: 90,
                child: Text(
                  'Kategori',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(
                width: 80,
                child: Text(
                  'Miktar/Birim',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
              const SizedBox(
                width: 90,
                child: Text(
                  'Birim Fiyat (₺)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
              const SizedBox(
                width: 100,
                child: Text(
                  'Toplam Tutar (₺)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
              const Expanded(
                child: Text(
                  'Notlar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 32),
            ],
          ),
        ),
        // Satırlar
        Expanded(
          child: list.isEmpty
              ? _EmptyTableState(
                  renk: widget.accent,
                  accentLight: widget.accentLight,
                  icon: Icons.receipt_long_rounded,
                  mesaj: _aramaMetni.isEmpty ? 'Henüz gider kaydı yok' : 'Aramanızla eşleşen sonuç bulunamadı',
                  onEkle: _aramaMetni.isEmpty ? () => _ekleDialog(context) : null,
                )
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (ctx, i) => Container(
                    height: 1,
                    color: c.border.withValues(alpha: 0.5),
                  ),
                  itemBuilder: (ctx, i) {
                    final k = list[i];
                    return _GiderSatiri(
                      projeAdi: p.ad,
                      proje: p,
                      kayit: k,
                      index: i,
                      onHizliOdeme: k.aciklama.isNotEmpty
                          ? () => _hizliOdemeDialog(context, k)
                          : null,
                      onSil: () async {
                        final ok = await showConfirm(
                          ctx,
                          title: 'Kaydı Sil',
                          message:
                              '"${k.aciklama.isNotEmpty ? k.aciklama : k.tur}" kalemini silmek istediğinize emin misiniz?',
                        );
                        if (ok && ctx.mounted) {
                          setState(() {
                            p.giderler.remove(k);
                          });
                          widget.onGuncelle();
                          showToast(ctx, 'Kayıt silindi', tip: ToastTip.uyari);
                        }
                      },
                      onEdit: () => showAnimatedDialog(
                        context: ctx,
                        dialog: _GiderEditDialog(
                          kayit: k,
                          accent: widget.accent,
                          accentLight: widget.accentLight,
                          onKaydet: (updated) {
                            setState(() {
                              final idx = p.giderler.indexOf(k);
                              if (idx != -1) p.giderler[idx] = updated;
                            });
                            widget.onGuncelle();
                            Navigator.pop(ctx);
                            showToast(
                              ctx,
                              'Kayıt güncellendi',
                              tip: ToastTip.basari,
                            );
                            showSuccessAnimation(
                              ctx,
                              msg: 'Kayıt Güncellendi!',
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
        // Toplam satırı
        if (p.giderler.isNotEmpty)
          Container(
            color: widget.accent.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Spacer(),
                Text(
                  'TOPLAM: ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: widget.accent,
                  ),
                ),
                Text(
                  formatTam(toplam),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: widget.accent,
                  ),
                ),
                const SizedBox(width: 32),
              ],
            ),
          ),
      ],
    );
  }

  void _hizliOdemeDialog(BuildContext context, GiderKalem k) {
    showAnimatedDialog(
      context: context,
      dialog: _GiderEkleDialog(
        projeAdi: p.ad,
        accent: widget.accent,
        accentLight: widget.accentLight,
        initialTur: k.tur,
        initialAciklama: k.aciklama,
        initialKategori: k.kategori,
        onKaydet: (yeni) {
          setState(() {
            p.giderler.add(yeni);
            p.aktiviteler.insert(
                0,
                Aktivite(
                    tip: 'eklendi',
                    tur: yeni.tur,
                    projeAdi: p.ad,
                    miktar: yeni.toplam,
                    zaman: DateTime.now(),
                    gelirMi: false));
          });
          widget.onGuncelle();
          Navigator.pop(context);
          showToast(context, 'Hızlı ödeme eklendi', tip: ToastTip.basari);
          showSuccessAnimation(context, msg: 'Ödeme Eklendi!');
        },
      ),
    );
  }

  void _ekleDialog(BuildContext context) {
    showAnimatedDialog(
      context: context,
      dialog: _GiderEkleDialog(
        projeAdi: p.ad,
        accent: widget.accent,
        accentLight: widget.accentLight,
        onKaydet: (k) {
          setState(() {
            p.giderler.add(k);
            p.aktiviteler.insert(
              0,
              Aktivite(
                tip: 'eklendi',
                tur: k.tur,
                projeAdi: p.ad,
                miktar: k.toplam,
                zaman: DateTime.now(),
                gelirMi: false,
              ),
            );
          });
          widget.onGuncelle();
          Navigator.pop(context);
          showToast(context, 'Gider kaydı eklendi', tip: ToastTip.basari);
          showSuccessAnimation(context, msg: 'Gider Eklendi!');
        },
      ),
    );
  }
}

class _GiderSatiri extends StatefulWidget {
  final GiderKalem kayit;
  final int index;
  final String projeAdi;
  final Proje proje;
  final VoidCallback onSil;
  final VoidCallback onEdit;
  final VoidCallback? onHizliOdeme;
  const _GiderSatiri({
    required this.kayit,
    required this.index,
    required this.projeAdi,
    required this.proje,
    required this.onSil,
    required this.onEdit,
    this.onHizliOdeme,
  });
  @override
  State<_GiderSatiri> createState() => _GiderSatiriState();
}

class _GiderSatiriState extends State<_GiderSatiri> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final k = widget.kayit;
    final tarih =
        '${k.tarih.day.toString().padLeft(2, '0')}.${k.tarih.month.toString().padLeft(2, '0')}.${k.tarih.year}';
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _h
            ? c.hoverRow
            : widget.index % 2 == 0
            ? Colors.transparent
            : c.inputFill.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                '${widget.index}',
                style: TextStyle(
                  fontSize: 12,
                  color: c.textSub,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                tarih,
                style: TextStyle(fontSize: 12, color: c.textSub),
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    k.tur,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (k.aciklama.isNotEmpty)
                    Text(
                      k.aciklama,
                      style: TextStyle(
                          fontSize: 10,
                          color: c.textSub,
                          fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  // Taşeron Özeti
                  () {
                    if (k.aciklama.isEmpty) return const SizedBox.shrink();
                    final matching =
                        widget.proje.giderler.where((g) => g.aciklama == k.aciklama);
                    double? contract;
                    double paid = 0;
                    for (var g in matching) {
                      paid += g.toplam;
                      if (g.sozlesmeTutari != null) contract = g.sozlesmeTutari;
                    }
                    if (contract == null) return const SizedBox.shrink();
                    final rem = contract - paid;
                    return Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: rem <= 0 ? AppColors.green.withValues(alpha: 0.1) : AppColors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Hakediş: ${formatTam(contract)} / Kalan: ${formatTam(rem)}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: rem <= 0 ? AppColors.green : AppColors.red,
                        ),
                      ),
                    );
                  }(),
                ],
              ),
            ),
            SizedBox(
              width: 90,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  k.kategori,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                formatSayi(k.miktar),
                style: TextStyle(fontSize: 12, color: c.text),
                textAlign: TextAlign.right,
              ),
            ),
            SizedBox(
              width: 90,
              child: Text(
                formatTam(k.birimFiyat),
                style: TextStyle(fontSize: 12, color: c.text),
                textAlign: TextAlign.right,
              ),
            ),
            SizedBox(
              width: 100,
              child: Text(
                formatTam(k.toplam),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.red,
                ),
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 10),
            if (k.faturaNo != null && k.faturaNo!.isNotEmpty)
              Icon(Icons.receipt_long_rounded, size: 14, color: c.textSub),
            const SizedBox(width: 4),
            _IBtn(
              icon: Icons.picture_as_pdf_rounded,
              color: c.textMut,
              onTap: () {
                double h = 0, kl = 0;
                if (k.sozlesmeTutari != null) {
                  final r = widget.proje.giderler
                      .where((x) => x.aciklama == k.aciklama)
                      .toList();
                  h = r.fold<double>(0.0, (s, x) => s + x.toplam);
                  kl = k.sozlesmeTutari! - h;
                }
                PdfService.generateAndPrintInvoice(
                  projectName: widget.projeAdi,
                  gider: k,
                  hakedis: k.sozlesmeTutari != null ? h : null,
                  kalan: k.sozlesmeTutari != null ? kl : null,
                );
              },
            ),
            Expanded(
              child: Text(
                k.notlar,
                style: TextStyle(fontSize: 11, color: c.textMut),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _h ? 1 : 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 15,
                      icon: const Icon(
                        Icons.edit_rounded,
                        color: AppColors.blue,
                      ),
                      onPressed: widget.onEdit,
                      tooltip: 'Düzenle',
                    ),
                  ),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 15,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.red,
                      ),
                      onPressed: widget.onSil,
                      tooltip: 'Sil',
                    ),
                  ),
                ],
              ),
            ),
            if (!_h) const SizedBox(width: 56),
          ],
        ),
      ),
    );
  }
}

class _GiderEkleDialog extends StatefulWidget {
  final String projeAdi;
  final Color accent, accentLight;
  final ValueChanged<GiderKalem> onKaydet;
  final String? initialTur, initialAciklama, initialKategori;
  const _GiderEkleDialog({
    required this.projeAdi,
    required this.accent,
    required this.accentLight,
    required this.onKaydet,
    this.initialTur,
    this.initialAciklama,
    this.initialKategori,
  });
  @override
  State<_GiderEkleDialog> createState() => _GiderEkleDialogState();
}

class _GiderEkleDialogState extends State<_GiderEkleDialog> {
  final aciklamaCtrl = TextEditingController(),
      miktarCtrl = TextEditingController(),
      fiyatCtrl = TextEditingController(),
      notlarCtrl = TextEditingController(),
      faturaNoCtrl = TextEditingController(),
      sozlesmeTutariCtrl = TextEditingController();
  late String secilenTur;
  late String kategori;
  DateTime tarih = DateTime.now();
  DateTime? faturaTarihi;

  @override
  void initState() {
    super.initState();
    aciklamaCtrl.text = widget.initialAciklama ?? '';
    secilenTur = widget.initialTur ?? kGiderTurleri.first;
    kategori = widget.initialKategori ?? kGiderKategoriler.first;
  }

  @override
  void dispose() {
    aciklamaCtrl.dispose();
    miktarCtrl.dispose();
    fiyatCtrl.dispose();
    notlarCtrl.dispose();
    faturaNoCtrl.dispose();
    sozlesmeTutariCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final toplamStr = () {
      final m = parsePara(miktarCtrl.text);
      final f = parsePara(fiyatCtrl.text);
      return m > 0 && f > 0 ? formatTam(m * f) : '—';
    }();
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 0,
      child: SizedBox(
        width: 480,
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.accentLight,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: widget.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'İnşaat Gider Kaydı',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          widget.projeAdi,
                          style: TextStyle(fontSize: 11, color: c.textSub),
                        ),
                      ],
                    ),
                  ),
                  _IBtn(
                    icon: Icons.close_rounded,
                    color: c.textMut,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: c.border),
              const SizedBox(height: 16),
              // Gider Türü (dropdown)
              InputDecorator(
                decoration: _deco(
                  'Gider Türü *',
                  Icons.receipt_long_rounded,
                  c,
                  color: widget.accent,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: secilenTur,
                    isDense: true,
                    isExpanded: true,
                    dropdownColor: c.card,
                    style: TextStyle(color: c.text, fontSize: 14),
                    items: kGiderTurleri
                        .map(
                          (e) => DropdownMenuItem(
                            value: e,
                            child: Text(e, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => secilenTur = v!),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Açıklama (opsiyonel ek not)
              _tf(
                'Açıklama / Not (opsiyonel)',
                aciklamaCtrl,
                Icons.description_rounded,
                c,
                color: widget.accent,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _tf(
                      'Fatura No',
                      faturaNoCtrl,
                      Icons.receipt_rounded,
                      c,
                      color: widget.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: faturaTarihi ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (p != null) setState(() => faturaTarihi = p);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          color: c.inputFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_month_rounded, size: 16, color: c.textSub),
                            const SizedBox(width: 10),
                            Text(
                              faturaTarihi == null
                                  ? 'Fatura Tarihi'
                                  : DateFormat('dd.MM.yyyy').format(faturaTarihi!),
                              style: TextStyle(
                                color: faturaTarihi == null ? c.textSub : c.text,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Kategori
              InputDecorator(
                decoration: _deco(
                  'Kategori',
                  Icons.category_rounded,
                  c,
                  color: widget.accent,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: kategori,
                    isDense: true,
                    dropdownColor: c.card,
                    style: TextStyle(color: c.text, fontSize: 14),
                    items: kGiderKategoriler
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => kategori = v!),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Miktar + Birim fiyat yan yana
              Row(
                children: [
                  Expanded(
                    child: _tfNum(
                      'Miktar / Birim',
                      miktarCtrl,
                      c,
                      color: widget.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _tfNum(
                      'Birim Fiyat (₺)',
                      fiyatCtrl,
                      c,
                      color: widget.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Sözleşme Tutarı
              _tfNum(
                'Sözleşme Toplam Tutarı (Opsiyonel)',
                sozlesmeTutariCtrl,
                c,
                color: widget.accent,
              ),
              const SizedBox(height: 10),
              const SizedBox(height: 8),
              // Toplam önizleme
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: widget.accentLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calculate_rounded,
                      size: 16,
                      color: widget.accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Toplam Tutar:',
                      style: TextStyle(fontSize: 13, color: widget.accent),
                    ),
                    const Spacer(),
                    Text(
                      toplamStr,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: widget.accent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Tarih
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: tarih,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                    builder: (ctx, ch) => Theme(
                      data:
                          (ThemeProvider.of(ctx).colors.dark
                                  ? ThemeData.dark()
                                  : ThemeData.light())
                              .copyWith(
                                colorScheme:
                                    (ThemeProvider.of(ctx).colors.dark
                                            ? const ColorScheme.dark()
                                            : const ColorScheme.light())
                                        .copyWith(primary: widget.accent),
                              ),
                      child: ch!,
                    ),
                  );
                  if (p != null) setState(() => tarih = p);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.inputFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: c.textSub,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${tarih.day.toString().padLeft(2, '0')}.${tarih.month.toString().padLeft(2, '0')}.${tarih.year}',
                        style: TextStyle(color: c.text, fontSize: 14),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.edit_calendar_rounded,
                        size: 14,
                        color: c.textSub,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _tf(
                'Notlar (opsiyonel)',
                notlarCtrl,
                Icons.notes_rounded,
                c,
                color: widget.accent,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _kaydet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Kaydet',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(
    String l,
    IconData icon,
    AppColors c, {
    Color color = AppColors.primary,
  }) => InputDecoration(
    labelText: l,
    labelStyle: TextStyle(color: c.textSub, fontSize: 14),
    filled: true,
    fillColor: c.inputFill,
    prefixIcon: Icon(icon, size: 20, color: c.textSub),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c.border.withValues(alpha: 0.6)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c.border.withValues(alpha: 0.6)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: 1.5),
    ),
  );
  Widget _tf(
    String l,
    TextEditingController ctrl,
    IconData icon,
    AppColors c, {
    Color color = AppColors.orange,
  }) => TextField(
    controller: ctrl,
    style: TextStyle(color: c.text, fontSize: 14),
    decoration: _deco(l, icon, c, color: color),
  );
  Widget _tfNum(
    String l,
    TextEditingController ctrl,
    AppColors c, {
    Color color = AppColors.orange,
    ValueChanged<String>? onChanged,
  }) => TextField(
    controller: ctrl,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      CurrencyFormatter(),
    ],
    style: TextStyle(color: c.text, fontSize: 14),
    decoration: _deco(l, Icons.attach_money_rounded, c, color: color),
    onChanged: (v) {
      if (onChanged != null) onChanged(v);
      setState(() {});
    },
  );
  void _kaydet() {
    final m = parsePara(miktarCtrl.text);
    final f = parsePara(fiyatCtrl.text);
    if (m <= 0 || f <= 0) {
      showToast(context, 'Geçerli miktar ve fiyat girin', tip: ToastTip.hata);
      return;
    }
    final st = parsePara(sozlesmeTutariCtrl.text);
    widget.onKaydet(
      GiderKalem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        tur: secilenTur,
        aciklama: aciklamaCtrl.text.trim(),
        kategori: kategori,
        miktar: m,
        birimFiyat: f,
        tarih: tarih,
        notlar: notlarCtrl.text.trim(),
        faturaNo: faturaNoCtrl.text.trim(),
        faturaTarih: faturaTarihi,
        sozlesmeTutari: st > 0 ? st.toDouble() : null,
      ),
    );
  }
}

// Gider Düzenleme Dialogu
class _GiderEditDialog extends StatefulWidget {
  final GiderKalem kayit;
  final Color accent, accentLight;
  final ValueChanged<GiderKalem> onKaydet;
  const _GiderEditDialog({
    required this.kayit,
    required this.accent,
    required this.accentLight,
    required this.onKaydet,
  });
  @override
  State<_GiderEditDialog> createState() => _GiderEditDialogState();
}

class _GiderEditDialogState extends State<_GiderEditDialog> {
  late TextEditingController aciklamaCtrl,
      miktarCtrl,
      fiyatCtrl,
      notlarCtrl,
      faturaNoCtrl,
      sozlesmeTutariCtrl;
  late String secilenTur, kategori;
  late DateTime tarih;
  @override
  void initState() {
    super.initState();
    final k = widget.kayit;
    aciklamaCtrl = TextEditingController(text: k.aciklama);
    miktarCtrl = TextEditingController(text: formatSayi(k.miktar));
    fiyatCtrl = TextEditingController(text: formatSayi(k.birimFiyat));
    notlarCtrl = TextEditingController(text: k.notlar);
    faturaNoCtrl = TextEditingController(text: k.faturaNo ?? '');
    sozlesmeTutariCtrl = TextEditingController(
        text: k.sozlesmeTutari != null ? formatSayi(k.sozlesmeTutari!) : '');
    secilenTur = k.tur;
    kategori = k.kategori;
    tarih = k.tarih;
  }

  @override
  void dispose() {
    aciklamaCtrl.dispose();
    miktarCtrl.dispose();
    fiyatCtrl.dispose();
    notlarCtrl.dispose();
    faturaNoCtrl.dispose();
    sozlesmeTutariCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final toplamStr = () {
      final m = parsePara(miktarCtrl.text);
      final f = parsePara(fiyatCtrl.text);
      return m > 0 && f > 0 ? formatTam(m * f) : '—';
    }();
    InputDecoration deco(String l, IconData icon) => InputDecoration(
      labelText: l,
      labelStyle: TextStyle(color: c.textSub, fontSize: 13),
      filled: true,
      fillColor: c.inputFill,
      prefixIcon: Icon(icon, size: 17, color: c.textSub),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: widget.accent, width: 1.5),
      ),
    );
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 0,
      child: SizedBox(
        width: 480,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.accentLight,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      color: widget.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gider Kaydı Düzenle',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          'Değişiklikleri kaydetmek için "Güncelle"ye basın',
                          style: TextStyle(fontSize: 11, color: c.textSub),
                        ),
                      ],
                    ),
                  ),
                  _IBtn(
                    icon: Icons.close_rounded,
                    color: c.textMut,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(height: 1, color: c.border),
              const SizedBox(height: 14),
              InputDecorator(
                decoration: deco('Gider Türü *', Icons.receipt_long_rounded),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: secilenTur,
                    isDense: true,
                    isExpanded: true,
                    dropdownColor: c.card,
                    style: TextStyle(color: c.text, fontSize: 14),
                    items: kGiderTurleri
                        .map(
                          (e) => DropdownMenuItem(
                            value: e,
                            child: Text(e, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => secilenTur = v!),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: aciklamaCtrl,
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: deco(
                  'Açıklama (opsiyonel)',
                  Icons.description_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: sozlesmeTutariCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  CurrencyFormatter()
                ],
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: deco(
                  'Sözleşme Toplam Tutarı (Opsiyonel)',
                  Icons.assignment_rounded,
                ),
              ),
              const SizedBox(height: 10),
              const SizedBox(height: 10),
              TextField(
                controller: faturaNoCtrl,
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: deco('Fatura No (opsiyonel)', Icons.receipt_rounded),
              ),
              const SizedBox(height: 10),
              InputDecorator(
                decoration: deco('Kategori', Icons.category_rounded),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: kategori,
                    isDense: true,
                    dropdownColor: c.card,
                    style: TextStyle(color: c.text, fontSize: 14),
                    items: kGiderKategoriler
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => kategori = v!),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: miktarCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: false,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyFormatter(),
                      ],
                      style: TextStyle(color: c.text, fontSize: 14),
                      onChanged: (_) => setState(() {}),
                      decoration: deco(
                        'Miktar / Birim',
                        Icons.straighten_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: fiyatCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: false,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyFormatter(),
                      ],
                      style: TextStyle(color: c.text, fontSize: 14),
                      onChanged: (_) => setState(() {}),
                      decoration: deco(
                        'Birim Fiyat (₺)',
                        Icons.attach_money_rounded,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: widget.accentLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calculate_rounded,
                      size: 16,
                      color: widget.accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Toplam Tutar:',
                      style: TextStyle(fontSize: 13, color: widget.accent),
                    ),
                    const Spacer(),
                    Text(
                      toplamStr,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: widget.accent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: tarih,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2035),
                  );
                  if (p != null) setState(() => tarih = p);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.inputFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: c.textSub,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${tarih.day.toString().padLeft(2, '0')}.${tarih.month.toString().padLeft(2, '0')}.${tarih.year}',
                        style: TextStyle(color: c.text, fontSize: 14),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.edit_calendar_rounded,
                        size: 14,
                        color: c.textSub,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notlarCtrl,
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: deco('Notlar (opsiyonel)', Icons.notes_rounded),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        final m = parsePara(miktarCtrl.text);
                        final f = parsePara(fiyatCtrl.text);
                        final st = parsePara(sozlesmeTutariCtrl.text);
                        if (m <= 0 || f <= 0) {
                          showToast(
                            context,
                            'Geçerli miktar ve fiyat girin',
                            tip: ToastTip.hata,
                          );
                          return;
                        }
                        widget.onKaydet(
                          GiderKalem(
                            id: widget.kayit.id,
                            tur: secilenTur,
                            aciklama: aciklamaCtrl.text.trim(),
                            kategori: kategori,
                            miktar: m,
                            birimFiyat: f,
                            tarih: tarih,
                            notlar: notlarCtrl.text.trim(),
                            faturaNo: faturaNoCtrl.text.trim(),
                            sozlesmeTutari: st > 0 ? st.toDouble() : null,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Güncelle',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// GELİR TAKİP SEKMESİ
// ═══════════════════════════════════════════════════════
class _GelirTakipTab extends StatefulWidget {
  final Proje proje;
  final Color accent, accentLight;
  final VoidCallback onGuncelle;
  const _GelirTakipTab({
    required this.proje,
    required this.accent,
    required this.accentLight,
    required this.onGuncelle,
  });
  @override
  State<_GelirTakipTab> createState() => _GelirTakipTabState();
}

class _GelirTakipTabState extends State<_GelirTakipTab> {
  Proje get p => widget.proje;
  String _aramaMetni = '';

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;

    // Filtreleme mantığı
    final list = p.gelirler.where((g) {
      final q = _aramaMetni.toLowerCase();
      return g.tur.toLowerCase().contains(q) ||
             g.aciklama.toLowerCase().contains(q) ||
             g.kategori.toLowerCase().contains(q) ||
             g.notlar.toLowerCase().contains(q);
    }).toList();

    final toplam = list.fold(0.0, (s, k) => s + k.toplam);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      widget.accent,
                      widget.accent.withValues(alpha: 0.6),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DALLAS İNŞAAT - GELİR TAKİP',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    Text(
                      '${list.length} kalem · ${formatTam(toplam)}',
                      style: TextStyle(fontSize: 11, color: c.textSub),
                    ),
                  ],
                ),
              ),
              // Arama Kutusu
              Container(
                width: 200,
                height: 34,
                margin: const EdgeInsets.only(right: 12),
                child: TextField(
                  onChanged: (v) => setState(() => _aramaMetni = v),
                  style: TextStyle(fontSize: 12, color: c.text),
                  decoration: InputDecoration(
                    hintText: 'Gelir ara...',
                    hintStyle: TextStyle(fontSize: 11, color: c.textSub),
                    prefixIcon: Icon(Icons.search_rounded, size: 16, color: c.textSub),
                    filled: true,
                    fillColor: c.inputFill,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: widget.accent),
                    ),
                  ),
                ),
              ),
              _HBtn(
                label: '+ Gelir Ekle',
                icon: Icons.add_rounded,
                renk: widget.accent,
                onTap: () => _ekleDialog(context),
              ),
            ],
          ),
        ),
        Container(height: 1, color: c.border),
        Container(
          color: widget.accent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const SizedBox(
                width: 32,
                child: Text('#', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(
                width: 80,
                child: Text('Tarih', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const Expanded(
                flex: 3,
                child: Text('Tür / Açıklama', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(
                width: 90,
                child: Text('Kategori', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(
                width: 80,
                child: Text('Miktar/Birim', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700), textAlign: TextAlign.right),
              ),
              const SizedBox(
                width: 90,
                child: Text('Birim Fiyat (₺)', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700), textAlign: TextAlign.right),
              ),
              const SizedBox(
                width: 100,
                child: Text('Toplam (₺)', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700), textAlign: TextAlign.right),
              ),
              const Expanded(
                child: Text('Notlar', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 32),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? _EmptyTableState(
                  renk: widget.accent,
                  accentLight: widget.accentLight,
                  icon: Icons.account_balance_wallet_rounded,
                  mesaj: _aramaMetni.isEmpty ? 'Henüz gelir kaydı yok' : 'Aramanızla eşleşen sonuç bulunamadı',
                  onEkle: _aramaMetni.isEmpty ? () => _ekleDialog(context) : null,
                )
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (ctx, i) => Container(height: 1, color: c.border.withValues(alpha: 0.5)),
                  itemBuilder: (ctx, i) {
                    final k = list[i];
                    return _GelirSatiri(
                      projeAdi: p.ad,
                      kayit: k,
                      index: i,
                      proje: p,
                      onSil: () async {
                        final ok = await showConfirm(
                          ctx,
                          title: 'Kaydı Sil',
                          message: '"${k.aciklama.isNotEmpty ? k.aciklama : k.tur}" kalemini silmek istediğinize emin misiniz?',
                        );
                        if (ok && ctx.mounted) {
                          setState(() { p.gelirler.remove(k); });
                          widget.onGuncelle();
                          showToast(ctx, 'Kayıt silindi', tip: ToastTip.uyari);
                        }
                      },
                      onEdit: () => showAnimatedDialog(
                        context: ctx,
                        dialog: _GelirEditDialog(
                          kayit: k,
                          accent: widget.accent,
                          accentLight: widget.accentLight,
                          onKaydet: (updated) {
                            setState(() {
                              final idx = p.gelirler.indexOf(k);
                              if (idx != -1) p.gelirler[idx] = updated;
                            });
                            widget.onGuncelle();
                            Navigator.pop(ctx);
                            showToast(ctx, 'Kayıt güncellendi', tip: ToastTip.basari);
                            showSuccessAnimation(ctx, msg: 'Kayıt Güncellendi!');
                          },
                        ),
                      ),
                      onUpdate: widget.onGuncelle,
                    );
                  },
                ),
        ),
        if (list.isNotEmpty)
          Container(
            color: widget.accent.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Spacer(),
                Text('TOPLAM GELİR: ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: widget.accent)),
                Text(formatTam(toplam), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: widget.accent)),
                const SizedBox(width: 32),
              ],
            ),
          ),
      ],
    );
  }

  void _ekleDialog(BuildContext context) {
    showAnimatedDialog(
      context: context,
      dialog: _GelirEkleDialog(
        projeAdi: p.ad,
        accent: widget.accent,
        accentLight: widget.accentLight,
        onKaydet: (k) {
          setState(() {
            p.gelirler.add(k);
            p.aktiviteler.insert(0, Aktivite(tip: 'eklendi', tur: k.tur, projeAdi: p.ad, miktar: k.toplam, zaman: DateTime.now(), gelirMi: true));
          });
          widget.onGuncelle();
          Navigator.pop(context);
          showToast(context, 'Gelir kaydı eklendi', tip: ToastTip.basari);
          showSuccessAnimation(context, msg: 'Gelir Eklendi!');
        },
      ),
    );
  }
}

class _GelirSatiri extends StatefulWidget {
  final GelirKalem kayit;
  final int index;
  final String projeAdi;
  final Proje proje;
  final VoidCallback onSil;
  final VoidCallback onEdit;
  final VoidCallback onUpdate;
  const _GelirSatiri({
    required this.projeAdi,
    required this.kayit,
    required this.index,
    required this.proje,
    required this.onSil,
    required this.onEdit,
    required this.onUpdate,
  });
  @override
  State<_GelirSatiri> createState() => _GelirSatiriState();
}

class _GelirSatiriState extends State<_GelirSatiri> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final k = widget.kayit;
    final tarih = '${k.tarih.day.toString().padLeft(2,'0')}.${k.tarih.month.toString().padLeft(2,'0')}.${k.tarih.year}';
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _h ? c.hoverRow : widget.index % 2 == 0 ? Colors.transparent : c.inputFill.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(width: 32, child: Text('${widget.index}', style: TextStyle(fontSize: 12, color: c.textSub, fontWeight: FontWeight.w600))),
            SizedBox(width: 80, child: Text(tarih, style: TextStyle(fontSize: 12, color: c.textSub))),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    k.tur,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (k.aciklama.isNotEmpty)
                    Text(
                      k.aciklama,
                      style: TextStyle(fontSize: 10, color: c.textSub),
                      overflow: TextOverflow.ellipsis,
                    ),
                  // Hakediş Özeti
                  () {
                    if (k.aciklama.isEmpty) return const SizedBox.shrink();
                    final matching = widget.proje.gelirler
                        .where((g) => g.aciklama == k.aciklama);
                    double? contract;
                    double received = 0;
                    for (var g in matching) {
                      received += g.toplam;
                      if (g.sozlesmeTutari != null) contract = g.sozlesmeTutari;
                    }
                    if (contract == null) return const SizedBox.shrink();
                    final rem = contract - received;
                    return Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: rem <= 0
                            ? AppColors.green.withValues(alpha: 0.1)
                            : AppColors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Hakediş: ${formatTam(contract)} / Kalan: ${formatTam(rem)}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: rem <= 0 ? AppColors.green : AppColors.blue,
                        ),
                      ),
                    );
                  }(),
                ],
              ),
            ),
            SizedBox(width: 90, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: AppColors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)), child: Text(k.kategori, style: const TextStyle(fontSize: 11, color: AppColors.green, fontWeight: FontWeight.w600)))),
            SizedBox(width: 80, child: Text(formatSayi(k.miktar), style: TextStyle(fontSize: 12, color: c.text), textAlign: TextAlign.right)),
            SizedBox(width: 90, child: Text(formatTam(k.birimFiyat), style: TextStyle(fontSize: 12, color: c.text), textAlign: TextAlign.right)),
            SizedBox(width: 100, child: Text(formatTam(k.toplam), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.green), textAlign: TextAlign.right)),
            const SizedBox(width: 10),
            if (k.faturaNo != null && k.faturaNo!.isNotEmpty)
              Icon(Icons.receipt_long_rounded, size: 14, color: c.textSub),
            const SizedBox(width: 4),
            _IBtn(
              icon: Icons.picture_as_pdf_rounded,
              color: c.textMut,
              onTap: () {
                double h = 0, kl = 0;
                if (k.sozlesmeTutari != null) {
                  final r = widget.proje.gelirler
                      .where((x) => x.aciklama == k.aciklama)
                      .toList();
                  h = r.fold<double>(0.0, (s, x) => s + x.toplam);
                  kl = k.sozlesmeTutari! - h;
                }
                PdfService.generateAndPrintInvoice(
                  projectName: widget.projeAdi,
                  gelir: k,
                  hakedis: k.sozlesmeTutari != null ? h : null,
                  kalan: k.sozlesmeTutari != null ? kl : null,
                );
              },
            ),
            Expanded(child: Text(k.notlar, style: TextStyle(fontSize: 11, color: c.textMut), overflow: TextOverflow.ellipsis)),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _h ? 1 : 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.kayit.taksitler != null && widget.kayit.taksitler!.isNotEmpty)
                    SizedBox(width: 28, height: 28, child: IconButton(padding: EdgeInsets.zero, iconSize: 15, icon: Icon(Icons.payments_rounded, color: widget.kayit.taksitler!.every((t) => t.odendiMi) ? AppColors.green : AppColors.amber), onPressed: _showOdemeler, tooltip: 'Ödemeler')),
                  SizedBox(width: 28, height: 28, child: IconButton(padding: EdgeInsets.zero, iconSize: 15, icon: const Icon(Icons.edit_rounded, color: AppColors.blue), onPressed: widget.onEdit, tooltip: 'Düzenle')),
                  SizedBox(width: 28, height: 28, child: IconButton(padding: EdgeInsets.zero, iconSize: 15, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red), onPressed: widget.onSil, tooltip: 'Sil')),
                ],
              ),
            ),
            if (!_h) const SizedBox(width: 56),
          ],
        ),
      ),
    );
  }

  void _showOdemeler() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setS) {
            final taksitler = widget.kayit.taksitler ?? [];
            return AlertDialog(
              backgroundColor: ThemeProvider.of(context).colors.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text('${widget.kayit.tur} - Ödemeler'),
              content: SizedBox(
                width: 400,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: taksitler.length,
                  itemBuilder: (context, i) {
                    final t = taksitler[i];
                    return ListTile(
                      dense: true,
                      leading: Icon(t.id.startsWith('p_') ? Icons.handshake_rounded : Icons.calendar_month_rounded, color: t.odendiMi ? AppColors.green : AppColors.amber),
                      title: Text(t.id.startsWith('p_') ? 'Peşinat' : '${i}. Taksit', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text(DateFormat('dd.MM.yyyy').format(t.vadeTarihi), style: const TextStyle(fontSize: 11)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(formatTam(t.miktar), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(width: 8),
                          Switch(
                            value: t.odendiMi,
                            onChanged: (v) {
                              setS(() => t.odendiMi = v);
                              setState(() {});
                              widget.onUpdate();
                            },
                            activeColor: AppColors.green,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
              ],
            );
          },
        );
      },
    );
  }
}

class _GelirEkleDialog extends StatefulWidget {
  final String projeAdi;
  final Color accent, accentLight;
  final ValueChanged<GelirKalem> onKaydet;
  const _GelirEkleDialog({required this.projeAdi, required this.accent, required this.accentLight, required this.onKaydet});
  @override
  State<_GelirEkleDialog> createState() => _GelirEkleDialogState();
}

class _GelirEkleDialogState extends State<_GelirEkleDialog> {
  final aciklamaCtrl = TextEditingController(),
      miktarCtrl = TextEditingController(),
      fiyatCtrl = TextEditingController(),
      notlarCtrl = TextEditingController(),
      faturaNoCtrl = TextEditingController(),
      sozlesmeTutariCtrl = TextEditingController();
  String secilenTur = kGelirTurleri.first;
  String kategori = kGelirKategoriler.first;
  DateTime tarih = DateTime.now();
  DateTime? faturaTarihi;
  List<GelirTaksit> taksitler = [];
  double pesinat = 0;

  @override
  void dispose() {
    aciklamaCtrl.dispose();
    miktarCtrl.dispose();
    fiyatCtrl.dispose();
    notlarCtrl.dispose();
    faturaNoCtrl.dispose();
    sozlesmeTutariCtrl.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final toplamStr = () {
      final m = parsePara(miktarCtrl.text);
      final f = parsePara(fiyatCtrl.text);
      return m > 0 && f > 0 ? formatTam(m * f) : '—';
    }();
    return Dialog(
      backgroundColor: c.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), elevation: 0,
      child: SizedBox(
        width: 480,
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: widget.accentLight, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.account_balance_wallet_rounded, color: widget.accent, size: 20)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Gelir Kaydı Ekle', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)), Text(widget.projeAdi, style: TextStyle(fontSize: 11, color: c.textSub))])),
                  _IBtn(icon: Icons.close_rounded, color: c.textMut, onTap: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 18), Container(height: 1, color: c.border), const SizedBox(height: 16),
              InputDecorator(
                decoration: _deco('Gelir Türü *', Icons.account_balance_wallet_rounded, c, color: widget.accent),
                child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: secilenTur, isDense: true, isExpanded: true, dropdownColor: c.card, style: TextStyle(color: c.text, fontSize: 14), items: kGelirTurleri.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => secilenTur = v!))),
              ),
              const SizedBox(height: 10),
              _tf('Açıklama / Not (opsiyonel)', aciklamaCtrl, Icons.description_rounded, c, color: widget.accent),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _tf('Fatura No', faturaNoCtrl, Icons.receipt_rounded, c, color: widget.accent)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(context: context, initialDate: faturaTarihi ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030));
                        if (p != null) setState(() => faturaTarihi = p);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(color: c.inputFill, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.border)),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_month_rounded, size: 16, color: c.textSub),
                            const SizedBox(width: 10),
                            Text(
                              faturaTarihi == null ? 'Fatura Tarihi' : DateFormat('dd.MM.yyyy').format(faturaTarihi!),
                              style: TextStyle(color: faturaTarihi == null ? c.textSub : c.text, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InputDecorator(
                decoration: _deco('Kategori', Icons.category_rounded, c, color: widget.accent),
                child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: kategori, isDense: true, dropdownColor: c.card, style: TextStyle(color: c.text, fontSize: 14), items: kGelirKategoriler.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => kategori = v!))),
              ),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: _tfNum('Miktar / Birim', miktarCtrl, c, color: widget.accent)), const SizedBox(width: 12), Expanded(child: _tfNum('Birim Fiyat (₺)', fiyatCtrl, c, color: widget.accent))]),
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: widget.accentLight, borderRadius: BorderRadius.circular(10)), child: Row(children: [Icon(Icons.calculate_rounded, size: 16, color: widget.accent), const SizedBox(width: 8), Text('Toplam Tutar:', style: TextStyle(fontSize: 13, color: widget.accent)), const Spacer(), Text(toplamStr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: widget.accent))])),
              const SizedBox(height: 10),
              _tfNum('Sözleşme Toplam Tutarı (Opsiyonel)', sozlesmeTutariCtrl, c, color: widget.accent),
              if (secilenTur.contains('Satış')) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _showTaksitEkle,
                  icon: const Icon(Icons.add_task_rounded, size: 16),
                  label: Text(taksitler.isEmpty ? 'Taksit Planı Oluştur' : '${taksitler.length} Taksit Eklendi'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.accent,
                    side: BorderSide(color: widget.accent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(context: context, initialDate: tarih, firstDate: DateTime(2020), lastDate: DateTime(2030));
                  if (p != null) setState(() => tarih = p);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), decoration: BoxDecoration(color: c.inputFill, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.border)), child: Row(children: [Icon(Icons.calendar_today_rounded, size: 16, color: c.textSub), const SizedBox(width: 10), Text('${tarih.day.toString().padLeft(2, '0')}.${tarih.month.toString().padLeft(2, '0')}.${tarih.year}', style: TextStyle(color: c.text, fontSize: 14)), const Spacer(), Icon(Icons.edit_calendar_rounded, size: 14, color: c.textSub)])),
              ),
              const SizedBox(height: 10),
              _tf('Notlar (opsiyonel)', notlarCtrl, Icons.notes_rounded, c, color: widget.accent),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(side: BorderSide(color: c.border), padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: Text('Vazgeç', style: TextStyle(color: c.textSub)))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        final m = parsePara(miktarCtrl.text);
                        final f = parsePara(fiyatCtrl.text);
                        if (m <= 0 || f <= 0) { showToast(context, 'Geçerli miktar ve fiyat girin', tip: ToastTip.hata); return; }
                        widget.onKaydet(GelirKalem(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          tur: secilenTur,
                          aciklama: aciklamaCtrl.text.trim(),
                          kategori: kategori,
                          miktar: m,
                          birimFiyat: f,
                          tarih: tarih,
                          notlar: notlarCtrl.text.trim(),
                          faturaNo: faturaNoCtrl.text.trim(),
                          faturaTarih: faturaTarihi,
                          taksitler: taksitler,
                          pesinat: pesinat,
                          sozlesmeTutari: parsePara(sozlesmeTutariCtrl.text) > 0 ? parsePara(sozlesmeTutariCtrl.text) : null,
                        ));
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: widget.accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTaksitEkle() {
    final mVal = parsePara(miktarCtrl.text);
    final fVal = parsePara(fiyatCtrl.text);
    final total = mVal * fVal;
    if (total <= 0) {
      showToast(context, 'Önce miktar ve birim fiyat girin', tip: ToastTip.uyari);
      return;
    }
    final pesinatCtrl = TextEditingController(text: '0');
    final countCtrl = TextEditingController(text: '12');
    
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setS) {
            final pVal = parsePara(pesinatCtrl.text).toDouble();
            final cVal = int.tryParse(countCtrl.text) ?? 1;
            final limitCount = cVal < 1 ? 1 : (cVal > 120 ? 120 : cVal);
            final kalan = total - pVal;
            final taksitTutari = kalan > 0 ? (kalan / limitCount).toDouble() : 0.0;

            return AlertDialog(
              backgroundColor: ThemeProvider.of(context).colors.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text('Taksit Planı Oluştur'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: widget.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Toplam Tutar:', style: TextStyle(color: widget.accent, fontSize: 13)),
                          Text(formatTam(total), style: TextStyle(fontWeight: FontWeight.bold, color: widget.accent, fontSize: 16)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _tfNum('Peşinat (₺)', pesinatCtrl, ThemeProvider.of(context).colors, color: widget.accent, onChanged: (v) => setS(() {})),
                    const SizedBox(height: 12),
                    _tfNum('Taksit Sayısı (Ay)', countCtrl, ThemeProvider.of(context).colors, color: widget.accent, onChanged: (v) => setS(() {})),
                    const SizedBox(height: 20),
                    if (kalan > 0)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: widget.accentLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: widget.accent.withValues(alpha: 0.2))),
                        child: Column(
                          children: [
                            Text('Taksitlendirilecek Kalan:', style: TextStyle(fontSize: 12, color: widget.accent.withValues(alpha: 0.8))),
                            const SizedBox(height: 4),
                            Text(formatTam(kalan), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: widget.accent)),
                            const Divider(height: 20),
                            Text('${limitCount} Ay x ${formatTam(taksitTutari)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: widget.accent)),
                          ],
                        ),
                      )
                    else if (pVal >= total)
                      const Text('Tutarın tamamı peşin ödenecek.', style: TextStyle(color: AppColors.green, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Vazgeç', style: TextStyle(color: ThemeProvider.of(context).colors.textSub))),
                ElevatedButton(
                  onPressed: () {
                    final p = parsePara(pesinatCtrl.text).toDouble();
                    final c = int.tryParse(countCtrl.text) ?? 1;
                    if (c < 1 && p < total) {
                      showToast(context, 'Geçerli taksit sayısı girin', tip: ToastTip.uyari);
                      return;
                    }
                    
                    final k = total - p;
                    final pay = k > 0 ? (k / (c > 0 ? c : 1)).toDouble() : 0.0;
                    
                    final list = <GelirTaksit>[];
                    if (p > 0) {
                      list.add(GelirTaksit(
                        id: 'p_${DateTime.now().millisecondsSinceEpoch}',
                        miktar: p,
                        vadeTarihi: tarih,
                        odendiMi: true,
                      ));
                    }
                    
                    if (k > 0 && c > 0) {
                      for (int i = 0; i < c; i++) {
                        list.add(GelirTaksit(
                          id: 't_${DateTime.now().millisecondsSinceEpoch}_$i',
                          miktar: pay,
                          vadeTarihi: DateTime(tarih.year, tarih.month + i + 1, tarih.day),
                          odendiMi: false,
                        ));
                      }
                    }
                    
                    setState(() {
                      taksitler = list;
                      this.pesinat = p;
                    });
                    Navigator.pop(ctx);
                    showToast(context, 'Taksit planı hazırlandı', tip: ToastTip.basari);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: widget.accent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: const Text('Planı Uygula'),
                ),
              ],
            );
          },
        );
      },
    );
  }
  InputDecoration _deco(String l, IconData icon, AppColors c, {Color color = AppColors.primary}) => InputDecoration(labelText: l, labelStyle: TextStyle(color: c.textSub, fontSize: 14), filled: true, fillColor: c.inputFill, prefixIcon: Icon(icon, size: 20, color: c.textSub), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.border.withValues(alpha: 0.6))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.border.withValues(alpha: 0.6))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: 1.5)));
  Widget _tf(String l, TextEditingController ctrl, IconData icon, AppColors c, {Color color = AppColors.green}) => TextField(controller: ctrl, style: TextStyle(color: c.text, fontSize: 14), decoration: _deco(l, icon, c, color: color));
  Widget _tfNum(String l, TextEditingController ctrl, AppColors c, {Color color = AppColors.green, ValueChanged<String>? onChanged}) => TextField(
    controller: ctrl,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      CurrencyFormatter(),
    ],
    style: TextStyle(color: c.text, fontSize: 14),
    decoration: _deco(l, Icons.attach_money_rounded, c, color: color),
    onChanged: (v) {
      if (onChanged != null) onChanged(v);
      setState(() {});
    },
  );
}

class _GelirEditDialog extends StatefulWidget {
  final GelirKalem kayit;
  final Color accent, accentLight;
  final ValueChanged<GelirKalem> onKaydet;
  const _GelirEditDialog({required this.kayit, required this.accent, required this.accentLight, required this.onKaydet});
  @override
  State<_GelirEditDialog> createState() => _GelirEditDialogState();
}

class _GelirEditDialogState extends State<_GelirEditDialog> {
  late TextEditingController aciklamaCtrl, miktarCtrl, fiyatCtrl, notlarCtrl, sozlesmeTutariCtrl;
  late String secilenTur, kategori;
  late DateTime tarih;
  @override
  void initState() {
    super.initState();
    final k = widget.kayit;
    aciklamaCtrl = TextEditingController(text: k.aciklama);
    miktarCtrl = TextEditingController(text: formatSayi(k.miktar));
    fiyatCtrl = TextEditingController(text: formatSayi(k.birimFiyat));
    notlarCtrl = TextEditingController(text: k.notlar);
    sozlesmeTutariCtrl = TextEditingController(text: k.sozlesmeTutari != null ? formatSayi(k.sozlesmeTutari!) : '');
    secilenTur = k.tur;
    kategori = k.kategori;
    tarih = k.tarih;
  }
  @override
  void dispose() { aciklamaCtrl.dispose(); miktarCtrl.dispose(); fiyatCtrl.dispose(); notlarCtrl.dispose(); sozlesmeTutariCtrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final toplamStr = () {
      final m = parsePara(miktarCtrl.text);
      final f = parsePara(fiyatCtrl.text);
      return m > 0 && f > 0 ? formatTam(m * f) : '—';
    }();
    InputDecoration deco(String l, IconData icon) => InputDecoration(labelText: l, labelStyle: TextStyle(color: c.textSub, fontSize: 13), filled: true, fillColor: c.inputFill, prefixIcon: Icon(icon, size: 17, color: c.textSub), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: widget.accent, width: 1.5)));
    return Dialog(
      backgroundColor: c.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), elevation: 0,
      child: SizedBox(
        width: 480,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: widget.accentLight, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.edit_rounded, color: widget.accent, size: 20)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Gelir Kaydı Düzenle', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)), Text('Değişiklikleri kaydetmek için "Güncelle"ye basın', style: TextStyle(fontSize: 11, color: c.textSub))])),
                  _IBtn(icon: Icons.close_rounded, color: c.textMut, onTap: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 16), Container(height: 1, color: c.border), const SizedBox(height: 14),
              InputDecorator(
                decoration: deco('Gelir Türü *', Icons.account_balance_wallet_rounded),
                child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: secilenTur, isDense: true, isExpanded: true, dropdownColor: c.card, style: TextStyle(color: c.text, fontSize: 14), items: kGelirTurleri.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => secilenTur = v!))),
              ),
              const SizedBox(height: 10),
              TextField(controller: aciklamaCtrl, style: TextStyle(color: c.text, fontSize: 14), decoration: deco('Açıklama (opsiyonel)', Icons.description_rounded)),
              const SizedBox(height: 10),
              InputDecorator(
                decoration: deco('Kategori', Icons.category_rounded),
                child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: kategori, isDense: true, dropdownColor: c.card, style: TextStyle(color: c.text, fontSize: 14), items: kGelirKategoriler.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => kategori = v!))),
              ),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: TextField(controller: miktarCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: false), inputFormatters: [FilteringTextInputFormatter.digitsOnly, CurrencyFormatter()], style: TextStyle(color: c.text, fontSize: 14), onChanged: (_) => setState(() {}), decoration: deco('Miktar / Birim', Icons.straighten_rounded))), const SizedBox(width: 12), Expanded(child: TextField(controller: fiyatCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: false), inputFormatters: [FilteringTextInputFormatter.digitsOnly, CurrencyFormatter()], style: TextStyle(color: c.text, fontSize: 14), onChanged: (_) => setState(() {}), decoration: deco('Birim Fiyat (₺)', Icons.attach_money_rounded)))]),
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: widget.accentLight, borderRadius: BorderRadius.circular(10)), child: Row(children: [Icon(Icons.calculate_rounded, size: 16, color: widget.accent), const SizedBox(width: 8), Text('Toplam Tutar:', style: TextStyle(fontSize: 13, color: widget.accent)), const Spacer(), Text(toplamStr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: widget.accent))])),
              const SizedBox(height: 10),
              TextField(controller: sozlesmeTutariCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: false), inputFormatters: [FilteringTextInputFormatter.digitsOnly, CurrencyFormatter()], style: TextStyle(color: c.text, fontSize: 14), onChanged: (_) => setState(() {}), decoration: deco('Sözleşme Toplam Tutarı (Opsiyonel)', Icons.attach_money_rounded)),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(context: context, initialDate: tarih, firstDate: DateTime(2015), lastDate: DateTime(2035));
                  if (p != null) setState(() => tarih = p);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), decoration: BoxDecoration(color: c.inputFill, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.border)), child: Row(children: [Icon(Icons.calendar_today_rounded, size: 16, color: c.textSub), const SizedBox(width: 10), Text('${tarih.day.toString().padLeft(2, '0')}.${tarih.month.toString().padLeft(2, '0')}.${tarih.year}', style: TextStyle(color: c.text, fontSize: 14)), const Spacer(), Icon(Icons.edit_calendar_rounded, size: 14, color: c.textSub)])),
              ),
              const SizedBox(height: 10),
              TextField(controller: notlarCtrl, style: TextStyle(color: c.text, fontSize: 14), decoration: deco('Notlar (opsiyonel)', Icons.notes_rounded)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(side: BorderSide(color: c.border), padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: Text('Vazgeç', style: TextStyle(color: c.textSub)))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        final m = parsePara(miktarCtrl.text);
                        final f = parsePara(fiyatCtrl.text);
                        if (m <= 0 || f <= 0) { showToast(context, 'Geçerli miktar ve fiyat girin', tip: ToastTip.hata); return; }
                        widget.onKaydet(GelirKalem(
                            id: widget.kayit.id,
                            tur: secilenTur,
                            aciklama: aciklamaCtrl.text.trim(),
                            kategori: kategori,
                            miktar: m,
                            birimFiyat: f,
                            tarih: tarih,
                            notlar: notlarCtrl.text.trim(),
                            pesinat: widget.kayit.pesinat,
                            taksitler: widget.kayit.taksitler,
                            sozlesmeTutari: parsePara(sozlesmeTutariCtrl.text) > 0 ? parsePara(sozlesmeTutariCtrl.text) : null,
                          ));
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: widget.accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('Güncelle', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// İŞÇİ ÖDEMELERİ SEKMESİ
// ═══════════════════════════════════════════════════════
class _IsciOdemelerTab extends StatefulWidget {
  final Proje proje;
  final Color accent, accentLight;
  final VoidCallback onGuncelle;
  const _IsciOdemelerTab({
    required this.proje,
    required this.accent,
    required this.accentLight,
    required this.onGuncelle,
  });
  @override
  State<_IsciOdemelerTab> createState() => _IsciOdemelerTabState();
}

class _IsciOdemelerTabState extends State<_IsciOdemelerTab> {
  Proje get p => widget.proje;
  String _aramaMetni = '';

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;

    // Filtreleme mantığı
    final list = p.isciOdemeleri.where((i) {
      final q = _aramaMetni.toLowerCase();
      return i.adSoyad.toLowerCase().contains(q) ||
             i.gorevi.toLowerCase().contains(q) ||
             i.notlar.toLowerCase().contains(q);
    }).toList();

    final toplam = list.fold(0.0, (s, k) => s + k.toplam);
    final odenen = list.where((i) => i.odendiMi).fold(0.0, (s, k) => s + k.toplam);
    final bakiye = toplam - odenen;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.blue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.people_rounded,
                  color: AppColors.blue,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'İŞÇİ ÖDEME TAKİP FORMU',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    Text(
                      '${list.length} personel · Toplam ${formatTam(toplam)}',
                      style: TextStyle(fontSize: 11, color: c.textSub),
                    ),
                  ],
                ),
              ),
              // Arama Kutusu
              Container(
                width: 200,
                height: 34,
                margin: const EdgeInsets.only(right: 12),
                child: TextField(
                  onChanged: (v) => setState(() => _aramaMetni = v),
                  style: TextStyle(fontSize: 12, color: c.text),
                  decoration: InputDecoration(
                    hintText: 'Personel ara...',
                    hintStyle: TextStyle(fontSize: 11, color: c.textSub),
                    prefixIcon: Icon(Icons.search_rounded, size: 16, color: c.textSub),
                    filled: true,
                    fillColor: c.inputFill,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: c.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.blue),
                    ),
                  ),
                ),
              ),
              // Ödendi/ödenmedi özet
              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Ödenen: ${formatTam(odenen)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Bakiye: ${formatTam(bakiye)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.red,
                  ),
                ),
              ),
              _HBtn(
                label: '+ İşçi Ekle',
                icon: Icons.person_add_rounded,
                renk: AppColors.blue,
                onTap: () => _ekleDialog(context),
              ),
            ],
          ),
        ),
        Container(height: 1, color: c.border),
        // Tablo başlık
        Container(
          color: const Color(0xFF1E3A5F),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: const Row(
            children: [
              SizedBox(
                width: 90,
                child: Text(
                  'Kayıt Tarihi',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'İşçi Adı / Soyadı',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 90,
                child: Text(
                  'Görevi',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  'Ödeme Geçmişi (Tarih - Tutar)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 110,
                child: Text(
                  'Toplam Alınan (₺)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
              SizedBox(
                width: 80,
                child: Text(
                  'Ödendi mi?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(
                child: Text(
                  'Notlar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 32),
            ],
          ),
        ),
        Expanded(
          child: p.isciOdemeleri.isEmpty
              ? _EmptyTableState(
                  renk: AppColors.blue,
                  accentLight: c.purpleLight,
                  icon: Icons.people_rounded,
                  mesaj: 'Henüz işçi kaydı yok',
                  onEkle: () => _ekleDialog(context),
                )
              : ListView.separated(
                  itemCount: p.isciOdemeleri.length,
                  separatorBuilder: (ctx, i) => Container(
                    height: 1,
                    color: c.border.withValues(alpha: 0.5),
                  ),
                  itemBuilder: (ctx, i) {
                    final k = p.isciOdemeleri[i];
                    return _IsciSatiri(
                      kayit: k,
                      index: i,
                      onSil: () async {
                        final ok = await showConfirm(
                          ctx,
                          title: 'Kaydı Sil',
                          message:
                              '"${k.adSoyad}" kaydını silmek istediğinize emin misiniz?',
                        );
                        if (ok && ctx.mounted) {
                          setState(() {
                            p.isciOdemeleri.remove(k);
                          });
                          widget.onGuncelle();
                          showToast(ctx, 'Kayıt silindi', tip: ToastTip.uyari);
                        }
                      },
                      onOdemeToggle: () {
                        setState(() => k.odendiMi = !k.odendiMi);
                      },
                    );
                  },
                ),
        ),
        if (p.isciOdemeleri.isNotEmpty)
          Container(
            color: const Color(0xFF1E3A5F).withValues(alpha: 0.1),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Spacer(),
                Text(
                  'TOPLAM: ',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue,
                  ),
                ),
                Text(
                  formatTam(toplam),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(width: 32),
              ],
            ),
          ),
      ],
    );
  }

  void _ekleDialog(BuildContext context) {
    showAnimatedDialog(
      context: context,
      dialog: _IsciEkleDialog(
        projeAdi: p.ad,
        onKaydet: (k) {
          setState(() {
            p.isciOdemeleri.add(k);
            p.aktiviteler.insert(
              0,
              Aktivite(
                tip: 'eklendi',
                tur: k.adSoyad,
                projeAdi: p.ad,
                miktar: k.toplam,
                zaman: DateTime.now(),
                gelirMi: false,
              ),
            );
          });
          widget.onGuncelle();
          Navigator.pop(context);
          showToast(context, 'İşçi kaydı eklendi', tip: ToastTip.basari);
          showSuccessAnimation(context, msg: 'İşçi Kaydı Eklendi!');
        },
      ),
    );
  }
}

class _IsciSatiri extends StatefulWidget {
  final IsciOdeme kayit;
  final int index;
  final VoidCallback onSil, onOdemeToggle;
  const _IsciSatiri({
    required this.kayit,
    required this.index,
    required this.onSil,
    required this.onOdemeToggle,
  });
  @override
  State<_IsciSatiri> createState() => _IsciSatiriState();
}

class _IsciSatiriState extends State<_IsciSatiri> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final k = widget.kayit;
    final tarih =
        '${k.tarih.day.toString().padLeft(2, '0')}.${k.tarih.month.toString().padLeft(2, '0')}.${k.tarih.year}';
    return MouseRegion(
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _h
            ? c.hoverRow
            : widget.index % 2 == 0
            ? Colors.transparent
            : c.inputFill.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 90,
              child: Text(
                tarih,
                style: TextStyle(fontSize: 12, color: c.textSub),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                k.adSoyad,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
            ),
            SizedBox(
              width: 90,
              child: Text(
                k.gorevi,
                style: TextStyle(fontSize: 12, color: c.textSub),
              ),
            ),
            Expanded(
              flex: 3,
              child: () {
                if (k.odemeler.isEmpty) return Text('Ödeme alınmadı', style: TextStyle(fontSize: 11, color: c.textMut, fontStyle: FontStyle.italic));
                return Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: k.odemeler.map((o) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.blue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${DateFormat('dd.MM').format(o.vadeTarihi)}: ${formatPara(o.miktar)}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.blue),
                    ),
                  )).toList(),
                );
              }(),
            ),
            SizedBox(
              width: 110,
              child: Text(
                formatTam(k.toplam),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.blue,
                ),
                textAlign: TextAlign.right,
              ),
            ),
            SizedBox(
              width: 80,
              child: Center(
                child: GestureDetector(
                  onTap: widget.onOdemeToggle,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: k.odendiMi
                          ? AppColors.green.withValues(alpha: 0.1)
                          : AppColors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      k.odendiMi ? 'Evet' : 'Hayır',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: k.odendiMi ? AppColors.green : AppColors.red,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Text(
                k.notlar,
                style: TextStyle(fontSize: 11, color: c.textMut),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _h ? 1 : 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 15,
                      icon: const Icon(
                        Icons.edit_rounded,
                        color: AppColors.blue,
                      ),
                      onPressed: () {
                         // Show Edit dialog
                        _showIsciEditDialog(context, k);
                      },
                      tooltip: 'Düzenle',
                    ),
                  ),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 15,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.red,
                      ),
                      onPressed: widget.onSil,
                      tooltip: 'Sil',
                    ),
                  ),
                ],
              ),
            ),
            if (!_h) const SizedBox(width: 56),
          ],
        ),
      ),
    );
  }
}

class _IsciEkleDialog extends StatefulWidget {
  final String projeAdi;
  final ValueChanged<IsciOdeme> onKaydet;
  const _IsciEkleDialog({required this.projeAdi, required this.onKaydet});
  @override
  State<_IsciEkleDialog> createState() => _IsciEkleDialogState();
}

class _IsciEkleDialogState extends State<_IsciEkleDialog> {
  final adCtrl = TextEditingController(),
      gorevCtrl = TextEditingController(),
      miktarCtrl = TextEditingController(),
      notlarCtrl = TextEditingController();
  DateTime tarih = DateTime.now();

  @override
  void dispose() {
    adCtrl.dispose();
    gorevCtrl.dispose();
    miktarCtrl.dispose();
    notlarCtrl.dispose();
    super.dispose();
  }

  InputDecoration _deco(String l, IconData icon, AppColors c) =>
      InputDecoration(
        labelText: l,
        labelStyle: TextStyle(color: c.textSub, fontSize: 14),
        filled: true,
        fillColor: c.inputFill,
        prefixIcon: Icon(icon, size: 20, color: c.textSub),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border.withValues(alpha: 0.6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 0,
      child: SizedBox(
        width: 460,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                   Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.purpleLight,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.person_add_rounded,
                      color: AppColors.blue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'İşçi Ödeme Kaydı',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          widget.projeAdi,
                          style: TextStyle(fontSize: 11, color: c.textSub),
                        ),
                      ],
                    ),
                  ),
                  _IBtn(
                    icon: Icons.close_rounded,
                    color: c.textMut,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(height: 1, color: c.border),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: adCtrl,
                      style: TextStyle(color: c.text, fontSize: 14),
                      decoration: _deco(
                        'İşçi Adı Soyadı *',
                        Icons.person_rounded,
                        c,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: gorevCtrl,
                      style: TextStyle(color: c.text, fontSize: 14),
                      decoration: _deco('Görevi', Icons.work_rounded, c),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: miktarCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: false,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyFormatter(),
                      ],
                      style: TextStyle(color: c.text, fontSize: 14),
                      decoration: _deco(
                        'Alınan Ödeme (₺)',
                        Icons.payments_rounded,
                        c,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: tarih,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (p != null) setState(() => tarih = p);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16.5,
                        ),
                        decoration: BoxDecoration(
                          color: c.inputFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                              color: c.textSub,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${tarih.day.toString().padLeft(2, '0')}.${tarih.month.toString().padLeft(2, '0')}.${tarih.year}',
                              style: TextStyle(color: c.text, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notlarCtrl,
                style: TextStyle(color: c.text, fontSize: 14),
                decoration: _deco('Notlar (opsiyonel)', Icons.notes_rounded, c),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('Vazgeç', style: TextStyle(color: c.textSub)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _kaydet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Kaydet',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _kaydet() {
    if (adCtrl.text.trim().isEmpty) {
      showToast(context, 'Ad boş olamaz', tip: ToastTip.hata);
      return;
    }
    final miktar = parsePara(miktarCtrl.text);
    if (miktar <= 0) {
      showToast(context, 'Geçerli bir ödeme miktarı girin', tip: ToastTip.hata);
      return;
    }
    
    final odeme = GelirTaksit(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      miktar: miktar,
      vadeTarihi: tarih,
      odendiMi: true,
    );

    widget.onKaydet(
      IsciOdeme(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        adSoyad: adCtrl.text.trim(),
        gorevi: gorevCtrl.text.trim(),
        odemeler: [odeme],
        tarih: tarih,
        notlar: notlarCtrl.text.trim(),
      ),
    );
  }
}

void _showIsciEditDialog(BuildContext context, IsciOdeme kayit) {
  showAnimatedDialog(
    context: context,
    dialog: _IsciEditDialog(
      kayit: kayit,
      onKaydet: (yeni) {
        // Since it's a reference, it might already be updated but we force rebuild
        Navigator.pop(context);
        showToast(context, 'İşçi kaydı güncellendi');
      },
    ),
  );
}

class _IsciEditDialog extends StatefulWidget {
  final IsciOdeme kayit;
  final ValueChanged<IsciOdeme> onKaydet;
  const _IsciEditDialog({required this.kayit, required this.onKaydet});
  @override
  State<_IsciEditDialog> createState() => _IsciEditDialogState();
}

class _IsciEditDialogState extends State<_IsciEditDialog> {
  late TextEditingController adCtrl, gorevCtrl, notlarCtrl;
  final yeniMiktarCtrl = TextEditingController();
  DateTime yeniTarih = DateTime.now();

  @override
  void initState() {
    super.initState();
    adCtrl = TextEditingController(text: widget.kayit.adSoyad);
    gorevCtrl = TextEditingController(text: widget.kayit.gorevi);
    notlarCtrl = TextEditingController(text: widget.kayit.notlar);
  }

  @override
  void dispose() {
    adCtrl.dispose();
    gorevCtrl.dispose();
    notlarCtrl.dispose();
    yeniMiktarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final k = widget.kayit;
    
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: SizedBox(
        width: 500,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('İşçi Kaydını Düzenle', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: c.text)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _tf('Ad Soyad', adCtrl, Icons.person_rounded, c)),
                  const SizedBox(width: 10),
                  Expanded(child: _tf('Görevi', gorevCtrl, Icons.work_rounded, c)),
                ],
              ),
              const SizedBox(height: 10),
              _tf('Notlar', notlarCtrl, Icons.notes_rounded, c),
              const Divider(height: 32),
              Text('Ödeme Ekle', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.blue)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: yeniMiktarCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, CurrencyFormatter()],
                      decoration: _deco('Ödeme Tutarı', Icons.add_card_rounded, c),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(context: context, initialDate: yeniTarih, firstDate: DateTime(2020), lastDate: DateTime(2030));
                        if (p != null) setState(() => yeniTarih = p);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                        decoration: BoxDecoration(color: c.inputFill, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.border)),
                        child: Text(DateFormat('dd.MM.yyyy').format(yeniTarih), style: TextStyle(color: c.text)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () {
                       final m = parsePara(yeniMiktarCtrl.text);
                       if (m > 0) {
                         setState(() {
                           k.odemeler.add(GelirTaksit(
                             id: DateTime.now().millisecondsSinceEpoch.toString(),
                             miktar: m,
                             vadeTarihi: yeniTarih,
                             odendiMi: true,
                           ));
                           yeniMiktarCtrl.clear();
                         });
                       }
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue, foregroundColor: Colors.white),
                    child: const Text('Ekle'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Ödeme Geçmişi:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 150),
                decoration: BoxDecoration(color: c.inputFill, borderRadius: BorderRadius.circular(10)),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: k.odemeler.length,
                  itemBuilder: (ctx, i) {
                    final o = k.odemeler[i];
                    return ListTile(
                      dense: true,
                      title: Text(formatTam(o.miktar), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(DateFormat('dd.MM.yyyy').format(o.vadeTarihi)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.red),
                        onPressed: () => setState(() => k.odemeler.removeAt(i)),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () {
                      k.adSoyad = adCtrl.text.trim();
                      k.gorevi = gorevCtrl.text.trim();
                      k.notlar = notlarCtrl.text.trim();
                      widget.onKaydet(k);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue, foregroundColor: Colors.white),
                    child: const Text('Güncelle'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(String l, IconData icon, AppColors c) => InputDecoration(labelText: l, labelStyle: TextStyle(color: c.textSub, fontSize: 13), filled: true, fillColor: c.inputFill, prefixIcon: Icon(icon, size: 18, color: c.textSub), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)));
  Widget _tf(String l, TextEditingController ctrl, IconData icon, AppColors c) => TextField(controller: ctrl, style: TextStyle(color: c.text, fontSize: 14), decoration: _deco(l, icon, c));
}

// ═══════════════════════════════════════════════════════
// GENEL ÖZET SEKMESİ
// ═══════════════════════════════════════════════════════
class _GenelOzetTab extends StatelessWidget {
  final Proje proje;
  const _GenelOzetTab({required this.proje});
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    final p = proje;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık özet
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'GENEL ÖZET',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        p.ad,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Proje tarihleri
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.green.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BAŞLANGIÇ',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: c.textMut,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${p.baslangicTarihi.day}.${p.baslangicTarihi.month}.${p.baslangicTarihi.year}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (p.bitisTarihi != null
                                      ? AppColors.red
                                      : AppColors.blue)
                                  .withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BİTİŞ',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: c.textMut,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              p.bitisTarihi != null
                                  ? '${p.bitisTarihi!.day}.${p.bitisTarihi!.month}.${p.bitisTarihi!.year}'
                                  : 'Devam Ediyor',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.bitisTarihi != null
                                    ? AppColors.red
                                    : AppColors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _ozetSatir(
                  c,
                  'Toplam İnşaat Gideri',
                  p.toplamInsaatGider,
                  AppColors.primary,
                  bgRenk: AppColors.primary.withValues(alpha: 0.05),
                ),
                _ozetSatir(
                  c,
                  'Toplam İşçi Ödemesi',
                  p.toplamIsciOdeme,
                  AppColors.blue,
                  bgRenk: AppColors.blue.withValues(alpha: 0.05),
                ),
                _ozetSatir(
                  c,
                  'Ödenen İşçi Ücreti',
                  p.odenenIsci,
                  AppColors.green,
                  bgRenk: AppColors.green.withValues(alpha: 0.05),
                ),
                _ozetSatir(
                  c,
                  'Ödenecek İşçi Bakiye',
                  p.odenecekBakiye,
                  AppColors.red,
                  bgRenk: AppColors.red.withValues(alpha: 0.05),
                  bold: true,
                ),
                _ozetSatir(
                  c,
                  'Toplam Gelir',
                  p.toplamGelir,
                  AppColors.green,
                  bgRenk: AppColors.green.withValues(alpha: 0.05),
                  bold: true,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF065F46),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'GENEL TOPLAM GİDER',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '(İnşaat + İşçi)',
                        style: TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                      const Spacer(),
                      Text(
                        formatTam(p.toplamGider),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.karZarar >= 0 ? AppColors.primary : AppColors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'NET KAR / ZARAR',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatTam(p.karZarar),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Aylık dağılım grafiği
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aylık Dağılım',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Son 6 ay',
                  style: TextStyle(fontSize: 11, color: c.textSub),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 160,
                  child: CustomPaint(
                    painter: _OzetBarChart(data: getAylikData(p), dark: c.dark),
                    size: const Size(double.infinity, 160),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Kategori dağılımı
          if (p.giderler.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kategori Dağılımı',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ..._kategoriDagilim(p, c),
                ],
              ),
            ),
          if (p.gelirler.isNotEmpty)
            const SizedBox(height: 20),
          if (p.gelirler.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gelir Kategori Dağılımı',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._gelirKategoriDagilim(p, c),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _ozetSatir(
    AppColors c,
    String label,
    double deger,
    Color renk, {
    Color? bgRenk,
    bool bold = false,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: bgRenk ?? Colors.transparent,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: bold ? renk : c.textSub,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        const Spacer(),
        Text(
          formatTam(deger),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: renk,
          ),
        ),
      ],
    ),
  );
  List<Widget> _kategoriDagilim(Proje p, AppColors c) {
    final map = <String, double>{};
    for (final k in p.giderler) {
      map[k.kategori] = (map[k.kategori] ?? 0) + k.toplam;
    }
    final total = p.toplamInsaatGider;
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) {
      final oran = total > 0 ? e.value / total : 0.0;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  e.key,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                Text(
                  formatTam(e.value),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: c.border.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: oran.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.6)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> _gelirKategoriDagilim(Proje p, AppColors c) {
    final map = <String, double>{};
    for (final k in p.gelirler) {
      map[k.kategori] = (map[k.kategori] ?? 0) + k.toplam;
    }
    final total = p.toplamGelir;
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) {
      final oran = total > 0 ? e.value / total : 0.0;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  e.key,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                Text(
                  formatTam(e.value),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: c.border.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: oran.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.green,
                          AppColors.green.withValues(alpha: 0.6)
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}

class _OzetBarChart extends CustomPainter {
  final List<AyData> data;
  final bool dark;
  _OzetBarChart({required this.data, required this.dark});
  @override
  void paint(Canvas canvas, Size size) {
    const lp = 64.0, rp = 8.0, tp = 6.0, bp = 26.0;
    final cw = size.width - lp - rp;
    final ch = size.height - tp - bp;
    double maxV = data.fold(
      0.0,
      (m, d) => math.max(m, math.max(d.gider, d.isci)),
    );
    if (maxV == 0) {
      return;
    }
    final gridC = dark ? const Color(0xFF2A3447) : const Color(0xFFEEF0F4);
    final labelC = dark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF);
    for (int j = 0; j <= 4; j++) {
      final y = tp + ch * (1 - j / 4);
      canvas.drawLine(
        Offset(lp, y),
        Offset(lp + cw, y),
        Paint()
          ..color = gridC
          ..strokeWidth = 1,
      );
      _l(
        canvas,
        formatPara(maxV * j / 4),
        Offset(0, y - 7),
        labelC,
        lp - 4,
        TextAlign.right,
      );
    }
    final bgW = cw / data.length;
    const gp = 7.0, gap = 2.0;
    final bw = (bgW - gp * 2 - gap) / 2;
    for (int i = 0; i < data.length; i++) {
      final d = data[i];
      final gx = lp + i * bgW + gp;
      final gh = (d.gider / maxV) * ch;
      if (gh > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(gx, tp + ch - gh, bw, gh),
            const Radius.circular(3),
          ),
          Paint()..color = AppColors.primary,
        );
      }
      final ih = (d.isci / maxV) * ch;
      if (ih > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(gx + bw + gap, tp + ch - ih, bw, ih),
            const Radius.circular(3),
          ),
          Paint()..color = AppColors.blue.withValues(alpha: 0.8),
        );
      }
      _l(
        canvas,
        d.label,
        Offset(lp + i * bgW, tp + ch + 8),
        labelC,
        bgW,
        TextAlign.center,
      );
    }
  }

  void _l(
    Canvas canvas,
    String text,
    Offset pos,
    Color color,
    double maxW,
    TextAlign align,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 10),
      ),
      textDirection: ui.TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: maxW);
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(_OzetBarChart old) => old.data.length != data.length;
}

// ═══════════════════════════════════════════════════════
// ORTAK WİDGETLER
// ═══════════════════════════════════════════════════════
class _EmptyTableState extends StatefulWidget {
  final Color renk, accentLight;
  final IconData icon;
  final String mesaj;
  final VoidCallback? onEkle;
  const _EmptyTableState({
    required this.renk,
    required this.accentLight,
    required this.icon,
    required this.mesaj,
    this.onEkle,
  });
  @override
  State<_EmptyTableState> createState() => _EmptyTableStateState();
}

class _EmptyTableStateState extends State<_EmptyTableState>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _a = Tween<double>(
      begin: 0.35,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));
    _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return FadeTransition(
      opacity: _a,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: widget.accentLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.icon,
              size: 28,
              color: widget.renk.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.mesaj,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: c.textSub,
            ),
          ),
          const SizedBox(height: 16),
          if (widget.onEkle != null)
            GestureDetector(
              onTap: widget.onEkle,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: widget.renk.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: widget.renk.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '+ İlk Kaydı Ekle',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: widget.renk,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Kart extends StatelessWidget {
  final String baslik;
  final IconData icon;
  final Color iconRenk;
  final Widget child;
  final Widget? headerExtra;
  final String? badge;
  final Color? badgeRenk;
  const _Kart({
    required this.baslik,
    required this.icon,
    required this.iconRenk,
    required this.child,
    this.headerExtra,
    this.badge,
    this.badgeRenk,
  });
  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconRenk.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconRenk, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    baslik,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                ),
                ?(badge != null
                    ? Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeRenk!.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: badgeRenk,
                          ),
                        ),
                      )
                    : null),
                ?headerExtra,
              ],
            ),
          ),
          Container(height: 1, color: c.border.withValues(alpha: 0.6)),
          child,
        ],
      ),
    );
  }
}

class _CountUp extends StatefulWidget {
  final double value;
  final TextStyle style;
  final String Function(double) formatter;
  const _CountUp({
    required this.value,
    required this.style,
    required this.formatter,
  });
  @override
  State<_CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<_CountUp>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;
  double _prev = 0;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _a = Tween(
      begin: 0.0,
      end: widget.value,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));
    _c.forward();
  }

  @override
  void didUpdateWidget(_CountUp old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _prev = old.value;
      _a = Tween(
        begin: _prev,
        end: widget.value,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (context, _) =>
        Text(widget.formatter(_a.value), style: widget.style),
  );
}

// ═══════════════════════════════════════════════════════
// NEXT-GEN WİDGETLAR
// ═══════════════════════════════════════════════════════

class _NextGenBackground extends StatefulWidget {
  final Widget child;
  const _NextGenBackground({required this.child});

  @override
  State<_NextGenBackground> createState() => _NextGenBackgroundState();
}

class _NextGenBackgroundState extends State<_NextGenBackground> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            color: c.bg,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                c.bg,
                c.dark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                c.bg,
              ],
              stops: [
                0.0,
                0.3 + (math.sin(_ctrl.value * math.pi * 2) * 0.1),
                1.0,
              ],
            ),
          ),
          child: Stack(
            children: [
              // Floating light blobs for Elite feel
              Positioned(
                top: -150 + (math.cos(_ctrl.value * math.pi * 2) * 80),
                right: -150 + (math.sin(_ctrl.value * math.pi * 2) * 80),
                child: Container(
                  width: 500,
                  height: 500,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: c.dark ? 0.04 : 0.08),
                  ),
                ),
              ),
              Positioned(
                bottom: -200 + (math.sin(_ctrl.value * math.pi * 2) * 100),
                left: -200 + (math.cos(_ctrl.value * math.pi * 2) * 100),
                child: Container(
                  width: 600,
                  height: 600,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.blue.withValues(alpha: c.dark ? 0.03 : 0.06),
                  ),
                ),
              ),
              widget.child,
            ],
          ),
        );
      },
    );
  }
}

class _Shimmer extends StatefulWidget {
  final double width, height, radius;
  const _Shimmer({this.width = double.infinity, this.height = 20, this.radius = 8});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ThemeProvider.of(context).colors;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                c.border.withValues(alpha: 0.1),
                c.border.withValues(alpha: 0.3),
                c.border.withValues(alpha: 0.1),
              ],
              stops: [
                (_c.value * 1.4) - 0.2,
                _c.value * 1.4,
                (_c.value * 1.4) + 0.2,
              ],
            ),
          ),
        );
      },
    );
  }
}

void showSuccessAnimation(BuildContext context, {required String msg}) {
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _SuccessDialog(msg: msg),
  );
}

class _SuccessDialog extends StatefulWidget {
  final String msg;
  const _SuccessDialog({required this.msg});

  @override
  State<_SuccessDialog> createState() => _SuccessDialogState();
}

class _SuccessDialogState extends State<_SuccessDialog> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _s, _o;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _s = Tween<double>(begin: 0.5, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.elasticOut));
    _o = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _c, curve: const Interval(0, 0.5, curve: Curves.easeIn)));
    _c.forward();
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ScaleTransition(
        scale: _s,
        child: FadeTransition(
          opacity: _o,
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: ThemeProvider.of(context).colors.card,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: AppColors.green.withValues(alpha: 0.3),
                  blurRadius: 40,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 48),
                ),
                const SizedBox(height: 24),
                Text(
                  widget.msg,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: ThemeProvider.of(context).colors.text,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

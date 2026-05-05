import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'package:intl/intl.dart';
import 'pdf_service.dart';

// ═══════════════════════════════════════════════════════
// LOCAL STORAGE SERVİSİ
// ═══════════════════════════════════════════════════════
class LocalStorage {
  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // --- SaaS LIFECYCLE ---
  static bool get isOnboarded => _prefs?.getBool('isOnboarded') ?? false;
  static Future<void> setOnboarded(bool v) async => await _prefs?.setBool('isOnboarded', v);

  static DateTime? get trialStartDate {
    final str = _prefs?.getString('trialStartDate');
    return str != null ? DateTime.parse(str) : null;
  }
  static Future<void> startTrial() async {
    if(trialStartDate == null) {
      // Set to 4 days ago to simulate an expired trial quickly if needed, or simply set to now.
      await _prefs?.setString('trialStartDate', DateTime.now().toIso8601String());
    }
  }

  static bool get hasSubscription => _prefs?.getBool('hasSubscription') ?? false;
  static Future<void> setSubscription(bool v) async => await _prefs?.setBool('hasSubscription', v);

  static bool get isSubscriptionCancelled => _prefs?.getBool('isSubCancelled') ?? false;
  static Future<void> setSubscriptionCancelled(bool v) async => await _prefs?.setBool('isSubCancelled', v);

  static Future<void> clearAccount() async {
    await _prefs?.remove('isOnboarded');
    await _prefs?.remove('trialStartDate');
    await _prefs?.remove('hasSubscription');
    await _prefs?.remove('isSubCancelled');
  }
  // --- END SaaS LIFECYCLE ---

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
  String? belgeGorseli;
  String? odemeYontemi;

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
    this.belgeGorseli,
    this.odemeYontemi,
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
    'belgeGorseli': belgeGorseli,
    'odemeYontemi': odemeYontemi,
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
    belgeGorseli: j['belgeGorseli'] as String?,
    odemeYontemi: j['odemeYontemi'] as String?,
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
  String? belgeGorseli;
  String? odemeYontemi;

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
    this.belgeGorseli,
    this.odemeYontemi,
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
    'belgeGorseli': belgeGorseli,
    'odemeYontemi': odemeYontemi,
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
    belgeGorseli: j['belgeGorseli'] as String?,
    odemeYontemi: j['odemeYontemi'] as String?,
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

class Isci {
  final String id;
  String adSoyad;
  String gorev;
  double aylikMaas;
  double gunlukYevmiye;
  DateTime iseGirisTarihi;
  
  Isci({required this.id, required this.adSoyad, required this.gorev, required this.aylikMaas, required this.iseGirisTarihi, double? gunlukYevmiye})
    : gunlukYevmiye = gunlukYevmiye ?? (aylikMaas / 26);
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'adSoyad': adSoyad,
    'gorev': gorev,
    'aylikMaas': aylikMaas,
    'gunlukYevmiye': gunlukYevmiye,
    'iseGirisTarihi': iseGirisTarihi.millisecondsSinceEpoch,
  };
  
  factory Isci.fromJson(Map<String, dynamic> j) => Isci(
    id: j['id'] as String,
    adSoyad: j['adSoyad'] as String,
    gorev: j['gorev'] as String,
    aylikMaas: (j['aylikMaas'] as num).toDouble(),
    gunlukYevmiye: (j['gunlukYevmiye'] as num?)?.toDouble(),
    iseGirisTarihi: DateTime.fromMillisecondsSinceEpoch(j['iseGirisTarihi'] as int),
  );
}

// Puantaj: Günlük devamsızlık kaydı
enum PuantajDurum { tamGun, yarimGun, gelmedi }

class PuantajKaydi {
  final String id;
  final String isciId;
  final DateTime tarih;
  PuantajDurum durum;
  String notlar;

  PuantajKaydi({
    required this.id,
    required this.isciId,
    required this.tarih,
    this.durum = PuantajDurum.tamGun,
    this.notlar = '',
  });

  double get kazanilan {
    switch (durum) {
      case PuantajDurum.tamGun: return 1.0;
      case PuantajDurum.yarimGun: return 0.5;
      case PuantajDurum.gelmedi: return 0.0;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'isciId': isciId, 'notlar': notlar,
    'tarih': tarih.millisecondsSinceEpoch,
    'durum': durum.index,
  };
  factory PuantajKaydi.fromJson(Map<String, dynamic> j) => PuantajKaydi(
    id: j['id'] as String, isciId: j['isciId'] as String,
    notlar: (j['notlar'] as String?) ?? '',
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    durum: PuantajDurum.values[j['durum'] as int],
  );
}

// Malzeme Talebi
enum TalepDurum { bekliyor, onaylandi, reddedildi }

class MalzemeTalebi {
  final String id;
  String malzemeAdi;
  String birim;
  double miktar;
  double tahminiMaliyet;
  String aciklama;
  TalepDurum durum;
  final DateTime olusturma;

  MalzemeTalebi({
    required this.id,
    required this.malzemeAdi,
    required this.birim,
    required this.miktar,
    required this.tahminiMaliyet,
    this.aciklama = '',
    this.durum = TalepDurum.bekliyor,
    required this.olusturma,
  });

  double get toplamMaliyet => miktar * tahminiMaliyet;

  Map<String, dynamic> toJson() => {
    'id': id, 'malzemeAdi': malzemeAdi, 'birim': birim, 'miktar': miktar,
    'tahminiMaliyet': tahminiMaliyet, 'aciklama': aciklama,
    'durum': durum.index, 'olusturma': olusturma.millisecondsSinceEpoch,
  };
  factory MalzemeTalebi.fromJson(Map<String, dynamic> j) => MalzemeTalebi(
    id: j['id'] as String,
    malzemeAdi: j['malzemeAdi'] as String,
    birim: j['birim'] as String,
    miktar: (j['miktar'] as num).toDouble(),
    tahminiMaliyet: (j['tahminiMaliyet'] as num).toDouble(),
    aciklama: (j['aciklama'] as String?) ?? '',
    durum: TalepDurum.values[j['durum'] as int],
    olusturma: DateTime.fromMillisecondsSinceEpoch(j['olusturma'] as int),
  );
}

// Hakediş Fişi (Taşeron için)
class HakedisKalem {
  final String id;
  String aciklama;
  double tutar;
  bool kesintimi; // true=kesinti, false=hakediş kalemi

  HakedisKalem({required this.id, required this.aciklama, required this.tutar, this.kesintimi = false});

  Map<String, dynamic> toJson() => {'id': id, 'aciklama': aciklama, 'tutar': tutar, 'kesintimi': kesintimi};
  factory HakedisKalem.fromJson(Map<String, dynamic> j) =>
    HakedisKalem(id: j['id'] as String, aciklama: j['aciklama'] as String, tutar: (j['tutar'] as num).toDouble(), kesintimi: (j['kesintimi'] as bool?) ?? false);
}

class HakedisOdeme {
  final String id;
  final DateTime tarih;
  final String taseronId;
  String donem;
  double ilerlemePct; // % tamamlanma
  double teminatKesintisi; // %5
  double avansMahsubu;
  List<HakedisKalem> kalemler;
  String notlar;

  HakedisOdeme({
    required this.id,
    required this.tarih,
    required this.taseronId,
    required this.donem,
    required this.ilerlemePct,
    this.teminatKesintisi = 0.05,
    this.avansMahsubu = 0,
    List<HakedisKalem>? kalemler,
    this.notlar = '',
  }) : kalemler = kalemler ?? [];

  double get brut => kalemler.where((k) => !k.kesintimi).fold(0, (s, k) => s + k.tutar);
  double get toplamKesinti => kalemler.where((k) => k.kesintimi).fold(0.0, (s, k) => s + k.tutar) + (brut * teminatKesintisi) + avansMahsubu;
  double get net => brut - toplamKesinti;

  Map<String, dynamic> toJson() => {
    'id': id, 'tarih': tarih.millisecondsSinceEpoch, 'taseronId': taseronId,
    'donem': donem, 'ilerlemePct': ilerlemePct, 'teminatKesintisi': teminatKesintisi,
    'avansMahsubu': avansMahsubu, 'notlar': notlar,
    'kalemler': kalemler.map((k) => k.toJson()).toList(),
  };
  factory HakedisOdeme.fromJson(Map<String, dynamic> j) => HakedisOdeme(
    id: j['id'] as String,
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    taseronId: j['taseronId'] as String,
    donem: j['donem'] as String,
    ilerlemePct: (j['ilerlemePct'] as num).toDouble(),
    teminatKesintisi: (j['teminatKesintisi'] as num).toDouble(),
    avansMahsubu: (j['avansMahsubu'] as num).toDouble(),
    notlar: (j['notlar'] as String?) ?? '',
    kalemler: (j['kalemler'] as List<dynamic>?)?.map((k) => HakedisKalem.fromJson(k as Map<String, dynamic>)).toList() ?? [],
  );
}

// Günlük Şantiye Raporu
class GunlukRapor {
  final String id;
  final DateTime tarih;
  String havalaDurumu;
  int ustaSayisi, kepceSayisi, vincSayisi;
  String ilerlemeNotu;
  String engelNotlar;
  List<String> fotograflar;

  GunlukRapor({
    required this.id,
    required this.tarih,
    this.havalaDurumu = 'Acik',
    this.ustaSayisi = 0, this.kepceSayisi = 0, this.vincSayisi = 0,
    this.ilerlemeNotu = '',
    this.engelNotlar = '',
    List<String>? fotograflar,
  }) : fotograflar = fotograflar ?? [];

  Map<String, dynamic> toJson() => {
    'id': id, 'tarih': tarih.millisecondsSinceEpoch,
    'havalaDurumu': havalaDurumu, 'ustaSayisi': ustaSayisi,
    'kepceSayisi': kepceSayisi, 'vincSayisi': vincSayisi,
    'ilerlemeNotu': ilerlemeNotu, 'engelNotlar': engelNotlar,
    'fotograflar': fotograflar,
  };
  factory GunlukRapor.fromJson(Map<String, dynamic> j) => GunlukRapor(
    id: j['id'] as String,
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    havalaDurumu: (j['havalaDurumu'] as String?) ?? 'Acik',
    ustaSayisi: (j['ustaSayisi'] as int?) ?? 0,
    kepceSayisi: (j['kepceSayisi'] as int?) ?? 0,
    vincSayisi: (j['vincSayisi'] as int?) ?? 0,
    ilerlemeNotu: (j['ilerlemeNotu'] as String?) ?? '',
    engelNotlar: (j['engelNotlar'] as String?) ?? '',
    fotograflar: (j['fotograflar'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
  );
}

// Cari Hesaplar (Tedarikçi)
class CariHareket {
  final String id;
  final DateTime tarih;
  String aciklama;
  double tutar;
  bool borcMu; // true=borç, false=ödeme

  CariHareket({required this.id, required this.tarih, required this.aciklama, required this.tutar, this.borcMu = true});

  Map<String, dynamic> toJson() => {
    'id': id, 'tarih': tarih.millisecondsSinceEpoch,
    'aciklama': aciklama, 'tutar': tutar, 'borcMu': borcMu,
  };
  factory CariHareket.fromJson(Map<String, dynamic> j) => CariHareket(
    id: j['id'] as String,
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    aciklama: j['aciklama'] as String,
    tutar: (j['tutar'] as num).toDouble(),
    borcMu: (j['borcMu'] as bool?) ?? true,
  );
}

class CariHesap {
  final String id;
  String firmaAdi;
  String telefon;
  String kategori; // 'Beton', 'Demir', 'Nakliye' vb
  List<CariHareket> hareketler;

  CariHesap({required this.id, required this.firmaAdi, this.telefon = '', this.kategori = 'Genel', List<CariHareket>? hareketler})
    : hareketler = hareketler ?? [];

  double get toplamBorc => hareketler.where((h) => h.borcMu).fold(0, (s, h) => s + h.tutar);
  double get toplamOdeme => hareketler.where((h) => !h.borcMu).fold(0, (s, h) => s + h.tutar);
  double get bakiye => toplamBorc - toplamOdeme;

  Map<String, dynamic> toJson() => {
    'id': id, 'firmaAdi': firmaAdi, 'telefon': telefon, 'kategori': kategori,
    'hareketler': hareketler.map((h) => h.toJson()).toList(),
  };
  factory CariHesap.fromJson(Map<String, dynamic> j) => CariHesap(
    id: j['id'] as String, firmaAdi: j['firmaAdi'] as String,
    telefon: (j['telefon'] as String?) ?? '',
    kategori: (j['kategori'] as String?) ?? 'Genel',
    hareketler: (j['hareketler'] as List<dynamic>?)?.map((h) => CariHareket.fromJson(h as Map<String, dynamic>)).toList() ?? [],
  );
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

class Taseron {
  final String id;
  String firmaAdi;
  String isHacmi;
  double sozlesmeTutari;
  double odenenTutar;
  List<HakedisOdeme> hakedisler;
  
  Taseron({required this.id, required this.firmaAdi, required this.isHacmi, required this.sozlesmeTutari, this.odenenTutar = 0, List<HakedisOdeme>? hakedisler})
    : hakedisler = hakedisler ?? [];

  double get toplamHakedis => hakedisler.fold(0, (s, h) => s + h.net);
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'firmaAdi': firmaAdi,
    'isHacmi': isHacmi,
    'sozlesmeTutari': sozlesmeTutari,
    'odenenTutar': odenenTutar,
    'hakedisler': hakedisler.map((h) => h.toJson()).toList(),
  };
  factory Taseron.fromJson(Map<String, dynamic> j) => Taseron(
    id: j['id'] as String,
    firmaAdi: j['firmaAdi'] as String,
    isHacmi: j['isHacmi'] as String,
    sozlesmeTutari: (j['sozlesmeTutari'] as num).toDouble(),
    odenenTutar: (j['odenenTutar'] as num).toDouble(),
    hakedisler: (j['hakedisler'] as List<dynamic>?)?.map((h) => HakedisOdeme.fromJson(h as Map<String, dynamic>)).toList() ?? [],
  );
}

class Asama {
  final String id;
  final String ad;
  final DateTime tarih;
  bool isCompleted;
  
  Asama({required this.id, required this.ad, required this.tarih, this.isCompleted = false});
  Map<String, dynamic> toJson() => {
    'id': id,
    'ad': ad,
    'tarih': tarih.millisecondsSinceEpoch,
    'isCompleted': isCompleted,
  };
  factory Asama.fromJson(Map<String, dynamic> j) => Asama(
    id: j['id'] as String,
    ad: j['ad'] as String,
    tarih: DateTime.fromMillisecondsSinceEpoch(j['tarih'] as int),
    isCompleted: j['isCompleted'] as bool,
  );
}

class Proje {
  String ad;
  final int colorIndex;
  String durum;
  String lokasyon;
  double plananButce;
  String musteriAdi;
  String musteriTel;
  String musteriEmail;
  String notlar;
  final DateTime baslangicTarihi;
  DateTime? bitisTarihi;
  List<GiderKalem> giderler;
  List<GelirKalem> gelirler;
  List<Isci> isciler;
  List<Taseron> taseronlar;
  List<Asama> asamalar;
  List<IsciOdeme> isciOdemeleri;
  List<Aktivite> aktiviteler;
  List<PuantajKaydi> puantajlar;
  List<MalzemeTalebi> malzemeTalepleri;
  List<GunlukRapor> gunlukRaporlar;

  Proje({
    required this.ad,
    required this.colorIndex,
    String? durum,
    this.lokasyon = '',
    this.plananButce = 0,
    this.musteriAdi = '',
    this.musteriTel = '',
    this.musteriEmail = '',
    this.notlar = '',
    DateTime? baslangicTarihi,
    this.bitisTarihi,
    List<GiderKalem>? giderler,
    List<GelirKalem>? gelirler,
    List<Isci>? isciler,
    List<Taseron>? taseronlar,
    List<Asama>? asamalar,
    List<IsciOdeme>? isciOdemeleri,
    List<Aktivite>? aktiviteler,
    List<PuantajKaydi>? puantajlar,
    List<MalzemeTalebi>? malzemeTalepleri,
    List<GunlukRapor>? gunlukRaporlar,
  }) : durum = durum ?? _dd(colorIndex),
       baslangicTarihi = baslangicTarihi ?? DateTime(2024, 1 + colorIndex % 11, (colorIndex * 3 % 28) + 1),
       giderler = giderler ?? [],
       gelirler = gelirler ?? [],
       isciler = isciler ?? [],
       taseronlar = taseronlar ?? [],
       asamalar = asamalar ?? [
         Asama(id: '1', ad: 'Ön Hazırlık & İskele', tarih: DateTime.now(), isCompleted: true),
         Asama(id: '2', ad: 'Temel ve Betonarme', tarih: DateTime.now().add(const Duration(days: 30))),
         Asama(id: '3', ad: 'Kaba İnşaat', tarih: DateTime.now().add(const Duration(days: 60))),
         Asama(id: '4', ad: 'İnce İşçilik', tarih: DateTime.now().add(const Duration(days: 90))),
         Asama(id: '5', ad: 'Çatı & Kaplama', tarih: DateTime.now().add(const Duration(days: 120))),
         Asama(id: '6', ad: 'Teslim', tarih: DateTime.now().add(const Duration(days: 150))),
       ],
       isciOdemeleri = isciOdemeleri ?? [],
       aktiviteler = aktiviteler ?? [],
       puantajlar = puantajlar ?? [],
       malzemeTalepleri = malzemeTalepleri ?? [],
       gunlukRaporlar = gunlukRaporlar ?? [];


  static String _dd(int i) {
    const d = ['Devam Ediyor', 'Tamamlandı', 'Devam Ediyor', 'Planlama', 'Devam Ediyor', 'Tamamlandı', 'Planlama', 'Devam Ediyor'];
    return d[i % d.length];
  }

  bool get bitisTarihiGerekli => durum == 'Tamamlandı' || durum == 'Durduruldu';
  double get toplamInsaatGider => giderler.fold(0, (s, k) => s + k.toplam);
  double get toplamIsciOdeme => isciOdemeleri.fold(0, (s, k) => s + k.toplam);
  double get odenenIsci => isciOdemeleri.where((i) => i.odendiMi).fold(0, (s, k) => s + k.toplam);
  double get odenecekBakiye => toplamIsciOdeme - odenenIsci;
  double get toplamGider => toplamInsaatGider + toplamIsciOdeme;
  double get toplamGelir => gelirler.fold(0, (s, k) => s + k.toplam);
  double get karZarar => toplamGelir - toplamGider;
  int get tamamlananAsamaSayisi => asamalar.where((a) => a.isCompleted).length;
  double get ilerlemeOrani => asamalar.isEmpty ? 0 : tamamlananAsamaSayisi / asamalar.length;
  int get bekleyenTalepSayisi => malzemeTalepleri.where((t) => t.durum == TalepDurum.bekliyor).length;

  // Puantaj helpers
  Map<String, double> puantajKazanilanlar(String isciId) {
    final buAy = DateTime.now();
    final kayitlar = puantajlar.where((p) => p.isciId == isciId && p.tarih.year == buAy.year && p.tarih.month == buAy.month).toList();
    return {'gunler': kayitlar.fold(0, (s, p) => s + p.kazanilan)};
  }

  Map<String, dynamic> toJson() => {
    'ad': ad, 'colorIndex': colorIndex, 'durum': durum,
    'lokasyon': lokasyon, 'plananButce': plananButce,
    'musteriAdi': musteriAdi, 'musteriTel': musteriTel, 'musteriEmail': musteriEmail,
    'notlar': notlar,
    'baslangicTarihi': baslangicTarihi.millisecondsSinceEpoch,
    'bitisTarihi': bitisTarihi?.millisecondsSinceEpoch,
    'giderler': giderler.map((g) => g.toJson()).toList(),
    'gelirler': gelirler.map((g) => g.toJson()).toList(),
    'isciler': isciler.map((i) => i.toJson()).toList(),
    'taseronlar': taseronlar.map((t) => t.toJson()).toList(),
    'asamalar': asamalar.map((a) => a.toJson()).toList(),
    'isciOdemeleri': isciOdemeleri.map((i) => i.toJson()).toList(),
    'aktiviteler': aktiviteler.map((a) => a.toJson()).toList(),
    'puantajlar': puantajlar.map((p) => p.toJson()).toList(),
    'malzemeTalepleri': malzemeTalepleri.map((m) => m.toJson()).toList(),
    'gunlukRaporlar': gunlukRaporlar.map((r) => r.toJson()).toList(),
  };

  factory Proje.fromJson(Map<String, dynamic> j) => Proje(
    ad: j['ad'] as String,
    colorIndex: j['colorIndex'] as int,
    durum: j['durum'] as String?,
    lokasyon: (j['lokasyon'] as String?) ?? '',
    plananButce: (j['plananButce'] as num?)?.toDouble() ?? 0,
    musteriAdi: (j['musteriAdi'] as String?) ?? '',
    musteriTel: (j['musteriTel'] as String?) ?? '',
    musteriEmail: (j['musteriEmail'] as String?) ?? '',
    notlar: (j['notlar'] as String?) ?? '',
    baslangicTarihi: DateTime.fromMillisecondsSinceEpoch(j['baslangicTarihi'] as int),
    bitisTarihi: j['bitisTarihi'] != null ? DateTime.fromMillisecondsSinceEpoch(j['bitisTarihi'] as int) : null,
    giderler: (j['giderler'] as List<dynamic>?)?.map((g) => GiderKalem.fromJson(g as Map<String, dynamic>)).toList() ?? [],
    gelirler: (j['gelirler'] as List<dynamic>?)?.map((g) => GelirKalem.fromJson(g as Map<String, dynamic>)).toList() ?? [],
    isciler: (j['isciler'] as List<dynamic>?)?.map((i) => Isci.fromJson(i as Map<String, dynamic>)).toList() ?? [],
    taseronlar: (j['taseronlar'] as List<dynamic>?)?.map((t) => Taseron.fromJson(t as Map<String, dynamic>)).toList() ?? [],
    asamalar: (j['asamalar'] as List<dynamic>?)?.map((a) => Asama.fromJson(a as Map<String, dynamic>)).toList() ?? [],
    isciOdemeleri: (j['isciOdemeleri'] as List<dynamic>?)?.map((i) => IsciOdeme.fromJson(i as Map<String, dynamic>)).toList() ?? [],
    aktiviteler: (j['aktiviteler'] as List<dynamic>?)?.map((a) => Aktivite.fromJson(a as Map<String, dynamic>)).toList() ?? [],
    puantajlar: (j['puantajlar'] as List<dynamic>?)?.map((p) => PuantajKaydi.fromJson(p as Map<String, dynamic>)).toList() ?? [],
    malzemeTalepleri: (j['malzemeTalepleri'] as List<dynamic>?)?.map((m) => MalzemeTalebi.fromJson(m as Map<String, dynamic>)).toList() ?? [],
    gunlukRaporlar: (j['gunlukRaporlar'] as List<dynamic>?)?.map((r) => GunlukRapor.fromJson(r as Map<String, dynamic>)).toList() ?? [],
  );
}

// Cari Hesaplar - Proje bağımsız, Şirket geneli
class CariHesapStorage {
  static Future<void> kaydet(List<CariHesap> hesaplar) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cariHesaplar', json.encode(hesaplar.map((h) => h.toJson()).toList()));
  }
  static Future<List<CariHesap>> yukle() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString('cariHesaplar');
    if (str == null) return [];
    return (json.decode(str) as List<dynamic>).map((h) => CariHesap.fromJson(h as Map<String, dynamic>)).toList();
  }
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
// MODELLER BİTTİ
// ═══════════════════════════════════════════════════════

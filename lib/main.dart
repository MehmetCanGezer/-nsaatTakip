import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:intl/date_symbol_data_local.dart';
import 'dashboard_view.dart';
import 'profile_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'auth_service.dart';
import 'auth_view.dart';
import 'firebase_options.dart';
import 'employee_project_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'purchase_service.dart';
import 'plans_view.dart';
import 'permission_service.dart';
import 'permission_view.dart';
import 'notification_service.dart';
import 'onboarding_view.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PaymentType { nakit, iban }

enum ProjectStatus { planlama, devamEdiyor, tamamlandi, durduruldu }

enum TodoPriority { low, normal, high }

class TodoItem {
  final String id;
  final String title;
  final String description;
  final TodoPriority priority;
  final DateTime dueDate;
  bool isCompleted;

  TodoItem({
    required this.id,
    required this.title,
    this.description = '',
    this.priority = TodoPriority.normal,
    required this.dueDate,
    this.isCompleted = false,
  });
}

class ProjectItem {
  final String id;
  final String title;
  final DateTime startDate;
  final DateTime? endDate;
  final Color color;
  final ProjectStatus status;
  ProjectItem({
    required this.id,
    required this.title,
    required this.startDate,
    this.endDate,
    required this.color,
    required this.status,
  });
}

extension ProjectStatusExtension on ProjectStatus {
  String get displayName {
    switch (this) {
      case ProjectStatus.planlama:
        return 'PLANLAMA';
      case ProjectStatus.devamEdiyor:
        return 'DEVAM EDİYOR';
      case ProjectStatus.tamamlandi:
        return 'TAMAMLANDI';
      case ProjectStatus.durduruldu:
        return 'DURDURULDU';
    }
  }
}

class TransactionItem {
  final String id;
  final String title;
  final double amount;
  final bool isIncome;
  final DateTime date;
  TransactionItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.date,
  });
}

class WorkerItem {
  final String id;
  final String name;
  final double dailyWage;
  final String iban;
  final DateTime startDate;
  final PaymentType paymentType;
  double accumulatedDebt;
  WorkerItem({
    required this.id,
    required this.name,
    required this.dailyWage,
    required this.iban,
    required this.startDate,
    required this.paymentType,
    this.accumulatedDebt = 0.0,
  });
}

class WorkerHakedisItem {
  final String id;
  final String projectId;
  final String workerId;
  final String workerName;
  final double amount;
  final String title;
  final DateTime date;
  bool isPaid;
  WorkerHakedisItem({
    required this.id,
    required this.projectId,
    required this.workerId,
    required this.workerName,
    required this.amount,
    required this.title,
    required this.date,
    this.isPaid = false,
  });
}

class FinanceProvider extends ChangeNotifier {
  // Dinamik Kasa Hesaplamaları (Canlı Veri) - Başlangıçta 0'dır, veriler girdikçe otomatik güncellenir
  double get toplamGelir => _transactions
      .where((t) => t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);
  double get toplamGider => _transactions
      .where((t) => !t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);
  double get netKasa => toplamGelir - toplamGider;

  final List<TransactionItem> _transactions = [];
  final List<WorkerItem> _workers = [];
  final List<ProjectItem> _projects = [];
  final List<WorkerHakedisItem> _hakedisler = [];
  final List<TodoItem> _todos = [];

  List<TransactionItem> get transactions => _transactions;
  List<WorkerItem> get workers => _workers;
  List<ProjectItem> get projects => _projects;
  List<WorkerHakedisItem> get hakedisler => _hakedisler;
  List<TodoItem> get todos => _todos;

  void addGider(double amount, String title) {
    _transactions.insert(
      0,
      TransactionItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        amount: amount,
        isIncome: false,
        date: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void addGelir(double amount, String title) {
    _transactions.insert(
      0,
      TransactionItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        amount: amount,
        isIncome: true,
        date: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void removeTransaction(String id) {
    final index = _transactions.indexWhere((t) => t.id == id);
    if (index != -1) {
      _transactions.removeAt(index);
      notifyListeners();
    }
  }

  void addWorker(WorkerItem worker) {
    _workers.add(worker);
    notifyListeners();
  }

  void updateWorker(String id, WorkerItem updatedWorker) {
    final index = _workers.indexWhere((w) => w.id == id);
    if (index != -1) {
      _workers[index] = updatedWorker;
      notifyListeners();
    }
  }

  void removeWorker(String id) {
    _workers.removeWhere((w) => w.id == id);
    notifyListeners();
  }

  void addWageToWorker(WorkerItem worker) {
    worker.accumulatedDebt += worker.dailyWage;
    // Otomatik olarak CARİLER sayfasına 'Gider' olarak işler ve Kasa'dan düşer
    addGider(worker.dailyWage, "${worker.name} - Günlük Yevmiye Ödemesi");
  }

  void addProject(ProjectItem project) {
    _projects.add(project);
    notifyListeners();
  }

  void removeProject(String id) {
    _projects.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  void payWorkerDebt(String workerId) {
    final index = _workers.indexWhere((w) => w.id == workerId);
    if (index != -1) {
      final worker = _workers[index];
      if (worker.accumulatedDebt > 0) {
        addGider(worker.accumulatedDebt, "${worker.name} - İşçi Maaş Gideri");
        worker.accumulatedDebt = 0.0;
        notifyListeners();
      }
    }
  }

  // --- AKILLI HAKEDİŞ / BORÇ YÖNETİMİ ---
  void addHakedis(WorkerHakedisItem hakedis) {
    _hakedisler.insert(0, hakedis);
    notifyListeners();
  }

  void payHakedis(String id, String projectTitle) {
    final index = _hakedisler.indexWhere((h) => h.id == id);
    if (index != -1 && !_hakedisler[index].isPaid) {
      final h = _hakedisler[index];
      h.isPaid = true;

      // Ana kasadan ve Proje Giderlerinden otomatik düşer
      addGider(
        h.amount,
        "$projectTitle - ${h.workerName} Ödemesi (${h.title})",
      );

      // Sistemdeki işçinin genel borcundan da otomatik olarak düşülür
      final workerIndex = _workers.indexWhere((w) => w.id == h.workerId);
      if (workerIndex != -1) {
        _workers[workerIndex].accumulatedDebt -= h.amount;
      }
      notifyListeners();
    }
  }

  void removeHakedis(String id) {
    _hakedisler.removeWhere((h) => h.id == id);
    notifyListeners();
  }

  // --- AKILLI YAPILACAKLAR (TO-DO) YÖNETİMİ ---
  void addTodo(TodoItem todo) {
    _todos.add(todo);
    notifyListeners();
  }

  void toggleTodo(String id) {
    final index = _todos.indexWhere((t) => t.id == id);
    if (index != -1) {
      _todos[index].isCompleted = !_todos[index].isCompleted;
      notifyListeners();
    }
  }

  void removeTodo(String id) {
    _todos.removeWhere((t) => t.id == id);
    notifyListeners();
  }
}

// Global Tema ve Dil (Lokalizasyon) Yönetimi
class SettingsProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  Locale _locale = const Locale('tr', 'TR');
  Locale get locale => _locale;

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void setLocale(Locale locale) {
    _locale = locale;
    notifyListeners();
  }
}

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Firebase Başlatma
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Çevrimdışı (Offline) Persistence (Bozuk önbelleğin cihazı dondurmasını engellemek için kapatıldı)
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );

    // Firebase Crashlytics Entegrasyonu (Hata Takibi)
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    // Firebase Performance İzleme
    FirebasePerformance.instance.setPerformanceCollectionEnabled(true);
  } catch (e) {
    debugPrint("Firebase Başlatma Hatası: $e");
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => FinanceProvider()),
        ChangeNotifierProvider(create: (_) => ProfileService()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: const NetMaliyetApp(),
    ),
  );
}

class NetMaliyetApp extends StatelessWidget {
  const NetMaliyetApp({super.key});

  @override
  Widget build(BuildContext context) {
    bool isRTL = false;
    try {
      isRTL = context.watch<ProfileService>().profile.isRTL; // Anlık dinleme
    } catch (_) {
      // ProfileService henüz hazır değilse çökmeyi (Null check operator) engelle
    }
    final settings = context.watch<SettingsProvider>();

    return MaterialApp(
      title: 'NetMaliyet',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return Directionality(
          textDirection: isRTL ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        );
      },
      themeMode: settings.themeMode,
      theme: ThemeData.light().copyWith(
        primaryColor: const Color(0xFF1E3A8A), // Modern İnşaat Mavisi
        scaffoldBackgroundColor: const Color(
          0xFFF8FAFC,
        ), // Temiz Beyaz/Açık Gri
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF1E3A8A),
          secondary: Color(0xFF3B82F6), // Açık Mavi
          surface: Colors.white,
          onSurface: Color(0xFF1E293B), // Koyu Metin
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF8FAFC),
          elevation: 0,
          iconTheme: IconThemeData(color: Color(0xFF1E3A8A)),
          titleTextStyle: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData.dark().copyWith(
        primaryColor: const Color(0xFF1E3A8A),
        scaffoldBackgroundColor: const Color(
          0xFF0F172A,
        ), // Koyu Lacivert/Siyah (Modern Gece Modu)
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF1E3A8A),
          secondary: Color(0xFF3B82F6),
          surface: Color(0xFF1E293B),
          onSurface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F172A),
          elevation: 0,
          iconTheme: IconThemeData(color: Color(0xFF1E3A8A)),
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      locale: settings.locale,
      home: const AppBootstrapper(),
    );
  }
}

class AppBootstrapper extends StatefulWidget {
  final bool skipOnboarding;
  const AppBootstrapper({super.key, this.skipOnboarding = false});

  @override
  State<AppBootstrapper> createState() => _AppBootstrapperState();
}

class _AppBootstrapperState extends State<AppBootstrapper> {
  bool _isChecking = true;
  bool _needsPermissions = false;
  bool _isFirstRun = false;
=======
// ═══════════════════════════════════════════════════════
// REGISTER
// ═══════════════════════════════════════════════════════
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterState();
}
class _RegisterState extends State<RegisterScreen> {
  final _nameC    = TextEditingController();
  final _firmC    = TextEditingController();
  final _emailC   = TextEditingController();
  final _passC    = TextEditingController();
  final _pass2C   = TextEditingController();
  bool _obs1 = true, _obs2 = true;
  final _fk = GlobalKey<FormState>();

  void _register() async {
    if (!_fk.currentState!.validate()) return;
    if (_passC.text != _pass2C.text) { _toast('Şifreler eşleşmiyor!', tip: ToastTip.hata); return; }
    currentUserName  = _nameC.text;
    currentUserEmail = _emailC.text;
    currentRole      = 'Patron';
    await LocalStorage.setOnboarded(true);
    await LocalStorage.startTrial();
    Navigator.pushReplacement(context, _slideFull(const TrialWelcomeScreen()));
  }

  void _toast(String m, {ToastTip tip = ToastTip.hata}) => showToast(context, m, tip: tip);

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: const Text('Hesap Oluştur')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _fk,
          child: Column(children: [
            _SectionHeader('Kişisel Bilgiler'),
            _FormField(label: 'Ad Soyad', icon: Icons.person_rounded, ctrl: _nameC, validator: _req),
            const SizedBox(height: 12),
            _FormField(label: 'Firma / Şahıs Unvanı', icon: Icons.business_rounded, ctrl: _firmC, validator: _req),
            const SizedBox(height: 24),
            _SectionHeader('Giriş Bilgileri'),
            _FormField(label: 'E-Posta', icon: Icons.email_rounded, ctrl: _emailC, keyboard: TextInputType.emailAddress, validator: (v) { if (v == null || !v.contains('@')) return 'Geçerli e-posta girin'; return null; }),
            const SizedBox(height: 12),
            _FormField(label: 'Şifre (min. 6 karakter)', icon: Icons.lock_rounded, ctrl: _passC, obs: _obs1,
              suffix: IconButton(icon: Icon(_obs1 ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: MobileTheme.textMuted), onPressed: () => setState(() => _obs1 = !_obs1)),
              validator: (v) { if (v == null || v.length < 6) return 'En az 6 karakter'; return null; }),
            const SizedBox(height: 12),
            _FormField(label: 'Şifre Tekrar', icon: Icons.lock_outline_rounded, ctrl: _pass2C, obs: _obs2,
              suffix: IconButton(icon: Icon(_obs2 ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: MobileTheme.textMuted), onPressed: () => setState(() => _obs2 = !_obs2)),
              validator: _req),
            const SizedBox(height: 32),
            _PrimaryBtn(label: 'Kayıt Ol ve Başla', onTap: _register),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// LOGIN
// ═══════════════════════════════════════════════════════
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}
class _LoginState extends State<LoginScreen> {
  final _emailC = TextEditingController();
  final _passC  = TextEditingController();
  bool _obs = true;
  bool _loading = false;

  void _login() async {
    if (_emailC.text.isEmpty || _passC.text.isEmpty) {
      showToast(context, 'E-posta ve şifre boş bırakılamaz', tip: ToastTip.uyari); return;
    }
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 600));
    currentUserEmail = _emailC.text;
    currentRole = _emailC.text.toLowerCase().contains('sef') ? 'Şantiye Şefi' : 'Patron';
    if (!LocalStorage.hasSubscription && LocalStorage.trialStartDate != null) {
      final days = DateTime.now().difference(LocalStorage.trialStartDate!).inDays;
      if (days >= 3) {
        setState(() => _loading = false);
        Navigator.pushReplacement(context, _slideFull(const PaywallScreen()));
        return;
      }
    }
    setState(() => _loading = false);
    Navigator.pushReplacement(context, _slideFull(const MainWrapper()));
  }

  void _forgot() {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MobileTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Şifre Sıfırlama', style: TextStyle(fontWeight: FontWeight.w800)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('E-postanıza şifre sıfırlama bağlantısı gönderilecektir.', style: TextStyle(color: MobileTheme.textMuted)),
        const SizedBox(height: 16),
        _FormField(label: 'E-Posta', icon: Icons.email_rounded, ctrl: _emailC),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal', style: TextStyle(color: MobileTheme.textMuted))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: MobileTheme.primary),
          onPressed: () { Navigator.pop(ctx); showToast(context, 'Sıfırlama bağlantısı gönderildi.', tip: ToastTip.basari); },
          child: const Text('Gönder', style: TextStyle(color: Colors.white)),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [MobileTheme.primary, Color(0xFFFF7A45)]), borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.construction_rounded, size: 32, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text('Hoş Geldiniz', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const Text('Hesabınıza giriş yapın', style: TextStyle(color: MobileTheme.textMuted, fontSize: 15)),
              const SizedBox(height: 40),
              _FormField(label: 'E-Posta', icon: Icons.email_rounded, ctrl: _emailC, keyboard: TextInputType.emailAddress),
              const SizedBox(height: 12),
              _FormField(label: 'Şifre', icon: Icons.lock_rounded, ctrl: _passC, obs: _obs,
                suffix: IconButton(icon: Icon(_obs ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: MobileTheme.textMuted), onPressed: () => setState(() => _obs = !_obs))),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: const Text('Şifremi Unuttum', style: TextStyle(color: MobileTheme.primary, fontWeight: FontWeight.w600)))),
              const SizedBox(height: 8),
              _loading
                ? const Center(child: CircularProgressIndicator(color: MobileTheme.primary))
                : _PrimaryBtn(label: 'Giriş Yap', onTap: _login),
              const SizedBox(height: 24),
              Center(child: GestureDetector(
                onTap: () async { await LocalStorage.clearAccount(); Navigator.pushReplacement(context, _slideFull(const OnboardingScreen())); },
                child: const Text.rich(TextSpan(children: [
                  TextSpan(text: 'Hesabın yok mu? ', style: TextStyle(color: MobileTheme.textMuted)),
                  TextSpan(text: 'Kayıt Ol', style: TextStyle(color: MobileTheme.primary, fontWeight: FontWeight.w700)),
                ])),
              )),
              const SizedBox(height: 32),
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: MobileTheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: MobileTheme.border)),
                child: const Row(children: [Icon(Icons.info_outline_rounded, color: MobileTheme.amber, size: 16), SizedBox(width: 8), Expanded(child: Text('İpucu: E-postanızda "sef" varsa Şantiye Şefi rolüyle giriş yaparsınız.', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11)))])),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// TRIAL WELCOME
// ═══════════════════════════════════════════════════════
class TrialWelcomeScreen extends StatelessWidget {
  const TrialWelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(color: MobileTheme.primary.withValues(alpha: 0.1), shape: BoxShape.circle, border: Border.all(color: MobileTheme.primary, width: 2)),
                child: const Icon(Icons.star_rounded, size: 52, color: MobileTheme.primary),
              ),
              const SizedBox(height: 32),
              const Text('3 Günlük Ücretsiz Deneme!', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              const Text('Tüm premium özellikleri 3 gün boyunca ücretsiz kullanın. Süre dolduğunda erişim durdurulur.\n\nVerileriniz her zaman güvende.', textAlign: TextAlign.center, style: TextStyle(color: MobileTheme.textMuted, fontSize: 15, height: 1.6)),
              const SizedBox(height: 40),
              FrostedGlassCard(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  _TrialFeature('Sınırsız Şantiye Yönetimi'),
                  _TrialFeature('Personel & Puantaj Takibi'),
                  _TrialFeature('Taşeron Hakediş Fişleri'),
                  _TrialFeature('Günlük Saha Raporları'),
                  _TrialFeature('Cari Hesap Yönetimi'),
                ]),
              ),
              const SizedBox(height: 32),
              _PrimaryBtn(label: 'Hemen Başla', onTap: () => Navigator.pushReplacement(context, _slideFull(const MainWrapper()))),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.push(context, _slideFull(const SubscriptionScreen())), child: const Text('Paketleri İncele', style: TextStyle(color: MobileTheme.primary, fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrialFeature extends StatelessWidget {
  final String text;
  const _TrialFeature(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Container(width: 22, height: 22, decoration: BoxDecoration(color: MobileTheme.success.withValues(alpha: 0.15), shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 14, color: MobileTheme.success)),
      const SizedBox(width: 12),
      Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]),
  );
}

// ═══════════════════════════════════════════════════════
// PAYWALL
// ═══════════════════════════════════════════════════════
class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const SizedBox(height: 32),
            Container(width: 80, height: 80, decoration: BoxDecoration(color: MobileTheme.danger.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.lock_rounded, size: 40, color: MobileTheme.danger)),
            const SizedBox(height: 24),
            const Text('Deneme Süreniz Doldu', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: MobileTheme.danger)),
            const SizedBox(height: 12),
            const Text('Verileriniz tamamen güvende. Devam etmek için bir plan seçin.', textAlign: TextAlign.center, style: TextStyle(color: MobileTheme.textMuted, height: 1.5)),
            const SizedBox(height: 32),
            Expanded(child: ListView(children: [
              _PlanTile(title: 'Aylık Standart', price: '750', period: 'ay', features: ['1 Aktif Şantiye', 'Temel Muhasebe', 'Personel Listesi'], onSelect: () async { await LocalStorage.setSubscription(true); Navigator.pushReplacement(context, _slideFull(const MainWrapper())); }),
              const SizedBox(height: 12),
              _PlanTile(title: 'Yıllık Avantaj', price: '7.000', period: 'yıl', popular: true, features: ['3 Şantiye', 'Puantaj + Malzeme', 'Günlük Raporlar', '→ %22 Tasarruf'], onSelect: () async { await LocalStorage.setSubscription(true); Navigator.pushReplacement(context, _slideFull(const MainWrapper())); }),
              const SizedBox(height: 12),
              _PlanTile(title: 'Yıllık Premium', price: '9.000', period: 'yıl', premium: true, features: ['Sınırsız Şantiye', 'Hakediş Fişleri', 'Cari Hesaplar', 'PDF Raporlama', 'Öncelikli Destek'], onSelect: () async { await LocalStorage.setSubscription(true); Navigator.pushReplacement(context, _slideFull(const MainWrapper())); }),
            ])),
          ]),
        ),
      ),
    );
  }
}

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: const Text('Lisans & Planlar')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _PlanTile(title: 'Aylık Standart', price: '750', period: 'ay', features: ['1 Aktif Şantiye', 'Temel Muhasebe', 'Personel Listesi'], onSelect: () async { await LocalStorage.setSubscription(true); showToast(context, 'Paket aktifleştirildi!', tip: ToastTip.basari); Navigator.pop(context); }),
          const SizedBox(height: 12),
          _PlanTile(title: 'Yıllık Avantaj', price: '7.000', period: 'yıl', popular: true, features: ['3 Şantiye', 'Puantaj + Malzeme', 'Günlük Raporlar', '→ %22 Tasarruf'], onSelect: () async { await LocalStorage.setSubscription(true); showToast(context, 'Paket aktifleştirildi!', tip: ToastTip.basari); Navigator.pop(context); }),
          const SizedBox(height: 12),
          _PlanTile(title: 'Yıllık Premium', price: '9.000', period: 'yıl', premium: true, features: ['Sınırsız Şantiye', 'Hakediş Fişleri', 'Cari Hesaplar', 'PDF Raporlama', 'Öncelikli Destek'], onSelect: () async { await LocalStorage.setSubscription(true); showToast(context, 'Paket aktifleştirildi!', tip: ToastTip.basari); Navigator.pop(context); }),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  final String title, price, period;
  final bool popular, premium;
  final List<String> features;
  final VoidCallback onSelect;
  const _PlanTile({required this.title, required this.price, required this.period, this.popular = false, this.premium = false, required this.features, required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final accent = premium ? MobileTheme.primary : (popular ? MobileTheme.success : MobileTheme.textMuted);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: MobileTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: popular || premium ? accent : MobileTheme.border, width: popular || premium ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: accent))),
          if (popular) _Badge('POPÜLER', MobileTheme.success),
          if (premium) _Badge('PREMİUM', MobileTheme.primary),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$price ₺', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          Padding(padding: const EdgeInsets.only(bottom: 4, left: 6), child: Text('/ $period', style: const TextStyle(color: MobileTheme.textMuted))),
        ]),
        const SizedBox(height: 16),
        ...features.map((f) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [Icon(Icons.check_rounded, size: 14, color: accent), const SizedBox(width: 8), Text(f, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 13))]))),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: premium || popular ? accent : MobileTheme.border, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: onSelect,
          child: Text('Bu Planı Seç', style: TextStyle(color: premium || popular ? Colors.white : MobileTheme.text, fontWeight: FontWeight.w700)),
        )),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text; final Color color;
  const _Badge(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)));
}

// ═══════════════════════════════════════════════════════
// MAIN WRAPPER + NAVIGATION
// ═══════════════════════════════════════════════════════
class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});
  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _idx = 0;
  List<Proje> _projeler = [];
  List<CariHesap> _cariler = [];
  bool _loading = true;
>>>>>>> fcc10c9891c0739bba374397f57d33b07bede99e

  @override
  void initState() {
    super.initState();
<<<<<<< HEAD
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Ağır Başlatma İşlemlerini Dağıt: Arayüzün donmasını önlemek için sıralı (sequential) ve non-blocking yapılandırıldı.
    try {
      await Future.wait([
        initializeDateFormatting('tr_TR', null),
        context.read<ProfileService>().loadSettings(),
        NotificationService().init(),
        PaymentService.instance.init(),
      ]);
    } catch (e) {
      debugPrint("Başlatma Hatası: $e");
    }

    final prefs = await SharedPreferences.getInstance();
    _isFirstRun = prefs.getBool('isFirstRun') ?? true;

    bool shouldShow = false;
    try {
      shouldShow = await PermissionService.shouldShowOnboarding().timeout(
        const Duration(seconds: 3),
      );
    } catch (_) {
      shouldShow =
          false; // Herhangi bir takılmada izin ekranını atla, ana uygulamayı aç
    }

    if (!mounted) return;
    setState(() {
      _needsPermissions = shouldShow;
      _isChecking = false;
    });

    // Tüm kritik veriler ve izin kontrolleri yüklendikten sonra Splash ekranını kaldırıyoruz.
    FlutterNativeSplash.remove();
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
        ),
      );
    }

    if (_isFirstRun && !widget.skipOnboarding) {
      return const OnboardingView();
    }

    // Anlık olarak izinler yoksa Bilgilendirme Onboarding ekranını göster
    if (_needsPermissions) {
      return const PermissionView();
    }

    // Her şey uygunsa normal Auth akışına gir
    return const AuthWrapper();
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    if (authProvider.isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A))),
            SizedBox(height: 16),
            Text(
              "Bağlantı ayarları kontrol ediliyor...",
              style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (authProvider.user != null) {
      // Kullanıcı veritabanından çekilemediyse veya henüz yükleniyorsa kilitlenmeyi önle
      if (authProvider.userModel == null) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Color(0xFF1E3A8A)),
                const SizedBox(height: 24),
                const Text(
                  "Profil bilgileri yükleniyor veya bağlantı yavaş...",
                  style: TextStyle(color: Color(0xFF64748B)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  icon: const Icon(Icons.refresh, color: Color(0xFF1E3A8A)),
                  onPressed: () => authProvider.retryFetchUserData(),
                  label: const Text(
                    "Tekrar Dene",
                    style: TextStyle(color: Color(0xFF1E3A8A)),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  onPressed: () => authProvider.signOut(),
                  label: const Text(
                    "Giriş Ekranına Dön",
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // Biyometrik doğrulama bekleniyorsa kilit ekranı göster
      if (authProvider.biometricEnabled &&
          !authProvider.isBiometricAuthenticated) {
        return const Scaffold(
          backgroundColor: Color(0xFFF8FAFC),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 64, color: Color(0xFF1E3A8A)),
                SizedBox(height: 16),
                Text(
                  "Biyometrik Doğrulama Bekleniyor...",
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        );
      }

      // ZORUNLU SATIN ALMA KONTROLÜ (PAYWALL) VE TAM ERİŞİM
      // Artık tüm roller (Patron, Muhasebeci, Şantiye Şefi) ana Dashboard'u görebilir.
      if (!authProvider.hasAccess && authProvider.isPatron) {
        return const PlansView(isForced: true);
      }
      return const DashboardView();
    }

    return const AuthView();
  }
}

// --- GLOBAL UX/UI ARAÇLARI ---

// Standart, Hızlı Onay Penceresi
Future<bool?> showGlassConfirmDialog(
  BuildContext context,
  String title,
  String message,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text("İptal"),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text("Onayla"),
        ),
      ],
    ),
  );
}

// Standart İşlem Başarılı Bildirimi
Future<void> showSuccessAnimation(BuildContext context, Color color) async {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text("İşlem Başarılı"),
      backgroundColor: Colors.green,
    ),
  );
}

// Tutarları yazarken anlık olarak binlik formatına çeviren (1.500) akıllı Formatter
class CurrencyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final intValue = int.tryParse(
      newValue.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (intValue == null) return oldValue;
    final text = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '',
      decimalDigits: 0,
    ).format(intValue).trim();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
=======
    if (currentRole == 'Şantiye Şefi') _idx = 0;
    _load();
  }

  Future<void> _load() async {
    var p = await LocalStorage.projeleriYukle();
    var c = await CariHesapStorage.yukle();
    if (p.isEmpty && currentRole == 'Patron') {
      p = [Proje(ad: 'İlk Şantiyeniz', colorIndex: 0, durum: 'Planlama')];
      await LocalStorage.projeleriKaydet(p);
    }
    if (mounted) setState(() { _projeler = p; _cariler = c; _loading = false; });
  }

  Future<void> _save() async {
    await LocalStorage.projeleriKaydet(_projeler);
    await CariHesapStorage.kaydet(_cariler);
    if (mounted) setState(() {});
  }

  bool get _patron => currentRole == 'Patron';

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: MobileTheme.background, body: Center(child: CircularProgressIndicator(color: MobileTheme.primary)));

    final pages = _patron ? [
      DashboardScreen(projeler: _projeler),
      ProjectsScreen(projeler: _projeler, onSave: _save, onLoad: _load),
      CariHesaplarScreen(hesaplar: _cariler, onSave: _save),
      ProfilScreen(onReset: _resetApp),
    ] : [
      ProjectsScreen(projeler: _projeler, onSave: _save, onLoad: _load),
      ProfilScreen(onReset: _resetApp),
    ];

    final tabs = _patron
      ? [const _Tab(Icons.dashboard_rounded, 'Ana Sayfa'), const _Tab(Icons.apartment_rounded, 'Şantiyeler'), const _Tab(Icons.account_balance_rounded, 'Cariler'), const _Tab(Icons.person_rounded, 'Profil')]
      : [const _Tab(Icons.apartment_rounded, 'Şantiyeler'), const _Tab(Icons.person_rounded, 'Profil')];

    return Scaffold(
      backgroundColor: MobileTheme.background,
      body: Stack(children: [
        IndexedStack(index: _idx, children: pages),
        Positioned(
          bottom: 20, left: 20, right: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: MobileTheme.elevated,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: MobileTheme.borderAlt),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 24, offset: const Offset(0, 8)),
                BoxShadow(color: MobileTheme.primary.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 0)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(tabs.length, (i) {
                final sel = _idx == i;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _idx = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: sel ? MobileTheme.primaryGradient : null,
                      color: sel ? null : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: sel ? [BoxShadow(color: MobileTheme.primary.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))] : [],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(tabs[i].icon, color: sel ? Colors.white : MobileTheme.textMuted, size: 20),
                      if (sel) ...[const SizedBox(width: 7), Text(tabs[i].label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.1))],
                    ]),
                  ),
                );
              }),
            ),
          ),
        ),
        // Bildirim noktası
        if (_patron && _projeler.any((p) => p.bekleyenTalepSayisi > 0))
          Positioned(bottom: 44, left: 16 + MediaQuery.of(context).size.width * 0.45,
            child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: MobileTheme.danger, shape: BoxShape.circle))),
      ]),
    );
  }

  void _resetApp() async {
    await LocalStorage.clearAccount();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('projeler');
    await prefs.remove('cariHesaplar');
    Navigator.pushReplacement(context, _slideFull(const AppRouter()));
  }
}

class _Tab {
  final IconData icon; final String label;
  const _Tab(this.icon, this.label);
}

// ═══════════════════════════════════════════════════════
// DASHBOARD
// ═══════════════════════════════════════════════════════
class DashboardScreen extends StatelessWidget {
  final List<Proje> projeler;
  const DashboardScreen({super.key, required this.projeler});

  @override
  Widget build(BuildContext context) {
    double tGelir = projeler.fold(0.0, (s, p) => s + p.toplamGelir);
    double tGider = projeler.fold(0.0, (s, p) => s + p.toplamGider);
    double net = tGelir - tGider;
    int toplamIsci = projeler.fold(0, (s, p) => s + p.isciler.length);
    int bekleyen = projeler.fold(0, (s, p) => s + p.bekleyenTalepSayisi);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 110, floating: true, pinned: false,
          backgroundColor: MobileTheme.background,
          flexibleSpace: FlexibleSpaceBar(
            titlePadding: const EdgeInsets.only(left: 24, bottom: 16),
            title: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Merhaba 👋', style: TextStyle(fontSize: 13, color: MobileTheme.textMuted)),
              const Text('İş Özeti', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Colors.white)),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          sliver: SliverList(delegate: SliverChildListDelegate([
            // NET CARD
            _NetCard(net: net, gelir: tGelir, gider: tGider),
            const SizedBox(height: 12),
            // STAT ROW
            Row(children: [
              Expanded(child: _StatCard(label: 'Şantiye', value: projeler.length.toString(), icon: Icons.foundation_rounded, color: MobileTheme.primary)),
              const SizedBox(width: 10),
              Expanded(child: _StatCard(label: 'Personel', value: toplamIsci.toString(), icon: Icons.people_rounded, color: MobileTheme.success)),
              const SizedBox(width: 10),
              Expanded(child: _StatCard(label: 'Bekleyen', value: bekleyen.toString(), icon: Icons.pending_actions_rounded, color: bekleyen > 0 ? MobileTheme.danger : MobileTheme.textMuted)),
            ]),
            const SizedBox(height: 20),
            const _SectionHeader('Şantiye Durumları'),
            const SizedBox(height: 8),
            ...projeler.map((p) => _ProjeOzetKart(proje: p)),
          ])),
        ),
      ],
    );
  }
}

class _NetCard extends StatelessWidget {
  final double net, gelir, gider;
  const _NetCard({required this.net, required this.gelir, required this.gider});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF1A2235), Color(0xFF0F1824)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: MobileTheme.borderAlt),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(
          gradient: net >= 0 ? MobileTheme.successGradient : MobileTheme.dangerGradient,
          borderRadius: BorderRadius.circular(12),
        ), child: Icon(net >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: Colors.white, size: 18)),
        const SizedBox(width: 12),
        const Text('NET BİLANÇO', style: TextStyle(color: MobileTheme.textMuted, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontSize: 11)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: (net >= 0 ? MobileTheme.success : MobileTheme.danger).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Text(net >= 0 ? 'Kâr' : 'Zarar', style: TextStyle(color: net >= 0 ? MobileTheme.success : MobileTheme.danger, fontWeight: FontWeight.w800, fontSize: 11)),
        ),
      ]),
      const SizedBox(height: 14),
      Text('${net >= 0 ? '+' : ''}${formatSayi(net)} ₺',
        style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: net >= 0 ? MobileTheme.text : MobileTheme.danger, letterSpacing: -1.5, height: 1)),
      const SizedBox(height: 18),
      Container(height: 1, color: MobileTheme.border),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _MiniStat('TOPLAM GELİR', formatSayi(gelir), MobileTheme.success)),
        Container(width: 1, height: 36, color: MobileTheme.border),
        Expanded(child: _MiniStat('TOPLAM GİDER', formatSayi(gider), MobileTheme.danger)),
      ]),
    ]),
  );
}

class _MiniStat extends StatelessWidget {
  final String label, value; final Color color;
  const _MiniStat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
    const SizedBox(height: 2),
    Text('$value ₺', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16)),
  ]);
}

class _StatCard extends StatelessWidget {
  final String label, value; final IconData icon; final Color color;
  const _StatCard({required this.label, required this.value, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: MobileTheme.surfaceAlt,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: MobileTheme.border),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 18),
      ),
      const SizedBox(height: 10),
      Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color, letterSpacing: -0.5)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
    ]),
  );
}

class _ProjeOzetKart extends StatelessWidget {
  final Proje proje;
  const _ProjeOzetKart({required this.proje});
  @override
  Widget build(BuildContext context) {
    final color = kRenkler[proje.colorIndex % 8];
    final net = proje.toplamGelir - proje.toplamGider;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: MobileTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MobileTheme.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, decoration: BoxDecoration(color: color)),
              Expanded(
                child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(proje.ad, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                    _DurumChip(proje.durum),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: proje.ilerlemeOrani, backgroundColor: MobileTheme.border, color: color, minHeight: 4)),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('%${(proje.ilerlemeOrani * 100).toStringAsFixed(0)} tamamlandı', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                    Text('${formatSayi(net)} ₺', style: TextStyle(color: net >= 0 ? MobileTheme.success : MobileTheme.danger, fontSize: 12, fontWeight: FontWeight.w800)),
                  ]),
                ])),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DurumChip extends StatelessWidget {
  final String durum;
  const _DurumChip(this.durum);
  @override
  Widget build(BuildContext context) {
    Color c = durum == 'Tamamlandı' ? MobileTheme.success : durum == 'Durduruldu' ? MobileTheme.danger : durum == 'Planlama' ? MobileTheme.amber : MobileTheme.primary;
    final IconData ico = durum == 'Tamamlandı' ? Icons.check_circle_rounded : durum == 'Durduruldu' ? Icons.pause_circle_rounded : durum == 'Planlama' ? Icons.schedule_rounded : Icons.construction_rounded;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.withValues(alpha: 0.2))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ico, size: 10, color: c),
        const SizedBox(width: 4),
        Text(durum, style: TextStyle(color: c, fontSize: 10, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PROJECTS SCREEN
// ═══════════════════════════════════════════════════════
class ProjectsScreen extends StatefulWidget {
  final List<Proje> projeler;
  final Future<void> Function() onSave;
  final Future<void> Function() onLoad;
  const ProjectsScreen({super.key, required this.projeler, required this.onSave, required this.onLoad});
  @override
  State<ProjectsScreen> createState() => _ProjectsState();
}

class _ProjectsState extends State<ProjectsScreen> {
  String _search = '';

  void _yeniSantiye() {
    Navigator.push(context, _slideFull(_YeniSantiyeForm(
      onSave: (p) async { widget.projeler.add(p); await widget.onSave(); setState(() {}); },
    )));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.projeler.where((p) => p.ad.toLowerCase().contains(_search.toLowerCase())).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(currentRole == 'Patron' ? 'Şantiyelerim' : 'Şantiye'),
        actions: [
          if (currentRole == 'Patron') IconButton(icon: const Icon(Icons.add_circle_rounded, color: MobileTheme.primary, size: 28), onPressed: _yeniSantiye),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _SearchField(hint: 'Şantiye ara...', onChanged: (v) => setState(() => _search = v))),
        Expanded(child: filtered.isEmpty
          ? _Empty(currentRole == 'Patron' ? 'Henüz şantiye yok.\nSağ üstten ekleyebilirsiniz.' : 'Atanmış şantiyeniz yok.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final p = filtered[i];
                return Padding(padding: const EdgeInsets.only(bottom: 12), child: Dismissible(
                  key: Key('proje_${p.ad}'),
                  direction: currentRole == 'Patron' ? DismissDirection.endToStart : DismissDirection.none,
                  confirmDismiss: (_) async => showConfirm(context, title: 'Şantiyeyi Sil', message: '"${p.ad}" şantiyesi ve tüm verileri silinecek. Bu işlem geri alınamaz.'),
                  onDismissed: (_) async { widget.projeler.remove(p); await widget.onSave(); showToast(context, 'Şantiye silindi.', tip: ToastTip.bilgi); },
                  background: _SwipeDelBg(),
                  child: GestureDetector(
                    onTap: () async { await Navigator.push(context, _slideFull(ProjeDetayScreen(proje: p))); widget.onSave(); },
                    child: Container(
                      decoration: BoxDecoration(
                        color: MobileTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MobileTheme.border),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 3))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Container(width: 5, color: kRenkler[p.colorIndex % 8]),
                          Expanded(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Container(width: 40, height: 40, decoration: BoxDecoration(color: kRenkler[p.colorIndex % 8].withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Icon(Icons.foundation_rounded, color: kRenkler[p.colorIndex % 8], size: 20)),
                              const SizedBox(width: 12),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.ad, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: -0.2)),
                                if (p.lokasyon.isNotEmpty) Text(p.lokasyon, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ])),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                _DurumChip(p.durum),
                                if (p.bekleyenTalepSayisi > 0) ...[const SizedBox(height: 4), _Badge('${p.bekleyenTalepSayisi} Talep', MobileTheme.danger)],
                              ]),
                            ]),
                            const SizedBox(height: 12),
                            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: p.ilerlemeOrani, backgroundColor: MobileTheme.border, color: kRenkler[p.colorIndex % 8], minHeight: 5)),
                            const SizedBox(height: 8),
                            Row(children: [
                              const Icon(Icons.people_outline_rounded, size: 12, color: MobileTheme.textMuted),
                              const SizedBox(width: 3),
                              Text('${p.isciler.length} personel', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                              const SizedBox(width: 10),
                              const Icon(Icons.flag_outlined, size: 12, color: MobileTheme.textMuted),
                              const SizedBox(width: 3),
                              Text('${p.tamamlananAsamaSayisi}/${p.asamalar.length} aşama', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                              const Spacer(),
                              Text('${formatSayi(p.toplamGelir - p.toplamGider)} ₺', style: TextStyle(color: (p.toplamGelir - p.toplamGider) >= 0 ? MobileTheme.success : MobileTheme.danger, fontWeight: FontWeight.w800, fontSize: 13)),
                            ]),
                          ]))),
                        ]),
                      ),
                    ),
                  ),
                ));
              }),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PROJE DETAY (Tab Host)
// ═══════════════════════════════════════════════════════
class ProjeDetayScreen extends StatefulWidget {
  final Proje proje;
  const ProjeDetayScreen({super.key, required this.proje});
  @override
  State<ProjeDetayScreen> createState() => _ProjeDetayState();
}

class _ProjeDetayState extends State<ProjeDetayScreen> {
  late PageController _pc;
  int _idx = 0;
  bool get patron => currentRole == 'Patron';

  late final List<(String, IconData)> _tabs;

  @override
  void initState() {
    super.initState();
    _pc = PageController();
    _tabs = patron
      ? [('ÖZET', Icons.pie_chart_rounded), ('İŞLEM', Icons.receipt_long_rounded), ('PERSONEL', Icons.people_rounded), ('TAŞERON', Icons.handyman_rounded), ('MALZEME', Icons.inventory_rounded), ('RAPOR', Icons.edit_note_rounded), ('KAYITLAR', Icons.list_alt_rounded), ('NOTLAR', Icons.sticky_note_2_rounded)]
      : [('İŞLEM', Icons.receipt_long_rounded), ('PERSONEL', Icons.people_rounded), ('MALZEME', Icons.inventory_rounded), ('RAPOR', Icons.edit_note_rounded), ('KAYITLAR', Icons.list_alt_rounded), ('NOTLAR', Icons.sticky_note_2_rounded)];
  }

  Future<void> _save() async {
    final all = await LocalStorage.projeleriYukle();
    final i = all.indexWhere((p) => p.ad == widget.proje.ad);
    if (i != -1) { all[i] = widget.proje; await LocalStorage.projeleriKaydet(all); }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(
        title: Text(widget.proje.ad, overflow: TextOverflow.ellipsis),
        titleTextStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Colors.white),
        actions: [
          IconButton(icon: const Icon(Icons.picture_as_pdf_rounded, color: MobileTheme.primary), tooltip: 'PDF Rapor', onPressed: () => showToast(context, 'PDF oluşturma yakında eklenecek.', tip: ToastTip.bilgi)),
        ],
      ),
      body: Column(children: [
        // SCROLL TAB BAR
        SizedBox(height: 52, child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 16, right: 8),
          itemCount: _tabs.length,
          itemBuilder: (_, i) {
            final sel = _idx == i;
            return GestureDetector(
              onTap: () { setState(() => _idx = i); _pc.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: sel ? MobileTheme.primary : MobileTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: sel ? MobileTheme.primary : MobileTheme.border),
                  boxShadow: sel ? [BoxShadow(color: MobileTheme.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))] : [],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_tabs[i].$2, size: 14, color: sel ? Colors.white : MobileTheme.textMuted),
                  const SizedBox(width: 5),
                  Text(_tabs[i].$1, style: TextStyle(color: sel ? Colors.white : MobileTheme.textMuted, fontWeight: FontWeight.w800, fontSize: 12)),
                ]),
              ),
            );
          },
        )),
        Expanded(child: PageView(
          controller: _pc, onPageChanged: (i) => setState(() => _idx = i),
          children: patron
            ? [OzetTab(proje: widget.proje, onSave: _save), IslemlerTab(proje: widget.proje, onSave: _save), PersonelTab(proje: widget.proje, onSave: _save), TaseronTab(proje: widget.proje, onSave: _save), MalzemeTab(proje: widget.proje, onSave: _save), GunlukRaporTab(proje: widget.proje, onSave: _save), KayitlarTab(proje: widget.proje, onSave: _save), NotlarTab(proje: widget.proje, onSave: _save)]
            : [IslemlerTab(proje: widget.proje, onSave: _save), PersonelTab(proje: widget.proje, onSave: _save), MalzemeTab(proje: widget.proje, onSave: _save), GunlukRaporTab(proje: widget.proje, onSave: _save), KayitlarTab(proje: widget.proje, onSave: _save), NotlarTab(proje: widget.proje, onSave: _save)],
        )),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ÖZET TAB
// ═══════════════════════════════════════════════════════
class OzetTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const OzetTab({super.key, required this.proje, required this.onSave});
  @override
  State<OzetTab> createState() => _OzetTabState();
}

class _OzetTabState extends State<OzetTab> {
  void _editProje() {
    Navigator.push(context, _slideFull(_SantiyeDuzenleForm(
      proje: widget.proje,
      onSave: () async { await widget.onSave(); setState(() {}); },
    )));
  }

  void _yeniAsama() {
    final adC = TextEditingController();
    DateTime tarih = DateTime.now().add(const Duration(days: 30));
    _sheet(context, 'Aşama Ekle', (ctx) => StatefulBuilder(builder: (ctx2, ss) => Column(children: [
      _FormField(label: 'Aşama Adı *', icon: Icons.flag_rounded, ctrl: adC),
      const SizedBox(height: 12),
      _DateField(label: 'Hedef Tamamlanma Tarihi', value: tarih, onPick: (d) => ss(() => tarih = d)),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Ekle', onTap: () async {
        if (adC.text.isEmpty) { showToast(ctx, 'Aşama adı boş olamaz', tip: ToastTip.uyari); return; }
        widget.proje.asamalar.add(Asama(id: DateTime.now().millisecondsSinceEpoch.toString(), ad: adC.text, tarih: tarih));
        await widget.onSave(); Navigator.pop(ctx); setState(() {});
      }),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.proje;
    final net = p.toplamGelir - p.toplamGider;
    final butcePct = p.plananButce > 0 ? (p.toplamGider / p.plananButce).clamp(0.0, 1.5) : 0.0;
    final now = DateTime.now();
    // Bu ay gelir/gider
    final buAyGelir = p.gelirler.where((g) => g.tarih.year == now.year && g.tarih.month == now.month).fold(0.0, (s, g) => s + g.toplam);
    final buAyGider = p.giderler.where((g) => g.tarih.year == now.year && g.tarih.month == now.month).fold(0.0, (s, g) => s + g.toplam);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 60),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Net bilanço kart
        _NetCard(net: net, gelir: p.toplamGelir, gider: p.toplamGider),
        const SizedBox(height: 12),

        // Bütçe takip kartı
        if (p.plananButce > 0) FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Bütçe Kullanımı', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            Text('%${(butcePct * 100).toStringAsFixed(1)}', style: TextStyle(color: butcePct > 1 ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 6),
          Stack(children: [
            Container(height: 12, decoration: BoxDecoration(color: MobileTheme.border, borderRadius: BorderRadius.circular(6))),
            FractionallySizedBox(widthFactor: butcePct.clamp(0.0, 1.0), child: Container(height: 12, decoration: BoxDecoration(color: butcePct > 0.85 ? MobileTheme.danger : MobileTheme.success, borderRadius: BorderRadius.circular(6)))),
          ]),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Harcanan: ${formatSayi(p.toplamGider)} ₺', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
            Text('Planlanan: ${formatSayi(p.plananButce)} ₺', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
          ]),
          if (butcePct > 1) const Padding(padding: EdgeInsets.only(top: 6), child: Row(children: [Icon(Icons.warning_rounded, color: MobileTheme.danger, size: 14), SizedBox(width: 4), Expanded(child: Text('⚠ Bütçe aşıldı!', style: TextStyle(color: MobileTheme.danger, fontSize: 12, fontWeight: FontWeight.w700)))])),
        ])),
        if (p.plananButce > 0) const SizedBox(height: 12),

        // Bu ay özet
        FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Bu Ay Finansal Durum', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _MiniStat('BU AY GELİR', formatSayi(buAyGelir), MobileTheme.success)),
            const SizedBox(width: 1, height: 32, child: VerticalDivider(color: MobileTheme.border)),
            Expanded(child: _MiniStat('BU AY GİDER', formatSayi(buAyGider), MobileTheme.danger)),
          ]),
        ])),
        const SizedBox(height: 12),

        // Müşteri / İşveren bilgisi
        if (p.musteriAdi.isNotEmpty) FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Müşteri / İşveren', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const Icon(Icons.person_pin_rounded, color: MobileTheme.primary, size: 18),
          ]),
          const SizedBox(height: 8),
          _InfoRow('Ad', p.musteriAdi),
          if (p.musteriTel.isNotEmpty) _InfoRow('Telefon', p.musteriTel),
          if (p.musteriEmail.isNotEmpty) _InfoRow('E-posta', p.musteriEmail),
        ])),
        if (p.musteriAdi.isNotEmpty) const SizedBox(height: 12),

        // Gider dağılımı
        if (p.giderler.isNotEmpty) _GiderDagilimKart(p),
        if (p.giderler.isNotEmpty) const SizedBox(height: 12),

        // Özet istatistikler
        Row(children: [
          Expanded(child: _StatCard(label: 'Personel', value: p.isciler.length.toString(), icon: Icons.people_rounded, color: MobileTheme.primary)),
          const SizedBox(width: 10),
          Expanded(child: _StatCard(label: 'İşlem', value: (p.giderler.length + p.gelirler.length).toString(), icon: Icons.swap_horiz_rounded, color: MobileTheme.amber)),
          const SizedBox(width: 10),
          Expanded(child: _StatCard(label: 'Taşeron', value: p.taseronlar.length.toString(), icon: Icons.handyman_rounded, color: const Color(0xFF8B5CF6))),
        ]),
        const SizedBox(height: 20),

        // Aşamalar
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const _SectionHeader('Proje Takvimi & Aşamalar'),
          GestureDetector(onTap: _yeniAsama, child: const Icon(Icons.add_circle_rounded, color: MobileTheme.primary, size: 24)),
        ]),
        const SizedBox(height: 8),
        ...p.asamalar.map((a) => Dismissible(
          key: Key('asama_${a.id}'),
          direction: DismissDirection.endToStart,
          background: _SwipeDelBg(),
          onDismissed: (_) async { p.asamalar.remove(a); await widget.onSave(); setState(() {}); },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FrostedGlassCard(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), radius: 16, child: Row(children: [
              GestureDetector(
                onTap: () { a.isCompleted = !a.isCompleted; widget.onSave(); setState(() {}); },
                child: AnimatedContainer(duration: const Duration(milliseconds: 200),
                  width: 26, height: 26,
                  decoration: BoxDecoration(color: a.isCompleted ? MobileTheme.success.withValues(alpha: 0.15) : Colors.transparent, shape: BoxShape.circle, border: Border.all(color: a.isCompleted ? MobileTheme.success : MobileTheme.border, width: 2)),
                  child: a.isCompleted ? const Icon(Icons.check_rounded, size: 14, color: MobileTheme.success) : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.ad, style: TextStyle(fontWeight: FontWeight.w700, decoration: a.isCompleted ? TextDecoration.lineThrough : null, color: a.isCompleted ? MobileTheme.textMuted : MobileTheme.text)),
                Text(DateFormat('dd MMM yyyy', 'tr_TR').format(a.tarih), style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
              ])),
              if (a.isCompleted) const Icon(Icons.check_circle_rounded, color: MobileTheme.success, size: 18),
            ])),
          ),
        )),
        const SizedBox(height: 12),
        _SecondaryBtn(label: 'Şantiye Bilgilerini Düzenle', onTap: _editProje),
      ]),
    );
  }
}

class _GiderDagilimKart extends StatelessWidget {
  final Proje proje;
  const _GiderDagilimKart(this.proje);
  @override
  Widget build(BuildContext context) {
    final Map<String, double> cats = {};
    for (var g in proje.giderler) cats[g.kategori] = (cats[g.kategori] ?? 0) + g.toplam;
    final sorted = cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Gider Dağılımı', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      const SizedBox(height: 12),
      ...sorted.take(5).map((e) {
        final pct = proje.toplamGider == 0 ? 0.0 : e.value / proje.toplamGider;
        return Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(e.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            Text('${formatSayi(e.value)} ₺', style: const TextStyle(fontSize: 12, color: MobileTheme.danger, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 3),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, backgroundColor: MobileTheme.border, color: MobileTheme.primary, minHeight: 5)),
        ]));
      }),
    ]));
  }
}

// ═══════════════════════════════════════════════════════
// İŞLEMLER TAB (Gelir + Gider)
// ═══════════════════════════════════════════════════════
class IslemlerTab extends StatelessWidget {
  final Proje proje; final Future<void> Function() onSave;
  const IslemlerTab({super.key, required this.proje, required this.onSave});

  void _gelirEkle(BuildContext ctx) {
    final acC    = TextEditingController();
    final tutarC = TextEditingController();
    final notuC  = TextEditingController();
    final fatNoC = TextEditingController();
    String kategori = 'Hakediş';
    String odeme    = 'Banka / Havale';
    DateTime tarih  = DateTime.now();

    _sheet(ctx, 'Gelir / Tahsilat Ekle', (shCtx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _FormField(label: 'Açıklama *', icon: Icons.description_rounded, ctrl: acC),
      const SizedBox(height: 12),
      _FormField(label: 'Tutar (₺) *', icon: Icons.attach_money_rounded, ctrl: tutarC, keyboard: TextInputType.number),
      const SizedBox(height: 12),
      _DropdownField(label: 'Kategori', value: kategori, items: const ['Hakediş', 'İş Avansı', 'Kira Geliri', 'Malzeme Satışı', 'Sözleşme Ödemesi', 'Diğer'], onChanged: (v) => ss(() => kategori = v!)),
      const SizedBox(height: 12),
      _DropdownField(label: 'Tahsilat Yöntemi', value: odeme, items: const ['Nakit', 'Banka / Havale', 'Çek', 'Kredi Kartı'], onChanged: (v) => ss(() => odeme = v!)),
      const SizedBox(height: 12),
      _FormField(label: 'Fatura No (isteğe bağlı)', icon: Icons.receipt_rounded, ctrl: fatNoC),
      const SizedBox(height: 12),
      _DateField(label: 'Tahsilat Tarihi', value: tarih, onPick: (d) => ss(() => tarih = d)),
      const SizedBox(height: 12),
      _FormField(label: 'Notlar', icon: Icons.notes_rounded, ctrl: notuC, max: 3),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Geliri Kaydet', onTap: () async {
        if (acC.text.isEmpty || tutarC.text.isEmpty) { showToast(shCtx, 'Açıklama ve tutar zorunlu', tip: ToastTip.uyari); return; }
        final t = parsePara(tutarC.text);
        if (t <= 0) { showToast(shCtx, 'Geçerli bir tutar girin', tip: ToastTip.uyari); return; }
        proje.gelirler.add(GelirKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), tur: acC.text, aciklama: acC.text, kategori: kategori, miktar: 1, birimFiyat: t, tarih: tarih, notlar: notuC.text, faturaNo: fatNoC.text.isEmpty ? null : fatNoC.text, odemeYontemi: odeme));
        await onSave();
        Navigator.pop(shCtx);
        showToast(ctx, '+${formatSayi(t)} ₺ gelir eklendi.', tip: ToastTip.basari);
      }),
    ])));
  }

  void _giderEkle(BuildContext ctx) {
    final acC     = TextEditingController();
    final tutarC  = TextEditingController();
    final miktarC = TextEditingController(text: '1');
    final birimC  = TextEditingController(text: '1');
    final notuC   = TextEditingController();
    final fatNoC  = TextEditingController();
    String kategori = 'Malzeme';
    String odeme    = 'Nakit';
    DateTime tarih  = DateTime.now();

    _sheet(ctx, 'Gider / Fatura Ekle', (shCtx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _FormField(label: 'Açıklama / Fatura Konusu *', icon: Icons.description_rounded, ctrl: acC),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _FormField(label: 'Birim Fiyat (₺) *', icon: Icons.attach_money_rounded, ctrl: tutarC, keyboard: TextInputType.number)),
        const SizedBox(width: 10),
        SizedBox(width: 90, child: _FormField(label: 'Adet/Miktar', icon: Icons.numbers_rounded, ctrl: miktarC, keyboard: TextInputType.number)),
      ]),
      const SizedBox(height: 8),
      if (tutarC.text.isNotEmpty && miktarC.text.isNotEmpty)
        Align(alignment: Alignment.centerRight, child: Text('Toplam: ${formatSayi((parsePara(tutarC.text) * (double.tryParse(miktarC.text) ?? 1)))} ₺', style: const TextStyle(color: MobileTheme.amber, fontWeight: FontWeight.w700, fontSize: 13))),
      const SizedBox(height: 12),
      _DropdownField(label: 'Kategori', value: kategori, items: kGiderTurleri, onChanged: (v) => ss(() => kategori = v!)),
      const SizedBox(height: 12),
      _DropdownField(label: 'Ödeme Yöntemi', value: odeme, items: const ['Nakit', 'Banka / Havale', 'Çek', 'Kredi Kartı', 'Vadeli'], onChanged: (v) => ss(() => odeme = v!)),
      const SizedBox(height: 12),
      _FormField(label: 'Fatura / İrsaliye No', icon: Icons.receipt_rounded, ctrl: fatNoC),
      const SizedBox(height: 12),
      _DateField(label: 'İşlem Tarihi', value: tarih, onPick: (d) => ss(() => tarih = d)),
      const SizedBox(height: 12),
      _FormField(label: 'Notlar', icon: Icons.notes_rounded, ctrl: notuC, max: 3),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Gideri Kaydet', onTap: () async {
        if (acC.text.isEmpty || tutarC.text.isEmpty) { showToast(shCtx, 'Açıklama ve tutar zorunlu', tip: ToastTip.uyari); return; }
        final birim = parsePara(tutarC.text);
        final mkt   = double.tryParse(miktarC.text) ?? 1;
        if (birim <= 0) { showToast(shCtx, 'Geçerli bir tutar girin', tip: ToastTip.uyari); return; }
        proje.giderler.add(GiderKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), tur: acC.text, aciklama: notuC.text, kategori: kategori, miktar: mkt, birimFiyat: birim, tarih: tarih, notlar: notuC.text, faturaNo: fatNoC.text.isEmpty ? null : fatNoC.text, odemeYontemi: odeme));
        await onSave();
        Navigator.pop(shCtx);
        showToast(ctx, '-${formatSayi(birim * mkt)} ₺ gider eklendi.', tip: ToastTip.hata);
      }),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Expanded(child: _BigActionBtn(label: 'Gelir / Tahsilat İşle', icon: Icons.trending_up_rounded, color: MobileTheme.success, onTap: () => _gelirEkle(context))),
          const SizedBox(width: 12),
          Expanded(child: _BigActionBtn(label: 'Gider / Fatura İşle', icon: Icons.trending_down_rounded, color: MobileTheme.danger, onTap: () => _giderEkle(context))),
        ]),
        const SizedBox(height: 20),
        FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Toplam Gelir', style: TextStyle(color: MobileTheme.textMuted, fontSize: 13)),
            Text('+${formatSayi(proje.toplamGelir)} ₺', style: const TextStyle(color: MobileTheme.success, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Toplam Gider', style: TextStyle(color: MobileTheme.textMuted, fontSize: 13)),
            Text('-${formatSayi(proje.toplamGider)} ₺', style: const TextStyle(color: MobileTheme.danger, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(color: MobileTheme.border)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Net Kâr / Zarar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            Text('${formatSayi(proje.toplamGelir - proje.toplamGider)} ₺', style: TextStyle(color: (proje.toplamGelir - proje.toplamGider) >= 0 ? MobileTheme.success : MobileTheme.danger, fontWeight: FontWeight.w900, fontSize: 18)),
          ]),
        ])),
        const SizedBox(height: 12),
        const Text('Son işlemler için "Kayıtlar" sekmesini açın.', style: TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
      ]),
    );
  }
}

class _BigActionBtn extends StatelessWidget {
  final String label; final IconData icon; final Color color; final VoidCallback onTap;
  const _BigActionBtn({required this.label, required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withValues(alpha: 0.3))),
      child: Column(children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    ),
  );
}

// ═══════════════════════════════════════════════════════
// PERSONEL TAB
// ═══════════════════════════════════════════════════════
class PersonelTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const PersonelTab({super.key, required this.proje, required this.onSave});
  @override
  State<PersonelTab> createState() => _PersonelTabState();
}

class _PersonelTabState extends State<PersonelTab> {
  String _search = '';

  void _isciEkle() {
    final adC    = TextEditingController();
    final gorevC = TextEditingController();
    final maasC  = TextEditingController();
    final telC   = TextEditingController();
    DateTime giris = DateTime.now();
    _sheet(context, 'Personel Ekle', (ctx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _FormField(label: 'Ad Soyad *', icon: Icons.person_rounded, ctrl: adC),
      const SizedBox(height: 12),
      _FormField(label: 'Görev / Meslek *', icon: Icons.work_rounded, ctrl: gorevC),
      const SizedBox(height: 12),
      _FormField(label: 'Aylık Maaş (₺) *', icon: Icons.payments_rounded, ctrl: maasC, keyboard: TextInputType.number),
      const SizedBox(height: 12),
      _FormField(label: 'Telefon', icon: Icons.phone_rounded, ctrl: telC, keyboard: TextInputType.phone),
      const SizedBox(height: 12),
      _DateField(label: 'İşe Giriş Tarihi', value: giris, onPick: (d) => ss(() => giris = d)),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Personel Ekle', onTap: () async {
        if (adC.text.isEmpty || gorevC.text.isEmpty || maasC.text.isEmpty) { showToast(ctx, 'Ad, Görev ve Maaş zorunlu', tip: ToastTip.uyari); return; }
        widget.proje.isciler.add(Isci(id: DateTime.now().millisecondsSinceEpoch.toString(), adSoyad: adC.text, gorev: gorevC.text, aylikMaas: parsePara(maasC.text), iseGirisTarihi: giris));
        await widget.onSave();
        Navigator.pop(ctx); setState(() {});
        showToast(context, '${adC.text} eklendi.', tip: ToastTip.basari);
      }),
    ])));
  }

  void _maasOde(Isci i) {
    final tutarC = TextEditingController(text: i.aylikMaas.toStringAsFixed(0));
    final notC   = TextEditingController();
    String donem = DateFormat('MMMM yyyy', 'tr_TR').format(DateTime.now());
    String odeme = 'Banka / Havale';
    _sheet(context, 'Maaş Öde: ${i.adSoyad}', (ctx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _InfoRow('Görev', i.gorev),
      _InfoRow('İşe Giriş', DateFormat('dd MMM yyyy', 'tr_TR').format(i.iseGirisTarihi)),
      _InfoRow('Günlük Yevmiye', '${formatSayi(i.gunlukYevmiye)} ₺'),
      const SizedBox(height: 16),
      _FormField(label: 'Ödeme Dönemi', icon: Icons.calendar_today_rounded, ctrl: TextEditingController(text: donem)),
      const SizedBox(height: 12),
      _FormField(label: 'Ödenecek Tutar (₺)', icon: Icons.payments_rounded, ctrl: tutarC, keyboard: TextInputType.number),
      const SizedBox(height: 12),
      _DropdownField(label: 'Ödeme Yöntemi', value: odeme, items: const ['Nakit', 'Banka / Havale', 'Çek'], onChanged: (v) => ss(() => odeme = v!)),
      const SizedBox(height: 12),
      _FormField(label: 'Not (isteğe bağlı)', icon: Icons.notes_rounded, ctrl: notC),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Maaşı Öde', onTap: () async {
        final t = parsePara(tutarC.text);
        if (t <= 0) { showToast(ctx, 'Geçerli bir tutar girin', tip: ToastTip.uyari); return; }
        widget.proje.giderler.add(GiderKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), tur: '${i.adSoyad} Maaşı ($donem)', aciklama: notC.text, kategori: 'İşçilik / Maaş', miktar: 1, birimFiyat: t, tarih: DateTime.now(), odemeYontemi: odeme));
        await widget.onSave();
        Navigator.pop(ctx); setState(() {});
        showToast(context, '${i.adSoyad} maaşı ödendi.', tip: ToastTip.basari);
      }),
    ])));
  }

  void _puantajAc(Isci i) => Navigator.push(context, _slideFull(PuantajScreen(proje: widget.proje, isci: i, onSave: widget.onSave)));

  @override
  Widget build(BuildContext context) {
    final filtered = widget.proje.isciler.where((i) => i.adSoyad.toLowerCase().contains(_search.toLowerCase())).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(backgroundColor: MobileTheme.primary, onPressed: _isciEkle, icon: const Icon(Icons.person_add_rounded, color: Colors.white), label: const Text('Personel Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _SearchField(hint: 'Personel ara...', onChanged: (v) => setState(() => _search = v))),
        Expanded(child: filtered.isEmpty
          ? _Empty('Henüz personel eklenmedi.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: filtered.length,
              itemBuilder: (ctx, idx) {
                final i = filtered[idx];
                final kaz = widget.proje.puantajKazanilanlar(i.id);
                final gunler = kaz['gunler'] ?? 0.0;
                return Padding(padding: const EdgeInsets.only(bottom: 10), child: Dismissible(
                  key: Key('isci_${i.id}'),
                  direction: DismissDirection.endToStart,
                  confirmDismiss: (_) => showConfirm(context, title: 'Personel Çıkar', message: '${i.adSoyad} şantiyeden çıkarılacak.'),
                  onDismissed: (_) async { widget.proje.isciler.remove(i); await widget.onSave(); setState(() {}); },
                  background: _SwipeDelBg(),
                  child: FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      CircleAvatar(radius: 22, backgroundColor: MobileTheme.primary.withValues(alpha: 0.15), child: Text(i.adSoyad[0].toUpperCase(), style: const TextStyle(color: MobileTheme.primary, fontWeight: FontWeight.w900, fontSize: 17))),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(i.adSoyad, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(i.gorev, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${formatSayi(i.aylikMaas)} ₺/ay', style: const TextStyle(fontWeight: FontWeight.w800, color: MobileTheme.primary)),
                        Text('${gunler.toStringAsFixed(1)} gün bu ay', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                      ]),
                    ]),
                    const SizedBox(height: 12),
                    const Divider(color: MobileTheme.border, height: 1),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _OutlineBtn(label: 'Puantaj', icon: Icons.calendar_month_rounded, color: MobileTheme.primary, onTap: () => _puantajAc(i))),
                      const SizedBox(width: 8),
                      Expanded(child: _OutlineBtn(label: 'Maaş Öde', icon: Icons.payments_rounded, color: MobileTheme.success, onTap: () => _maasOde(i))),
                    ]),
                  ])),
                ));
              },
            ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PUANTAJ SCREEN
// ═══════════════════════════════════════════════════════
class PuantajScreen extends StatefulWidget {
  final Proje proje; final Isci isci; final Future<void> Function() onSave;
  const PuantajScreen({super.key, required this.proje, required this.isci, required this.onSave});
  @override
  State<PuantajScreen> createState() => _PuantajState();
}
class _PuantajState extends State<PuantajScreen> {
  late DateTime _ay;
  @override
  void initState() { super.initState(); _ay = DateTime(DateTime.now().year, DateTime.now().month); }

  bool _dateEq(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  int _gunSayisi() => DateTime(_ay.year, _ay.month + 1, 0).day;

  PuantajKaydi? _bul(int gun) {
    final d = DateTime(_ay.year, _ay.month, gun);
    try { return widget.proje.puantajlar.firstWhere((p) => p.isciId == widget.isci.id && _dateEq(p.tarih, d)); } catch (_) { return null; }
  }

  void _toggle(int gun) {
    final d = DateTime(_ay.year, _ay.month, gun);
    final m = _bul(gun);
    setState(() {
      if (m == null) widget.proje.puantajlar.add(PuantajKaydi(id: '${widget.isci.id}_${d.millisecondsSinceEpoch}', isciId: widget.isci.id, tarih: d, durum: PuantajDurum.tamGun));
      else m.durum = PuantajDurum.values[(m.durum.index + 1) % 3];
    });
    widget.onSave();
  }

  Color _renk(PuantajDurum? d) { if (d == null) return MobileTheme.border; switch (d) { case PuantajDurum.tamGun: return MobileTheme.success; case PuantajDurum.yarimGun: return MobileTheme.amber; case PuantajDurum.gelmedi: return MobileTheme.danger; } }
  String _harf(PuantajDurum? d) { if (d == null) return '–'; switch (d) { case PuantajDurum.tamGun: return 'T'; case PuantajDurum.yarimGun: return 'Y'; case PuantajDurum.gelmedi: return 'G'; } }

  @override
  Widget build(BuildContext context) {
    final sinir = _gunSayisi();
    double toplam = 0;
    for (int g = 1; g <= sinir; g++) toplam += _bul(g)?.kazanilan ?? 0;
    final hesap = toplam * widget.isci.gunlukYevmiye;

    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: Text('Puantaj: ${widget.isci.adSoyad}')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(icon: const Icon(Icons.chevron_left_rounded, size: 28), onPressed: () => setState(() => _ay = DateTime(_ay.year, _ay.month - 1))),
          Text(DateFormat('MMMM yyyy', 'tr_TR').format(_ay), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          IconButton(icon: const Icon(Icons.chevron_right_rounded, size: 28), onPressed: () => setState(() => _ay = DateTime(_ay.year, _ay.month + 1))),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FrostedGlassCard(radius: 16, padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _PuantajStat('Çalışılan', '${toplam.toStringAsFixed(1)} gün', MobileTheme.primary),
          _PuantajStat('Hesaplanan', '${formatSayi(hesap)} ₺', MobileTheme.success),
          _PuantajStat('Yevmiye', '${formatSayi(widget.isci.gunlukYevmiye)} ₺', MobileTheme.textMuted),
        ]))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _PuantajLegend(MobileTheme.success, 'T = Tam Gün'),
          _PuantajLegend(MobileTheme.amber, 'Y = Yarım Gün'),
          _PuantajLegend(MobileTheme.danger, 'G = Gelmedi'),
        ])),
        // Weekday headers
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: ['Pt','Sa','Ça','Pe','Cu','Ct','Pz'].map((g) => Expanded(child: Center(child: Text(g, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w700))))).toList())),
        Expanded(child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 5, mainAxisSpacing: 5, childAspectRatio: 0.85),
          itemCount: sinir,
          itemBuilder: (_, i) {
            final gun = i + 1;
            final k = _bul(gun);
            final c = _renk(k?.durum);
            return GestureDetector(
              onTap: () => _toggle(gun),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8), border: Border.all(color: c, width: k != null ? 1.5 : 0.8)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('$gun', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(_harf(k?.durum), style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 11)),
                ]),
              ),
            );
          },
        )),
      ]),
    );
  }
}

class _PuantajStat extends StatelessWidget {
  final String label, value; final Color color;
  const _PuantajStat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: color)),
    Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
  ]);
}

class _PuantajLegend extends StatelessWidget {
  final Color color; final String text;
  const _PuantajLegend(this.color, this.text);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 4),
    Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
  ]);
}

// ═══════════════════════════════════════════════════════
// TAŞERON TAB
// ═══════════════════════════════════════════════════════
class TaseronTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const TaseronTab({super.key, required this.proje, required this.onSave});
  @override
  State<TaseronTab> createState() => _TaseronTabState();
}
class _TaseronTabState extends State<TaseronTab> {
  void _ekle() {
    final adC  = TextEditingController();
    final isC  = TextEditingController();
    final sozC = TextEditingController();
    final telC = TextEditingController();
    _sheet(context, 'Taşeron Ekle', (ctx) => Column(children: [
      _FormField(label: 'Firma Adı *', icon: Icons.business_rounded, ctrl: adC),
      const SizedBox(height: 12),
      _FormField(label: 'İş Konusu / Hacmi *', icon: Icons.handyman_rounded, ctrl: isC),
      const SizedBox(height: 12),
      _FormField(label: 'Sözleşme Tutarı (₺) *', icon: Icons.receipt_long_rounded, ctrl: sozC, keyboard: TextInputType.number),
      const SizedBox(height: 12),
      _FormField(label: 'Telefon', icon: Icons.phone_rounded, ctrl: telC, keyboard: TextInputType.phone),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Taşeron Ekle', onTap: () async {
        if (adC.text.isEmpty || isC.text.isEmpty || sozC.text.isEmpty) { showToast(ctx, 'Firma adı, iş konusu ve sözleşme tutarı zorunlu', tip: ToastTip.uyari); return; }
        widget.proje.taseronlar.add(Taseron(id: DateTime.now().millisecondsSinceEpoch.toString(), firmaAdi: adC.text, isHacmi: isC.text, sozlesmeTutari: parsePara(sozC.text)));
        await widget.onSave();
        Navigator.pop(ctx); setState(() {});
        showToast(context, '${adC.text} eklendi.', tip: ToastTip.basari);
      }),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(backgroundColor: MobileTheme.primary, onPressed: _ekle, icon: const Icon(Icons.add, color: Colors.white), label: const Text('Taşeron Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      body: widget.proje.taseronlar.isEmpty
        ? _Empty('Henüz taşeron eklenmedi.')
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: widget.proje.taseronlar.length,
            itemBuilder: (ctx, i) {
              final t = widget.proje.taseronlar[i];
              final pct = t.sozlesmeTutari == 0 ? 0.0 : (t.odenenTutar / t.sozlesmeTutari).clamp(0.0, 1.0);
              return Padding(padding: const EdgeInsets.only(bottom: 12), child: Dismissible(
                key: Key('taseron_${t.id}'),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) => showConfirm(context, title: 'Taşeronu Sil', message: '"${t.firmaAdi}" silinecek.'),
                onDismissed: (_) async { widget.proje.taseronlar.remove(t); await widget.onSave(); setState(() {}); },
                background: _SwipeDelBg(),
                child: FrostedGlassCard(padding: const EdgeInsets.all(20), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFF8B5CF6).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.handyman_rounded, color: Color(0xFF8B5CF6), size: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.firmaAdi, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(t.isHacmi, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
                    ])),
                  ]),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Sözleşme: ${formatSayi(t.sozlesmeTutari)} ₺', style: const TextStyle(fontSize: 12, color: MobileTheme.textMuted)),
                    Text('Ödenen: ${formatSayi(t.odenenTutar)} ₺', style: const TextStyle(fontSize: 12, color: MobileTheme.success, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, backgroundColor: MobileTheme.border, color: const Color(0xFF8B5CF6), minHeight: 8)),
                  const SizedBox(height: 6),
                  Text('Kalan: ${formatSayi(t.sozlesmeTutari - t.odenenTutar)} ₺ (%${((1 - pct) * 100).toStringAsFixed(0)})', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                  const SizedBox(height: 14),
                  _OutlineBtn(label: 'Hakediş Fişi Oluştur', icon: Icons.receipt_long_rounded, color: const Color(0xFF8B5CF6), onTap: () => Navigator.push(ctx, _slideFull(HakedisScreen(proje: widget.proje, taseron: t, onSave: widget.onSave)))),
                  if (t.hakedisler.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('${t.hakedisler.length} önceki hakediş fişi', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                  ],
                ])),
              ));
            },
          ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// HAKEDİŞ SCREEN
// ═══════════════════════════════════════════════════════
class HakedisScreen extends StatefulWidget {
  final Proje proje; final Taseron taseron; final Future<void> Function() onSave;
  const HakedisScreen({super.key, required this.proje, required this.taseron, required this.onSave});
  @override
  State<HakedisScreen> createState() => _HakedisState();
}

class _HakedisState extends State<HakedisScreen> {
  final _donemC = TextEditingController(text: DateFormat('MMMM yyyy', 'tr_TR').format(DateTime.now()));
  final _acC    = TextEditingController();
  final _tutarC = TextEditingController();
  final _notC   = TextEditingController();
  double _ilerleme = 0.5, _teminat = 0.05, _avans = 0;
  final List<HakedisKalem> _kalemler = [];
  bool _kesinti = false;

  double get _brut => _kalemler.where((k) => !k.kesintimi).fold(0.0, (s, k) => s + k.tutar);
  double get _topKesinti => _kalemler.where((k) => k.kesintimi).fold(0.0, (s, k) => s + k.tutar) + (_brut * _teminat) + _avans;
  double get _net => _brut - _topKesinti;

  void _addKalem() {
    if (_acC.text.isEmpty || _tutarC.text.isEmpty) return;
    setState(() { _kalemler.add(HakedisKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), aciklama: _acC.text, tutar: parsePara(_tutarC.text), kesintimi: _kesinti)); _acC.clear(); _tutarC.clear(); });
  }

  void _kaydet() async {
    if (_donemC.text.isEmpty || _kalemler.isEmpty) { showToast(context, 'Dönem ve en az 1 kalem giriniz.', tip: ToastTip.uyari); return; }
    final h = HakedisOdeme(id: DateTime.now().millisecondsSinceEpoch.toString(), tarih: DateTime.now(), taseronId: widget.taseron.id, donem: _donemC.text, ilerlemePct: _ilerleme, teminatKesintisi: _teminat, avansMahsubu: _avans, kalemler: List.from(_kalemler), notlar: _notC.text);
    widget.taseron.hakedisler.add(h);
    widget.taseron.odenenTutar += _net;
    widget.proje.giderler.add(GiderKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), tur: '${widget.taseron.firmaAdi} – Hakediş (${_donemC.text})', aciklama: _notC.text, kategori: 'Taşeron', miktar: 1, birimFiyat: _net, tarih: DateTime.now()));
    await widget.onSave();
    showToast(context, 'Hakediş fişi oluşturuldu. Net: ${formatSayi(_net)} ₺', tip: ToastTip.basari);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: Text('Hakediş – ${widget.taseron.firmaAdi}', overflow: TextOverflow.ellipsis)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Genel Bilgiler', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 12),
          _FormField(label: 'Dönem (örn: Nisan 2025)', icon: Icons.calendar_month_rounded, ctrl: _donemC),
          const SizedBox(height: 10),
          Text('İlerleme: %${(_ilerleme * 100).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Slider(value: _ilerleme, onChanged: (v) => setState(() => _ilerleme = v), activeColor: MobileTheme.primary, inactiveColor: MobileTheme.border),
          Text('Teminat Kesintisi: %${(_teminat * 100).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Slider(value: _teminat, max: 0.15, divisions: 15, onChanged: (v) => setState(() => _teminat = v), activeColor: MobileTheme.danger, inactiveColor: MobileTheme.border),
          _FormField(label: 'Avans Mahsubu (₺)', icon: Icons.remove_circle_outline_rounded, ctrl: TextEditingController(text: _avans.toStringAsFixed(0)), keyboard: TextInputType.number),
        ])),
        const SizedBox(height: 12),
        FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Hakediş Kalemleri', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _FormField(label: 'Kalem / Açıklama', icon: Icons.label_rounded, ctrl: _acC)),
            const SizedBox(width: 8),
            SizedBox(width: 100, child: _FormField(label: 'Tutar ₺', icon: Icons.attach_money_rounded, ctrl: _tutarC, keyboard: TextInputType.number)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Switch(value: _kesinti, onChanged: (v) => setState(() => _kesinti = v), activeColor: MobileTheme.danger),
            Text(_kesinti ? 'Kesinti kalemi' : 'Hakediş kalemi', style: TextStyle(color: _kesinti ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w600)),
            const Spacer(),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _kesinti ? MobileTheme.danger : MobileTheme.success, minimumSize: const Size(60, 36)), onPressed: _addKalem, child: const Text('Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          ]),
          if (_kalemler.isNotEmpty) ...[
            const Divider(color: MobileTheme.border),
            ..._kalemler.map((k) => Dismissible(
              key: Key(k.id),
              onDismissed: (_) => setState(() => _kalemler.remove(k)),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                Icon(k.kesintimi ? Icons.remove_circle_rounded : Icons.add_circle_rounded, color: k.kesintimi ? MobileTheme.danger : MobileTheme.success, size: 16),
                const SizedBox(width: 8),
                Expanded(child: Text(k.aciklama, style: const TextStyle(fontWeight: FontWeight.w600))),
                Text('${k.kesintimi ? "-" : "+"}${formatSayi(k.tutar)} ₺', style: TextStyle(color: k.kesintimi ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w700)),
              ])),
            )),
          ],
        ])),
        const SizedBox(height: 12),
        FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(16), child: Column(children: [
          _HRow('Brüt Hakediş', _brut, MobileTheme.success),
          _HRow('Teminat (%${(_teminat*100).toStringAsFixed(0)})', -(_brut * _teminat), MobileTheme.danger),
          if (_avans > 0) _HRow('Avans Mahsubu', -_avans, MobileTheme.danger),
          const Divider(color: MobileTheme.border),
          _HRow('NET ÖDENECEk', _net, _net >= 0 ? Colors.white : MobileTheme.danger, big: true),
        ])),
        const SizedBox(height: 12),
        _FormField(label: 'Notlar', icon: Icons.notes_rounded, ctrl: _notC, max: 3),
        const SizedBox(height: 20),
        _PrimaryBtn(label: 'Hakediş Fişini Kaydet', onTap: _kaydet),
      ])),
    );
  }
}

class _HRow extends StatelessWidget {
  final String label; final double val; final Color color; final bool big;
  const _HRow(this.label, this.val, this.color, {this.big = false});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(color: big ? MobileTheme.text : MobileTheme.textMuted, fontWeight: big ? FontWeight.w900 : FontWeight.w600, fontSize: big ? 14 : 12)),
      Text('${formatSayi(val.abs())} ₺', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: big ? 18 : 14)),
    ]),
  );
}

// ═══════════════════════════════════════════════════════
// MALZEME TALEBİ TAB
// ═══════════════════════════════════════════════════════
class MalzemeTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const MalzemeTab({super.key, required this.proje, required this.onSave});
  @override
  State<MalzemeTab> createState() => _MalzemeTabState();
}
class _MalzemeTabState extends State<MalzemeTab> {
  void _yeniTalep() {
    final adC    = TextEditingController();
    final miktarC = TextEditingController();
    final fiyatC  = TextEditingController();
    final notC    = TextEditingController();
    String birim = 'Adet';
    _sheet(context, 'Malzeme Talebi Oluştur', (ctx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _FormField(label: 'Malzeme Adı *', icon: Icons.inventory_rounded, ctrl: adC),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _FormField(label: 'Miktar *', icon: Icons.numbers_rounded, ctrl: miktarC, keyboard: TextInputType.number)),
        const SizedBox(width: 10),
        Expanded(child: _DropdownField(label: 'Birim', value: birim, items: const ['Adet', 'Ton', 'Kg', 'm²', 'm³', 'm', 'Litre', 'Tüp', 'Kamyon'], onChanged: (v) => ss(() => birim = v!))),
      ]),
      const SizedBox(height: 12),
      _FormField(label: 'Tahmini Birim Fiyat (₺)', icon: Icons.attach_money_rounded, ctrl: fiyatC, keyboard: TextInputType.number),
      const SizedBox(height: 6),
      if (miktarC.text.isNotEmpty && fiyatC.text.isNotEmpty)
        Align(alignment: Alignment.centerRight, child: Text('Tahmini Toplam: ${formatSayi((double.tryParse(miktarC.text) ?? 0) * parsePara(fiyatC.text))} ₺', style: const TextStyle(color: MobileTheme.amber, fontWeight: FontWeight.w700, fontSize: 12))),
      const SizedBox(height: 12),
      _FormField(label: 'Açıklama / Gerekçe', icon: Icons.notes_rounded, ctrl: notC, max: 2),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Talep Gönder', onTap: () async {
        if (adC.text.isEmpty || miktarC.text.isEmpty) { showToast(ctx, 'Malzeme adı ve miktar zorunlu', tip: ToastTip.uyari); return; }
        widget.proje.malzemeTalepleri.add(MalzemeTalebi(id: DateTime.now().millisecondsSinceEpoch.toString(), malzemeAdi: adC.text, birim: birim, miktar: double.tryParse(miktarC.text) ?? 0, tahminiMaliyet: parsePara(fiyatC.text), aciklama: notC.text, olusturma: DateTime.now()));
        await widget.onSave(); Navigator.pop(ctx); setState(() {});
        showToast(context, '${adC.text} talebi gönderildi. Onay bekleniyor.', tip: ToastTip.bilgi);
      }),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    final patron = currentRole == 'Patron';
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(backgroundColor: MobileTheme.primary, onPressed: _yeniTalep, icon: const Icon(Icons.add, color: Colors.white), label: const Text('Talep Oluştur', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      body: widget.proje.malzemeTalepleri.isEmpty
        ? _Empty('Henüz malzeme talebi yok.')
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: widget.proje.malzemeTalepleri.length,
            itemBuilder: (ctx, i) {
              final t = widget.proje.malzemeTalepleri[i];
              final durumRenk = t.durum == TalepDurum.onaylandi ? MobileTheme.success : (t.durum == TalepDurum.reddedildi ? MobileTheme.danger : MobileTheme.amber);
              final durumText = ['Onay Bekliyor', 'Onaylandı', 'Reddedildi'][t.durum.index];
              return Padding(padding: const EdgeInsets.only(bottom: 10), child: FrostedGlassCard(padding: const EdgeInsets.all(18), radius: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(t.malzemeAdi, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                  _Badge(durumText, durumRenk),
                ]),
                const SizedBox(height: 6),
                Text('${t.miktar} ${t.birim} • Tahmini: ${formatSayi(t.toplamMaliyet)} ₺', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
                Text(DateFormat('dd MMM HH:mm', 'tr_TR').format(t.olusturma), style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                if (t.aciklama.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.aciklama, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12))),
                if (patron && t.durum == TalepDurum.bekliyor) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _OutlineBtn(label: 'Onayla & Gidere İşle', icon: Icons.check_rounded, color: MobileTheme.success, onTap: () async {
                      t.durum = TalepDurum.onaylandi;
                      widget.proje.giderler.add(GiderKalem(id: DateTime.now().millisecondsSinceEpoch.toString(), tur: '${t.malzemeAdi} (Malzeme Alımı)', aciklama: t.aciklama, kategori: 'Malzeme', miktar: t.miktar, birimFiyat: t.tahminiMaliyet, tarih: DateTime.now()));
                      await widget.onSave(); setState(() {});
                      showToast(context, 'Onaylandı ve gidere eklendi.', tip: ToastTip.basari);
                    })),
                    const SizedBox(width: 8),
                    _OutlineBtn(label: 'Reddet', icon: Icons.close_rounded, color: MobileTheme.danger, onTap: () async { t.durum = TalepDurum.reddedildi; await widget.onSave(); setState(() {}); }),
                  ]),
                ],
              ])));
            },
          ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// GÜNLÜK RAPOR TAB
// ═══════════════════════════════════════════════════════
class GunlukRaporTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const GunlukRaporTab({super.key, required this.proje, required this.onSave});
  @override
  State<GunlukRaporTab> createState() => _GunlukRaporTabState();
}
class _GunlukRaporTabState extends State<GunlukRaporTab> {
  void _yeniRapor() {
    final ilerlemeC = TextEditingController();
    final engelC    = TextEditingController();
    final ustaSC    = TextEditingController(text: '0');
    final kepceSC   = TextEditingController(text: '0');
    final vincSC    = TextEditingController(text: '0');
    String hava = 'Acik';
    DateTime tarih = DateTime.now();
    _sheet(context, 'Günlük Şantiye Raporu', (ctx) => StatefulBuilder(builder: (gCtx, ss) => Column(children: [
      _DateField(label: 'Rapor Tarihi', value: tarih, onPick: (d) => ss(() => tarih = d)),
      const SizedBox(height: 12),
      _DropdownField(label: 'Hava Durumu', value: hava, items: const ['Acik', 'Bulutlu', 'Yagmurlu', 'Karli', 'Firtina'], onChanged: (v) => ss(() => hava = v!)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _FormField(label: 'Usta Sayısı', icon: Icons.people_rounded, ctrl: ustaSC, keyboard: TextInputType.number)),
        const SizedBox(width: 8),
        Expanded(child: _FormField(label: 'Kepçe', icon: Icons.agriculture_rounded, ctrl: kepceSC, keyboard: TextInputType.number)),
        const SizedBox(width: 8),
        Expanded(child: _FormField(label: 'Vinç', icon: Icons.precision_manufacturing_rounded, ctrl: vincSC, keyboard: TextInputType.number)),
      ]),
      const SizedBox(height: 12),
      _FormField(label: 'İlerleme Notu *', icon: Icons.edit_note_rounded, ctrl: ilerlemeC, max: 3),
      const SizedBox(height: 12),
      _FormField(label: 'Engel / Mücbir Sebep', icon: Icons.warning_rounded, ctrl: engelC, max: 2),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Raporu Kaydet', onTap: () async {
        if (ilerlemeC.text.isEmpty) { showToast(gCtx, 'İlerleme notu zorunlu', tip: ToastTip.uyari); return; }
        widget.proje.gunlukRaporlar.add(GunlukRapor(id: DateTime.now().millisecondsSinceEpoch.toString(), tarih: tarih, havalaDurumu: hava, ustaSayisi: int.tryParse(ustaSC.text) ?? 0, kepceSayisi: int.tryParse(kepceSC.text) ?? 0, vincSayisi: int.tryParse(vincSC.text) ?? 0, ilerlemeNotu: ilerlemeC.text, engelNotlar: engelC.text));
        await widget.onSave(); Navigator.pop(gCtx); setState(() {});
        showToast(context, 'Günlük rapor kaydedildi.', tip: ToastTip.basari);
      }),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    final raporlar = [...widget.proje.gunlukRaporlar]..sort((a, b) => b.tarih.compareTo(a.tarih));
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(backgroundColor: MobileTheme.primary, onPressed: _yeniRapor, icon: const Icon(Icons.edit_note_rounded, color: Colors.white), label: const Text('Rapor Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      body: raporlar.isEmpty
        ? _Empty('Henüz günlük rapor girilmedi.')
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: raporlar.length,
            itemBuilder: (_, i) {
              final r = raporlar[i];
              final havaIcon = r.havalaDurumu == 'Acik' ? Icons.wb_sunny_rounded : r.havalaDurumu.contains('Yag') ? Icons.water_drop_rounded : r.havalaDurumu.contains('Kar') ? Icons.ac_unit_rounded : r.havalaDurumu.contains('Fir') ? Icons.thunderstorm_rounded : Icons.cloud_rounded;
              return Padding(padding: const EdgeInsets.only(bottom: 10), child: Dismissible(
                key: Key('rapor_${r.id}'),
                direction: DismissDirection.endToStart,
                onDismissed: (_) async { widget.proje.gunlukRaporlar.remove(r); await widget.onSave(); setState(() {}); },
                background: _SwipeDelBg(),
                child: FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(DateFormat('dd MMMM yyyy, EEEE', 'tr_TR').format(r.tarih), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                    Icon(havaIcon, color: MobileTheme.amber, size: 18),
                    const SizedBox(width: 4),
                    Text(r.havalaDurumu, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    if (r.ustaSayisi > 0) _InfoChip(Icons.people_rounded, '${r.ustaSayisi} usta'),
                    if (r.kepceSayisi > 0) _InfoChip(Icons.agriculture_rounded, '${r.kepceSayisi} kepçe'),
                    if (r.vincSayisi > 0) _InfoChip(Icons.precision_manufacturing_rounded, '${r.vincSayisi} vinç'),
                  ]),
                  const SizedBox(height: 8),
                  Text(r.ilerlemeNotu, style: const TextStyle(fontSize: 13, height: 1.4)),
                  if (r.engelNotlar.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.warning_rounded, color: MobileTheme.danger, size: 14),
                    const SizedBox(width: 4),
                    Expanded(child: Text(r.engelNotlar, style: const TextStyle(color: MobileTheme.danger, fontSize: 12))),
                  ])),
                ])),
              ));
            },
          ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon; final String text;
  const _InfoChip(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: MobileTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8), border: Border.all(color: MobileTheme.border)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 11, color: MobileTheme.primary), const SizedBox(width: 4), Text(text, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w600))]),
  );
}

// ═══════════════════════════════════════════════════════
// KAYITLAR TAB (tüm gelir+gider, arama, süz)
// ═══════════════════════════════════════════════════════
class KayitlarTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const KayitlarTab({super.key, required this.proje, required this.onSave});
  @override
  State<KayitlarTab> createState() => _KayitlarTabState();
}
class _KayitlarTabState extends State<KayitlarTab> {
  String _search = '';
  String _filter = 'Tümü'; // 'Tümü', 'Gelir', 'Gider'

  @override
  Widget build(BuildContext context) {
    List<dynamic> kayitlar = [];
    if (_filter != 'Gider') kayitlar.addAll(widget.proje.gelirler);
    if (_filter != 'Gelir') kayitlar.addAll(widget.proje.giderler);
    kayitlar.sort((a, b) { dynamic da = a; dynamic db = b; return db.tarih.compareTo(da.tarih); });
    if (_search.isNotEmpty) kayitlar = kayitlar.where((k) { dynamic dk = k; return dk.tur.toLowerCase().contains(_search.toLowerCase()); }).toList();

    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: _SearchField(hint: 'Kayıt ara...', onChanged: (v) => setState(() => _search = v))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Row(children: ['Tümü', 'Gelir', 'Gider'].map((f) => Padding(padding: const EdgeInsets.only(right: 8), child: GestureDetector(
        onTap: () => setState(() => _filter = f),
        child: AnimatedContainer(duration: const Duration(milliseconds: 150), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7), decoration: BoxDecoration(color: _filter == f ? MobileTheme.primary : MobileTheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _filter == f ? MobileTheme.primary : MobileTheme.border)),
          child: Text(f, style: TextStyle(color: _filter == f ? Colors.white : MobileTheme.textMuted, fontWeight: FontWeight.w700, fontSize: 12))),
      ))).toList())),
      Expanded(child: kayitlar.isEmpty
        ? _Empty('Kayıt bulunamadı.')
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 60),
            itemCount: kayitlar.length,
            itemBuilder: (ctx, i) {
              dynamic a = kayitlar[i];
              bool isGelir = a is GelirKalem;
              return Padding(padding: const EdgeInsets.only(bottom: 8), child: Dismissible(
                key: Key('kayit_${a.id}'),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) => showConfirm(context, title: 'Kaydı Sil', message: 'Bu işlem geri alınamaz.'),
                onDismissed: (_) async {
                  if (isGelir) widget.proje.gelirler.remove(a);
                  else widget.proje.giderler.remove(a);
                  await widget.onSave(); setState(() {});
                  showToast(context, 'Kayıt silindi.', tip: ToastTip.bilgi);
                },
                background: _SwipeDelBg(),
                child: FrostedGlassCard(padding: const EdgeInsets.all(14), radius: 16, child: Row(children: [
                  Container(width: 36, height: 36, decoration: BoxDecoration(color: (isGelir ? MobileTheme.success : MobileTheme.danger).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(isGelir ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: isGelir ? MobileTheme.success : MobileTheme.danger, size: 18)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.tur, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Text('${a.kategori}${a.odemeYontemi != null ? " • ${a.odemeYontemi}" : ""} • ${DateFormat("dd.MM.yy HH:mm").format(a.tarih)}', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 10)),
                    if (a.faturaNo != null && a.faturaNo!.isNotEmpty) Text('Fatura: ${a.faturaNo}', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 10)),
                  ])),
                  Text('${isGelir ? "+" : "-"}${formatSayi(a.toplam)} ₺', style: TextStyle(color: isGelir ? MobileTheme.success : MobileTheme.danger, fontWeight: FontWeight.w800, fontSize: 14)),
                ])),
              ));
            },
          ),
      ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════
// YENİ ŞANTİYE FORMU (tam ekran)
// ═══════════════════════════════════════════════════════
class _YeniSantiyeForm extends StatefulWidget {
  final Future<void> Function(Proje) onSave;
  const _YeniSantiyeForm({required this.onSave});
  @override
  State<_YeniSantiyeForm> createState() => _YeniSantiyeFormState();
}
class _YeniSantiyeFormState extends State<_YeniSantiyeForm> {
  final _adC      = TextEditingController();
  final _yeriC    = TextEditingController();
  final _butceC   = TextEditingController();
  final _mustC    = TextEditingController();
  final _mustTelC = TextEditingController();
  final _mustMailC = TextEditingController();
  final _notC     = TextEditingController();
  String _durum   = 'Planlama';
  DateTime _bas   = DateTime.now();
  DateTime? _bit;
  bool _loading   = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: const Text('Yeni Şantiye Ekle')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _SectionHeader('Temel Bilgiler'),
          const SizedBox(height: 10),
          _FormField(label: 'Şantiye Adı *', icon: Icons.location_city_rounded, ctrl: _adC),
          const SizedBox(height: 12),
          _FormField(label: 'Lokasyon / Adres', icon: Icons.location_on_rounded, ctrl: _yeriC),
          const SizedBox(height: 12),
          _DropdownField(label: 'Proje Durumu', value: _durum, items: kDurumlar, onChanged: (v) => setState(() => _durum = v!)),
          const SizedBox(height: 12),
          _FormField(label: 'Toplam Bütçe (₺)', icon: Icons.account_balance_wallet_rounded, ctrl: _butceC, keyboard: TextInputType.number),
          const SizedBox(height: 12),
          _DateField(label: 'Başlangıç Tarihi', value: _bas, onPick: (d) => setState(() => _bas = d)),
          const SizedBox(height: 12),
          _BitisSecici(value: _bit, onPick: (d) => setState(() => _bit = d), onClear: () => setState(() => _bit = null)),
          const SizedBox(height: 24),
          const _SectionHeader('Müşteri / İşveren'),
          const SizedBox(height: 10),
          _FormField(label: 'Ad Soyad / Firma', icon: Icons.person_rounded, ctrl: _mustC),
          const SizedBox(height: 12),
          _FormField(label: 'Telefon', icon: Icons.phone_rounded, ctrl: _mustTelC, keyboard: TextInputType.phone),
          const SizedBox(height: 12),
          _FormField(label: 'E-Posta', icon: Icons.email_rounded, ctrl: _mustMailC, keyboard: TextInputType.emailAddress),
          const SizedBox(height: 24),
          const _SectionHeader('Ek Bilgi'),
          const SizedBox(height: 10),
          _FormField(label: 'Şantiye Notları', icon: Icons.notes_rounded, ctrl: _notC, max: 4),
          const SizedBox(height: 32),
          _loading
            ? const Center(child: CircularProgressIndicator(color: MobileTheme.primary))
            : _PrimaryBtn(label: 'Şantiye Oluştur', onTap: () async {
                if (_adC.text.trim().isEmpty) { showToast(context, 'Şantiye adı zorunlu!', tip: ToastTip.uyari); return; }
                setState(() => _loading = true);
                final proje = Proje(
                  ad: _adC.text.trim(), colorIndex: DateTime.now().millisecondsSinceEpoch % 8,
                  durum: _durum, lokasyon: _yeriC.text, plananButce: parsePara(_butceC.text),
                  musteriAdi: _mustC.text, musteriTel: _mustTelC.text, musteriEmail: _mustMailC.text,
                  notlar: _notC.text, baslangicTarihi: _bas, bitisTarihi: _bit,
                );
                await widget.onSave(proje);
                setState(() => _loading = false);
                Navigator.pop(context);
                showToast(context, '${proje.ad} oluşturuldu!', tip: ToastTip.basari);
              }),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ŞANTİYE DÜZENLE FORMU (tam ekran)
// ═══════════════════════════════════════════════════════
class _SantiyeDuzenleForm extends StatefulWidget {
  final Proje proje;
  final Future<void> Function() onSave;
  const _SantiyeDuzenleForm({required this.proje, required this.onSave});
  @override
  State<_SantiyeDuzenleForm> createState() => _SantiyeDuzenleFormState();
}
class _SantiyeDuzenleFormState extends State<_SantiyeDuzenleForm> {
  late TextEditingController _adC, _yeriC, _butceC, _mustC, _mustTelC, _mustMailC, _notC;
  late String _durum;
  late DateTime? _bit;

  @override
  void initState() {
    super.initState();
    final p = widget.proje;
    _adC       = TextEditingController(text: p.ad);
    _yeriC     = TextEditingController(text: p.lokasyon);
    _butceC    = TextEditingController(text: p.plananButce > 0 ? p.plananButce.toStringAsFixed(0) : '');
    _mustC     = TextEditingController(text: p.musteriAdi);
    _mustTelC  = TextEditingController(text: p.musteriTel);
    _mustMailC = TextEditingController(text: p.musteriEmail);
    _notC      = TextEditingController(text: p.notlar);
    _durum     = p.durum;
    _bit       = p.bitisTarihi;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: const Text('Şantiye Düzenle')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _SectionHeader('Temel Bilgiler'),
          const SizedBox(height: 10),
          _FormField(label: 'Şantiye Adı *', icon: Icons.location_city_rounded, ctrl: _adC),
          const SizedBox(height: 12),
          _FormField(label: 'Lokasyon / Adres', icon: Icons.location_on_rounded, ctrl: _yeriC),
          const SizedBox(height: 12),
          _DropdownField(label: 'Proje Durumu', value: _durum, items: kDurumlar, onChanged: (v) => setState(() => _durum = v!)),
          const SizedBox(height: 12),
          _FormField(label: 'Toplam Bütçe (₺)', icon: Icons.account_balance_wallet_rounded, ctrl: _butceC, keyboard: TextInputType.number),
          const SizedBox(height: 12),
          _BitisSecici(value: _bit, onPick: (d) => setState(() => _bit = d), onClear: () => setState(() => _bit = null)),
          const SizedBox(height: 24),
          const _SectionHeader('Müşteri / İşveren'),
          const SizedBox(height: 10),
          _FormField(label: 'Ad Soyad / Firma', icon: Icons.person_rounded, ctrl: _mustC),
          const SizedBox(height: 12),
          _FormField(label: 'Telefon', icon: Icons.phone_rounded, ctrl: _mustTelC, keyboard: TextInputType.phone),
          const SizedBox(height: 12),
          _FormField(label: 'E-Posta', icon: Icons.email_rounded, ctrl: _mustMailC, keyboard: TextInputType.emailAddress),
          const SizedBox(height: 24),
          const _SectionHeader('Ek Bilgi'),
          const SizedBox(height: 10),
          _FormField(label: 'Şantiye Notları', icon: Icons.notes_rounded, ctrl: _notC, max: 4),
          const SizedBox(height: 32),
          _PrimaryBtn(label: 'Değişiklikleri Kaydet', onTap: () async {
            if (_adC.text.trim().isEmpty) { showToast(context, 'Şantiye adı zorunlu!', tip: ToastTip.uyari); return; }
            widget.proje.ad = _adC.text.trim();
            widget.proje.lokasyon = _yeriC.text;
            widget.proje.durum = _durum;
            widget.proje.plananButce = parsePara(_butceC.text);
            widget.proje.musteriAdi = _mustC.text;
            widget.proje.musteriTel = _mustTelC.text;
            widget.proje.musteriEmail = _mustMailC.text;
            widget.proje.notlar = _notC.text;
            widget.proje.bitisTarihi = _bit;
            await widget.onSave();
            Navigator.pop(context);
            showToast(context, 'Şantiye güncellendi.', tip: ToastTip.basari);
          }),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

// Bitiş tarihi seçici helper widget
class _BitisSecici extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final VoidCallback onClear;
  const _BitisSecici({required this.value, required this.onPick, required this.onClear});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () async {
      final d = await showDatePicker(context: context, initialDate: value ?? DateTime.now().add(const Duration(days: 180)), firstDate: DateTime(2020), lastDate: DateTime(2035), builder: (ctx, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: MobileTheme.primary)), child: child!));
      if (d != null) onPick(d);
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(color: MobileTheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: MobileTheme.border)),
      child: Row(children: [
        const Icon(Icons.event_rounded, color: MobileTheme.textMuted, size: 18),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Planlanan Bitiş Tarihi', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
          Text(value != null ? DateFormat('dd MMM yyyy', 'tr_TR').format(value!) : 'Seçiniz (isteğe bağlı)', style: TextStyle(fontWeight: value != null ? FontWeight.w700 : FontWeight.w400, color: value != null ? MobileTheme.text : MobileTheme.textMuted, fontSize: 14)),
        ]),
        if (value != null) ...[const Spacer(), GestureDetector(onTap: onClear, child: const Icon(Icons.close_rounded, color: MobileTheme.textMuted, size: 18))],
      ]),
    ),
  );
}

// ═══════════════════════════════════════════════════════
// NOTLAR TAB
// ═══════════════════════════════════════════════════════
class NotlarTab extends StatefulWidget {
  final Proje proje; final Future<void> Function() onSave;
  const NotlarTab({super.key, required this.proje, required this.onSave});
  @override
  State<NotlarTab> createState() => _NotlarTabState();
}
class _NotlarTabState extends State<NotlarTab> {
  final _notC = TextEditingController();
  bool _editing = false;

  @override
  void initState() { super.initState(); _notC.text = widget.proje.notlar; }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: MobileTheme.primary,
        onPressed: () async {
          if (_editing) { widget.proje.notlar = _notC.text; await widget.onSave(); showToast(context, 'Not kaydedildi.', tip: ToastTip.basari); }
          setState(() => _editing = !_editing);
        },
        icon: Icon(_editing ? Icons.save_rounded : Icons.edit_rounded, color: Colors.white),
        label: Text(_editing ? 'Kaydet' : 'Düzenle', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(widget.proje.ad, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
            _DurumChip(widget.proje.durum),
          ]),
          if (widget.proje.lokasyon.isNotEmpty) ...[const SizedBox(height: 4), Row(children: [const Icon(Icons.location_on_rounded, size: 13, color: MobileTheme.textMuted), const SizedBox(width: 4), Expanded(child: Text(widget.proje.lokasyon, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12)))])],
          if (widget.proje.bitisTarihi != null) ...[const SizedBox(height: 4), Row(children: [
            const Icon(Icons.event_rounded, size: 13, color: MobileTheme.textMuted), const SizedBox(width: 4),
            Text('Bitiş: ${DateFormat("dd MMM yyyy", "tr_TR").format(widget.proje.bitisTarihi!)}', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
            const SizedBox(width: 8),
            if (DateTime.now().isAfter(widget.proje.bitisTarihi!)) const Text('GECİKTİ!', style: TextStyle(color: MobileTheme.danger, fontWeight: FontWeight.w800, fontSize: 11)),
          ])],
        ])),
        const SizedBox(height: 16),
        const _SectionHeader('Şantiye Notları'),
        const SizedBox(height: 8),
        Expanded(child: _editing
          ? Container(
              decoration: BoxDecoration(color: MobileTheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: MobileTheme.primary, width: 1.5)),
              child: TextField(
                controller: _notC, maxLines: null, expands: true,
                style: const TextStyle(fontSize: 14, height: 1.6),
                decoration: const InputDecoration(contentPadding: EdgeInsets.all(16), border: InputBorder.none, hintText: 'Şantiyeye ait notlar...\n\nÖrnek:\n- Teslim tarihi öne alındı\n- Belediye ruhsat onayı bekleniyor', hintStyle: TextStyle(color: MobileTheme.textMuted, fontSize: 13)),
              ),
            )
          : GestureDetector(
              onTap: () => setState(() => _editing = true),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(color: MobileTheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: MobileTheme.border)),
                padding: const EdgeInsets.all(16),
                child: widget.proje.notlar.isEmpty
                  ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.sticky_note_2_rounded, size: 48, color: MobileTheme.border),
                      SizedBox(height: 12),
                      Text('Henüz not eklenmedi.\nDüzenle tuşuna basarak not girebilirsiniz.', textAlign: TextAlign.center, style: TextStyle(color: MobileTheme.textMuted, fontSize: 13)),
                    ])
                  : Text(widget.proje.notlar, style: const TextStyle(fontSize: 14, height: 1.6)),
              ),
            ),
        ),
      ])),
    );
  }
}

// ═══════════════════════════════════════════════════════
// CARİ HESAPLAR
// ═══════════════════════════════════════════════════════
class CariHesaplarScreen extends StatefulWidget {
  final List<CariHesap> hesaplar;
  final Future<void> Function() onSave;
  const CariHesaplarScreen({super.key, required this.hesaplar, required this.onSave});
  @override
  State<CariHesaplarScreen> createState() => _CariHesaplarState();
}
class _CariHesaplarState extends State<CariHesaplarScreen> {
  String _search = '';

  void _yeni() {
    final adC   = TextEditingController();
    final katC  = TextEditingController(text: 'Genel');
    final telC  = TextEditingController();
    _sheet(context, 'Tedarikçi / Cari Ekle', (ctx) => Column(children: [
      _FormField(label: 'Firma Adı *', icon: Icons.business_rounded, ctrl: adC),
      const SizedBox(height: 12),
      _FormField(label: 'Kategori (Beton, Demir, ...)', icon: Icons.category_rounded, ctrl: katC),
      const SizedBox(height: 12),
      _FormField(label: 'Telefon', icon: Icons.phone_rounded, ctrl: telC, keyboard: TextInputType.phone),
      const SizedBox(height: 24),
      _PrimaryBtn(label: 'Cari Ekle', onTap: () async {
        if (adC.text.isEmpty) { showToast(ctx, 'Firma adı zorunlu', tip: ToastTip.uyari); return; }
        widget.hesaplar.add(CariHesap(id: DateTime.now().millisecondsSinceEpoch.toString(), firmaAdi: adC.text, kategori: katC.text, telefon: telC.text));
        await widget.onSave(); Navigator.pop(ctx); setState(() {});
      }),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.hesaplar.where((h) => h.firmaAdi.toLowerCase().contains(_search.toLowerCase())).toList();
    double toplamBorc = widget.hesaplar.fold(0.0, (s, h) => s + h.bakiye);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Cari Hesaplar'), actions: [IconButton(icon: const Icon(Icons.add_circle_rounded, color: MobileTheme.primary, size: 28), onPressed: _yeni)]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Toplam Net Borç', style: TextStyle(color: MobileTheme.textMuted, fontSize: 12)),
            Text('${formatSayi(toplamBorc)} ₺', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: toplamBorc > 0 ? MobileTheme.danger : MobileTheme.success)),
          ]),
          Text('${widget.hesaplar.length} tedarikçi', style: const TextStyle(color: MobileTheme.textMuted)),
        ]))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: _SearchField(hint: 'Tedarikçi ara...', onChanged: (v) => setState(() => _search = v))),
        Expanded(child: filtered.isEmpty
          ? _Empty('Henüz cari hesap eklenmedi.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final h = filtered[i];
                return Padding(padding: const EdgeInsets.only(bottom: 10), child: GestureDetector(
                  onTap: () => Navigator.push(context, _slideFull(CariDetayScreen(hesap: h, onSave: widget.onSave))).then((_) => setState(() {})),
                  child: FrostedGlassCard(padding: const EdgeInsets.all(16), radius: 20, child: Row(children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(color: MobileTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.business_rounded, color: MobileTheme.primary, size: 22)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(h.firmaAdi, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      Text('${h.kategori} • ${h.hareketler.length} hareket', style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                      if (h.telefon.isNotEmpty) Text(h.telefon, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${formatSayi(h.bakiye)} ₺', style: TextStyle(color: h.bakiye > 0 ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w900, fontSize: 16)),
                      Text(h.bakiye > 0 ? 'Borçlu' : 'Alacaklı', style: TextStyle(color: h.bakiye > 0 ? MobileTheme.danger : MobileTheme.success, fontSize: 10)),
                    ]),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, color: MobileTheme.textMuted, size: 18),
                  ])),
                ));
              },
            ),
        ),
      ]),
    );
  }
}

class CariDetayScreen extends StatefulWidget {
  final CariHesap hesap; final Future<void> Function() onSave;
  const CariDetayScreen({super.key, required this.hesap, required this.onSave});
  @override
  State<CariDetayScreen> createState() => _CariDetayState();
}
class _CariDetayState extends State<CariDetayScreen> {
  void _hareket(bool borcMu) {
    final acC   = TextEditingController();
    final tutC  = TextEditingController();
    DateTime tarih = DateTime.now();
    _sheet(context, borcMu ? 'Borç Ekle' : 'Ödeme Ekle', (ctx) => StatefulBuilder(builder: (_, ss) => Column(children: [
      _FormField(label: 'Açıklama *', icon: Icons.description_rounded, ctrl: acC),
      const SizedBox(height: 12),
      _FormField(label: 'Tutar (₺) *', icon: Icons.attach_money_rounded, ctrl: tutC, keyboard: TextInputType.number),
      const SizedBox(height: 12),
      _DateField(label: 'İşlem Tarihi', value: tarih, onPick: (d) => ss(() => tarih = d)),
      const SizedBox(height: 24),
      _PrimaryBtn(label: borcMu ? 'Borç Ekle' : 'Ödeme Kaydet', onTap: () async {
        if (acC.text.isEmpty || tutC.text.isEmpty) { showToast(ctx, 'Açıklama ve tutar zorunlu', tip: ToastTip.uyari); return; }
        final t = parsePara(tutC.text);
        if (t <= 0) { showToast(ctx, 'Geçerli bir tutar girin', tip: ToastTip.uyari); return; }
        widget.hesap.hareketler.add(CariHareket(id: DateTime.now().millisecondsSinceEpoch.toString(), tarih: tarih, aciklama: acC.text, tutar: t, borcMu: borcMu));
        await widget.onSave(); Navigator.pop(ctx); setState(() {});
      }),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    final hareketler = [...widget.hesap.hareketler]..sort((a, b) => b.tarih.compareTo(a.tarih));
    return Scaffold(
      backgroundColor: MobileTheme.background,
      appBar: AppBar(title: Text(widget.hesap.firmaAdi)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: Row(children: [
          Expanded(child: FrostedGlassCard(radius: 16, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Borç', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11)), Text('${formatSayi(widget.hesap.toplamBorc)} ₺', style: const TextStyle(color: MobileTheme.danger, fontWeight: FontWeight.w900, fontSize: 18))]))),
          const SizedBox(width: 10),
          Expanded(child: FrostedGlassCard(radius: 16, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Ödeme', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11)), Text('${formatSayi(widget.hesap.toplamOdeme)} ₺', style: const TextStyle(color: MobileTheme.success, fontWeight: FontWeight.w900, fontSize: 18))]))),
          const SizedBox(width: 10),
          Expanded(child: FrostedGlassCard(radius: 16, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Bakiye', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11)), Text('${formatSayi(widget.hesap.bakiye)} ₺', style: TextStyle(color: widget.hesap.bakiye > 0 ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w900, fontSize: 18))]))),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Row(children: [
          Expanded(child: _OutlineBtn(label: 'Borç Ekle', icon: Icons.add_rounded, color: MobileTheme.danger, onTap: () => _hareket(true))),
          const SizedBox(width: 12),
          Expanded(child: _OutlineBtn(label: 'Ödeme Ekle', icon: Icons.check_rounded, color: MobileTheme.success, onTap: () => _hareket(false))),
        ])),
        Expanded(child: hareketler.isEmpty
          ? _Empty('Henüz hareket yok.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: hareketler.length,
              itemBuilder: (_, i) {
                final h = hareketler[i];
                return Padding(padding: const EdgeInsets.only(bottom: 8), child: Dismissible(
                  key: Key('cari_${h.id}'),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) async { widget.hesap.hareketler.remove(h); await widget.onSave(); setState(() {}); },
                  background: _SwipeDelBg(),
                  child: FrostedGlassCard(padding: const EdgeInsets.all(14), radius: 14, child: Row(children: [
                    Container(width: 32, height: 32, decoration: BoxDecoration(color: (h.borcMu ? MobileTheme.danger : MobileTheme.success).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)), child: Icon(h.borcMu ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, color: h.borcMu ? MobileTheme.danger : MobileTheme.success, size: 16)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(h.aciklama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(DateFormat('dd MMM yyyy', 'tr_TR').format(h.tarih), style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11)),
                    ])),
                    Text('${h.borcMu ? "+" : "-"}${formatSayi(h.tutar)} ₺', style: TextStyle(color: h.borcMu ? MobileTheme.danger : MobileTheme.success, fontWeight: FontWeight.w800)),
                  ])),
                ));
              },
            ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PROFİL EKRANI
// ═══════════════════════════════════════════════════════
class ProfilScreen extends StatefulWidget {
  final VoidCallback onReset;
  const ProfilScreen({super.key, required this.onReset});
  @override
  State<ProfilScreen> createState() => _ProfilState();
}
class _ProfilState extends State<ProfilScreen> {
  @override
  Widget build(BuildContext context) {
    bool hasSub = LocalStorage.hasSubscription;
    bool isCancelled = LocalStorage.isSubscriptionCancelled;
    DateTime? trialStart = LocalStorage.trialStartDate;
    int kalan = trialStart != null ? (3 - DateTime.now().difference(trialStart).inDays).clamp(0, 3) : 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Profil & Ayarlar')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 120), children: [
        // AVATAR
        Center(child: Column(children: [
          Container(width: 80, height: 80, decoration: BoxDecoration(gradient: const LinearGradient(colors: [MobileTheme.primary, Color(0xFFFF7A45)]), shape: BoxShape.circle), child: Center(child: Text(currentUserEmail.isNotEmpty ? currentUserEmail[0].toUpperCase() : 'K', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white)))),
          const SizedBox(height: 12),
          Text(currentUserEmail.isEmpty ? 'kullanici@example.com' : currentUserEmail, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          _Badge(currentRole, currentRole == 'Patron' ? MobileTheme.primary : MobileTheme.amber),
          const SizedBox(height: 16),
        ])),
        // LİSANS KARTI
        FrostedGlassCard(radius: 20, padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Lisans Durumu', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 12),
          Row(children: [
            Icon(hasSub ? Icons.verified_rounded : Icons.hourglass_top_rounded, color: hasSub ? MobileTheme.success : MobileTheme.amber, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(hasSub ? (isCancelled ? 'Aktif – İptal Planlandı' : 'Premium Aktif') : 'Deneme Sürümü ($kalan gün kaldı)', style: TextStyle(fontWeight: FontWeight.w800, color: hasSub ? MobileTheme.success : MobileTheme.amber))),
          ]),
          if (!hasSub && kalan <= 1) ...[const SizedBox(height: 8), const Text('Süreniz dolmak üzere! Erişimi kaybetmemek için plan seçin.', style: TextStyle(color: MobileTheme.danger, fontSize: 12))],
          const SizedBox(height: 14),
          if (hasSub && !isCancelled)
            _OutlineBtn(label: 'Aboneliği İptal Et (Gelecek Ay)', icon: Icons.cancel_rounded, color: MobileTheme.danger, onTap: () async {
              final ok = await showConfirm(context, title: 'Aboneliği İptal Et', message: 'Bu ay ücretlendirildiniz. Aboneliğiniz gelecek fatura döneminden itibaren iptal edilecek.');
              if (ok) { await LocalStorage.setSubscriptionCancelled(true); setState(() {}); showToast(context, 'İptal planlandı.', tip: ToastTip.bilgi); }
            }),
          if (!hasSub) _PrimaryBtn(label: 'Plan Seç', onTap: () => Navigator.push(context, _slideFull(const SubscriptionScreen()))),
        ])),
        const SizedBox(height: 12),
        // AYARLAR
        _MenuTile(icon: Icons.upgrade_rounded, label: 'Plan Yükselt', onTap: () => Navigator.push(context, _slideFull(const SubscriptionScreen()))),
        _MenuTile(icon: Icons.notifications_rounded, label: 'Bildirimler', onTap: () => showToast(context, 'Bildirim ayarları yakında', tip: ToastTip.bilgi)),
        _MenuTile(icon: Icons.security_rounded, label: 'Güvenlik & Şifre', onTap: () => showToast(context, 'Şifre güncelleme yakında', tip: ToastTip.bilgi)),
        _MenuTile(icon: Icons.help_outline_rounded, label: 'Yardım & SSS', onTap: () => showToast(context, 'destek@dallastakip.com', tip: ToastTip.bilgi)),
        const SizedBox(height: 12),
        // ÇIKIŞ
        _OutlineBtn(label: 'Çıkış Yap', icon: Icons.logout_rounded, color: MobileTheme.textMuted, onTap: widget.onReset),
        const SizedBox(height: 8),
        const Center(child: Text('Dallas İnşaat Takip v1.0.0', style: TextStyle(color: MobileTheme.textMuted, fontSize: 11))),
      ]),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon; final String label; final VoidCallback onTap;
  const _MenuTile({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    leading: Container(width: 38, height: 38, decoration: BoxDecoration(color: MobileTheme.surface, borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: MobileTheme.primary, size: 20)),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    trailing: const Icon(Icons.chevron_right, color: MobileTheme.textMuted),
    onTap: onTap,
  );
}

// ═══════════════════════════════════════════════════════
// REUSABLE WIDGETS
// ═══════════════════════════════════════════════════════
class _PrimaryBtn extends StatelessWidget {
  final String label; final VoidCallback onTap;
  final IconData? icon;
  const _PrimaryBtn({required this.label, required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 56,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFF8534), Color(0xFFD05F0A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: MobileTheme.primary.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 8)],
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 0.2)),
        ]),
      ),
    ),
  );
}

class _SecondaryBtn extends StatelessWidget {
  final String label; final VoidCallback onTap;
  const _SecondaryBtn({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 54,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: MobileTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MobileTheme.borderAlt),
        ),
        child: Center(child: Text(label, style: const TextStyle(color: MobileTheme.text, fontWeight: FontWeight.w700, fontSize: 15))),
      ),
    ),
  );
}

class _OutlineBtn extends StatelessWidget {
  final String label; final IconData icon; final Color color; final VoidCallback onTap;
  const _OutlineBtn({required this.label, required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    ),
  );
}

class _FormField extends StatelessWidget {
  final String label; final IconData icon; final TextEditingController? ctrl;
  final TextInputType? keyboard; final bool? obs; final Widget? suffix;
  final String? Function(String?)? validator; final int max;
  const _FormField({required this.label, required this.icon, this.ctrl, this.keyboard, this.obs, this.suffix, this.validator, this.max = 1});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: MobileTheme.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: MobileTheme.border),
    ),
    child: TextFormField(
      controller: ctrl, keyboardType: keyboard, obscureText: obs ?? false,
      maxLines: max, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: MobileTheme.text),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: MobileTheme.textMuted, fontSize: 12, fontWeight: FontWeight.w500),
        floatingLabelStyle: const TextStyle(color: MobileTheme.primary, fontSize: 11, fontWeight: FontWeight.w700),
        prefixIcon: Icon(icon, color: MobileTheme.textMuted, size: 17),
        suffixIcon: suffix, border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        errorStyle: const TextStyle(color: MobileTheme.danger, fontSize: 11),
      ),
    ),
  );
}

class _DropdownField extends StatelessWidget {
  final String label, value; final List<String> items; final ValueChanged<String?> onChanged;
  const _DropdownField({required this.label, required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(color: MobileTheme.surfaceAlt, borderRadius: BorderRadius.circular(14), border: Border.all(color: MobileTheme.border)),
    child: DropdownButtonHideUnderline(child: DropdownButton<String>(
      value: value, isExpanded: true,
      dropdownColor: MobileTheme.elevated,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: MobileTheme.textMuted),
      hint: Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 13)),
      style: const TextStyle(color: MobileTheme.text, fontWeight: FontWeight.w600, fontSize: 14),
      items: items.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: onChanged,
    )),
  );
}

class _DateField extends StatelessWidget {
  final String label; final DateTime value; final ValueChanged<DateTime> onPick;
  const _DateField({required this.label, required this.value, required this.onPick});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () async {
      final d = await showDatePicker(context: context, initialDate: value, firstDate: DateTime(2020), lastDate: DateTime(2035), builder: (ctx, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: MobileTheme.primary, surface: MobileTheme.elevated)), child: child!));
      if (d != null) onPick(d);
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(color: MobileTheme.surfaceAlt, borderRadius: BorderRadius.circular(14), border: Border.all(color: MobileTheme.border)),
      child: Row(children: [
        Container(width: 34, height: 34, decoration: BoxDecoration(color: MobileTheme.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.calendar_today_rounded, color: MobileTheme.primary, size: 16)),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(DateFormat('dd MMM yyyy', 'tr_TR').format(value), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: MobileTheme.text)),
        ]),
        const Spacer(),
        const Icon(Icons.chevron_right_rounded, color: MobileTheme.textMuted, size: 16),
      ]),
    ),
  );
}

class _SearchField extends StatelessWidget {
  final String hint; final ValueChanged<String> onChanged;
  const _SearchField({required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: MobileTheme.surfaceAlt, borderRadius: BorderRadius.circular(14), border: Border.all(color: MobileTheme.border)),
    child: TextField(
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14, color: MobileTheme.text),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: MobileTheme.textMuted, fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, color: MobileTheme.textMuted, size: 19),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 3, height: 16, decoration: BoxDecoration(gradient: MobileTheme.primaryGradient, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 8),
    Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 0.1, color: MobileTheme.text)),
  ]);
}

class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    Text(label, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 12, fontWeight: FontWeight.w500)),
    Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: MobileTheme.text)),
  ]));
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(48), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 72, height: 72, decoration: BoxDecoration(color: MobileTheme.surfaceAlt, borderRadius: BorderRadius.circular(24), border: Border.all(color: MobileTheme.border)),
      child: const Icon(Icons.inbox_rounded, size: 36, color: MobileTheme.borderAlt)),
    const SizedBox(height: 16),
    Text(text, textAlign: TextAlign.center, style: const TextStyle(color: MobileTheme.textMuted, fontSize: 14, height: 1.5)),
  ])));
}

class _SwipeDelBg extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFFEF4444)], begin: Alignment.centerLeft, end: Alignment.centerRight),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.delete_rounded, color: Colors.white, size: 22),
      SizedBox(height: 2),
      Text('Sil', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
    ]),
  );
}

// ─── HELPERS ────────────────────────────────────────────────────────────────
String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Bu alan zorunlu' : null;

PageRouteBuilder<T> _slide<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, __, ___) => _Bg(child: page),
  transitionsBuilder: (_, a, __, child) => SlideTransition(position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeInOutCubic)), child: child),
  transitionDuration: const Duration(milliseconds: 350),
);

// Full-screen pages that already have their own Scaffold (avoid double Scaffold grey areas)
PageRouteBuilder<T> _slideFull<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, __, ___) => page,
  transitionsBuilder: (_, a, __, child) => SlideTransition(position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeInOutCubic)), child: child),
  transitionDuration: const Duration(milliseconds: 350),
);

void _sheet(BuildContext context, String title, Widget Function(BuildContext) builder) {
  showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: (ctx) => AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: MobileTheme.elevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: MobileTheme.borderAlt, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Row(children: [
            Container(width: 3, height: 20, decoration: BoxDecoration(gradient: MobileTheme.primaryGradient, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: MobileTheme.text)),
          ])),
          const SizedBox(height: 4),
          Flexible(child: SingleChildScrollView(child: Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 40), child: builder(ctx)))),
        ]),
      ),
    ),
  );
}

const List<String> kGiderTurleri = [
  'Malzeme', 'Hazır Beton', 'Demir / Çelik', 'Kalıp', 'Seramik / Kaplama',
  'Çatı', 'Elektrik', 'Sıhhi Tesisat', 'İşçilik / Maaş', 'Nakliye',
  'Kira / Makine', 'Taşeron', 'İdari Gider', 'Vergi / Harç', 'Diğer',
];
>>>>>>> fcc10c9891c0739bba374397f57d33b07bede99e

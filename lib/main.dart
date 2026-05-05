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

  @override
  void initState() {
    super.initState();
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

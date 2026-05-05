import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'purchase_service.dart';
import 'auth_service.dart';
import 'terms_of_service_screen.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class PlansView extends StatefulWidget {
  final bool isForced;
  const PlansView({super.key, this.isForced = false});

  @override
  State<PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<PlansView> {
  Offerings? _offerings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPackages();
    FirebaseAnalytics.instance.logEvent(name: 'paket_incelendi');
  }

  // RevenueCat panelinde 'Current/Default' olarak işaretlenmemiş paketleri bulmak için Fallback (Kurtarıcı) Metot
  Offering? get _activeOffering {
    final currentOfferings = _offerings;
    if (currentOfferings == null) return null;

    // 1. Öncelikle doğrudan 'default' id'sine sahip olanı kontrol et
    final defaultOffering = currentOfferings.all['default'];
    if (defaultOffering != null &&
        defaultOffering.availablePackages.isNotEmpty) {
      return defaultOffering;
    }

    // 2. 'Current' olarak işaretlenen varsa onu kullan
    final currentOffering = currentOfferings.current;
    if (currentOffering != null &&
        currentOffering.availablePackages.isNotEmpty) {
      return currentOffering;
    }

    // 3. Hiçbiri yoksa ilk bulduğu dolu paketi getir
    for (var offering in currentOfferings.all.values) {
      if (offering.availablePackages.isNotEmpty) {
        return offering;
      }
    }
    return null;
  }

  Future<void> _fetchPackages() async {
    setState(() => _isLoading = true);
    final offerings = await PaymentService.instance.fetchOfferings();
    if (mounted) {
      setState(() {
        _offerings = offerings;
        _isLoading = false;
      });
    }
  }

  Future<void> _purchasePackage(Package package) async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    final userId = auth.user?.uid;

    if (userId == null) {
      setState(() => _isLoading = false);
      return;
    }

    final success = await PaymentService.instance.purchasePackage(
      package,
      userId,
    );

    if (success) {
      // Satın alma başarılıysa Firestore senkronizasyonu tetiklenir
      await PaymentService.instance.syncSubscription(userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Abonelik başarıyla başlatıldı, harika iş!"),
            backgroundColor: Colors.green,
          ),
        );
        // Satın alma bitiminde en başa (Ana sayfaya) geri dönüyoruz.
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } else {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Satın alma işlemi başarısız veya iptal edildi."),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final activeOffering = _activeOffering;
    final packages = activeOffering?.availablePackages ?? [];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Premium'a Yükselt",
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
        automaticallyImplyLeading: !widget.isForced,
        actions: widget.isForced
            ? [
                IconButton(
                  icon: const Icon(Icons.logout, color: Color(0xFF1E3A8A)),
                  onPressed: () => context.read<AuthProvider>().signOut(),
                ),
              ]
            : null,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
            )
          : packages.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Şu anda uygun paket bulunamadı.\n(İnternet bağlantınızı kontrol edin)",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: _fetchPackages,
                    icon: const Icon(Icons.refresh, color: Color(0xFF1E3A8A)),
                    label: const Text(
                      "Tekrar Dene",
                      style: TextStyle(color: Color(0xFF1E3A8A)),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: packages.length,
                    itemBuilder: (context, index) {
                      final package = packages[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 24),
                        color: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 12,
                        shadowColor: const Color(
                          0xFF1E3A8A,
                        ).withValues(alpha: 0.2),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Text(
                                package.storeProduct.title,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1E3A8A),
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                package.storeProduct.priceString,
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                package.storeProduct.description,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Color(0xFF1E3A8A),
                                  fontWeight: FontWeight.w900,
                                  height: 1.4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 32),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF1E3A8A),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 18,
                                    ),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () => _purchasePackage(package),
                                  child: Text(
                                    auth.isWithinTrial
                                        ? "3 Gün Ücretsiz Dene"
                                        : "Hemen Başla",
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: 16.0,
                      left: 24,
                      right: 24,
                    ),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TermsOfServiceScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        "Kullanım Şartları ve Mesafeli Satış Sözleşmesi",
                        style: TextStyle(
                          color: Color(0xFF1E3A8A),
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

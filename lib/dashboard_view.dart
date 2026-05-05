import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'main.dart';
import 'auth_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'app_models.dart';
import 'settings_view.dart';
import 'insaatlar_view.dart';
import 'monthly_reports_view.dart';
import 'plans_view.dart';
import 'app_drawer.dart';
import 'notification_service.dart';
import 'gider_ekle_view.dart';
import 'gelir_ekle_view.dart';
import 'ui_utils.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _selectedIndex = 0;
  double _usdRate = 32.45;
  double _eurRate = 35.12;
  String _chartFilter = 'Aylık'; // 'Haftalık' veya 'Aylık'

  // Dinleyicilerin (Stream) her setState/render'da yeniden oluşturulmasını (Ram şişmesini) engellemek için önbelleğe alıyoruz.
  late Stream<QuerySnapshot> _tasksStream;
  late Stream<QuerySnapshot> _projectsStream;

  @override
  void initState() {
    super.initState();
    _fetchCurrencyRates();

    final auth = context.read<AuthProvider>();
    final uid = auth.userModel!.uid;

    _tasksStream = FirebaseFirestore.instance
        .collection('tasks')
        .where('uID', isEqualTo: uid)
        .orderBy('dueDate')
        .snapshots();

    _projectsStream = FirebaseFirestore.instance
        .collection('projects')
        .where('team', arrayContains: uid)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Future<void> _fetchCurrencyRates() async {
    try {
      final res = await http.get(
        Uri.parse('https://api.exchangerate-api.com/v4/latest/USD'),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final tryRate = data['rates']['TRY'] ?? 32.45;
        final eurRate = data['rates']['EUR'] ?? 0.92;
        setState(() {
          _usdRate = tryRate;
          _eurRate = tryRate / eurRate;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final currentUser = auth.userModel;

    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 4 Ana Sekme: Dashboard, Şantiyeler, Finans, Ayarlar
    final List<Widget> pages = [
      _buildDashboardContent(context, auth, currentUser),
      const InsaatlarView(),
      const MonthlyReportsView(),
      const SettingsView(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_getAppBarTitle(auth.userName)),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none),
            onPressed: () {
              HapticFeedback.lightImpact();
            },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          HapticFeedback.lightImpact();

          // ZORUNLU ABONELİK KİLİDİ: Şantiye (1), Finans (2)
          if ((index == 1 || index == 2) && !auth.hasAccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "Deneme süreniz doldu, devam etmek için paket seçin.",
                ),
                backgroundColor: Colors.redAccent,
              ),
            );
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PlansView()),
            );
            return;
          }

          setState(() {
            _selectedIndex = index;
          });
        },
        selectedItemColor: const Color(0xFF1E3A8A),
        unselectedItemColor: const Color(0xFF94A3B8),
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 12,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          letterSpacing: 0.3,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        items: const [
          BottomNavigationBarItem(
            icon: SizedBox(height: 6),
            activeIcon: SizedBox(height: 4),
            label: 'Ana Ekran',
          ),
          BottomNavigationBarItem(
            icon: SizedBox(height: 6),
            activeIcon: SizedBox(height: 4),
            label: 'Şantiyeler',
          ),
          BottomNavigationBarItem(
            icon: SizedBox(height: 6),
            activeIcon: SizedBox(height: 4),
            label: 'Finans',
          ),
          BottomNavigationBarItem(
            icon: SizedBox(height: 6),
            activeIcon: SizedBox(height: 4),
            label: 'Ayarlar',
          ),
        ],
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              backgroundColor: Theme.of(context).primaryColor,
              child: const Icon(Icons.add, color: Colors.white),
              onPressed: () {
                // ERİŞİM KONTROLÜ
                if (!auth.hasAccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Deneme süreniz doldu, devam etmek için paket seçin.",
                      ),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PlansView()),
                  );
                  return;
                }

                // MENÜ GÖSTERİMİ
                showModalBottomSheet(
                  context: context,
                  backgroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  builder: (ctx) {
                    return SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Text(
                              "Hızlı İşlem Menüsü",
                              style: TextStyle(
                                color: Color(0xFF1E3A8A),
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          ListTile(
                            leading: const Icon(
                              Icons.arrow_downward,
                              color: Color(0xFFF43F5E),
                            ),
                            title: const Text(
                              "Yeni Gider Ekle",
                              style: TextStyle(
                                color: Color(0xFF1E293B),
                                fontSize: 16,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const GiderEkleView(),
                                ),
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(
                              Icons.arrow_upward,
                              color: Color(0xFF10B981),
                            ),
                            title: const Text(
                              "Gelir & Hakediş Ekle",
                              style: TextStyle(
                                color: Color(0xFF1E293B),
                                fontSize: 16,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const GelirEkleView(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            )
          : null,
    );
  }

  String _getAppBarTitle(String? userName) {
    switch (_selectedIndex) {
      case 0:
        return "Merhaba, ${userName ?? 'Kullanıcı'}";
      case 1:
        return "Şantiyeler";
      case 2:
        return "Finansal Özet";
      case 3:
        return "Ayarlar";
      default:
        return "Mütait Hesabım";
    }
  }

  Widget _buildDashboardContent(
    BuildContext context,
    AuthProvider auth,
    UserModel currentUser,
  ) {
    // 1. Adım: Kullanıcının dahil olduğu tüm projeleri dinle
    return StreamBuilder<QuerySnapshot>(
      stream: _projectsStream,
      builder: (context, projectSnap) {
        if (projectSnap.hasError) {
          return const Center(
            child: Text(
              "Projeler yüklenemedi.",
              style: TextStyle(color: Color(0xFF64748B)),
            ),
          );
        }

        if (projectSnap.connectionState == ConnectionState.waiting) {
          return _buildSkeletonDashboard();
        }

        final projectDocs = projectSnap.data?.docs ?? [];
        final List<String> activeProjectIds = [];
        int activeProjects = 0;

        for (var doc in projectDocs) {
          final data = doc.data() as Map<String, dynamic>;

          // Soft Delete kontrolü (Stream'den dönen verilerde garanti olsun diye Dart tarafında da bırakıyoruz)
          if (data['isDeleted'] == true) continue;

          activeProjectIds.add(doc.id);

          // Durum (status) filtresini 's' alanı üzerinden küçük harfe çevirerek kontrol ediyoruz
          final status = data['s']?.toString().toLowerCase() ?? '';
          if (status == 'aktif' ||
              status == 'devamediyor' ||
              status == 'planlama') {
            activeProjects++;
          }
        }

        // 2. Adım: Sadece mevcut şantiyelerin verilerini çekerek Dinamik Filtreleme yap
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('transactions')
              .snapshots(),
          builder: (context, txSnap) {
            if (txSnap.connectionState == ConnectionState.waiting) {
              return _buildSkeletonDashboard();
            }

            double toplamGelir = 0;
            double insaatGideri = 0;
            double isciOdemeleri = 0;
            List<Map<String, dynamic>> rawTransactions = [];

            DateTime now = DateTime.now();
            DateTime filterStartDate;
            if (_chartFilter == 'Haftalık') {
              filterStartDate = now.subtract(const Duration(days: 7));
            } else if (_chartFilter == 'Aylık') {
              filterStartDate = now.subtract(const Duration(days: 30));
            } else {
              filterStartDate = DateTime(now.year, 1, 1); // Yıllık
            }

            if (txSnap.hasData && txSnap.data!.docs.isNotEmpty) {
              for (var doc in txSnap.data!.docs) {
                final data = doc.data() as Map<String, dynamic>;
                final pID = data['pID'] as String?;

                // Şantiye silindiyse işlemleri dinamik olarak hariç tut (Dinamik Filtreleme)
                if (pID == null || !activeProjectIds.contains(pID)) continue;

                // İşlem silindiyse hariç tut
                if (data['isDeleted'] == true) continue;

                final isPaid = data['isPaid'] ?? true;
                // Finansal özet tutarlarını ve tiplerini alırken varsa veritabanındaki kısa adlarına (a, ty vb.) göre de okuma yapıyoruz.
                final amount =
                    (data['amount'] as num?)?.toDouble() ??
                    (data['a'] as num?)?.toDouble() ??
                    0.0;
                final type =
                    data['type']?.toString() ??
                    data['ty']?.toString() ??
                    'expense';
                final date =
                    (data['t'] as Timestamp?)?.toDate() ?? DateTime.now();
                final title = data['desc'] ?? data['title'] ?? 'İşlem';
                final category = data['category'] as String?;

                // Filtreleme: Kullanıcının seçtiği zaman aralığına göre gelir/gider hesaplamasını sınırla
                if (date.isBefore(filterStartDate)) continue;

                rawTransactions.add({
                  'amount': amount,
                  'type': type,
                  'date': date,
                  'title': title,
                  'category': category,
                  'isPaid': isPaid,
                  'id': doc.id,
                });

                if (type == 'income' && isPaid == true) {
                  toplamGelir += amount;
                } else if ((type == 'labor' ||
                        category == 'İşçilik & Taşeron') &&
                    isPaid == true) {
                  isciOdemeleri += amount;
                } else if (type == 'expense' && isPaid == true) {
                  insaatGideri += amount;
                }
              }
            }

            rawTransactions.sort(
              (a, b) =>
                  (b['date'] as DateTime).compareTo(a['date'] as DateTime),
            );

            double toplamGider = insaatGideri + isciOdemeleri;

            String chartTitle;
            String chartSubtitle;

            switch (_chartFilter) {
              case 'Haftalık':
                chartTitle = "Son 4 Haftanın Finansal Analizi";
                chartSubtitle = "Haftalık bazda harcama ve kazanç trendiniz";
                break;
              case 'Aylık':
                chartTitle = "Son 6 Ayın Finansal Analizi";
                chartSubtitle = "Aylık bazda gelir ve gider dağılımınız";
                break;
              case 'Yıllık':
              default:
                chartTitle = "Yıllık Finansal Analiz";
                chartSubtitle = "Bu yılın aylık bazda gelir ve gider özeti";
                break;
            }

            return RefreshIndicator(
              onRefresh: () async {},
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // YENİ: DÖVİZ KURU BİLGİLENDİRME BANDI
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 16,
                      ),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Text(
                            "🇺🇸 USD: ${_usdRate.toStringAsFixed(2)} ₺",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            "🇪🇺 EUR: ${_eurRate.toStringAsFixed(2)} ₺",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 1. FİNANSAL ÖZET BÖLÜMÜ
                    _buildSectionTitle("Finansal Özet"),
                    const SizedBox(height: 12),
                    _buildFinancialSummary(
                      context,
                      toplamGelir,
                      toplamGider,
                      isciOdemeleri,
                      insaatGideri,
                      activeProjects,
                    ),
                    const SizedBox(height: 32),

                    // YENİ: İŞÇİ ÖDEMELERİ BÖLÜMÜ
                    _buildSectionTitle("Son İşçi Ödemeleri"),
                    const SizedBox(height: 12),
                    _buildLaborPaymentsList(rawTransactions),
                    const SizedBox(height: 32),

                    // 2. FİNANSAL ANALİZ GRAFİĞİ BÖLÜMÜ
                    _buildSectionTitle(chartTitle),
                    const SizedBox(height: 4),
                    Text(
                      chartSubtitle,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFinancialChart(rawTransactions),
                    const SizedBox(height: 32),

                    _buildSectionTitle("Son Aktiviteler"),
                    const SizedBox(height: 12),
                    _buildActivityFeed(currentUser),
                    const SizedBox(height: 32),

                    // 3. AKILLI YAPILACAKLAR BÖLÜMÜ
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildSectionTitle("Akıllı Yapılacaklar"),
                        IconButton(
                          icon: const Text(
                            "+ EKLE",
                            style: TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: () => _showTaskModal(context, currentUser),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildTodoList(context, auth, currentUser),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Color(0xFF1E293B),
        fontSize: 18,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildSkeletonDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              height: 40,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 24),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.4,
            children: List.generate(
              4,
              (index) => Shimmer.fromColors(
                baseColor: Colors.grey[200]!,
                highlightColor: Colors.white,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonList({int count = 3, double height = 72}) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      padding: EdgeInsets.zero,
      itemBuilder: (context, index) => Shimmer.fromColors(
        baseColor: Colors.grey[200]!,
        highlightColor: Colors.white,
        child: Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: SizedBox(height: height, width: double.infinity),
        ),
      ),
    );
  }

  Widget _buildFinancialSummary(
    BuildContext context,
    double toplamGelir,
    double toplamGider,
    double isciOdemeleri,
    double insaatGideri,
    int activeProjects,
  ) {
    double netKasa = toplamGelir - toplamGider;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: [
        _buildGridCard(
          "TOPLAM GELİR",
          toplamGelir,
          const Color(0xFF10B981),
          Icons.arrow_upward_rounded,
        ),
        _buildGridCard(
          "TOPLAM GİDER",
          toplamGider,
          const Color(0xFFF43F5E),
          Icons.arrow_downward_rounded,
        ),
        _buildGridCard(
          "NET KAR / ZARAR",
          netKasa,
          const Color(0xFF3B82F6),
          Icons.account_balance_wallet_rounded,
          isHighlighted: true,
        ),
        _buildGridCard(
          "İNŞAAT GİDERLERİ",
          insaatGideri,
          const Color(0xFFF97316),
          Icons.construction,
        ),
        _buildGridCard(
          "İŞÇİ ÖDEMELERİ",
          isciOdemeleri,
          const Color(0xFF8B5CF6),
          Icons.people_outline,
        ),
        _buildGridCard(
          "AKTİF ŞANTİYE",
          activeProjects.toDouble(),
          const Color(0xFF14B8A6),
          Icons.business,
          isCount: true,
        ),
      ],
    );
  }

  Widget _buildGridCard(
    String title,
    double amount,
    Color color,
    IconData icon, {
    bool isHighlighted = false,
    bool isCount = false,
  }) {
    final currencyFormat = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 2,
    );
    final formattedAmount = isCount
        ? amount.toInt().toString()
        : currencyFormat.format(amount);

    final bgColor = isHighlighted ? const Color(0xFF1E3A8A) : Colors.white;
    final textColor = isHighlighted ? Colors.white : const Color(0xFF1E293B);
    final subtitleColor = isHighlighted
        ? Colors.white70
        : const Color(0xFF64748B);
    final iconColor = isHighlighted ? Colors.white : color;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted ? Colors.transparent : const Color(0xFFE2E8F0),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1E3A8A).withValues(alpha: 0.1),
            blurRadius: 10,
            spreadRadius: 1,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: subtitleColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            formattedAmount,
            style: TextStyle(
              color: isHighlighted
                  ? (amount >= 0 ? Colors.white : const Color(0xFFFF8A8A))
                  : textColor,
              fontSize: amount > 999999 ? 15 : 18,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // --- YENİ NESİL ANALİTİK GRAFİĞİ ---
  Widget _buildFinancialChart(List<Map<String, dynamic>> transactions) {
    List<BarChartGroupData> barGroups = [];
    List<String> xLabels = [];
    DateTime now = DateTime.now();

    BarChartGroupData makeGroupData(int x, double income, double expense) {
      return BarChartGroupData(
        x: x,
        barRods: [
          BarChartRodData(
            toY: income,
            color: const Color(0xFF10B981),
            width: 10,
            borderRadius: BorderRadius.circular(4),
          ),
          BarChartRodData(
            toY: expense,
            color: const Color(0xFFF43F5E),
            width: 10,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      );
    }

    if (_chartFilter == 'Haftalık') {
      // Haftalık Görünüm (Son 4 Hafta)
      for (int i = 3; i >= 0; i--) {
        DateTime weekEnd = now.subtract(Duration(days: i * 7));
        DateTime weekStart = weekEnd.subtract(const Duration(days: 7));
        double inc = 0, exp = 0;
        for (var tx in transactions) {
          DateTime d = tx['date'];
          if (d.isAfter(weekStart) &&
              d.isBefore(weekEnd.add(const Duration(days: 1)))) {
            if (tx['type'] == 'income')
              inc += tx['amount'];
            else
              exp += tx['amount'];
          }
        }
        barGroups.add(makeGroupData(3 - i, inc, exp));
        xLabels.add("Hafta ${4 - i}");
      }
    } else if (_chartFilter == 'Aylık') {
      // Aylık Görünüm (Son 6 Ay)
      for (int i = 5; i >= 0; i--) {
        DateTime monthDate = DateTime(now.year, now.month - i, 1);
        double inc = 0, exp = 0;
        for (var tx in transactions) {
          DateTime d = tx['date'];
          if (d.year == monthDate.year && d.month == monthDate.month) {
            if (tx['type'] == 'income')
              inc += tx['amount'];
            else
              exp += tx['amount'];
          }
        }
        barGroups.add(makeGroupData(5 - i, inc, exp));
        xLabels.add(DateFormat('MMM', 'tr_TR').format(monthDate));
      }
    } else {
      // Yıllık
      // Yıllık Görünüm (Mevcut Yılın Ayları)
      for (int i = 1; i <= 12; i++) {
        double inc = 0, exp = 0;
        for (var tx in transactions) {
          DateTime d = tx['date'];
          if (d.year == now.year && d.month == i) {
            if (tx['type'] == 'income') {
              inc += tx['amount'];
            } else {
              exp += tx['amount'];
            }
          }
        }
        barGroups.add(makeGroupData(i - 1, inc, exp));
        xLabels.add(DateFormat('MMM', 'tr_TR').format(DateTime(now.year, i)));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Haftalık', label: Text('Haftalık')),
                ButtonSegment(value: 'Aylık', label: Text('Aylık')),
                ButtonSegment(value: 'Yıllık', label: Text('Yıllık')),
              ],
              selected: {_chartFilter},
              onSelectionChanged: (Set<String> newSelection) {
                setState(() => _chartFilter = newSelection.first);
                HapticFeedback.lightImpact();
              },
              style: ButtonStyle(visualDensity: VisualDensity.compact),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 260,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (v) =>
                    FlLine(color: const Color(0xFFE2E8F0), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) =>
                      const Color(0xFF1E3A8A).withOpacity(0.9),
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    return BarTooltipItem(
                      NumberFormat.currency(
                        locale: 'tr_TR',
                        symbol: '₺',
                      ).format(rod.toY),
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      int index = value.toInt();
                      if (index >= 0 && index < xLabels.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            xLabels[index],
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }
                      return const SizedBox();
                    },
                  ),
                ),
              ),
              barGroups: barGroups,
            ),
          ),
        ),
      ],
    );
  }

  // --- YENİ: SON AKTİVİTELER BÖLÜMÜ ---
  Widget _buildActivityFeed(UserModel currentUser) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('logs')
          .where('uID', isEqualTo: currentUser.uid)
          .orderBy('t', descending: true)
          .limit(10)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          if (snapshot.error.toString().contains('index') ||
              snapshot.error.toString().contains('FAILED_PRECONDITION')) {
            debugPrint(
              "🔥 [FIRESTORE INDEX HATASI] Loglar için dizin eksik. Link:\n${snapshot.error}",
            );
            return const Text(
              "Aktiviteler için veritabanı dizini oluşturuluyor...",
              style: TextStyle(color: Colors.orangeAccent),
            );
          }
          return const Text(
            "Aktiviteler yüklenirken hata oluştu.",
            style: TextStyle(color: Colors.redAccent),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Text(
            "Henüz aktivite bulunmuyor.",
            style: TextStyle(color: Color(0xFF64748B)),
          );
        }

        return Column(
          children: snapshot.data!.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            if (data['isDeleted'] == true)
              return const SizedBox(); // Soft delete olanları atla

            final action = data['action'] ?? '';
            final details = data['details'] ?? '';
            final time = (data['t'] as Timestamp?)?.toDate() ?? DateTime.now();

            bool isIncome = action.toLowerCase().contains('gelir');
            bool isExpense =
                action.toLowerCase().contains('gider') ||
                action.toLowerCase().contains('ödem');
            bool isDelete = action.toLowerCase().contains('sil');

            Color iconColor = const Color(0xFF1E3A8A); // Varsayılan Lacivert
            IconData icon = Icons.history;

            if (isIncome) {
              iconColor = const Color(0xFF10B981); // Yeşil
              icon = Icons.arrow_upward_rounded;
            } else if (isDelete) {
              iconColor = Colors.orangeAccent; // Turuncu
              icon = Icons.delete_outline;
            } else if (isExpense) {
              iconColor = const Color(0xFFF43F5E); // Kırmızı
              icon = Icons.arrow_downward_rounded;
            }

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: CircleAvatar(
                  backgroundColor: iconColor.withValues(alpha: 0.1),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                title: Text(
                  action,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF1E293B),
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    details,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                trailing: Text(
                  DateFormat('HH:mm\ndd MMM', 'tr_TR').format(time),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  void _showTaskModal(
    BuildContext context,
    UserModel currentUser, {
    TaskModel? existingTask,
  }) {
    final titleCtrl = TextEditingController(text: existingTask?.title ?? '');
    final descCtrl = TextEditingController(
      text: existingTask?.description ?? '',
    );
    final amountCtrl = TextEditingController(
      text: existingTask?.amount?.toString() ?? '',
    );
    DateTime selectedDate =
        existingTask?.dueDate ?? DateTime.now().add(const Duration(hours: 1));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existingTask == null ? "Yeni Görev Ekle" : "Görevi Düzenle",
                    style: const TextStyle(
                      color: Color(0xFF1E3A8A),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: "Görev Başlığı (Örn: Çimento Ödemesi)",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: "Açıklama / Detaylar",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Tutar (₺) - İsteğe Bağlı",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      "Tarih & Saat: ${DateFormat('dd MMM yyyy - HH:mm', 'tr_TR').format(selectedDate)}",
                      style: const TextStyle(color: Color(0xFF1E293B)),
                    ),
                    trailing: const Icon(
                      Icons.calendar_month,
                      color: Color(0xFF1E3A8A),
                    ),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.fromDateTime(selectedDate),
                        );
                        if (t != null) {
                          setModalState(() {
                            selectedDate = DateTime(
                              d.year,
                              d.month,
                              d.day,
                              t.hour,
                              t.minute,
                            );
                          });
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    onPressed: () async {
                      if (titleCtrl.text.isEmpty) return;
                      final amount = double.tryParse(amountCtrl.text);

                      final taskRef = FirebaseFirestore.instance
                          .collection('tasks')
                          .doc(existingTask?.id);
                      final task = TaskModel(
                        id: taskRef.id,
                        title: titleCtrl.text,
                        description: descCtrl.text,
                        dueDate: selectedDate,
                        isCompleted: existingTask?.isCompleted ?? false,
                        uID: currentUser.uid,
                        amount: amount,
                      );

                      await taskRef.set(task.toFirestore());

                      // Bildirim Ayarla (Eğer geçmişte değilse)
                      if (task.dueDate.isAfter(DateTime.now())) {
                        final notifId = task.id.hashCode & 0x7FFFFFFF;
                        await NotificationService().scheduleNotification(
                          id: notifId,
                          title: "Görev Hatırlatıcısı",
                          body: task.title,
                          scheduledTime: task.dueDate,
                        );
                      }

                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text(
                      "KAYDET",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _toggleTaskCompletion(
    TaskModel task,
    UserModel currentUser,
  ) async {
    HapticFeedback.selectionClick();
    final newValue = !task.isCompleted;

    if (newValue &&
        (task.title.toLowerCase().contains('ödem') || task.amount != null)) {
      bool? addExpense = await showGlassConfirmDialog(
        context,
        "Giderlere Eklensin mi?",
        "Bu görevi tamamladınız. İşlem tutarını finansal kayıtlara gider olarak eklemek ister misiniz?",
      );
      if (addExpense == true) {
        await FirebaseFirestore.instance.collection('transactions').add({
          'pID': '', // Genel gider
          'desc': task.title,
          'amount': task.amount ?? 0.0,
          'type': 'expense',
          't': FieldValue.serverTimestamp(),
          'uID': currentUser.uid,
        });
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Gider başarıyla kaydedildi."),
              backgroundColor: Colors.green,
            ),
          );
      }
    }

    await FirebaseFirestore.instance.collection('tasks').doc(task.id).update({
      'isCompleted': newValue,
    });
  }

  Widget _buildTodoList(
    BuildContext context,
    AuthProvider auth,
    UserModel currentUser,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: _tasksStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Text(
              "Görevler yüklenirken bir sorun oluştu veya veritabanı optimize ediliyor.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildSkeletonList(count: 2, height: 76);
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              children: [
                SizedBox(height: 16),
                Text(
                  "Henüz yapılacak bir iş yok.",
                  style: TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  "Yeni görevler ekleyerek süreçleri takip edebilirsiniz.",
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        final docs = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final task = TaskModel.fromFirestore(docs[index]);
            final canDelete = auth.isPatron || task.uID == currentUser.uid;

            return Dismissible(
              key: Key(task.id),
              direction: canDelete
                  ? DismissDirection.horizontal
                  : DismissDirection
                        .startToEnd, // Sadece tamamla (sağa kaydır) açık kalır
              background: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 20),
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  "TAMAMLA",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              secondaryBackground: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  "SİL",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              confirmDismiss: (direction) async {
                if (direction == DismissDirection.endToStart) {
                  // Sola Kaydırma -> Sil
                  await FirebaseFirestore.instance
                      .collection('tasks')
                      .doc(task.id)
                      .delete();
                  NotificationService().cancelNotification(
                    task.id.hashCode & 0x7FFFFFFF,
                  );
                  return true;
                } else {
                  // Sağa Kaydırma -> Tamamlandı İşaretle (Listede bırakır)
                  await _toggleTaskCompletion(task, currentUser);
                  return false;
                }
              },
              child: InkWell(
                onTap: () =>
                    _showTaskModal(context, currentUser, existingTask: task),
                child: Card(
                  color: Colors.white,
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 16.0,
                      horizontal: 16.0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                style: TextStyle(
                                  color: const Color(0xFF1E293B),
                                  fontWeight: FontWeight.bold,
                                  decoration: task.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Son Tarih: ${DateFormat('dd MMM yyyy - HH:mm', 'tr_TR').format(task.dueDate)}",
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (task.isCompleted)
                          const Text(
                            "Tamamlandı",
                            style: TextStyle(
                              color: Colors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        else
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.grey,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- YENİ: TAKSİT VE TAHSİLAT KONTROL MODAL'I ---
  void _showInstallmentModal(Map<String, dynamic> tx) {
    bool currentIsPaid = tx['isPaid'] ?? true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Tahsilat Yönetimi: ${tx['title']}",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SwitchListTile(
                    title: const Text(
                      "Tahsil Edildi (Kasaya Ekle)",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text("Bu işlem kasaya dahil edilir."),
                    value: currentIsPaid,
                    activeColor: const Color(0xFF10B981),
                    onChanged: (val) async {
                      setModalState(() => currentIsPaid = val);
                      await FirebaseFirestore.instance
                          .collection('transactions')
                          .doc(tx['id'])
                          .update({
                            'isPaid': val,
                            'editTime': FieldValue.serverTimestamp(),
                          });
                      if (ctx.mounted) Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            val
                                ? "Tahsilat yapıldı, kasaya eklendi."
                                : "Tahsilat iptal edildi, kasadan düşüldü.",
                          ),
                          backgroundColor: val
                              ? Colors.green
                              : Colors.redAccent,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLaborPaymentsList(List<Map<String, dynamic>> rawTransactions) {
    final laborTxs = rawTransactions
        .where(
          (t) => t['type'] == 'labor' || t['category'] == 'İşçilik & Taşeron',
        )
        .take(5)
        .toList();

    if (laborTxs.isEmpty) {
      return const Text(
        "Henüz işçi ödemesi bulunmuyor.",
        style: TextStyle(color: Color(0xFF64748B)),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: laborTxs.length,
      padding: EdgeInsets.zero,
      itemBuilder: (context, index) {
        final tx = laborTxs[index];
        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: ListTile(
            onTap: () => _showInstallmentModal(tx),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF8B5CF6).withOpacity(0.1),
              child: const Icon(Icons.person, color: Color(0xFF8B5CF6)),
            ),
            title: Text(
              tx['title'] ?? 'İşçi Ödemesi',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            subtitle: Row(
              children: [
                Text(
                  DateFormat('dd MMM yyyy', 'tr_TR').format(tx['date']),
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                if (tx['isPaid'] == false)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      "Ödenmedi",
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            trailing: Text(
              NumberFormat.currency(
                locale: 'tr_TR',
                symbol: '₺',
              ).format(tx['amount']),
              style: TextStyle(
                color: tx['isPaid'] == false
                    ? const Color(0xFF64748B)
                    : const Color(0xFFF43F5E),
                fontWeight: FontWeight.bold,
                decoration: tx['isPaid'] == false
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}

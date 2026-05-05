import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import 'app_models.dart';

class FinansalOzetView extends StatefulWidget {
  const FinansalOzetView({super.key});

  @override
  State<FinansalOzetView> createState() => _FinansalOzetViewState();
}

class _FinansalOzetViewState extends State<FinansalOzetView> {
  ProjectModel? _selectedProject;
  late Stream<List<ProjectModel>> _projectsStream;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final uid = auth.userModel?.uid ?? auth.user?.uid ?? '';
    final role = auth.userRole ?? '';
    _projectsStream = FirestoreService().streamProjects(uid, role);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<List<ProjectModel>>(
        stream: _projectsStream,
        builder: (context, snapshot) {
          // Shimmer Yükleme Efekti
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildShimmerLoading();
          }
          // Hata veya Veri Yoksa
          if (snapshot.hasError) {
            return Column(
              children: [
                _buildAppBar(),
                const Expanded(
                  child: Center(
                    child: Text("Şantiyeler yüklenirken bir hata oluştu."),
                  ),
                ),
              ],
            );
          }

          final projects = snapshot.data ?? [];

          // Empty State (Proje Yoksa)
          if (projects.isEmpty) {
            return Column(
              children: [
                _buildAppBar(),
                Expanded(child: _buildEmptyState()),
              ],
            );
          }

          // Varsayılan olarak ilk projeyi seç
          if (_selectedProject == null ||
              !projects.any((p) => p.id == _selectedProject!.id)) {
            _selectedProject = projects.first;
          }

          return Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProjectSelector(projects),
                      const SizedBox(height: 24),
                      _buildDashboardData(),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- GÖRSEL KİMLİK / HEADER ---
  Widget _buildAppBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        left: 24,
        right: 24,
        bottom: 16,
      ),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.analytics_rounded,
              color: Color(0xFF1E3A8A),
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            "Aylık Raporlar",
            style: TextStyle(
              color: Color(0xFF1E3A8A),
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  // --- ŞANTİYE SEÇİCİ ---
  Widget _buildProjectSelector(List<ProjectModel> projects) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Analiz Edilecek Şantiye",
          style: TextStyle(
            color: Color(0xFF64748B),
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E293B).withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ProjectModel>(
              value: _selectedProject,
              isExpanded: true,
              icon: const Icon(
                Icons.unfold_more_rounded,
                color: Color(0xFF1E3A8A),
              ),
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(16),
              items: projects.map((p) {
                return DropdownMenuItem(
                  value: p,
                  child: Text(
                    p.title,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  HapticFeedback.lightImpact();
                  setState(() => _selectedProject = val);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  // --- ANA DASHBOARD VERİ ÇEKİMİ ---
  Widget _buildDashboardData() {
    if (_selectedProject == null) return const SizedBox();

    return StreamBuilder<List<TransactionModel>>(
      stream: FirestoreService().streamAllTransactions([_selectedProject!.id]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildDashboardShimmer();
        }
        if (snapshot.hasError) {
          return Center(child: Text("Hata: ${snapshot.error}"));
        }

        final txs = snapshot.data ?? [];
        if (txs.isEmpty) {
          return _buildEmptyTransactionsState();
        }

        double totalIncome = 0;
        double totalExpense = 0;
        for (var t in txs) {
          if (t.type == 'income') {
            totalIncome += t.amount;
          } else if (t.type == 'expense' || t.type == 'labor') {
            totalExpense += t.amount;
          }
        }
        double balance = totalIncome - totalExpense;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSummaryCards(totalIncome, totalExpense, balance),
            const SizedBox(height: 24),
            _buildChart(txs),
            const SizedBox(height: 32),
            _buildRecentTransactionsList(txs),
          ],
        );
      },
    );
  }

  // --- ÖZET KARTLARI ---
  Widget _buildSummaryCards(double income, double expense, double balance) {
    return Column(
      children: [
        _buildBalanceCard(balance),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMiniCard(
                "Toplam Gelir",
                income,
                const Color(0xFF10B981),
                Icons.arrow_upward_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMiniCard(
                "Toplam Gider",
                expense,
                const Color(0xFFF43F5E),
                Icons.arrow_downward_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBalanceCard(double balance) {
    final formattedAmount = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
    ).format(balance);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.03),
            blurRadius: 10,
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Color(0xFF3B82F6),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                "Güncel Bakiye",
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            formattedAmount,
            style: const TextStyle(
              color: Color(0xFF1E3A8A),
              fontSize: 32,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniCard(
    String title,
    double amount,
    Color color,
    IconData icon,
  ) {
    final formattedAmount = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
    ).format(amount);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formattedAmount,
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // --- GRAFİK ALANI (Aylık Nakit Akışı) ---
  Widget _buildChart(List<TransactionModel> txs) {
    Map<String, double> monthlyIncome = {};
    Map<String, double> monthlyExpense = {};

    for (var t in txs) {
      String monthKey =
          "${t.date.year}-${t.date.month.toString().padLeft(2, '0')}";
      if (t.type == 'income') {
        monthlyIncome[monthKey] = (monthlyIncome[monthKey] ?? 0) + t.amount;
      } else {
        monthlyExpense[monthKey] = (monthlyExpense[monthKey] ?? 0) + t.amount;
      }
    }

    List<String> sortedMonths = {
      ...monthlyIncome.keys,
      ...monthlyExpense.keys,
    }.toList()..sort();
    List<BarChartGroupData> barGroups = [];

    for (int i = 0; i < sortedMonths.length; i++) {
      String mKey = sortedMonths[i];
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: monthlyIncome[mKey] ?? 0,
              color: const Color(0xFF10B981),
              width: 10,
              borderRadius: BorderRadius.circular(4),
            ),
            BarChartRodData(
              toY: monthlyExpense[mKey] ?? 0,
              color: const Color(0xFFF43F5E),
              width: 10,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Aylık Nakit Akışı",
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 220,
            child: barGroups.isEmpty
                ? const Center(child: Text("Grafik için yeterli veri yok."))
                : BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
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
                              if (value.toInt() >= 0 &&
                                  value.toInt() < sortedMonths.length) {
                                String mKey = sortedMonths[value.toInt()];
                                DateTime d = DateTime.parse("$mKey-01");
                                String mStr = DateFormat(
                                  'MMM',
                                  'tr_TR',
                                ).format(d);
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Text(
                                    mStr,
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
      ),
    );
  }

  // --- SON İŞLEMLER (Recent Transactions) ---
  Widget _buildRecentTransactionsList(List<TransactionModel> txs) {
    final recentTxs = txs.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Son İşlemler",
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recentTxs.length,
            separatorBuilder: (context, index) =>
                const Divider(color: Color(0xFFF1F5F9), height: 1),
            itemBuilder: (context, index) {
              final t = recentTxs[index];
              final isIncome = t.type == 'income';
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: CircleAvatar(
                  backgroundColor: isIncome
                      ? const Color(0xFF10B981).withValues(alpha: 0.1)
                      : const Color(0xFFF43F5E).withValues(alpha: 0.1),
                  child: Icon(
                    isIncome
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    color: isIncome
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF43F5E),
                  ),
                ),
                title: Text(
                  t.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  DateFormat('dd MMM yyyy', 'tr_TR').format(t.date),
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
                trailing: Text(
                  "${isIncome ? '+' : '-'}${NumberFormat.currency(locale: 'tr_TR', symbol: '₺').format(t.amount)}",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isIncome
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF43F5E),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- YÜKLEME VE BOŞ DURUMLARI (SHIMMER / EMPTY STATES) ---
  Widget _buildShimmerLoading() {
    return Column(
      children: [
        _buildAppBar(),
        Expanded(
          child: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Container(
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        children: [
          Container(
            height: 120,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.business_center_outlined,
            size: 80,
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            "Henüz Şantiye Bulunamadı",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Finansal analizler için yeni bir şantiye oluşturun.",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTransactionsState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              size: 64,
              color: Color(0xFF1E3A8A),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "Bu Şantiyede İşlem Yok",
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Gelir veya gider eklendiğinde\nanaliz grafikleri burada oluşacaktır.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
          ),
        ],
      ),
    );
  }
}

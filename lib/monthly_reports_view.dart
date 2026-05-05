import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'app_models.dart';

class MonthlyReportsView extends StatefulWidget {
  const MonthlyReportsView({super.key});

  @override
  State<MonthlyReportsView> createState() => _MonthlyReportsViewState();
}

class _MonthlyReportsViewState extends State<MonthlyReportsView> {
  String _timeFilter = 'Aylık'; // Haftalık, Aylık, Yıllık

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final currentUser = auth.userModel;

    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Finansal Özet",
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _timeFilter,
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: Color(0xFF1E3A8A),
                ),
                style: const TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.bold,
                ),
                items: ['Haftalık', 'Aylık', 'Yıllık'].map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    HapticFeedback.lightImpact();
                    setState(() => _timeFilter = val);
                  }
                },
              ),
            ),
          ),
        ],
      ),
      body: _buildBody(currentUser),
    );
  }

  Widget _buildBody(UserModel currentUser) {
    DateTime startDate;
    DateTime now = DateTime.now();

    if (_timeFilter == 'Haftalık') {
      startDate = now.subtract(const Duration(days: 42)); // Last 6 weeks
    } else if (_timeFilter == 'Aylık') {
      startDate = DateTime(now.year, now.month - 5, 1); // Last 6 months
    } else {
      startDate = DateTime(now.year - 5, 1, 1); // Last 6 years
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where('uID', isEqualTo: currentUser.uid)
          .where('t', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .orderBy('t') // uID ve t dizinini (index) tetiklemek için zorunlu
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
          );
        }

        if (snapshot.hasError) {
          final errorStr = snapshot.error.toString();
          if (errorStr.contains('failed-precondition') ||
              errorStr.contains('index')) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.build_circle_outlined,
                      size: 64,
                      color: Colors.orangeAccent,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Veritabanı Optimize Ediliyor",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.orangeAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Sorgu dizini (Index) oluşturuluyor. Lütfen Firebase Console -> Firestore -> Indexes sekmesinden 'transactions' koleksiyonu için 'uID' (Ascending) ve 't' (Ascending) dizinini oluşturun.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }
          return const Center(
            child: Text(
              "Veriler yüklenirken hata oluştu.",
              style: TextStyle(color: Colors.redAccent),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        List<TransactionModel> txs = [];

        for (var doc in docs) {
          final data = doc.data() as Map<String, dynamic>;
          if (data['isDeleted'] == true) continue;
          txs.add(TransactionModel.fromFirestore(doc));
        }

        if (txs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  size: 80,
                  color: const Color(0xFF1E3A8A).withValues(alpha: 0.2),
                ),
                const SizedBox(height: 16),
                Text(
                  "Henüz veri girişi yapılmamış",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Seçilen tarih aralığında finansal hareket bulunamadı.",
                  style: TextStyle(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          );
        }

        // Calculate card values
        double totalIncome = 0;
        double totalExpense = 0;
        double unpaidLabor = 0;

        for (var t in txs) {
          if (t.isIncome) {
            totalIncome += t.amount;
          } else {
            totalExpense += t.amount;
            if (t.type == 'labor' && !t.isPaid) {
              unpaidLabor += t.amount;
            }
          }
        }

        double netBalance = totalIncome - totalExpense;

        return ListView(
          padding: const EdgeInsets.all(24),
          physics: const BouncingScrollPhysics(),
          children: [
            _buildSummaryGrid(
              totalIncome,
              totalExpense,
              netBalance,
              unpaidLabor,
            ),
            const SizedBox(height: 32),
            const Text(
              "Finansal Analiz",
              style: TextStyle(
                color: Color(0xFF1E3A8A),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildChart(txs),
            const SizedBox(height: 32),
            const Text(
              "Son Aktiviteler",
              style: TextStyle(
                color: Color(0xFF1E3A8A),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildActivityFeed(currentUser),
          ],
        );
      },
    );
  }

  Widget _buildSummaryGrid(
    double income,
    double expense,
    double net,
    double unpaidLabor,
  ) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.3,
      children: [
        _buildCard(
          "Toplam Gelir",
          income,
          const Color(0xFF10B981),
          Icons.arrow_upward_rounded,
        ),
        _buildCard(
          "Toplam Gider",
          expense,
          const Color(0xFFF43F5E),
          Icons.arrow_downward_rounded,
        ),
        _buildCard(
          "Net Kasa",
          net,
          const Color(0xFF3B82F6),
          Icons.account_balance_wallet_rounded,
          isHighlighted: true,
        ),
        _buildCard(
          "İşçi Borcu",
          unpaidLabor,
          const Color(0xFFF97316),
          Icons.warning_amber_rounded,
        ),
      ],
    );
  }

  Widget _buildCard(
    String title,
    double amount,
    Color color,
    IconData icon, {
    bool isHighlighted = false,
  }) {
    final formatCurrency = NumberFormat.currency(
      locale: "tr_TR",
      symbol: "₺",
      decimalDigits: 2,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlighted
            ? Theme.of(context).primaryColor
            : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isHighlighted
              ? Colors.transparent
              : Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
            blurRadius: 10,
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? Colors.white.withValues(alpha: 0.2)
                      : color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isHighlighted ? Colors.white : color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isHighlighted
                        ? Colors.white70
                        : Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 12,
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
            formatCurrency.format(amount),
            style: TextStyle(
              color: isHighlighted
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface,
              fontSize: amount > 999999 ? 16 : 18,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildChart(List<TransactionModel> txs) {
    List<BarChartGroupData> barGroups = [];
    List<String> xLabels = [];
    DateTime now = DateTime.now();

    if (_timeFilter == 'Haftalık') {
      // Haftalık (Son 6 Hafta)
      List<DateTime> weeks = [];
      for (int i = 5; i >= 0; i--) {
        weeks.add(now.subtract(Duration(days: i * 7)));
        xLabels.add("H${6 - i}");
      }

      for (int i = 0; i < 6; i++) {
        double inc = 0;
        double exp = 0;
        DateTime weekEnd = weeks[i];
        DateTime weekStart = weekEnd.subtract(const Duration(days: 7));

        for (var t in txs) {
          if (t.date.isAfter(weekStart) &&
              t.date.isBefore(weekEnd.add(const Duration(days: 1)))) {
            if (t.isIncome) {
              inc += t.amount;
            } else {
              exp += t.amount;
            }
          }
        }
        barGroups.add(_makeGroupData(i, inc, exp));
      }
    } else if (_timeFilter == 'Aylık') {
      // Aylık (Son 6 Ay)
      for (int i = 5; i >= 0; i--) {
        DateTime monthDate = DateTime(now.year, now.month - i, 1);
        xLabels.add(DateFormat('MMM', 'tr_TR').format(monthDate));

        double inc = 0;
        double exp = 0;
        for (var t in txs) {
          if (t.date.year == monthDate.year &&
              t.date.month == monthDate.month) {
            if (t.isIncome) {
              inc += t.amount;
            } else {
              exp += t.amount;
            }
          }
        }
        barGroups.add(_makeGroupData(i, inc, exp));
      }
    } else {
      // Yıllık (Son 6 Yıl)
      for (int i = 5; i >= 0; i--) {
        int year = now.year - i;
        xLabels.add(year.toString());

        double inc = 0;
        double exp = 0;
        for (var t in txs) {
          if (t.date.year == year) {
            if (t.isIncome) {
              inc += t.amount;
            } else {
              exp += t.amount;
            }
          }
        }
        barGroups.add(_makeGroupData(i, inc, exp));
      }
    }

    return Container(
      height: 300,
      padding: const EdgeInsets.only(top: 24, right: 16, left: 8, bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegend("GELİR", const Color(0xFF10B981)),
              const SizedBox(width: 16),
              _buildLegend("GİDER", const Color(0xFFF43F5E)),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (v) =>
                      FlLine(color: const Color(0xFFE2E8F0), strokeWidth: 1),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) =>
                        const Color(0xFF1E3A8A).withValues(alpha: 0.9),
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
                                fontSize: 11,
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

  BarChartGroupData _makeGroupData(int x, double income, double expense) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: income,
          color: const Color(0xFF10B981),
          width: 12,
          borderRadius: BorderRadius.circular(4),
        ),
        BarChartRodData(
          toY: expense,
          color: const Color(0xFFF43F5E),
          width: 12,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }

  Widget _buildLegend(String title, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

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
          final errorStr = snapshot.error.toString();
          if (errorStr.contains('failed-precondition') ||
              errorStr.contains('index')) {
            return const Center(
              child: Text(
                "Aktivite dizini (Index) oluşturuluyor...",
                style: TextStyle(color: Colors.orangeAccent),
              ),
            );
          }
          return const SizedBox();
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Text(
            "Henüz aktivite kaydı bulunamadı.",
            style: TextStyle(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          );
        }

        return Column(
          children: docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            if (data['isDeleted'] == true) return const SizedBox();

            final action = data['action'] ?? '';
            final details = data['details'] ?? '';
            final date = (data['t'] as Timestamp?)?.toDate() ?? DateTime.now();
            final isDelete = action.toLowerCase().contains('sil');
            final isExpense = action.toLowerCase().contains('gider');

            Color iconColor = const Color(0xFF1E3A8A);
            IconData icon = Icons.history;

            if (isDelete || isExpense) {
              iconColor = Colors.redAccent;
              icon = isDelete
                  ? Icons.delete_outline
                  : Icons.arrow_downward_rounded;
            } else if (action.toLowerCase().contains('gelir')) {
              iconColor = const Color(0xFF10B981);
              icon = Icons.arrow_upward_rounded;
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          action,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          details,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat('HH:mm\ndd MMM', 'tr_TR').format(date),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

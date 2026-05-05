import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'main.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'pdf_service.dart';

class MonthlyReportDetailView extends StatefulWidget {
  final ProjectItem project;
  const MonthlyReportDetailView({super.key, required this.project});

  @override
  State<MonthlyReportDetailView> createState() =>
      _MonthlyReportDetailViewState();
}

class _MonthlyReportDetailViewState extends State<MonthlyReportDetailView> {
  // Dinamik, Uyumlu (Harmonious) Renk Üretici (Altın Oran ile)
  Color _getHarmoniousColor(int index, Color baseColor) {
    if (index == 0) return baseColor;
    final hsl = HSLColor.fromColor(baseColor);
    final newHue =
        (hsl.hue + (index * 137.5)) % 360.0; // Altın Oran renk kaydırması
    return hsl
        .withHue(newHue)
        .withSaturation(0.85)
        .withLightness(0.45) // Açık tema için biraz daha doygun (darker) tonlar
        .toColor();
  }

  // Dokunarak Tam Ekrana Geçme Protokolü
  void _showFullScreenChart(BuildContext context, String title, Widget chart) {
    HapticFeedback.lightImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible:
          false, // Arka plana basıldığında özel kapatma yazacağız
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: GestureDetector(
            // Tam ekrandayken herhangi bir yere dokunulursa kapatır
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.pop(context);
            },
            behavior: HitTestBehavior.opaque,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  margin: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1E293B).withValues(alpha: 0.1),
                        blurRadius: 40,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  height: MediaQuery.of(context).size.height * 0.6,
                  width: double.infinity,
                  child: Column(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFF1E3A8A),
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Kapatmak için ekrana dokunun",
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Expanded(
                        // Tam ekranda grafik içi etkileşimlerin (Tooltip) çalışması için AbsorbPointer kaldırıldı
                        // Karmaşık grafiği kendi çizim (paint) katmanına izole ediyoruz:
                        child: RepaintBoundary(child: chart),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.85, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Grafiklerin doğrudan ve anlık olarak Firestore Gerçek Verileriyle Senkronize Edilmesi
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where('pID', isEqualTo: widget.project.id)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF8FAFC),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
            ),
          );
        }

        List<TransactionItem> projectTxs = [];
        if (snapshot.hasData && snapshot.data != null) {
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final type = data['type'] as String? ?? 'expense';
            projectTxs.add(
              TransactionItem(
                id: doc.id,
                title: data['title'] as String? ?? 'İşlem',
                amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
                isIncome: type == 'income',
                date: (data['t'] as Timestamp?)?.toDate() ?? DateTime.now(),
              ),
            );
          }
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: Text(
              "${widget.project.title} Analizi",
              style: const TextStyle(
                color: Color(0xFF1E3A8A),
                fontWeight: FontWeight.bold,
              ),
            ),
            iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            children: [
              if (projectTxs.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16.0),
                  child: Text(
                    "Bu projede henüz finansal bir işlem (gelir/gider) bulunmuyor. Eklendikçe grafikler otomatik oluşacaktır.",
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ),

              const Text(
                "Grafiklere dokunarak büyütebilirsiniz.",
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
              const SizedBox(height: 16),

              // 1. Pasta Grafik (Gider Dağılımı)
              _buildChartGlassCard(
                title: "Gider Dağılımı (Kategoriler)",
                chart: _buildDonutChart(projectTxs),
              ),
              const SizedBox(height: 24),

              // 2. Çizgi Grafik (Nakit Akışı - Toplam Bakiye)
              _buildChartGlassCard(
                title: "Nakit Akışı (Toplam Bakiye Trendi)",
                chart: _buildLineChart(projectTxs),
              ),
              const SizedBox(height: 24),

              // 3. Sütun Grafik (Aylık Akış - Gelir/Gider)
              _buildChartGlassCard(
                title: "Aylık Akış Karşılaştırması",
                chart: _buildBarChart(projectTxs),
              ),
              const SizedBox(height: 32),

              // PDF Rapor Oluştur Butonu (İzinler ve Insaatlar stillerine uygun)
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    "PDF Rapor Oluştur",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await PdfService.showReportMenu(
                      context,
                      currentProject: widget.project,
                    );
                  },
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        );
      },
    );
  }

  // Cam Efektli Grafik Kartı Sarmalayıcısı
  Widget _buildChartGlassCard({required String title, required Widget chart}) {
    return GestureDetector(
      onTap: () => _showFullScreenChart(context, title, chart),
      child: Container(
        padding: const EdgeInsets.all(20),
        height: 280,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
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
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF1E3A8A),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: AbsorbPointer(child: RepaintBoundary(child: chart)),
            ),
          ],
        ),
      ),
    );
  }

  // --- 1. PASTA GRAFİĞİ (DONUT CHART) ---
  Widget _buildDonutChart(List<TransactionItem> txs) {
    return _InteractiveDonutChart(txs: txs, projectColor: widget.project.color);
  }

  // --- 2. ÇİZGİ GRAFİĞİ (LINE CHART) ---
  Widget _buildLineChart(List<TransactionItem> txs) {
    List<FlSpot> balanceSpots = [];
    List<DateTime> dates = [];
    double currentBalance = 0;

    var sortedTxs = List<TransactionItem>.from(txs)
      ..sort((a, b) => a.date.compareTo(b.date));
    for (int i = 0; i < sortedTxs.length; i++) {
      var t = sortedTxs[i];
      currentBalance += t.isIncome ? t.amount : -t.amount;
      balanceSpots.add(FlSpot(i.toDouble(), currentBalance));
      dates.add(t.date);
    }
    if (balanceSpots.isEmpty) {
      balanceSpots.add(const FlSpot(0, 0));
      dates.add(DateTime.now());
    }

    return Column(
      children: [
        // Lüks Transparan Lejand (Açıklama)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendItem(
              "TOPLAM BAKİYE",
              const Color(0xFF3B82F6),
            ), // Lacivert-Mavi Uyumu
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: LineChart(
            key:
                UniqueKey(), // Dependency hatası (Assertion failed) kesin çözümü
            LineChartData(
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) =>
                    FlLine(color: const Color(0xFFE2E8F0), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (value, meta) {
                      int index = value.toInt();
                      if (index >= 0 && index < dates.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            DateFormat('d MMM', 'tr_TR').format(dates[index]),
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 10,
                            ),
                          ),
                        );
                      }
                      return const SizedBox();
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: balanceSpots,
                  isCurved: true,
                  color: const Color(0xFF3B82F6),
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                  ),
                ),
              ],
            ),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem(String title, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: const Color(0xFF1E293B),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. SÜTUN GRAFİĞİ (BAR CHART) ---
  Widget _buildBarChart(List<TransactionItem> txs) {
    List<BarChartGroupData> barGroups = [];
    List<int> sortedMonths = [];

    Map<int, double> incomeByMonth = {};
    Map<int, double> expenseByMonth = {};

    for (var t in txs) {
      int m = t.date.month;
      if (t.isIncome) {
        incomeByMonth[m] = (incomeByMonth[m] ?? 0) + t.amount;
      } else {
        expenseByMonth[m] = (expenseByMonth[m] ?? 0) + t.amount;
      }
    }

    sortedMonths = {...incomeByMonth.keys, ...expenseByMonth.keys}.toList()
      ..sort();
    for (int i = 0; i < sortedMonths.length; i++) {
      int m = sortedMonths[i];
      barGroups.add(
        _makeGroupData(i, incomeByMonth[m] ?? 0, expenseByMonth[m] ?? 0),
      );
    }

    if (barGroups.isEmpty) {
      barGroups.add(_makeGroupData(0, 0, 0));
      sortedMonths.add(DateTime.now().month);
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendItem("GELİR", const Color(0xFF10B981)), // Canlı YeşiL
            const SizedBox(width: 16),
            _buildLegendItem("GİDER", const Color(0xFFF43F5E)), // Net Kırmızı
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: BarChart(
            key: UniqueKey(),
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      int index = value.toInt();
                      if (index >= 0 && index < sortedMonths.length) {
                        int monthNum = sortedMonths[index];
                        String monthName = DateFormat(
                          'MMM',
                          'tr_TR',
                        ).format(DateTime(2024, monthNum));
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            monthName,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 10,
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
            swapAnimationDuration: const Duration(milliseconds: 800),
            swapAnimationCurve: Curves.easeOutCubic,
          ),
        ),
      ],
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        BarChartRodData(
          toY: expense,
          color: const Color(0xFFF43F5E),
          width: 12,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ],
    );
  }
}

// --- ETKİLEŞİMLİ YENİ NESİL PASTA GRAFİĞİ BİLEŞENİ ---
class _InteractiveDonutChart extends StatefulWidget {
  final List<TransactionItem> txs;
  final Color projectColor;
  const _InteractiveDonutChart({
    super.key,
    required this.txs,
    required this.projectColor,
  });

  @override
  State<_InteractiveDonutChart> createState() => _InteractiveDonutChartState();
}

class _InteractiveDonutChartState extends State<_InteractiveDonutChart> {
  int touchedIndex = -1;

  Color _getHarmoniousColor(int index, Color baseColor) {
    if (index == 0) return baseColor;
    final hsl = HSLColor.fromColor(baseColor);
    final newHue = (hsl.hue + (index * 137.5)) % 360.0;
    return hsl
        .withHue(newHue)
        .withSaturation(0.85)
        .withLightness(0.45)
        .toColor();
  }

  @override
  void deactivate() {
    // Grafik ağaçtan çıkarıldığında etkileşim durumunu sıfırlayarak
    // _dependents.isEmpty is not true (memory leak) hatasını önler.
    touchedIndex = -1;
    super.deactivate();
  }

  Widget _buildSmallLegendItem(String title, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              color: const Color(0xFF1E293B),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Map<String, double> expenses = {};
    double total = 0.0;

    for (var t in widget.txs) {
      if (!t.isIncome) {
        String cat = t.title.split('-').last.replaceAll('Gideri', '').trim();
        if (cat.isEmpty) cat = "Diğer";
        expenses[cat] = (expenses[cat] ?? 0) + t.amount;
        total += t.amount;
      }
    }

    var sortedExpenses = expenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    List<PieChartSectionData> sections = [];
    List<Widget> legendItems = [];

    for (int i = 0; i < sortedExpenses.length; i++) {
      final isTouched = i == touchedIndex;
      final color = _getHarmoniousColor(i, widget.projectColor);
      sections.add(
        PieChartSectionData(
          value: sortedExpenses[i].value,
          color: color,
          radius: isTouched ? 60 : 50,
          showTitle: false, // Metin çakışmasını engellemek için kapatıyoruz
        ),
      );
      legendItems.add(_buildSmallLegendItem(sortedExpenses[i].key, color));
    }

    return Column(
      children: [
        Expanded(
          child: PieChart(
            key: UniqueKey(), // Dependency hatası için kritik düzeltme
            PieChartData(
              sections: sections,
              centerSpaceRadius: 40,
              sectionsSpace: 4,
              borderData: FlBorderData(show: false),
              pieTouchData: PieTouchData(
                touchCallback: (FlTouchEvent event, pieTouchResponse) {
                  setState(() {
                    if (!event.isInterestedForInteractions ||
                        pieTouchResponse == null ||
                        pieTouchResponse.touchedSection == null) {
                      touchedIndex = -1;
                      return;
                    }
                    touchedIndex =
                        pieTouchResponse.touchedSection!.touchedSectionIndex;
                  });
                },
              ),
            ),
            swapAnimationDuration: const Duration(milliseconds: 800),
            swapAnimationCurve: Curves.easeOutCubic,
          ),
        ),
        const SizedBox(height: 16),
        // --- LEJAND (AÇIKLAMA) KUTUSU ---
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: legendItems,
        ),
        const SizedBox(height: 16),
        // Lüks Cam Efektli Dinamik Tooltip
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: touchedIndex != -1
              ? Container(
                  key: ValueKey(touchedIndex),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1E293B).withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    "${sortedExpenses[touchedIndex].key} - %${((sortedExpenses[touchedIndex].value / total) * 100).toStringAsFixed(1)}",
                    style: TextStyle(
                      color: const Color(0xFF1E293B),
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : Container(
                  key: const ValueKey(-1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: const Text(
                    "Detay için bir dilime dokunun",
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                ),
        ),
      ],
    );
  }
}

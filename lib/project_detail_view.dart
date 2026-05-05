import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'main.dart';
import 'auth_service.dart';
import 'app_models.dart';
import 'employee_search_sheet.dart';
import 'pdf_service.dart'; // Yeni PDF Modülü
import 'package:cloud_firestore/cloud_firestore.dart';
import 'project_service.dart';
import 'firestore_service.dart';
import 'gunluk_rapor_view.dart'; // YENİ GÜNLÜK RAPOR DOSYASI EKLENDİ

class ProjectDetailView extends StatefulWidget {
  final String tag;
  final ProjectItem project;
  const ProjectDetailView({
    super.key,
    required this.tag,
    required this.project,
  });

  @override
  State<ProjectDetailView> createState() => _ProjectDetailViewState();
}

class _ProjectDetailViewState extends State<ProjectDetailView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ProjectModel? _fullProject;
  List<Widget> _tabs = [];
  List<Widget> _tabViews = [];
  bool _tabsInitialized = false;

  @override
  void initState() {
    super.initState();
    _fetchFullProject();
    // TabController will be initialized in didChangeDependencies
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_tabsInitialized) {
      _setupTabs();
      _tabsInitialized = true;
    }
  }

  Future<void> _fetchFullProject() async {
    final doc = await FirebaseFirestore.instance
        .collection('projects')
        .doc(widget.project.id)
        .get();
    if (doc.exists && mounted) {
      setState(() {
        _fullProject = ProjectModel.fromFirestore(doc);
      });
    }
  }

  // 4. ROL BAZLI AKSİYON KISITLAMASI
  void _setupTabs() {
    final auth = context.read<AuthProvider>();
    List<Widget> localTabs = [];
    List<Widget> localTabViews = [];

    // Herkes Genel Özeti görür
    localTabs.add(const Tab(text: "Genel Özet"));
    localTabViews.add(_GenelOzetTab(project: widget.project));

    // Muhasebeci ve Patron finans sekmelerini görür
    if (auth.isMuhasebeci || auth.isPatron) {
      localTabs.addAll([
        const Tab(text: "Gelir Ekle"),
        const Tab(text: "Gider Ekle"),
        const Tab(text: "İşçi Ödemeleri"),
      ]);
      localTabViews.addAll([
        _GelirForm(project: widget.project),
        _GiderForm(project: widget.project),
        _IsciOdemeleriTab(project: widget.project),
      ]);
    }

    // Tüm meslekler (roller) günlük rapor (log) sayfasını görebilir
    localTabs.add(const Tab(text: "Günlük Rapor"));
    localTabViews.add(GunlukRaporView(project: widget.project));

    setState(() {
      _tabs = localTabs;
      _tabViews = localTabViews;
      _tabController = TabController(length: _tabs.length, vsync: this);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!_tabsInitialized) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: widget.project.color),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: widget.project.color),
        title: Hero(
          tag: widget.tag,
          child: Material(
            color: Colors.transparent,
            child: Text(
              widget.project.title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        // 2. PROJE BAZLI EKİP EKLEME BUTONU
        actions: [
          if (auth.isPatron)
            IconButton(
              icon: Icon(
                Icons.person_add_alt_1_rounded,
                color: widget.project.color,
              ),
              onPressed: () async {
                final result = await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => EmployeeSearchSheet(
                    projectId: widget.project.id,
                    currentTeam: _fullProject?.team ?? [],
                    projectColor: widget.project.color,
                  ),
                );
                if (result == true && mounted) {
                  await _fetchFullProject(); // Ekip listesini yenile
                }
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: widget.project.color,
          labelColor: widget.project.color,
          unselectedLabelColor: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.5),
          indicatorWeight: 3,
          onTap: (index) {
            HapticFeedback.selectionClick();
            _tabController.animateTo(index);
          },
          tabs: _tabs,
        ),
      ),
      body: TabBarView(controller: _tabController, children: _tabViews),
    );
  }
}

// ----------------- GENEL ÖZET (FINANCIAL DASHBOARD) -----------------
class _GenelOzetTab extends StatelessWidget {
  final ProjectItem project;
  const _GenelOzetTab({required this.project});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final formatCurrency = NumberFormat.currency(
      locale: "tr_TR",
      symbol: "₺",
      decimalDigits: 2,
    );

    return StreamBuilder<List<TransactionModel>>(
      stream: FirestoreService().streamEverything([project.id]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: project.color));
        }
        final txs = snapshot.data!;

        double gelir = 0.0;
        double gider = 0.0;
        double isciOdenen = 0.0;

        for (var t in txs) {
          if (t.type == 'income') gelir += t.amount;
          if (t.type == 'expense') gider += t.amount;
          if (t.type == 'labor') isciOdenen += t.amount;
        }
        double butce = gelir - gider - isciOdenen;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildPdfButton(context, finance),
            const SizedBox(height: 24),
            _buildInfoCard(
              context,
              title: "Toplam Bütçe Durumu",
              child: Column(
                children: [
                  _buildRow(
                    context,
                    "Proje Gelirleri",
                    formatCurrency.format(gelir),
                    const Color(0xFF39FF14),
                  ),
                  const SizedBox(height: 8),
                  _buildRow(
                    context,
                    "Genel Giderler",
                    formatCurrency.format(gider),
                    const Color(0xFFFF3131),
                  ),
                  const SizedBox(height: 8),
                  _buildRow(
                    context,
                    "İşçi Ödemeleri",
                    formatCurrency.format(isciOdenen),
                    const Color(0xFFFF3131),
                  ),
                  const Divider(color: Colors.white24, height: 24),
                  _buildRow(
                    context,
                    "Net Kasa",
                    formatCurrency.format(butce),
                    butce >= 0
                        ? const Color(0xFF39FF14)
                        : const Color(0xFFFF3131),
                    isBold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoCard(
              context,
              title: "Proje İlerlemesi",
              child: _buildProgress(context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPdfButton(BuildContext context, FinanceProvider finance) {
    return GestureDetector(
      onTap: () async {
        HapticFeedback.mediumImpact();
        await PdfService.showReportMenu(context, currentProject: project);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: project.color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: project.color.withValues(alpha: 0.5),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: project.color.withValues(alpha: 0.2),
              blurRadius: 15,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.picture_as_pdf_rounded, color: project.color, size: 28),
            const SizedBox(width: 12),
            Text(
              "PDF RAPOR OLUŞTUR",
              style: TextStyle(
                color: project.color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                shadows: [
                  Shadow(
                    color: project.color.withValues(alpha: 0.5),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: project.color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              shadows: [
                Shadow(
                  color: project.color.withValues(alpha: 0.5),
                  blurRadius: 10,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    String label,
    String val,
    Color color, {
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
            fontSize: 15,
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, -0.2),
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: Text(
            val,
            key: ValueKey<String>(val), // Veri tetikleyici
            style: TextStyle(
              color: color,
              fontSize: isBold ? 18 : 16,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress(BuildContext context) {
    if (project.endDate == null) {
      int days = DateTime.now().difference(project.startDate).inDays;
      return Text(
        "Süresiz / Devam Ediyor - $days. Gün",
        style: const TextStyle(color: Colors.white, fontSize: 16),
      );
    }
    int total = project.endDate!.difference(project.startDate).inDays;
    int current = DateTime.now().difference(project.startDate).inDays;
    double percent = total > 0 ? (current / total).clamp(0.0, 1.0) : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat('dd MMM yyyy', 'tr_TR').format(project.startDate),
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
            Text(
              DateFormat('dd MMM yyyy', 'tr_TR').format(project.endDate!),
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: percent,
            backgroundColor: Colors.white.withValues(alpha: 0.1),
            valueColor: AlwaysStoppedAnimation<Color>(project.color),
            minHeight: 10,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            "%${(percent * 100).toStringAsFixed(1)} Tamamlandı",
            style: TextStyle(color: project.color, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

// ----------------- GELİŞMİŞ GİDER FORMU -----------------
class _GiderForm extends StatefulWidget {
  final ProjectItem project;
  const _GiderForm({required this.project});

  @override
  State<_GiderForm> createState() => _GiderFormState();
}

class _GiderFormState extends State<_GiderForm> {
  final List<String> _giderTypes = [
    'Tuğla',
    'Beton',
    'Demir',
    'Kum',
    'Hazır Beton',
    'Elektrik/Priz',
    'Sıhhi Tesisat',
    'Kamyon Kiralama',
    'Hafriyat',
    'Vinç',
    'Akaryakıt',
    'İşçilik',
    'Diğer',
  ];
  final List<String> _birimler = ['Adet', 'Ton', 'Litre', 'm³', 'Saat'];

  String _selectedType = 'Beton';
  String _selectedBirim = 'm³';

  final _miktarCtrl = TextEditingController();
  final _fiyatCtrl = TextEditingController();
  final _faturaNoCtrl = TextEditingController();
  final _sozlesmeCtrl = TextEditingController();

  double _toplamTutar = 0.0;

  @override
  void initState() {
    super.initState();
    _miktarCtrl.addListener(_hesapla);
    _fiyatCtrl.addListener(_hesapla);
  }

  void _hesapla() {
    double miktar =
        double.tryParse(_miktarCtrl.text.replaceAll('.', '')) ?? 0.0;
    double fiyat = double.tryParse(_fiyatCtrl.text.replaceAll('.', '')) ?? 0.0;
    setState(() => _toplamTutar = miktar * fiyat);
  }

  @override
  void dispose() {
    _miktarCtrl.dispose();
    _fiyatCtrl.dispose();
    _faturaNoCtrl.dispose();
    _sozlesmeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formatCurrency = NumberFormat.currency(
      locale: "tr_TR",
      symbol: "₺",
      decimalDigits: 2,
    );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // GİDER TÜRÜ
        _buildDropdown(
          "Gider Türü",
          _giderTypes,
          _selectedType,
          (v) => setState(() => _selectedType = v!),
        ),
        const SizedBox(height: 16),

        // BİRİM VE MİKTAR (Yanyana Lüks Form)
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildDropdown(
                "Birim",
                _birimler,
                _selectedBirim,
                (v) => setState(() => _selectedBirim = v!),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: LuxuryInput(
                hint: "Miktar",
                controller: _miktarCtrl,
                type: TextInputType.number,
                formatters: [CurrencyFormatter()],
                focusColor: widget.project.color,
              ),
            ),
          ],
        ),

        LuxuryInput(
          hint: "Birim Fiyat (₺)",
          controller: _fiyatCtrl,
          type: TextInputType.number,
          formatters: [CurrencyFormatter()],
          focusColor: widget.project.color,
        ),

        // OTOMATİK HESAPLANAN TOPLAM TUTAR
        Container(
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: widget.project.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.project.color.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Toplam Tutar:",
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                  fontSize: 16,
                ),
              ),
              Text(
                formatCurrency.format(_toplamTutar),
                style: TextStyle(
                  color: widget.project.color,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: widget.project.color.withValues(alpha: 0.5),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        LuxuryInput(
          hint: "Fatura No (Sadece Sayı)",
          controller: _faturaNoCtrl,
          type: TextInputType.number,
          focusColor: widget.project.color,
        ),
        LuxuryInput(
          hint: "Sözleşme Toplam Tutarı (Opsiyonel)",
          controller: _sozlesmeCtrl,
          type: TextInputType.number,
          formatters: [CurrencyFormatter()],
          focusColor: widget.project.color,
        ),

        const SizedBox(height: 24),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.project.color,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () async {
            if (_toplamTutar <= 0) return;
            HapticFeedback.mediumImpact();
            bool? confirm = await showGlassConfirmDialog(
              context,
              "Gideri Kaydet",
              "$_selectedType faturası (₺${formatCurrency.format(_toplamTutar)}) kaydedilecek. Emin misiniz?",
            );
            if (confirm == true) {
              if (!context.mounted) return;
              final auth = context.read<AuthProvider>();
              final currentUser = auth.userModel;
              final tx = TransactionModel(
                id: '',
                projectId: widget.project.id,
                title: "$_selectedType Gideri",
                amount: _toplamTutar,
                type: 'expense',
                date: DateTime.now(),
              );
              if (currentUser != null) {
                await ProjectService().addTransaction(
                  widget.project.id,
                  tx,
                  currentUser,
                );
              }

              if (!context.mounted) return;
              await showSuccessAnimation(context, widget.project.color);
              _miktarCtrl.clear();
              _fiyatCtrl.clear();
              _faturaNoCtrl.clear();
              _sozlesmeCtrl.clear();
            }
          },
          child: const Text(
            "GİDERİ KAYDET",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    String label,
    List<String> items,
    String val,
    Function(String?) onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: val,
          dropdownColor: Theme.of(context).colorScheme.surface,
          icon: Icon(Icons.keyboard_arrow_down, color: widget.project.color),
          isExpanded: true,
          items: items
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(
                    e,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ----------------- GELİR FORMU & TAKSİT SİHİRBAZI -----------------
class _GelirForm extends StatefulWidget {
  final ProjectItem project;
  const _GelirForm({required this.project});

  @override
  State<_GelirForm> createState() => _GelirFormState();
}

class _GelirFormState extends State<_GelirForm> {
  final List<String> _gelirTypes = [
    'Hakediş Ödemesi',
    'Daire Satışı',
    'Dükkan Satışı',
    'Sermaye Artırımı',
    'Kredi Kullanımı',
    'Diğer Gelir',
  ];
  String _selectedType = 'Hakediş Ödemesi';
  String _paymentMode = 'Peşin';
  final _tutarCtrl = TextEditingController();

  @override
  void dispose() {
    _tutarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isSales =
        _selectedType == 'Daire Satışı' || _selectedType == 'Dükkan Satışı';
    final formatCurrency = NumberFormat.currency(
      locale: "tr_TR",
      symbol: "₺",
      decimalDigits: 2,
    );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedType,
              dropdownColor: Theme.of(context).colorScheme.surface,
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: widget.project.color,
              ),
              isExpanded: true,
              items: _gelirTypes
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(
                        e,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _selectedType = v!;
                _tutarCtrl.clear();
              }),
            ),
          ),
        ),
        const SizedBox(height: 24),

        if (isSales) ...[
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _paymentMode == 'Peşin'
                        ? widget.project.color
                        : Colors.grey.withValues(alpha: 0.2),
                    foregroundColor: _paymentMode == 'Peşin'
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => setState(() => _paymentMode = 'Peşin'),
                  child: const Text("Nakit / Peşin"),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _paymentMode == 'Taksitli'
                        ? widget.project.color
                        : Colors.grey.withValues(alpha: 0.2),
                    foregroundColor: _paymentMode == 'Taksitli'
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    setState(() => _paymentMode = 'Taksitli');
                    _openWizard(formatCurrency);
                  },
                  child: const Text("Taksitli Ödeme"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],

        if (!isSales || _paymentMode == 'Peşin') ...[
          LuxuryInput(
            hint: "Tutar (₺)",
            controller: _tutarCtrl,
            type: TextInputType.number,
            formatters: [CurrencyFormatter()],
            focusColor: widget.project.color,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.project.color,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () async {
              if (_tutarCtrl.text.isEmpty) return;
              double tutar =
                  double.tryParse(_tutarCtrl.text.replaceAll('.', '')) ?? 0.0;
              if (tutar <= 0) return;
              HapticFeedback.mediumImpact();
              bool? confirm = await showGlassConfirmDialog(
                context,
                "Geliri Kaydet",
                "$_selectedType geliri (₺${formatCurrency.format(tutar)}) kaydedilecek. Emin misiniz?",
              );
              if (confirm == true) {
                if (!context.mounted) return;
                final auth = context.read<AuthProvider>();
                final currentUser = auth.userModel;
                final tx = TransactionModel(
                  id: '',
                  projectId: widget.project.id,
                  title: _selectedType,
                  amount: tutar,
                  type: 'income',
                  date: DateTime.now(),
                  incomeType: _selectedType,
                );
                if (currentUser != null) {
                  await ProjectService().addTransaction(
                    widget.project.id,
                    tx,
                    currentUser,
                  );
                }

                if (!context.mounted) return;
                await showSuccessAnimation(context, widget.project.color);
                _tutarCtrl.clear();
              }
            },
            child: const Center(
              child: Text(
                "GELİRİ KAYDET",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _openWizard(NumberFormat formatCurrency) {
    final satisCtrl = TextEditingController();
    final pesinatCtrl = TextEditingController();
    final taksitCtrl = TextEditingController();
    final aylikTutar = ValueNotifier<double>(0.0);

    void hesapla() {
      double satis = double.tryParse(satisCtrl.text.replaceAll('.', '')) ?? 0.0;
      double pesinat =
          double.tryParse(pesinatCtrl.text.replaceAll('.', '')) ?? 0.0;
      int taksit = int.tryParse(taksitCtrl.text) ?? 1;
      if (taksit < 1) taksit = 1;
      double kalan = satis - pesinat;
      aylikTutar.value = kalan > 0 ? kalan / taksit : 0.0;
    }

    satisCtrl.addListener(hesapla);
    pesinatCtrl.addListener(hesapla);
    taksitCtrl.addListener(hesapla);

    showDialog(
      context: context,
      builder: (dialogContext) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A).withValues(alpha: 0.9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(
              color: widget.project.color.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          title: Text(
            "Taksit Sihirbazı",
            style: TextStyle(
              color: widget.project.color,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LuxuryInput(
                  hint: "Toplam Satış Fiyatı (₺)",
                  controller: satisCtrl,
                  type: TextInputType.number,
                  formatters: [CurrencyFormatter()],
                  focusColor: widget.project.color,
                ),
                LuxuryInput(
                  hint: "Peşinat (₺)",
                  controller: pesinatCtrl,
                  type: TextInputType.number,
                  formatters: [CurrencyFormatter()],
                  focusColor: widget.project.color,
                ),
                LuxuryInput(
                  hint: "Taksit Sayısı",
                  controller: taksitCtrl,
                  type: TextInputType.number,
                  focusColor: widget.project.color,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: widget.project.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: widget.project.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Aylık Ödeme:",
                        style: TextStyle(color: Colors.white70),
                      ),
                      ValueListenableBuilder<double>(
                        valueListenable: aylikTutar,
                        builder: (context, val, child) => Text(
                          formatCurrency.format(val),
                          style: TextStyle(
                            color: widget.project.color,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                "İPTAL",
                style: TextStyle(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.project.color,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                double pe =
                    double.tryParse(pesinatCtrl.text.replaceAll('.', '')) ??
                    0.0;
                if (pe > 0) {
                  final auth = context.read<AuthProvider>();
                  final currentUser = auth.userModel;
                  final tx = TransactionModel(
                    id: '',
                    projectId: widget.project.id,
                    title: "Daire Satış Peşinatı",
                    amount: pe,
                    type: 'income',
                    date: DateTime.now(),
                  );
                  if (currentUser != null) {
                    await ProjectService().addTransaction(
                      widget.project.id,
                      tx,
                      currentUser,
                    );
                  }
                }
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (!mounted) return;
                await showSuccessAnimation(context, widget.project.color);
              },
              child: const Text(
                "PLANI ONAYLA",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    ).then((_) {
      satisCtrl.dispose();
      pesinatCtrl.dispose();
      taksitCtrl.dispose();
      aylikTutar.dispose();
    });
  }
}

// ----------------- İŞÇİ ÖDEMELERİ TABLOSU -----------------
class _IsciOdemeleriTab extends StatefulWidget {
  final ProjectItem project;
  const _IsciOdemeleriTab({required this.project});

  @override
  State<_IsciOdemeleriTab> createState() => _IsciOdemeleriTabState();
}

class _IsciOdemeleriTabState extends State<_IsciOdemeleriTab> {
  void _showPaymentModal({WorkerPaymentModel? payment}) {
    HapticFeedback.lightImpact();
    final nameCtrl = TextEditingController(text: payment?.workerName ?? '');
    final roleCtrl = TextEditingController(text: payment?.role ?? '');
    final hakedisCtrl = TextEditingController(
      text: payment?.totalHakedis.toString() ?? '',
    );
    final paidCtrl = TextEditingController(
      text: payment?.paidAmount.toString() ?? '',
    );
    final notesCtrl = TextEditingController(text: payment?.notes ?? '');
    DateTime selectedDate = payment?.date ?? DateTime.now();
    bool isFullyPaid = payment != null ? payment.isPaid : false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
                    payment == null
                        ? "Yeni İşçi Ödeme Kaydı"
                        : "Ödemeyi Düzenle",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: "İşçi Adı Soyadı",
                      labelStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  TextField(
                    controller: roleCtrl,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: "Görev (Örn: Elektrikçi)",
                      labelStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  TextField(
                    controller: hakedisCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: "Toplam Hakediş (₺)",
                      labelStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    onChanged: (val) {
                      if (isFullyPaid) setModalState(() => paidCtrl.text = val);
                    },
                  ),
                  TextField(
                    controller: paidCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: "Alınan/Ödenen Tutar (₺)",
                      labelStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  TextField(
                    controller: notesCtrl,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: "Notlar",
                      labelStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    title: Text(
                      "Tamamı Ödendi",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    value: isFullyPaid,
                    activeColor: Colors.green,
                    onChanged: (val) {
                      setModalState(() {
                        isFullyPaid = val;
                        if (val) paidCtrl.text = hakedisCtrl.text;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.project.color,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    onPressed: () async {
                      if (nameCtrl.text.isEmpty || hakedisCtrl.text.isEmpty)
                        return;
                      final auth = context.read<AuthProvider>();
                      final db = FirebaseFirestore.instance;
                      final docRef = payment == null
                          ? db.collection('worker_payments').doc()
                          : db.collection('worker_payments').doc(payment.id);

                      final newPayment = WorkerPaymentModel(
                        id: docRef.id,
                        pID: widget.project.id,
                        workerName: nameCtrl.text,
                        role: roleCtrl.text,
                        totalHakedis: double.tryParse(hakedisCtrl.text) ?? 0.0,
                        paidAmount: double.tryParse(paidCtrl.text) ?? 0.0,
                        date: selectedDate,
                        notes: notesCtrl.text,
                        uID: auth.userModel!.uid,
                      );

                      final txRef = db
                          .collection('transactions')
                          .doc(docRef.id);
                      final tx = TransactionModel(
                        id: docRef.id,
                        projectId: widget.project.id,
                        title: "İşçi Ödemesi: ${newPayment.workerName}",
                        amount: newPayment.paidAmount,
                        type: 'labor',
                        category: 'İşçilik & Taşeron',
                        subCategory: newPayment.role,
                        date: newPayment.date,
                        notes: newPayment.notes,
                        isPaid: newPayment.isPaid,
                        createdBy: auth.userModel!.uid,
                      );

                      final batch = db.batch();
                      batch.set(
                        docRef,
                        newPayment.toFirestore(),
                        SetOptions(merge: true),
                      );
                      batch.set(
                        txRef,
                        tx.toFirestore(),
                        SetOptions(merge: true),
                      );
                      await batch.commit();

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        backgroundColor: widget.project.color,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showPaymentModal(),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('worker_payments')
            .where('pID', isEqualTo: widget.project.id)
            .orderBy('date', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                "Kayıtlı işçi ödemesi bulunmuyor.",
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            );
          }

          final workerPayments = snapshot.data!.docs
              .map((d) => WorkerPaymentModel.fromFirestore(d))
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: workerPayments.length,
            itemBuilder: (context, index) {
              final wp = workerPayments[index];
              return Card(
                color: Theme.of(context).colorScheme.surface,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: Theme.of(
                      context,
                    ).dividerColor.withValues(alpha: 0.1),
                  ),
                ),
                child: InkWell(
                  onTap: () => _showPaymentModal(payment: wp),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                wp.workerName,
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "${wp.role} • ${DateFormat('dd MMM yyyy').format(wp.date)}",
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                  fontSize: 12,
                                ),
                              ),
                              if (wp.notes.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  wp.notes,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.4),
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              NumberFormat.currency(
                                locale: 'tr_TR',
                                symbol: '₺',
                              ).format(wp.totalHakedis),
                              style: TextStyle(
                                color: widget.project.color,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  wp.isPaid ? "Ödendi" : "Bakiye",
                                  style: TextStyle(
                                    color: wp.isPaid
                                        ? Colors.green
                                        : Colors.redAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 24,
                                  child: Switch(
                                    value: wp.isPaid,
                                    activeColor: Colors.green,
                                    inactiveThumbColor: Colors.redAccent,
                                    inactiveTrackColor: Colors.redAccent
                                        .withValues(alpha: 0.3),
                                    onChanged: (val) async {
                                      HapticFeedback.lightImpact();
                                      double newAmount = val
                                          ? wp.totalHakedis
                                          : 0.0;
                                      final batch = FirebaseFirestore.instance
                                          .batch();
                                      batch.update(
                                        FirebaseFirestore.instance
                                            .collection('worker_payments')
                                            .doc(wp.id),
                                        {'paidAmount': newAmount},
                                      );
                                      batch.update(
                                        FirebaseFirestore.instance
                                            .collection('transactions')
                                            .doc(wp.id),
                                        {'amount': newAmount, 'isPaid': val},
                                      );
                                      await batch.commit();
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class LuxuryInput extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final TextInputType? type;
  final List<TextInputFormatter>? formatters;
  final Color focusColor;
  final String? prefixText;

  const LuxuryInput({
    super.key,
    required this.hint,
    required this.controller,
    this.type,
    this.formatters,
    required this.focusColor,
    this.prefixText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: TextField(
        controller: controller,
        keyboardType: type,
        inputFormatters: formatters,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: hint,
          labelStyle: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          prefixText: prefixText,
          prefixStyle: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: focusColor, width: 2),
          ),
        ),
      ),
    );
  }
}

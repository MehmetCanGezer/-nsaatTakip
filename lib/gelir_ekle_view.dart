import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'app_models.dart';
import 'auth_service.dart';
import 'project_service.dart';
import 'firestore_service.dart';

class GelirEkleView extends StatefulWidget {
  const GelirEkleView({super.key});

  @override
  State<GelirEkleView> createState() => _GelirEkleViewState();
}

class _GelirEkleViewState extends State<GelirEkleView> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedProjectId;
  String _incomeType = 'Daire Satışı';
  bool _isInstallment = false; // Peşin/Taksitli Switcher
  String _incomeCategory = 'Resmi';

  final _titleCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController(text: "1");
  final _unitPriceCtrl = TextEditingController();
  final _installmentCountCtrl = TextEditingController(text: "1");
  final _noteCtrl = TextEditingController();

  bool _isLoading = false;

  // Otomatik Tutar Hesaplama
  double get _calculatedTotal {
    final qty = double.tryParse(_quantityCtrl.text.replaceAll('.', '')) ?? 1.0;
    final price =
        double.tryParse(_unitPriceCtrl.text.replaceAll('.', '')) ?? 0.0;
    return qty * price;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final uid = auth.userModel?.uid ?? '';
    final role = auth.userRole ?? '';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Gelir Kaydı Ekle"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<List<ProjectModel>>(
        stream: FirestoreService().streamProjects(uid, role),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final projects = snapshot.data!;
          if (_selectedProjectId == null && projects.isNotEmpty) {
            _selectedProjectId = projects.first.id;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _buildDropdown(
                  "İlgili Şantiye",
                  projects
                      .map(
                        (p) =>
                            DropdownMenuItem(value: p.id, child: Text(p.title)),
                      )
                      .toList(),
                  _selectedProjectId,
                  (val) => setState(() => _selectedProjectId = val),
                ),
                const SizedBox(height: 16),
                _buildDropdown(
                  "Gelir Tipi",
                  [
                        'Hakediş Ödemesi',
                        'Daire Satışı',
                        'Dükkan Satışı',
                        'Sermaye Artırımı',
                        'Kredi Kullanımı',
                      ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  _incomeType,
                  (val) => setState(() => _incomeType = val.toString()),
                ),
                const SizedBox(height: 16),

                _buildDropdown(
                  "Kategori",
                  ['Resmi', 'Özel', 'Finansman']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  _incomeCategory,
                  (val) => setState(() => _incomeCategory = val.toString()),
                ),
                const SizedBox(height: 16),

                if (_incomeType == 'Daire Satışı' ||
                    _incomeType == 'Dükkan Satışı') ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: SwitchListTile(
                      title: const Text(
                        "Taksitli Satış",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      subtitle: const Text(
                        "Geleceğe dönük ödeme planı oluşturur",
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      value: _isInstallment,
                      activeThumbColor: const Color(0xFF1E3A8A),
                      onChanged: (val) => setState(() => _isInstallment = val),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                _buildTextField(
                  _titleCtrl,
                  "İşlem Başlığı (Örn: A Blok Daire 5 Satışı)",
                  Icons.title,
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        _quantityCtrl,
                        "Miktar/Adet",
                        Icons.numbers,
                        isNumber: true,
                        useFormatter: true,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildTextField(
                        _unitPriceCtrl,
                        "Birim Fiyat (₺)",
                        Icons.attach_money,
                        isNumber: true,
                        useFormatter: true,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_isInstallment &&
                    (_incomeType == 'Daire Satışı' ||
                        _incomeType == 'Dükkan Satışı')) ...[
                  _buildTextField(
                    _installmentCountCtrl,
                    "Taksit Sayısı (Ay)",
                    Icons.calendar_month,
                    isNumber: true,
                  ),
                  const SizedBox(height: 16),
                ],

                _buildTextField(
                  _noteCtrl,
                  "Ek Notlar (İsteğe Bağlı)",
                  Icons.note,
                  isRequired: false,
                ),
                const SizedBox(height: 32),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Toplam Gelir Tutarı:",
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        "${_calculatedTotal.toStringAsFixed(2)} ₺",
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    minimumSize: const Size(double.infinity, 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _isLoading ? null : _saveGelir,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          "GELİRİ KAYDET",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isNumber = false,
    bool isRequired = true,
    bool useFormatter = false,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      inputFormatters: useFormatter ? [_CurrencyFormatter()] : [],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
      ),
      validator: isRequired
          ? ((v) => v!.isEmpty ? 'Zorunlu alan' : null)
          : null,
    );
  }

  Widget _buildDropdown(
    String label,
    List<DropdownMenuItem<dynamic>> items,
    dynamic value,
    void Function(dynamic)? onChanged,
  ) {
    return DropdownButtonFormField(
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
      ),
      initialValue: value,
      items: items,
      onChanged: onChanged,
    );
  }

  Future<void> _saveGelir() async {
    if (!_formKey.currentState!.validate() || _selectedProjectId == null) {
      return;
    }
    setState(() => _isLoading = true);

    try {
      final currentUser = context.read<AuthProvider>().userModel!;

      List<TransactionModel> txList = [];

      if (_isInstallment &&
          (_incomeType == 'Daire Satışı' || _incomeType == 'Dükkan Satışı')) {
        int count = int.tryParse(_installmentCountCtrl.text) ?? 1;
        if (count < 1) count = 1;
        double installmentAmount = _calculatedTotal / count;

        for (int i = 0; i < count; i++) {
          // İlk ödeme peşinat (anında ödendi) kabul edilir, diğerleri ödeme bekleyen taksitlerdir.
          bool isPaid = i == 0;
          txList.add(
            TransactionModel(
              id: '',
              projectId: _selectedProjectId!,
              title:
                  "${_titleCtrl.text} (${i == 0 ? 'Peşinat' : '${i + 1}. Taksit'})",
              amount: installmentAmount,
              type: 'income',
              category: _incomeCategory,
              date: DateTime.now().add(Duration(days: 30 * i)),
              incomeType: _incomeType,
              subCategory: _noteCtrl.text,
              isPaid: isPaid,
              installmentNo: i + 1,
              totalInstallments: count,
            ),
          );
        }
      } else {
        // Peşin Satış / Tek Seferlik Gelir
        txList.add(
          TransactionModel(
            id: '',
            projectId: _selectedProjectId!,
            title: _titleCtrl.text,
            amount: _calculatedTotal,
            type: 'income',
            category: _incomeCategory,
            date: DateTime.now(),
            incomeType: _incomeType,
            subCategory: _noteCtrl.text,
            isPaid: true,
          ),
        );
      }

      // Toplu Kayıt İşlemi
      await ProjectService().addTransactionsBatch(
        _selectedProjectId!,
        txList,
        currentUser,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("İşlem Başarılı"),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Hata: $e")));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}

class _CurrencyFormatter extends TextInputFormatter {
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

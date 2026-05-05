import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'auth_service.dart';
import 'project_service.dart';

class GiderEkleView extends StatefulWidget {
  const GiderEkleView({super.key});

  @override
  State<GiderEkleView> createState() => _GiderEkleViewState();
}

class _GiderEkleViewState extends State<GiderEkleView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  String? _selectedProjectId;
  String? _selectedCategory;
  String? _selectedSubCategory;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;

  // Kapsamlı ve Profesyonel İnşaat Gider Kalemleri
  final Map<String, List<String>> _categories = {
    "Malzeme": ["Beton", "Demir", "Çimento", "Tuğla", "Kum", "Yalıtım"],
    "İşçilik": ["Taşeron Ödemeleri", "Günlük Yevmiyeler", "SGK Ödemeleri"],
    "Makine/Ekipman": ["Yakıt", "Vinç Kiralama", "Nakliye"],
  };

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _saveExpense() async {
    if (_formKey.currentState?.validate() != true) return;

    // Kategori Validation Kontrolleri
    if (_selectedCategory == null) {
      _showErrorSnackBar("Lütfen bir ana kategori seçin.");
      return;
    }

    if (_selectedSubCategory == null) {
      _showErrorSnackBar("Lütfen bir alt kategori seçin.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final auth = context.read<AuthProvider>();
      final currentUser = auth.userModel;
      if (currentUser == null) {
        _showErrorSnackBar(
          "Kullanıcı bilgileri okunamadı. Lütfen tekrar giriş yapın.",
        );
        setState(() => _isLoading = false);
        return;
      }
      final amount =
          double.tryParse(_amountCtrl.text.replaceAll('.', '')) ?? 0.0;
      final pId = _selectedProjectId ?? '';

      final docRef = FirebaseFirestore.instance
          .collection('transactions')
          .doc();

      await docRef
          .set({
            'id': docRef.id,
            'pID': pId,
            'title': _titleCtrl.text.trim(),
            'desc': _titleCtrl.text.trim(),
            'amount': amount,
            'type': 'expense',
            'category': _selectedCategory,
            'subCategory': _selectedSubCategory,
            'isPaid': true, // Gider olarak onaylı kaydedilir
            'date': Timestamp.fromDate(_selectedDate),
            't': FieldValue.serverTimestamp(),
            'uID': currentUser.uid,
            'createdBy': currentUser.uid,
            'r': currentUser.role.isNotEmpty ? currentUser.role : 'Personel',
            'uName': currentUser.name.isNotEmpty
                ? currentUser.name
                : 'Bilinmeyen Kullanıcı',
          })
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception(
              "Zaman Aşımı: İnternet bağlantınızı kontrol edin.",
            ),
          );

      if (pId.isNotEmpty) {
        await ProjectService().logActivity(
          pId,
          currentUser,
          'Gider Eklendi',
          '$amount TL tutarında "${_titleCtrl.text.trim()}" işlemi eklendi.',
          txID: docRef.id,
        );
      }

      if (mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Gider Başarıyla Kaydedildi",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _showErrorSnackBar(
          "Erişim Reddedildi: Kayıt yapmak için yetkiniz yok.",
        );
      } else {
        _showErrorSnackBar("Veritabanı Hatası: ${e.message}");
      }
    } catch (e) {
      _showErrorSnackBar(e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final currentUser = auth.userModel;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          "Yeni Gider Ekle",
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                physics: const BouncingScrollPhysics(),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (currentUser != null)
                        StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('constructions')
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) return const SizedBox();
                            // Index ve ArrayContains hatasını atlatmak için Dart tarafında güvenli filtreleme
                            final projects = snapshot.data!.docs.where((doc) {
                              final data = doc.data() as Map<String, dynamic>;
                              final team = List<String>.from(
                                data['team'] ?? data['u'] ?? [],
                              );
                              final createdBy =
                                  data['uID']?.toString() ??
                                  data['uid']?.toString() ??
                                  data['createdBy']?.toString() ??
                                  '';
                              return team.contains(currentUser.uid) ||
                                  createdBy == currentUser.uid;
                            }).toList();

                            return DropdownButtonFormField<String>(
                              value: _selectedProjectId,
                              decoration: _inputDecoration(
                                "Şantiye / Proje Seçin (Opsiyonel)",
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text(
                                    "Genel Gider (Proje Bağımsız)",
                                    style: TextStyle(color: Color(0xFF64748B)),
                                  ),
                                ),
                                ...projects.map((doc) {
                                  final data =
                                      doc.data() as Map<String, dynamic>;
                                  return DropdownMenuItem(
                                    value: doc.id,
                                    child: Text(
                                      data['n'] ??
                                          data['title'] ??
                                          'İsimsiz Proje',
                                    ),
                                  );
                                }),
                              ],
                              onChanged: (val) =>
                                  setState(() => _selectedProjectId = val),
                            );
                          },
                        ),
                      const SizedBox(height: 20),

                      // Dinamik Ana Kategori Dropdown
                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        validator: (value) =>
                            value == null ? "Lütfen ana kategori seçin" : null,
                        decoration: _inputDecoration("Ana Kategori Seçin *"),
                        items: _categories.keys.map((cat) {
                          return DropdownMenuItem(value: cat, child: Text(cat));
                        }).toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedCategory = val;
                            _selectedSubCategory =
                                null; // Kategori değişince alt kategoriyi sıfırla
                          });
                        },
                      ),
                      const SizedBox(height: 20),

                      // Dinamik Alt Kategori Dropdown
                      if (_selectedCategory != null)
                        DropdownButtonFormField<String>(
                          value: _selectedSubCategory,
                          validator: (value) => value == null
                              ? "Lütfen alt kategori seçin"
                              : null,
                          decoration: _inputDecoration("Alt Kategori Seçin *"),
                          items: _categories[_selectedCategory]!.map((subCat) {
                            return DropdownMenuItem(
                              value: subCat,
                              child: Text(subCat),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedSubCategory = val),
                        ),
                      if (_selectedCategory != null) const SizedBox(height: 20),

                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          _CurrencyFormatter(),
                        ], // Binlik ayırıcı
                        validator: (value) {
                          if (value == null || value.trim().isEmpty)
                            return "Lütfen tutar girin";
                          if (double.tryParse(value.replaceAll('.', '')) ==
                              null)
                            return "Geçerli bir tutar girin";
                          return null;
                        },
                        decoration: _inputDecoration("Tutar (₺) *").copyWith(
                          prefixIcon: const Icon(
                            Icons.attach_money,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      TextFormField(
                        controller: _titleCtrl,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? "Lütfen açıklama girin"
                            : null,
                        decoration: _inputDecoration("Açıklama / Başlık *"),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 20),

                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        tileColor: Colors.white,
                        title: Text(
                          "İşlem Tarihi: ${DateFormat('dd MMM yyyy', 'tr_TR').format(_selectedDate)}",
                          style: const TextStyle(
                            color: Color(0xFF1E293B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.calendar_today,
                          color: Color(0xFF1E3A8A),
                        ),
                        onTap: () => _selectDate(context),
                      ),
                      const SizedBox(height: 24),
                      const Divider(),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Text(
                          "Bugünkü İşlemler",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                      _buildTodayTransactions(),
                      const SizedBox(
                        height: 80,
                      ), // Butonun arkasında kalmaması için
                    ],
                  ),
                ),
              ),
            ),

            // Sabit Gider Kaydet Butonu Restorasyonu
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1E293B).withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: _isLoading ? null : _saveExpense,
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      )
                    : const Text(
                        "GİDERİ KAYDET",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayTransactions() {
    final auth = context.read<AuthProvider>();
    final uid = auth.userModel?.uid ?? '';

    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where('uID', isEqualTo: uid)
          .where('type', isEqualTo: 'expense')
          // orderBy ve inequality (>, <) aynı anda kullanılırsa Index gerekir.
          // Index hatasından kaçınmak için Firestore'da sadece eşitliklere bakıp tarihi Dart tarafında filtreleyeceğiz.
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snapshot.hasError) {
          if (snapshot.error.toString().contains('index')) {
            debugPrint(
              "🔥 [FIRESTORE INDEX HATASI] Dizini oluşturmak için bu linke tıklayın:\n${snapshot.error}",
            );
            return const Text(
              "Dizin (Index) oluşturuluyor... Lütfen bekleyin.",
              style: TextStyle(color: Colors.orangeAccent),
            );
          }
          return const Text("Bir hata oluştu.");
        }
        if (!snapshot.hasData || (snapshot.data?.docs.isEmpty ?? true)) {
          return const Text(
            "Bugün için henüz gider girilmedi.",
            style: TextStyle(color: Color(0xFF64748B)),
          );
        }

        // INDEX HATASI ÇÖZÜMÜ: Zaman aralığı filtresi Dart'a alındı
        final allDocs = snapshot.data?.docs ?? [];
        final docs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final txDate = (data['t'] as Timestamp?)?.toDate() ?? DateTime.now();
          return txDate.isAfter(
                startOfDay.subtract(const Duration(seconds: 1)),
              ) &&
              txDate.isBefore(endOfDay.add(const Duration(seconds: 1)));
        }).toList();

        // Tarihe göre sıralama
        docs.sort((a, b) {
          final dateA = (a.data() as Map<String, dynamic>)['t'] as Timestamp?;
          final dateB = (b.data() as Map<String, dynamic>)['t'] as Timestamp?;
          return (dateB?.toDate() ?? DateTime.now()).compareTo(
            dateA?.toDate() ?? DateTime.now(),
          );
        });

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final title = data['desc'] ?? data['title'] ?? 'İşlem';
            final amount = data['amount']?.toDouble() ?? 0.0;
            final cat = data['category'] ?? '';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFF43F5E).withOpacity(0.1),
                child: const Icon(
                  Icons.receipt_long,
                  color: Color(0xFFF43F5E),
                  size: 18,
                ),
              ),
              title: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(cat, style: const TextStyle(fontSize: 12)),
              trailing: Text(
                "- $amount ₺",
                style: const TextStyle(
                  color: Color(0xFFF43F5E),
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          },
        );
      },
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF64748B)),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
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

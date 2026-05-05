import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'app_models.dart';
import 'main.dart'; // CurrencyFormatter ve showGlassConfirmDialog için

class WorkersView extends StatefulWidget {
  final String projectId;
  final UserModel currentUser;

  const WorkersView({
    super.key,
    required this.projectId,
    required this.currentUser,
  });

  @override
  State<WorkersView> createState() => _WorkersViewState();
}

class _WorkersViewState extends State<WorkersView> {
  void _showPaymentModal({WorkerPaymentModel? payment}) {
    HapticFeedback.lightImpact();
    final nameCtrl = TextEditingController(text: payment?.workerName ?? '');
    final roleCtrl = TextEditingController(text: payment?.role ?? '');
    final hakedisFormatter = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '',
      decimalDigits: 0,
    );
    final hakedisCtrl = TextEditingController(
      text: payment != null && payment.totalHakedis > 0
          ? hakedisFormatter.format(payment.totalHakedis).trim()
          : '',
    );
    final notesCtrl = TextEditingController(text: payment?.notes ?? '');
    DateTime selectedDate = payment?.date ?? DateTime.now();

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
                    payment == null
                        ? "Yeni İşçi Ödeme Kaydı"
                        : "Ödemeyi Düzenle",
                    style: const TextStyle(
                      color: Color(0xFF1E3A8A),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: "İşçi Adı Soyadı",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  TextField(
                    controller: roleCtrl,
                    decoration: const InputDecoration(
                      labelText: "Görev (Örn: Elektrikçi)",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  TextField(
                    controller: hakedisCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CurrencyFormatter()],
                    decoration: const InputDecoration(
                      labelText: "Toplam Hakediş (₺)",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: "Notlar",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (payment != null) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF1F5F9),
                        foregroundColor: const Color(0xFF1E3A8A),
                        minimumSize: const Size(double.infinity, 50),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PaymentHistoryScreen(
                              worker: payment,
                              projectId: widget.projectId,
                              currentUser: widget.currentUser,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.history),
                      label: const Text(
                        "Tekrarlanan Ödeme & Geçmiş",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    onPressed: () async {
                      if (nameCtrl.text.isEmpty || hakedisCtrl.text.isEmpty)
                        return;

                      final db = FirebaseFirestore.instance;
                      final docRef = payment == null
                          ? db.collection('worker_payments').doc()
                          : db.collection('worker_payments').doc(payment.id);

                      final parsedHakedis =
                          double.tryParse(
                            hakedisCtrl.text.replaceAll('.', ''),
                          ) ??
                          0.0;

                      final newPayment = WorkerPaymentModel(
                        id: docRef.id,
                        pID: widget.projectId,
                        workerName: nameCtrl.text,
                        role: roleCtrl.text,
                        totalHakedis: parsedHakedis,
                        paidAmount: payment?.paidAmount ?? 0.0,
                        date: selectedDate,
                        notes: notesCtrl.text,
                        uID: widget.currentUser.uid,
                      );

                      await docRef.set(
                        newPayment.toFirestore(),
                        SetOptions(merge: true),
                      );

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

  Widget _buildStatCard(
    String title,
    double amount,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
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
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            NumberFormat.currency(
              locale: 'tr_TR',
              symbol: '₺',
              decimalDigits: 0,
            ).format(amount),
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "İşçi Ödemeleri & Genel Özet",
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF1E3A8A),
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showPaymentModal(),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('transactions')
            .where('pID', isEqualTo: widget.projectId)
            .snapshots(),
        builder: (context, txSnap) {
          if (txSnap.connectionState == ConnectionState.waiting)
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
            );

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('worker_payments')
                .where('pID', isEqualTo: widget.projectId)
                .orderBy('date', descending: true)
                .snapshots(),
            builder: (context, wpSnap) {
              if (wpSnap.connectionState == ConnectionState.waiting)
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
                );

              // --- HESAPLAMALAR ---
              double toplamInsaatGideri = 0;
              double toplamGelir = 0;

              if (txSnap.hasData) {
                for (var doc in txSnap.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final type = data['type'] as String? ?? 'expense';
                  final isPaid = data['isPaid'] ?? true;
                  final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;

                  if (type == 'expense' && isPaid) toplamInsaatGideri += amount;
                  if (type == 'income' && isPaid) toplamGelir += amount;
                }
              }

              double toplamIsciHakedis = 0;
              double odenenIsciUcreti = 0;
              List<WorkerPaymentModel> workerPayments = [];

              if (wpSnap.hasData) {
                workerPayments = wpSnap.data!.docs
                    .map((d) => WorkerPaymentModel.fromFirestore(d))
                    .toList();
                for (var wp in workerPayments) {
                  toplamIsciHakedis += wp.totalHakedis;
                  odenenIsciUcreti += wp.paidAmount;
                }
              }

              double odenecekIsciBakiyesi =
                  toplamIsciHakedis - odenenIsciUcreti;
              double genelToplamGider = toplamInsaatGideri + odenenIsciUcreti;
              double netKarZarar = toplamGelir - genelToplamGider;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // GENEL ÖZET PANELİ
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E3A8A).withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "ŞANTİYE GENEL ÖZETİ",
                          style: TextStyle(
                            color: Color(0xFF1E3A8A),
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                "Ödenen Maaş",
                                odenenIsciUcreti,
                                Colors.green,
                                Icons.check_circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                "Ödenecek / Bekleyen",
                                odenecekIsciBakiyesi,
                                Colors.orangeAccent,
                                Icons.pending_actions,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                "İnşaat Gideri",
                                toplamInsaatGideri,
                                Colors.blueAccent,
                                Icons.construction,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                "Net Kar/Zarar",
                                netKarZarar,
                                netKarZarar >= 0
                                    ? Colors.green
                                    : Colors.redAccent,
                                Icons.account_balance_wallet,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // İŞÇİ ÖDEME LİSTESİ
                  const Text(
                    "İşçi Ödeme Takip Formu",
                    style: TextStyle(
                      color: Color(0xFF1E3A8A),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (workerPayments.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          "Kayıtlı işçi ödemesi bulunmuyor.",
                          style: TextStyle(color: Color(0xFF64748B)),
                        ),
                      ),
                    )
                  else
                    ...workerPayments.map((wp) {
                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        wp.workerName,
                                        style: const TextStyle(
                                          color: Color(0xFF1E293B),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        "${wp.role} • ${DateFormat('dd MMM yyyy').format(wp.date)}",
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (wp.notes.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          wp.notes,
                                          style: const TextStyle(
                                            color: Color(0xFF94A3B8),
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
                                      style: const TextStyle(
                                        color: Color(0xFF1E3A8A),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          wp.isPaid
                                              ? "Tamamen Ödendi"
                                              : "Bakiye: ${NumberFormat.currency(locale: 'tr_TR', symbol: '₺').format(wp.totalHakedis - wp.paidAmount)}",
                                          style: TextStyle(
                                            color: wp.isPaid
                                                ? Colors.green
                                                : Colors.redAccent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    PaymentHistoryScreen(
                                                      worker: wp,
                                                      projectId:
                                                          widget.projectId,
                                                      currentUser:
                                                          widget.currentUser,
                                                    ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                0xFF1E3A8A,
                                              ).withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Text(
                                              "Ödemeleri Yönet",
                                              style: TextStyle(
                                                color: Color(0xFF1E3A8A),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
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
                    }),
                  const SizedBox(height: 80),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// --- YENİ SEKMELER / EKRANLAR: ÖDEME GEÇMİŞİ VE TEKRARLANAN ÖDEMELER ---
class PaymentHistoryScreen extends StatefulWidget {
  final WorkerPaymentModel worker;
  final String projectId;
  final UserModel currentUser;

  const PaymentHistoryScreen({
    super.key,
    required this.worker,
    required this.projectId,
    required this.currentUser,
  });

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<bool> _authenticate() async {
    try {
      final localAuth = LocalAuthentication();
      bool canCheck =
          await localAuth.canCheckBiometrics ||
          await localAuth.isDeviceSupported();
      if (!canCheck) return true;
      return await localAuth.authenticate(
        localizedReason: 'Ödemeyi onaylamak için doğrulama yapın',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return true; // Hata durumunda işlemi engelleme
    }
  }

  void _showAddPaymentModal({PaymentHistoryModel? payment}) {
    final amountFormatter = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '',
      decimalDigits: 0,
    );
    final amountCtrl = TextEditingController(
      text: payment != null && payment.amount > 0
          ? amountFormatter.format(payment.amount).trim()
          : '',
    );
    DateTime pDate = payment?.paymentDate ?? DateTime.now();
    DateTime? nDate = payment?.nextPaymentDate;
    String selectedStatus = payment?.status ?? 'Ödendi';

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
                    payment == null ? "Yeni Ödeme Ekle" : "Ödemeyi Düzenle",
                    style: const TextStyle(
                      color: Color(0xFF1E3A8A),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CurrencyFormatter()],
                    decoration: const InputDecoration(
                      labelText: "Ödenen / Ödenecek Tutar (₺)",
                      labelStyle: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // UI Modernizasyonu: Tamamı Ödendi Butonu
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      double balance =
                          widget.worker.totalHakedis - widget.worker.paidAmount;
                      if (balance > 0) {
                        amountCtrl.text = amountFormatter
                            .format(balance)
                            .trim();
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E3A8A),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF1E3A8A).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        "Tamamı Ödendi",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      "Şu Anki Ödeme Tarihi: ${DateFormat('dd MMM yyyy').format(pDate)}",
                    ),
                    trailing: const Icon(
                      Icons.calendar_today,
                      color: Color(0xFF1E3A8A),
                    ),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: pDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setModalState(() => pDate = d);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      nDate != null
                          ? "Sonraki Ödeme: ${DateFormat('dd MMM yyyy').format(nDate!)}"
                          : "Sonraki Ödeme (İsteğe Bağlı)",
                    ),
                    trailing: const Icon(
                      Icons.update,
                      color: Colors.orangeAccent,
                    ),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate:
                            nDate ??
                            DateTime.now().add(const Duration(days: 30)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setModalState(() => nDate = d);
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedStatus,
                    decoration: const InputDecoration(
                      labelText: "Ödeme Durumu",
                    ),
                    items: ['Ödendi', 'Bekliyor']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setModalState(() => selectedStatus = v!),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    onPressed: () async {
                      if (amountCtrl.text.isEmpty) return;
                      if (!await _authenticate()) return;

                      final docRef = payment == null
                          ? _db
                                .collection('worker_payments')
                                .doc(widget.worker.id)
                                .collection('payment_history')
                                .doc()
                          : _db
                                .collection('worker_payments')
                                .doc(widget.worker.id)
                                .collection('payment_history')
                                .doc(payment.id);
                      final parsedAmount =
                          double.tryParse(
                            amountCtrl.text.replaceAll('.', ''),
                          ) ??
                          0.0;

                      final hist = PaymentHistoryModel(
                        id: docRef.id,
                        paymentDate: pDate,
                        amount: parsedAmount,
                        nextPaymentDate: nDate,
                        status: selectedStatus,
                        creationDate: payment?.creationDate,
                        createdBy: payment?.createdBy ?? widget.currentUser.uid,
                      );

                      final snap = await _db
                          .collection('worker_payments')
                          .doc(widget.worker.id)
                          .collection('payment_history')
                          .get();
                      double currentTotal = 0;
                      for (var d in snap.docs) {
                        if (d.id != docRef.id &&
                            d.data()['status'] == 'Ödendi') {
                          currentTotal += (d.data()['amount'] ?? 0.0);
                        }
                      }
                      if (selectedStatus == 'Ödendi')
                        currentTotal += parsedAmount;

                      final batch = _db.batch();
                      batch.set(docRef, hist.toFirestore());
                      batch.update(
                        _db.collection('worker_payments').doc(widget.worker.id),
                        {'paidAmount': currentTotal},
                      );

                      final txRef = _db
                          .collection('transactions')
                          .doc(docRef.id);
                      if (selectedStatus == 'Ödendi') {
                        final tx = TransactionModel(
                          id: docRef.id,
                          projectId: widget.projectId,
                          title: "İşçi Ödemesi: ${widget.worker.workerName}",
                          amount: parsedAmount,
                          type: 'labor',
                          category: 'İşçilik & Taşeron',
                          subCategory: widget.worker.role,
                          date: pDate,
                          isPaid: true,
                          createdBy: widget.currentUser.uid,
                        );
                        batch.set(
                          txRef,
                          tx.toFirestore(),
                          SetOptions(merge: true),
                        );
                      } else {
                        batch.delete(txRef);
                      }

                      await batch.commit();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text(
                      "ÖDEMEYİ KAYDET",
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

  Future<void> _togglePaymentStatus(
    PaymentHistoryModel payment,
    bool isPaid,
  ) async {
    HapticFeedback.mediumImpact();
    final newStatus = isPaid ? 'Ödendi' : 'Bekliyor';

    final workerRef = _db.collection('worker_payments').doc(widget.worker.id);
    final paymentRef = workerRef.collection('payment_history').doc(payment.id);
    final txRef = _db.collection('transactions').doc(payment.id);

    final batch = _db.batch();
    batch.update(paymentRef, {'status': newStatus});

    final snap = await workerRef.collection('payment_history').get();
    double currentTotal = 0;
    for (var d in snap.docs) {
      if (d.id == payment.id) {
        if (newStatus == 'Ödendi') currentTotal += payment.amount;
      } else {
        if (d.data()['status'] == 'Ödendi') {
          currentTotal += (d.data()['amount'] ?? 0.0);
        }
      }
    }
    batch.update(workerRef, {'paidAmount': currentTotal});

    if (newStatus == 'Ödendi') {
      final tx = TransactionModel(
        id: payment.id,
        projectId: widget.projectId,
        title: "İşçi Ödemesi: ${widget.worker.workerName}",
        amount: payment.amount,
        type: 'labor',
        category: 'İşçilik & Taşeron',
        subCategory: widget.worker.role,
        date: payment.paymentDate,
        isPaid: true,
        createdBy: widget.currentUser.uid,
      );
      batch.set(txRef, tx.toFirestore(), SetOptions(merge: true));
    } else {
      batch.delete(txRef);
    }

    await batch.commit();
  }

  Future<void> _deletePayment(PaymentHistoryModel payment) async {
    // Güvenlik Kontrolü
    final txDoc = await _db.collection('transactions').doc(payment.id).get();
    if (txDoc.exists) {
      final txData = txDoc.data() as Map<String, dynamic>;
      if (widget.currentUser.role != 'patron' &&
          txData['uID'] != widget.currentUser.uid) {
        throw Exception(
          'Bu işlemi silme yetkiniz yok. Sadece kendi eklediğiniz verileri silebilirsiniz.',
        );
      }
    }

    final snap = await _db
        .collection('worker_payments')
        .doc(widget.worker.id)
        .collection('payment_history')
        .get();
    double newTotal = 0;
    for (var d in snap.docs) {
      if (d.id != payment.id && d.data()['status'] == 'Ödendi') {
        newTotal += (d.data()['amount'] ?? 0.0);
      }
    }
    final batch = _db.batch();
    batch.delete(
      _db
          .collection('worker_payments')
          .doc(widget.worker.id)
          .collection('payment_history')
          .doc(payment.id),
    );
    batch.update(_db.collection('worker_payments').doc(widget.worker.id), {
      'paidAmount': newTotal,
    });
    batch.delete(_db.collection('transactions').doc(payment.id));
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text("${widget.worker.workerName} - Ödemeler"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF1E3A8A),
        onPressed: () => _showAddPaymentModal(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Yeni Ödeme Ekle",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _db
            .collection('worker_payments')
            .doc(widget.worker.id)
            .collection('payment_history')
            .orderBy('paymentDate', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
            );
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
            return const Center(
              child: Text(
                "Henüz ödeme geçmişi bulunmuyor.",
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            );

          final docs = snapshot.data!.docs;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final hist = PaymentHistoryModel.fromFirestore(docs[index]);
              final bool canDelete =
                  widget.currentUser.role == 'patron' ||
                  hist.createdBy == widget.currentUser.uid;

              return Dismissible(
                key: Key(hist.id),
                direction: canDelete
                    ? DismissDirection.endToStart
                    : DismissDirection.none,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                // ÇÖZÜM: Red Screen hatasını önlemek için silme işlemi asenkron beklenip liste ağacından öyle düşürülür.
                confirmDismiss: (direction) async {
                  try {
                    await _deletePayment(hist);
                    return true;
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          e.toString().replaceAll('Exception: ', ''),
                        ),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                    return false;
                  }
                },
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    onTap: () => _showAddPaymentModal(payment: hist),
                    title: Text(
                      "${NumberFormat.currency(locale: 'tr_TR', symbol: '₺').format(hist.amount)} - ${hist.status}",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: hist.status == 'Ödendi'
                            ? Colors.green
                            : Colors.orangeAccent,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          "İlk Ödeme Tarihi: ${DateFormat('dd MMM yyyy').format(hist.paymentDate)}",
                        ),
                        if (hist.nextPaymentDate != null)
                          Text(
                            "Sonraki Ödeme: ${DateFormat('dd MMM yyyy').format(hist.nextPaymentDate!)}",
                            style: const TextStyle(color: Colors.orangeAccent),
                          ),
                        if (hist.creationDate != null)
                          Text(
                            "Kayıt Tarihi: ${DateFormat('dd MMM yyyy').format(hist.creationDate!)}",
                            style: const TextStyle(
                              color: Colors.blueAccent,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: hist.status == 'Ödendi',
                          activeColor: Colors.green,
                          inactiveThumbColor: Colors.orangeAccent,
                          onChanged: (val) => _togglePaymentStatus(hist, val),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.edit,
                            color: Color(0xFF64748B),
                            size: 20,
                          ),
                          onPressed: () => _showAddPaymentModal(payment: hist),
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import 'auth_service.dart';
import 'main.dart'; // ProjectItem modeli için
import 'project_service.dart';

class GunlukRaporView extends StatefulWidget {
  final ProjectItem project;

  const GunlukRaporView({super.key, required this.project});

  @override
  State<GunlukRaporView> createState() => _GunlukRaporViewState();
}

class _GunlukRaporViewState extends State<GunlukRaporView> {
  late Stream<QuerySnapshot> _logsStream;

  @override
  void initState() {
    super.initState();
    _logsStream = FirebaseFirestore.instance
        .collection('logs')
        .where('pID', isEqualTo: widget.project.id)
        .orderBy('t', descending: true)
        .snapshots();
  }

  void _showEditLogModal(
    BuildContext context,
    String docId,
    String currentAction,
    String currentDetails,
    Color color,
  ) {
    final actionCtrl = TextEditingController(text: currentAction);
    final detailsCtrl = TextEditingController(text: currentDetails);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalContext).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(30),
              ),
              border: Border(
                top: BorderSide(
                  color: color.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Log Kaydını Düzenle",
                    style: TextStyle(
                      color: const Color(0xFF1E293B),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: actionCtrl,
                    style: const TextStyle(color: Color(0xFF1E293B)),
                    decoration: InputDecoration(
                      labelText: "İşlem Başlığı",
                      labelStyle: TextStyle(color: const Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: const Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: Color(0xFF1E3A8A),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: detailsCtrl,
                    style: const TextStyle(color: Color(0xFF1E293B)),
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: "İşlem Detayı / Açıklama",
                      labelStyle: TextStyle(color: const Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: const Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: Color(0xFF1E3A8A),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: const Color(0xFF1E3A8A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () async {
                      if (actionCtrl.text.trim().isEmpty) return;
                      await FirebaseFirestore.instance
                          .collection('logs')
                          .doc(docId)
                          .update({
                            'action': actionCtrl.text.trim(),
                            'details': detailsCtrl.text.trim(),
                            'editTime': FieldValue.serverTimestamp(),
                          });
                      if (modalContext.mounted) {
                        Navigator.pop(modalContext);
                      }
                    },
                    child: const Text(
                      "GÜNCELLE",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return StreamBuilder<QuerySnapshot>(
      stream: _logsStream,
      builder: (context, snapshot) {
        // YÜKLEME DURUMU
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: widget.project.color),
          );
        }

        // HATA DURUMU
        if (snapshot.hasError) {
          final errorStr = snapshot.error.toString();
          // Dizin oluşuyorsa özel mesaj
          if (errorStr.contains('failed-precondition') ||
              errorStr.contains('index')) {
            return const Center(
              child: Text(
                "Veritabanı optimize ediliyor (Dizin oluşturuluyor).\nLütfen 2-3 dakika bekleyin...",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.orangeAccent, fontSize: 14),
              ),
            );
          }
          return Center(
            child: Text(
              "Hata: ${snapshot.error}",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.redAccent),
            ),
          );
        }

        // BOŞ DURUM
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              "Henüz işlem yapılmadı.",
              style: TextStyle(color: Color(0xFF64748B), fontSize: 16),
            ),
          );
        }

        final docs = snapshot.data!.docs;

        // LİSTE GÖRÜNÜMÜ
        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final docId = docs[index].id;
            final data = docs[index].data() as Map<String, dynamic>;
            final uID = data['uID'] as String?;
            final action = data['action'] ?? 'İşlem';
            final details = data['details'] ?? '';
            final uName = data['uName'] ?? 'Bilinmeyen Kullanıcı';
            final t = data['t'] as Timestamp?;
            final date = t?.toDate() ?? DateTime.now();

            final currentUid = auth.user?.uid ?? auth.userModel?.uid;
            final userRole = auth.userRole;
            final canEdit =
                (userRole == 'patron') || (uID != null && uID == currentUid);

            // Renk ve İkon mantığı
            bool isIncome = action.toLowerCase().contains('gelir');
            bool isExpense =
                action.toLowerCase().contains('gider') ||
                action.toLowerCase().contains('işçi ödemesi');
            Color iconColor = const Color(0xFF1E3A8A); // Mavi
            IconData icon = Icons.history;

            if (isIncome) {
              iconColor = const Color(0xFF39FF14);
              icon = Icons.arrow_upward_rounded;
            } else if (isExpense) {
              iconColor = const Color(0xFFFF3131);
              icon = Icons.arrow_downward_rounded;
            }

            return Slidable(
              key: ValueKey(docId),
              enabled: canEdit,
              endActionPane: ActionPane(
                motion: const ScrollMotion(),
                extentRatio: 0.25,
                children: [
                  SlidableAction(
                    onPressed: (ctx) async {
                      bool? confirm = await showGlassConfirmDialog(
                        context,
                        "Tam Silme (Senkronize)",
                        "Bu işlem hem günlük rapordan hem de finansal bakiyeden kalıcı olarak silinecek. Devam?",
                      );
                      if (confirm == true) {
                        final currentUser = context
                            .read<AuthProvider>()
                            .userModel;
                        if (currentUser != null) {
                          await ProjectService().deleteLogAndTransaction(
                            docId,
                            widget.project.id,
                            details,
                            currentUser,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Kayıt tamamen silindi ve bakiye güncellendi.',
                                ),
                              ),
                            );
                          }
                        }
                      }
                    },
                    backgroundColor: const Color(
                      0xFFFF3131,
                    ).withValues(alpha: 0.8),
                    foregroundColor: Colors.white,
                    icon: Icons.delete_outline,
                    label: 'Sil',
                    borderRadius: BorderRadius.circular(16),
                  ),
                ],
              ),
              child: Card(
                color: Theme.of(context).colorScheme.surface,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: Theme.of(
                      context,
                    ).dividerColor.withValues(alpha: 0.1),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: iconColor, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "$uName - $action",
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              details,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.6),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              DateFormat(
                                'dd MMM yyyy - HH:mm',
                                'tr_TR',
                              ).format(date),
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.4),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canEdit)
                        Column(
                          children: [
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Colors.blueAccent,
                                size: 20,
                              ),
                              onPressed: () => _showEditLogModal(
                                context,
                                docId,
                                action,
                                details,
                                iconColor,
                              ),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              onPressed: () async {
                                bool? confirm = await showGlassConfirmDialog(
                                  context,
                                  "Tam Silme (Senkronize)",
                                  "Bu işlem hem günlük rapordan hem de finansal bakiyeden kalıcı olarak silinecek. Devam?",
                                );
                                if (confirm == true) {
                                  final currentUser = context
                                      .read<AuthProvider>()
                                      .userModel;
                                  if (currentUser != null) {
                                    await ProjectService()
                                        .deleteLogAndTransaction(
                                          docId,
                                          widget.project.id,
                                          details,
                                          currentUser,
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Kayıt tamamen silindi ve bakiye güncellendi.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                }
                              },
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
    );
  }
}

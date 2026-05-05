import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class RecycleBinView extends StatefulWidget {
  const RecycleBinView({super.key});

  @override
  State<RecycleBinView> createState() => _RecycleBinViewState();
}

class _RecycleBinViewState extends State<RecycleBinView> {
  // Otomatik Temizlik Fonksiyonu (24 Saati aşanları kalıcı siler)
  Future<void> _checkAndAutoClean(
    DocumentSnapshot doc,
    String collection,
  ) async {
    final data = doc.data() as Map<String, dynamic>;
    final deletedAt = (data['deletedAt'] as Timestamp?)?.toDate();

    if (deletedAt != null &&
        DateTime.now().difference(deletedAt).inHours >= 24) {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(doc.id)
          .delete();
    }
  }

  Future<void> _restoreItem(String collection, String id) async {
    await FirebaseFirestore.instance.collection(collection).doc(id).update({
      'isDeleted': false,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Öğe başarıyla geri yüklendi."),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _hardDelete(String collection, String id) async {
    await FirebaseFirestore.instance.collection(collection).doc(id).delete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          "Çöp Kutusu",
          style: TextStyle(
            color: Colors.redAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.redAccent),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Colors.redAccent.withOpacity(0.1),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.info_outline, color: Colors.redAccent, size: 20),
                SizedBox(width: 8),
                Text(
                  "Sildiğiniz öğeler 24 saat içinde kalıcı olarak silinir.",
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('transactions')
                  .where('isDeleted', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "Çöp kutusu boş.",
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;

                    // 24 Saat kontrolü
                    _checkAndAutoClean(doc, 'transactions');

                    final title =
                        data['desc'] ?? data['title'] ?? 'Bilinmeyen İşlem';
                    final amount = data['amount']?.toString() ?? '0.0';
                    final deletedAt =
                        (data['deletedAt'] as Timestamp?)?.toDate() ??
                        DateTime.now();

                    return Dismissible(
                      key: Key(doc.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.delete_forever,
                          color: Colors.white,
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        await _hardDelete('transactions', doc.id);
                        return true;
                      },
                      child: Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFF1F5F9),
                            child: Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                          ),
                          title: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                          subtitle: Text(
                            "Silinme: ${DateFormat('dd MMM HH:mm', 'tr_TR').format(deletedAt)}\nTutar: $amount ₺",
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.restore,
                              color: Colors.green,
                            ),
                            onPressed: () =>
                                _restoreItem('transactions', doc.id),
                            tooltip: "Geri Al",
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

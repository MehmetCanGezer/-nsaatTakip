import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'santiye_model.dart';

// Firebase Şantiye Servisi (Stabil Sürüm)
class SantiyeService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> saveSantiye(
    SantiyeModel santiye, {
    required String userRole,
    required String userId,
    String subscriptionPlan = 'Ücretsiz', // Varsayılan olarak Free kabul edilir
  }) async {
    // Yetki Kontrolü: Patron değilse ve şantiyeyi o oluşturmadıysa engelle
    if (userRole != 'patron' &&
        santiye.id != null &&
        santiye.createdBy != userId) {
      throw Exception("Bu şantiyeyi düzenleme yetkiniz bulunmuyor.");
    }

    final docRef = santiye.id != null
        ? _db.collection('projects').doc(santiye.id)
        : _db.collection('projects').doc();

    await docRef.set(santiye.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteSantiye(String id, {required String userRole}) async {
    if (userRole != 'patron') {
      throw Exception("Şantiye silme yetkiniz yalnızca patronlara aittir.");
    }

    final batch = _db.batch();

    // Soft Delete (Çöp Kutusuna Gönder) Flags
    final deleteData = {
      'isDeleted': true,
      'deletedAt': FieldValue.serverTimestamp(),
    };

    final txSnapshot = await _db
        .collection('transactions')
        .where('pID', isEqualTo: id)
        .get();
    for (var doc in txSnapshot.docs) {
      batch.update(doc.reference, deleteData);
    }

    final logsSnapshot = await _db
        .collection('logs')
        .where('pID', isEqualTo: id)
        .get();
    for (var doc in logsSnapshot.docs) {
      batch.update(doc.reference, deleteData);
    }

    final wpSnapshot = await _db
        .collection('worker_payments')
        .where('pID', isEqualTo: id)
        .get();
    for (var doc in wpSnapshot.docs) {
      batch.update(doc.reference, deleteData);
    }

    final projectRef = _db.collection('projects').doc(id);
    batch.update(projectRef, deleteData);

    // İşlemi atomik (WriteBatch) olarak çalıştır: Ya hepsi silinir ya hiçbiri
    await batch.commit();
  }
}

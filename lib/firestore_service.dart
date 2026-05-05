import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_models.dart';

// Clean Architecture odaklı Veritabanı Yönetimi
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // --- KULLANICI YÖNETİMİ ---
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists) return UserModel.fromFirestore(doc);
    } catch (e) {
      // Hata raporlama entegrasyonu buraya gelecek
    }
    return null;
  }

  // --- PROJE YÖNETİMİ (Project Sharing & RBAC) ---
  Stream<List<ProjectModel>> streamProjects(String userId, String userRole) {
    return _db
        .collection('projects')
        .snapshots()
        .map((snapshot) {
          // HATA YAKALAMA VE VERİ KONTROLÜ
          if (snapshot.docs.isEmpty) {
            // İSTENEN EMPTY STATE LOGLAMASI
            print("Kullanıcı ID: $userId için veri bulunamadı");
          }

          final List<ProjectModel> allProjects = [];
          for (var doc in snapshot.docs) {
            try {
              // VERİ YAPISI KONTROLÜ: Gelen ham Firestore verisini terminale yazdırır
              debugPrint(
                "📦 [DEBUG] Ham Şantiye Verisi (${doc.id}): ${doc.data()}",
              );

              final project = ProjectModel.fromFirestore(doc);

              // GÜVENLİ FİLTRELEME MANTIĞI:
              // Firebase filtre sorunlarından kaçınmak için filtrelemeyi Dart tarafında yapıyoruz.
              if (project.createdBy == userId ||
                  project.team.contains(userId)) {
                allProjects.add(project);
              }
            } catch (e) {
              // Model alan isimleri (Örn: pName vs name) eşleşmiyorsa çökmeyi önler ve hatayı yazar
              debugPrint("❌ [DEBUG] MODEL DÖNÜŞTÜRME HATASI (${doc.id}): $e");
            }
          }

          // Sıralamayı (En yeni en üstte) Dart tarafında güvenli şekilde yapıyoruz (Index gerektirmez)
          allProjects.sort((a, b) => b.startDate.compareTo(a.startDate));

          return allProjects;
        })
        .handleError((error) {
          debugPrint(
            "🔥 [FIRESTORE HATA] Şantiyeler çekilemedi. İzinler veya koleksiyon adı hatalı olabilir: $error",
          );
        });
  }

  // --- YENİ: TÜM İŞLEMLERİ pID ÜZERİNDEN SORGULAMA (SYNC FIX) ---
  Stream<List<TransactionModel>> streamAllTransactions(
    List<String> projectIds,
  ) {
    if (projectIds.isEmpty) return Stream.value([]);
    return _db
        .collection('transactions')
        .where('pID', whereIn: projectIds)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => TransactionModel.fromFirestore(d))
              .toList();
          list.sort(
            (a, b) => b.date.compareTo(a.date),
          ); // Dart tarafında güvenli sıralama
          return list;
        });
  }

  Stream<List<TransactionModel>> streamAllLaborPayments(
    List<String> projectIds,
  ) {
    if (projectIds.isEmpty) return Stream.value([]);
    return _db
        .collection('transactions') // Tek merkez
        .where('pID', whereIn: projectIds)
        .snapshots()
        .map((snapshot) {
          final docs = snapshot.docs.where(
            (d) => (d.data() as Map<String, dynamic>)['type'] == 'labor',
          );
          final list = docs
              .map((doc) => TransactionModel.fromFirestore(doc))
              .toList();
          list.sort((a, b) => b.date.compareTo(a.date));
          return list;
        });
  }

  // --- YENİ: DASHBOARD İÇİN TÜM HAREKETLERİ ÇEKEN STREAM ---
  Stream<List<TransactionModel>> streamEverything(List<String> projectIds) {
    if (projectIds.isEmpty) return Stream.value([]);
    return _db
        .collection('transactions')
        .where('pID', whereIn: projectIds)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => TransactionModel.fromFirestore(d)).toList(),
        );
  }
}

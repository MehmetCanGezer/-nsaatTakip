import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'app_models.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class ProjectService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // --- 1. KULLANICI ARAMA VE FİLTRELEME (SearchService mantığı) ---
  Future<List<UserModel>> searchUsers(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return [];

    try {
      // 1. & 2. E-posta üzerinden büyük/küçük harf duyarsız arama
      final emailFuture = _db
          .collection('users')
          .where('email', isEqualTo: trimmedQuery.toLowerCase())
          .get();

      // 3. İsim üzerinden 'ile başlayan' esnek arama (case-sensitive)
      // Not: Firestore'un 'startsWith' sorguları büyük/küçük harfe duyarlıdır.
      // Tam bir çözüm için veritabanında 'name_lowercase' gibi bir alan tutulmalıdır.
      final nameFuture = _db
          .collection('users')
          .where('name', isGreaterThanOrEqualTo: trimmedQuery)
          .where('name', isLessThanOrEqualTo: '$trimmedQuery\uf8ff')
          .get();

      // Her iki sorguyu aynı anda çalıştırıp sonuçları bekle
      final results = await Future.wait([emailFuture, nameFuture]);
      final emailDocs = results[0].docs;
      final nameDocs = results[1].docs;

      // Yinelenen sonuçları engellemek için Map kullan
      final Map<String, UserModel> uniqueUsers = {};

      for (var doc in emailDocs) {
        uniqueUsers[doc.id] = UserModel.fromFirestore(doc);
      }
      for (var doc in nameDocs) {
        uniqueUsers[doc.id] = UserModel.fromFirestore(doc);
      }

      return uniqueUsers.values.toList();
    } catch (e) {
      return [];
    }
  }

  // --- YENİ: PROJE & ŞANTİYE OLUŞTURMA (AUTHOR TRACKING İLE) ---
  Future<String> createProject(
    ProjectModel project,
    UserModel currentUser,
  ) async {
    // 2. & 5. Yetki ve Veri Doğrulaması (Null ve Boş Kontrolü)
    if (currentUser.uid.isEmpty || currentUser.role.isEmpty) {
      throw Exception(
        "Yetkilendirme Hatası: Geçerli bir kullanıcı oturumu veya rolü bulunamadı.",
      );
    }
    if (project.title.trim().isEmpty) {
      throw Exception("Veri Hatası: Şantiye (Proje) adı boş bırakılamaz.");
    }

    final docRef = _db.collection('projects').doc();

    // 3. VERİ TABANINDAKİ 'A' PROJESİ GÜVENCESİ:
    // Proje oluşturulurken kişinin kendisi de otomatik olarak 'team' dizisine ve 'permissions' map'ine eklenir.
    final List<String> updatedTeam = List.from(project.team);
    if (!updatedTeam.contains(currentUser.uid))
      updatedTeam.add(currentUser.uid);

    final Map<String, dynamic> updatedPermissions = Map.from(
      project.permissions,
    );
    updatedPermissions[currentUser.uid] = currentUser.role;

    final newProject = ProjectModel(
      id: docRef.id,
      title: project.title,
      startDate: project.startDate,
      endDate: project.endDate,
      colorHex: project.colorHex,
      status: project.status,
      team: updatedTeam,
      permissions: updatedPermissions,
      createdBy: currentUser.uid, // uID atanıyor
      authorRole: currentUser.role, // r atanıyor
    );

    // 1. & 3. & 4. Await Doğrulaması, Try-Catch ve Offline (Zaman Aşımı) Kontrolü
    try {
      // İnternet yoksa veya kural engeline takılırsa 10 saniye içinde hata fırlatır
      await docRef
          .set(newProject.toFirestore())
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception(
              "Zaman Aşımı: İnternet bağlantınızı kontrol edin. Veriniz internet geldiğinde senkronize edilecektir.",
            ),
          );

      // Analytics Log: Şantiye Eklendi
      await FirebaseAnalytics.instance.logEvent(
        name: 'santiye_eklendi',
        parameters: {'project_id': docRef.id, 'role': currentUser.role},
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          "Erişim Reddedildi: Şantiye eklemek için yetkiniz yok veya deneme süreniz dolmuş olabilir.",
        );
      }
      throw Exception("Veritabanı Hatası: ${e.message}");
    } catch (e) {
      throw Exception(e.toString());
    }

    // 4. KONSOL LOGLAMA (Debug): İşlem bittikten sonra ID'yi yazdır
    debugPrint(
      "🔥 [DEBUG] Yeni Şantiye Başarıyla Oluşturuldu. Koleksiyon: 'projects', Döküman ID: ${docRef.id}, Oluşturan: ${currentUser.uid}",
    );

    return docRef.id;
  }

  // --- YENİ: GİDER/GELİR KAYDI OLUŞTURMA (AUTHOR TRACKING İLE) ---
  Future<void> addTransaction(
    String projectId,
    TransactionModel transaction,
    UserModel currentUser,
  ) async {
    final docRef = _db.collection('transactions').doc();

    final transactionData = transaction.toFirestore();
    transactionData['pID'] = projectId;
    transactionData['uID'] = currentUser.uid;
    transactionData['createdBy'] =
        currentUser.uid; // Modelin işlemi tanıması için zorunlu
    transactionData['type'] = transaction.type;
    transactionData['amount'] = transaction.amount;
    transactionData['t'] = FieldValue.serverTimestamp();
    transactionData['r'] = currentUser.role.isNotEmpty
        ? currentUser.role
        : 'Personel';
    // GÜVENLİK VE RULES UYUMU: 'uName' alanı zorunlu!
    transactionData['uName'] = currentUser.name.isNotEmpty
        ? currentUser.name
        : 'Bilinmeyen Kullanıcı';

    // HATA AYIKLAMA (DEBUG) İÇİN KONSOL LOGU
    print("Gönderilen Veri: $transactionData");

    await docRef.set(transactionData);

    await logActivity(
      projectId,
      currentUser,
      transaction.type == 'income' ? 'Gelir Eklendi' : 'Gider Eklendi',
      '${transaction.amount} TL tutarında "${transaction.title}" işlemi eklendi.',
      txID: docRef.id,
    );
  }

  // --- YENİ: TOPLU GELİR/GİDER KAYDI OLUŞTURMA (TAKSİTLENDİRME DESTEĞİ) ---
  Future<void> addTransactionsBatch(
    String projectId,
    List<TransactionModel> transactions,
    UserModel currentUser,
  ) async {
    final batch = _db.batch();

    for (var tx in transactions) {
      final docRef = _db.collection('transactions').doc();
      final txData = tx.toFirestore();
      txData['pID'] = projectId;
      txData['uID'] = currentUser.uid;
      txData['createdBy'] = currentUser.uid;
      txData['type'] = tx.type;
      txData['amount'] = tx.amount;
      txData['t'] = Timestamp.fromDate(
        tx.date,
      ); // Taksitler için ileri tarih atanır
      txData['r'] = currentUser.role.isNotEmpty ? currentUser.role : 'Personel';
      txData['uName'] = currentUser.name.isNotEmpty
          ? currentUser.name
          : 'Bilinmeyen Kullanıcı';

      batch.set(docRef, txData);

      await logActivity(
        projectId,
        currentUser,
        tx.type == 'income' ? 'Gelir Eklendi' : 'Gider Eklendi',
        '${tx.amount} TL tutarında "${tx.title}" işlemi eklendi.',
        txID: docRef.id,
      );
    }

    await batch.commit();
  }

  Future<void> deleteTransaction(
    String projectId,
    TransactionModel transaction,
    UserModel currentUser,
  ) async {
    if (currentUser.role != 'patron' &&
        transaction.createdBy != currentUser.uid) {
      throw Exception(
        'Bu işlemi silme yetkiniz yok. Sadece kendi eklediğiniz verileri silebilirsiniz.',
      );
    }

    // YENİ: Soft Delete Mantığı
    final deleteData = {
      'isDeleted': true,
      'deletedAt': FieldValue.serverTimestamp(),
    };
    await _db.collection('transactions').doc(transaction.id).update(deleteData);

    final exactLogs = await _db
        .collection('logs')
        .where('txID', isEqualTo: transaction.id)
        .get();
    for (var doc in exactLogs.docs) {
      await doc.reference.update(deleteData);
    }

    final oldLogsSnapshot = await _db
        .collection('logs')
        .where('pID', isEqualTo: projectId)
        .get();

    for (var doc in oldLogsSnapshot.docs) {
      final details = doc.data()['details'] as String? ?? '';
      if (details.contains(transaction.title) &&
          details.contains(transaction.amount.toString())) {
        await doc.reference.update(deleteData);
      }
    }

    await logActivity(
      projectId,
      currentUser,
      'İşlem Silindi',
      '${currentUser.name} tarafından "${transaction.title}" işlemi kalıcı olarak silindi.',
    );
  }

  // --- YENİ: LOG ÜZERİNDEN SİLME (TAM SENKRONİZASYON) ---
  Future<void> deleteLogAndTransaction(
    String logId,
    String projectId,
    String details,
    UserModel currentUser,
  ) async {
    final logDoc = await _db.collection('logs').doc(logId).get();
    if (logDoc.exists) {
      final logData = logDoc.data() as Map<String, dynamic>;
      if (currentUser.role != 'patron' && logData['uID'] != currentUser.uid) {
        throw Exception(
          'Bu log kaydını silme yetkiniz yok. Sadece kendi eklediğiniz verileri silebilirsiniz.',
        );
      }
    }

    // 1. Logu sil
    await _db.collection('logs').doc(logId).delete();

    // 2. İlgili finansal işlemi (Transaction) bul ve sil (Bakiyeden anında düşmesi için)
    final txSnapshot = await _db
        .collection('transactions')
        .where('pID', isEqualTo: projectId)
        .get();

    for (var doc in txSnapshot.docs) {
      final txData = doc.data();
      final title = txData['title'] as String? ?? '';
      final amount = txData['amount']?.toString() ?? '';

      // Eğer tutar ve başlık log detaylarında geçiyorsa bu o işlemdir, siliyoruz
      if (details.contains(title) && details.contains(amount)) {
        await doc.reference.delete();
      }
    }
  }

  Future<void> deleteLaborPayment(
    String projectId,
    TransactionModel payment,
    UserModel currentUser,
  ) async {
    if (currentUser.role != 'patron' && payment.createdBy != currentUser.uid) {
      throw Exception(
        'Bu işlemi silme yetkiniz yok. Sadece kendi eklediğiniz verileri silebilirsiniz.',
      );
    }

    final deleteData = {
      'isDeleted': true,
      'deletedAt': FieldValue.serverTimestamp(),
    };
    await _db.collection('transactions').doc(payment.id).update(deleteData);

    await logActivity(
      projectId,
      currentUser,
      'İşçi Ödemesi Silindi',
      '${payment.amount} TL tutarındaki "${payment.title}" işçi ödemesi silindi.',
    );
  }

  // --- YENİ: İŞLEM DÜZENLEME (LAST EDITED BY DESTEKLİ) ---
  Future<void> updateTransaction(
    String transactionId,
    String projectId,
    Map<String, dynamic> updates,
    UserModel currentUser,
  ) async {
    updates['lastEditedBy'] = currentUser.name;
    updates['lastEditedById'] = currentUser.uid;
    updates['editTime'] = FieldValue.serverTimestamp();

    print("🔥 [DEBUG] Güncellenecek İşlem (Transaction): $updates");
    await _db.collection('transactions').doc(transactionId).update(updates);

    await logActivity(
      projectId,
      currentUser,
      'Düzenleme Yapıldı', // YENİ İSTENEN METİN
      '${currentUser.name} tarafından "${updates['title'] ?? 'bir işlem'}" işlemi düzenlendi.',
      txID: transactionId,
    );
  }

  Future<void> addLaborPayment({
    required String projectId,
    required String personnel,
    required double amount,
    required UserModel currentUser,
  }) async {
    final docRef = _db.collection('transactions').doc();

    final newPayment = TransactionModel(
      id: docRef.id,
      projectId: projectId,
      title: personnel,
      amount: amount,
      type: 'labor',
      date: DateTime.now(),
      createdBy: currentUser.uid,
    );

    final paymentData = newPayment.toFirestore();
    paymentData['pID'] = projectId;
    paymentData['uID'] = currentUser.uid;
    paymentData['createdBy'] =
        currentUser.uid; // Modelin işlemi tanıması için zorunlu
    paymentData['type'] = 'labor';
    paymentData['amount'] = amount;
    paymentData['t'] = FieldValue.serverTimestamp();
    paymentData['r'] = currentUser.role.isNotEmpty
        ? currentUser.role
        : 'Personel';
    // GÜVENLİK VE RULES UYUMU: 'uName' alanı zorunlu!
    paymentData['uName'] = currentUser.name.isNotEmpty
        ? currentUser.name
        : 'Bilinmeyen Kullanıcı';

    // HATA AYIKLAMA (DEBUG) İÇİN KONSOL LOGU
    print("Gönderilen Veri: $paymentData");

    await docRef.set(paymentData);

    await logActivity(
      projectId,
      currentUser,
      'İşçi Ödemesi Eklendi',
      '$amount TL tutarında "$personnel" için işçi ödemesi kaydedildi.',
      txID: docRef.id,
    );
  }

  // --- PROJEYE ÜYE EKLEME (RBAC) ---
  Future<void> addMemberToProject(String projectId, UserModel user) async {
    // update yerine set(merge:true) kullanıyoruz. Proje dokümanı eksikse çökmeyi önler.
    await _db.collection('projects').doc(projectId).set({
      'team': FieldValue.arrayUnion([user.uid]),
      'permissions': {user.uid: user.role},
    }, SetOptions(merge: true));
  }

  // --- 3. MERKEZİ LOGLAMA (LOGS KOLEKSİYONU) ---
  Future<void> logActivity(
    String projectId,
    UserModel currentUser,
    String action,
    String details, {
    String? txID,
  }) async {
    final logRef = _db.collection('logs').doc();

    final Map<String, dynamic> logData = {
      'pID': projectId,
      'uID': currentUser.uid,
      'type': 'log',
      'amount': 0.0,
      'uName': currentUser.name.isNotEmpty
          ? currentUser.name
          : 'Bilinmeyen Kullanıcı',
      'uRole': currentUser.role.isNotEmpty ? currentUser.role : 'Personel',
      'action': action,
      'details': details,
      't': FieldValue.serverTimestamp(),
      if (txID != null) 'txID': txID,
    };
    print("Gönderilen Veri: $logData");

    await logRef.set(logData);
  }

  // --- 4. VERİ GÜVENLİĞİ SİMÜLASYONU VE LİSTELEME ---
  Stream<List<ActivityLogModel>> streamActivityLogs(
    String projectId,
    String currentUserId,
    List<String> projectTeam,
  ) {
    if (!projectTeam.contains(currentUserId)) {
      return Stream.value([]);
    }

    return _db
        .collection('logs')
        .where('pID', isEqualTo: projectId)
        .orderBy('t', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            return ActivityLogModel(
              id: doc.id,
              userId: data['uID'] ?? '',
              userName: data['uName'] ?? 'Bilinmeyen',
              action: "${data['action']} - ${data['details']}",
              timestamp: (data['t'] as Timestamp?)?.toDate() ?? DateTime.now(),
            );
          }).toList(),
        );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_models.dart';

class SubscriptionService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 1. Ödeme sonrası aboneliği kaydetme / güncelleme
  Future<void> saveSubscription(SubscriptionModel model) async {
    await _db
        .collection('subscriptions')
        .doc(model.userId)
        .set(model.toFirestore(), SetOptions(merge: true));
  }

  // 2. Kullanıcının abonelik durumunu anlık olarak (Stream) dinleme
  Stream<SubscriptionModel?> getSubscription(String userId) {
    return _db
        .collection('subscriptions')
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists ? SubscriptionModel.fromFirestore(doc) : null);
  }

  // 3. Kullanıcı giriş yaptığında aboneliği yoksa ücretsiz (free) planı başlatma
  Future<void> initializeSubscription(String userId) async {
    final docRef = _db.collection('subscriptions').doc(userId);
    final docSnap = await docRef.get();

    // Eğer koleksiyonda kullanıcıya ait bir döküman yoksa oluştur
    if (!docSnap.exists) {
      final defaultSubscription = SubscriptionModel(
        userId: userId,
        planType: 'free',
        status: 'active',
        startDate: DateTime.now(),
        willRenew: false,
      );

      await docRef.set(defaultSubscription.toFirestore());
    }
  }
}

import 'package:flutter/material.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_models.dart';
import 'subscription_service.dart';
import 'purchase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _user;
  User? get user => _user;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _userRole;
  String? get userRole => _userRole;

  String? _userName;
  String? get userName => _userName;

  UserModel? _userModel;
  UserModel? get userModel => _userModel;

  // Beni Hatırla ve Biyometrik Seçenekleri
  bool _rememberMe = true;
  bool get rememberMe => _rememberMe;
  bool _biometricEnabled = false;
  bool get biometricEnabled => _biometricEnabled;
  bool _isBiometricAuthenticated = false;
  bool get isBiometricAuthenticated => _isBiometricAuthenticated;

  // --- DİNAMİK ABONELİK (PAYWALL LOGIC) ---
  SubscriptionModel? _subscription;
  SubscriptionModel? get subscription => _subscription;
  bool get isPremium => (_subscription?.planType ?? 'free') != 'free';

  // 3 Günlük Ücretsiz Deneme Süresi Kontrolü
  bool get isWithinTrial {
    final creationTime = _user?.metadata.creationTime;
    if (creationTime == null) return false;
    final diff = DateTime.now().difference(creationTime);
    return diff.inDays < 3;
  }

  int get remainingTrialDays {
    final creationTime = _user?.metadata.creationTime;
    if (creationTime == null) return 0;
    final diff = DateTime.now().difference(creationTime);
    final remaining = 3 - diff.inDays;
    return remaining > 0 ? remaining : 0;
  }

  // MAĞAZA İNCELEMESİ (APP REVIEW) İÇİN ÖZEL TEST HESABI TANIMI
  bool get isTestAccount =>
      _user?.email?.toLowerCase() == 'test@netmaliyet.com';

  // PATRON OLMAYAN KULLANICILAR VE TEST HESAPLARI ABONELİKTEN MUAFTIR
  bool get hasAccess {
    if (isTestAccount) return true;
    if (!isPatron) return true;
    return isPremium || isWithinTrial;
  }

  StreamSubscription<SubscriptionModel?>? _subStream;

  // RBAC (Rol Bazlı Yetkilendirme) Helper Metotları
  bool get isPatron => _userRole == 'patron';
  bool get isMuhasebeci => _userRole == 'muhasebeci';
  bool get isSefi => _userRole == 'sefi';

  final LocalAuthentication _localAuth = LocalAuthentication();

  AuthProvider() {
    _initSettings();
  }

  Future<void> _initSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _rememberMe = prefs.getBool('rememberMe') ?? true;
    _biometricEnabled = prefs.getBool('biometricEnabled') ?? false;

    // Eğer beni hatırla kapalıysa ve önceden giriş yapılmışsa çıkış yap
    if (!_rememberMe && _auth.currentUser != null) {
      await _auth.signOut();
    } else if (_biometricEnabled && _auth.currentUser != null) {
      // Biyometrik aktifse başlangıçta kilitli tut
      _isBiometricAuthenticated = false;
      _triggerBiometricAuth();
    } else {
      _isBiometricAuthenticated = true;
    }

    _auth.authStateChanges().listen((User? user) async {
      _user = user;
      if (user != null) {
        await _fetchUserData(user.uid);

        // Premium erişim için abonelik Stream dinleyicisi başlatılıyor
        _subStream?.cancel();
        _subStream = SubscriptionService().getSubscription(user.uid).listen((
          sub,
        ) {
          _subscription = sub;
          notifyListeners();
        });
      } else {
        _userModel = null; // Çıkış yapıldığında modeli mutlaka sıfırla
        _userRole = null;
        _userName = null;
        _subscription = null;
        _subStream?.cancel();
      }
      _isLoading = false;
      notifyListeners();
    });

    // Her koşulda (internet yavaşlığı, stream takılması vb.) 6 saniye sonra zorla açılışı tetikle
    Future.delayed(const Duration(seconds: 6), () {
      if (_isLoading) {
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  Future<void> _triggerBiometricAuth() async {
    try {
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'NetMaliyet\'e giriş yapmak için doğrulayın',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
      _isBiometricAuthenticated = didAuthenticate;
      if (!didAuthenticate) {
        await signOut(); // Doğrulama iptal edilirse çıkış yap
      }
      notifyListeners();
    } catch (e) {
      _isBiometricAuthenticated =
          true; // Hata durumunda (ör. emülatör) fallback
      notifyListeners();
    }
  }

  Future<void> toggleRememberMe(bool value) async {
    _rememberMe = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rememberMe', value);
    notifyListeners();
  }

  Future<void> toggleBiometric(bool value) async {
    _biometricEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometricEnabled', value);
    notifyListeners();
  }

  Future<void> _fetchUserData(String uid) async {
    try {
      // Zaman aşımı (Timeout) eklenerek sonsuz bekleme engellendi
      final doc = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(
            const Duration(
              seconds: 10,
            ), // İnternet yavaşlığına karşı süre uzatıldı
            onTimeout: () => throw Exception("Firebase API Zaman Aşımı"),
          );
      if (doc.exists) {
        _userModel = UserModel.fromFirestore(doc);
        _userRole = _userModel?.role;
        _userName = _userModel?.name;

        // Test hesabı için otomatik dummy (Demo) veri oluştur (App Review için)
        if (isTestAccount) {
          await _seedTestAccountData(uid);
        }

        // Kullanıcının aboneliği yoksa Free planı otomatik başlat
        await SubscriptionService()
            .initializeSubscription(uid)
            .timeout(const Duration(seconds: 5));
        // RevenueCat ile güncel durumu senkronize et
        await PaymentService.instance.syncSubscription(uid);
      } else {
        // Döküman yanlışlıkla silinmişse veya kayıt yarım kalmışsa otomatik onar
        final email = _user?.email ?? '';
        final name = _user?.displayName ?? 'Yeni Kullanıcı';
        await _firestore.collection('users').doc(uid).set({
          'uid': uid,
          'name': name,
          'fullName': name,
          'email': email,
          'role': 'patron',
          'createdAt': FieldValue.serverTimestamp(),
          'assignedSites': [],
        });
        final newDoc = await _firestore.collection('users').doc(uid).get();
        _userModel = UserModel.fromFirestore(newDoc);
        _userRole = _userModel?.role;
        _userName = _userModel?.name;
      }
    } catch (e) {
      debugPrint("Kullanıcı verisi çekilemedi: $e");
    }
  }

  // Bağlantı koptuğunda kullanıcının manuel tekrar veri çekmesi için metot
  Future<void> retryFetchUserData() async {
    if (_user != null) {
      _isLoading = true;
      notifyListeners();
      await _fetchUserData(_user!.uid);
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' ||
          e.code == 'invalid-credential' ||
          e.code == 'wrong-password') {
        throw Exception('E-posta veya şifre hatalı.');
      } else if (e.code == 'network-request-failed') {
        throw Exception(
          'İnternet bağlantınız yok veya ağ isteği başarısız oldu.',
        );
      } else if (e.code == 'invalid-app-id') {
        throw Exception('Yapılandırma dosyası hatalı (App ID geçersiz).');
      } else if (e.code == 'operation-not-allowed' ||
          e.code == 'configuration-not-found') {
        debugPrint(
          "UYARI: Firebase Console > Auth > Sign-in Method altından E-posta/Şifre özelliğini açın!",
        );
        throw Exception(
          'Giriş yöntemi sunucu tarafında kapalı veya yapılandırılmamış.',
        );
      } else {
        throw Exception('Giriş başarısız: ${e.message}');
      }
    } catch (_) {
      throw Exception('Beklenmeyen bir hata oluştu.');
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> signUp(
    String name,
    String email,
    String password,
    String role,
  ) async {
    try {
      UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      final user = cred.user;
      if (user == null) throw Exception('Kullanıcı hesabı oluşturulamadı.');

      // Firestore'a rol ve kullanıcı bilgilerini yaz (Otomasyon)
      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name.trim(), // Geriye dönük uyumluluk için
        'fullName': name.trim(),
        'email': email.trim().toLowerCase(),
        'role': role.isNotEmpty ? role : 'Patron',
        'createdAt': FieldValue.serverTimestamp(),
        'assignedSites': [],
      });
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        throw Exception(
          'Şifreniz çok zayıf. Lütfen en az 6 karakterli daha güçlü bir şifre belirleyin.',
        );
      } else if (e.code == 'email-already-in-use') {
        throw Exception('Bu e-posta adresi sistemde zaten kayıtlı.');
      } else if (e.code == 'network-request-failed') {
        throw Exception(
          'İnternet bağlantınız yok veya ağ isteği başarısız oldu.',
        );
      } else if (e.code == 'invalid-email') {
        throw Exception('Geçersiz bir e-posta adresi girdiniz.');
      } else if (e.code == 'invalid-app-id') {
        throw Exception('Yapılandırma dosyası hatalı (App ID geçersiz).');
      } else if (e.code == 'operation-not-allowed' ||
          e.code == 'configuration-not-found') {
        debugPrint(
          "UYARI: Firebase Console > Auth > Sign-in Method altından E-posta/Şifre özelliğini açın!",
        );
        throw Exception(
          'Kayıt yöntemi sunucu tarafında kapalı veya yapılandırılmamış.',
        );
      } else {
        throw Exception('Kayıt başarısız oldu: ${e.message}');
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          'Veritabanı erişim izni reddedildi. Lütfen Firestore kurallarınızı kontrol edin.',
        );
      }
      throw Exception(
        'Kullanıcı hesabı açıldı ancak veritabanına kaydedilirken hata oluştu.',
      );
    } catch (_) {
      throw Exception('Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.');
    }
  }

  // --- TEST HESABI DEMO VERİSİ (APP REVIEW İÇİN ÖZEL) ---
  Future<void> _seedTestAccountData(String uid) async {
    try {
      // Önceden demo verisi oluşturulup oluşturulmadığını kontrol et
      final projectsRef = await _firestore
          .collection('projects')
          .where('team', arrayContains: uid)
          .limit(1)
          .get();

      if (projectsRef.docs.isEmpty) {
        final pRef = _firestore.collection('projects').doc();
        await pRef.set({
          'n': 'Demo Lüks Konut Projesi',
          'c': '#1E3A8A',
          's': 'devamEdiyor',
          'sd': FieldValue.serverTimestamp(),
          'uID': uid,
          'team': [uid],
          'p': {uid: 'patron'},
        });

        final batch = _firestore.batch();

        // Demo Gelir Verisi (Daire Satışı)
        final t1 = _firestore.collection('transactions').doc();
        batch.set(t1, {
          'pID': pRef.id,
          'desc': 'A Blok Daire 1 Peşinatı',
          'amount': 1500000.0,
          'type': 'income',
          'category': 'Daire Satışı',
          'isPaid': true,
          't': FieldValue.serverTimestamp(),
          'uID': uid,
          'createdBy': uid,
          'r': 'patron',
          'uName': 'Test Kullanıcısı',
        });

        // Demo Gider Verisi (Malzeme)
        final t2 = _firestore.collection('transactions').doc();
        batch.set(t2, {
          'pID': pRef.id,
          'desc': 'C30 Hazır Beton Alımı',
          'amount': 250000.0,
          'type': 'expense',
          'category': 'Malzeme',
          'subCategory': 'Beton',
          'isPaid': true,
          't': FieldValue.serverTimestamp(),
          'uID': uid,
          'createdBy': uid,
          'r': 'patron',
          'uName': 'Test Kullanıcısı',
        });

        // Demo İşçi & Taşeron Ödemesi (Bakiye Bekliyor Durumunda)
        final w1Id = _firestore.collection('worker_payments').doc().id;

        final w1 = _firestore.collection('worker_payments').doc(w1Id);
        batch.set(w1, {
          'pID': pRef.id,
          'workerName': 'Ahmet Usta',
          'role': 'Kalıpçı & Demirci',
          'totalHakedis': 45000.0,
          'paidAmount': 10000.0, // 35.000 TL bakiye kalmış
          'date': FieldValue.serverTimestamp(),
          'uID': uid,
          'notes': 'Test hesabı demo verisi',
        });

        await batch.commit();
      }
    } catch (e) {
      debugPrint("Demo Veri Hatası: $e");
    }
  }

  // --- YENİ: GOOGLE İLE GİRİŞ ---
  Future<void> signInWithGoogle() async {
    try {
      debugPrint(
        "Google Sign-In Tetiklendi. SHA-1 parmak izinin Firebase Console'da ekli olduğundan emin olun.",
      );
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCred = await _auth.signInWithCredential(
        credential,
      );
      await _syncSocialUserToFirestore(userCred);
    } catch (e) {
      throw Exception('Google ile giriş başarısız oldu: $e');
    }
  }

  // --- YENİ: APPLE İLE GİRİŞ ---
  Future<void> signInWithApple() async {
    try {
      debugPrint(
        "Apple Sign-In Tetiklendi. Service ID ve App ID yapılandırmalarının Apple Developer Portal ve Firebase üzerinde tam olduğunu doğrulayın.",
      );
      final AuthorizationCredentialAppleID appleCredential =
          await SignInWithApple.getAppleIDCredential(
            scopes: [
              AppleIDAuthorizationScopes.email,
              AppleIDAuthorizationScopes.fullName,
            ],
          );

      final OAuthCredential credential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
      );

      final UserCredential userCred = await _auth.signInWithCredential(
        credential,
      );
      String? appleName;
      if (appleCredential.givenName != null ||
          appleCredential.familyName != null) {
        appleName =
            '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'
                .trim();
      }
      await _syncSocialUserToFirestore(userCred, socialName: appleName);
    } catch (e) {
      throw Exception('Apple ile giriş başarısız oldu: $e');
    }
  }

  Future<void> _syncSocialUserToFirestore(
    UserCredential userCred, {
    String? socialName,
  }) async {
    final user = userCred.user;
    if (user == null) return;

    final docRef = _firestore.collection('users').doc(user.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      String name = socialName ?? user.displayName ?? 'Yeni Kullanıcı';
      if (name.isEmpty) name = 'Yeni Kullanıcı';

      await docRef.set({
        'uid': user.uid,
        'name': name,
        'fullName': name,
        'email': user.email ?? '',
        'role': 'patron',
        'photoUrl': user.photoURL,
        'createdAt': FieldValue.serverTimestamp(),
        'assignedSites': [],
      });
    } else {
      if (user.photoURL != null) {
        await docRef.update({'photoUrl': user.photoURL});
      }
    }
  }

  // --- YENİ: HESABI VE TÜM VERİLERİ KALICI OLARAK SİL ---
  Future<void> deleteAccount(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("Oturum açık değil.");
    final email = user.email;
    if (email == null) throw Exception("Kullanıcı e-posta adresi bulunamadı.");

    // 1. Re-Authentication (Yeniden Doğrulama)
    try {
      AuthCredential credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } catch (e) {
      throw Exception(
        "Şifre doğrulama başarısız. Lütfen şifrenizi kontrol edin.",
      );
    }

    final uid = user.uid;

    try {
      // 2. Firestore Veri Temizliği
      Future<void> deleteUserDocs(String collection) async {
        final snap = await _firestore
            .collection(collection)
            .where('uID', isEqualTo: uid)
            .get();
        for (var doc in snap.docs) {
          await doc.reference.delete();
        }
      }

      // Kullanıcının oluşturduğu tüm dökümanları temizle
      await deleteUserDocs('projects');
      await deleteUserDocs('transactions');
      await deleteUserDocs('worker_payments');
      await deleteUserDocs('tasks');
      await deleteUserDocs('logs');

      await _firestore.collection('users').doc(uid).delete();
      await _firestore.collection('subscriptions').doc(uid).delete();

      // 3. Yerel Hafızayı Temizle ve Auth'tan Sil
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await user.delete();

      _user = null;
      _userModel = null;
      _userRole = null;
      _subscription = null;
      notifyListeners();
    } catch (e) {
      throw Exception("Hesap silinirken bir hata oluştu: $e");
    }
  }
}

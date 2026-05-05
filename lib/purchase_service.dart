import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_models.dart';
import 'subscription_service.dart';

class PaymentService {
  // Singleton Pattern
  static final PaymentService instance = PaymentService._internal();
  PaymentService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Ortak RevenueCat API Anahtarı
  final String _apiKey = 'test_yAPhavKzcXzeEQILXQhLPFVtsXq';

  String? _lastEntitlementState;

  Future<void> init() async {
    try {
      // Performans için debug modu kapatıldı, sadece hatalar
      await Purchases.setLogLevel(LogLevel.error);

      PurchasesConfiguration? configuration;
      if (Platform.isAndroid || Platform.isIOS) {
        configuration = PurchasesConfiguration(_apiKey);
      }

      if (configuration != null) {
        await Purchases.configure(configuration);
      }

      // Gereksiz setState döngüsünü önleyen akıllı dinleyici
      Purchases.addCustomerInfoUpdateListener((customerInfo) {
        final isActive =
            customerInfo.entitlements.all["NetMaliyet Premium"]?.isActive ==
                true ||
            customerInfo.entitlements.all["Mütait Hesabım Premium"]?.isActive ==
                true ||
            customerInfo.entitlements.all["premium"]?.isActive == true;

        final currentState = isActive ? "premium" : "free";
        if (_lastEntitlementState != currentState) {
          _lastEntitlementState = currentState;
          final userId = FirebaseAuth.instance.currentUser?.uid;
          if (userId != null) {
            syncSubscription(userId);
          }
        }
      });
    } catch (_) {
      // Güvenlik sigortası, uygulamanın donmasını önler
    }
  }

  // Aktif paketleri getirir
  Future<Offerings?> fetchOfferings() async {
    try {
      Offerings offerings = await Purchases.getOfferings();
      return offerings;
    } on PlatformException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  // Satın Alma İşlemi
  Future<bool> purchasePackage(Package package, String userId) async {
    try {
      CustomerInfo customerInfo = await Purchases.purchasePackage(package);

      // Ödeme başarılıysa Entitlements güncellenir (Yeni ID: Mütait Hesabım Premium)
      // Fallback olarak eski ID'ler de kontrol ediliyor
      if (customerInfo.entitlements.all["NetMaliyet Premium"]?.isActive ==
              true ||
          customerInfo.entitlements.all["Mütait Hesabım Premium"]?.isActive ==
              true ||
          customerInfo.entitlements.all["premium"]?.isActive == true) {
        String planType = 'premium';
        if (package.packageType == PackageType.weekly)
          planType = 'weekly';
        else if (package.packageType == PackageType.monthly)
          planType = 'monthly';
        else if (package.packageType == PackageType.annual)
          planType = 'yearly';

        await saveSubscriptionToFirestore(userId, planType, customerInfo);
        return true;
      }
      return false;
    } on PlatformException catch (_) {
      return false;
    } catch (_) {
      return false;
    }
  }

  // Firestore'a Subscription Modeli Kaydı
  Future<void> saveSubscriptionToFirestore(
    String userId,
    String planType,
    CustomerInfo customerInfo,
  ) async {
    final entitlement =
        customerInfo.entitlements.all["NetMaliyet Premium"] ??
        customerInfo.entitlements.all["Mütait Hesabım Premium"] ??
        customerInfo.entitlements.all["premium"];
    DateTime? expirationDate;

    final expStr = entitlement?.expirationDate;
    if (entitlement != null && expStr != null) {
      expirationDate = DateTime.parse(expStr);
    } else {
      expirationDate = DateTime.now().add(const Duration(days: 30));
    }

    final model = SubscriptionModel(
      userId: userId,
      planType: planType,
      status: 'active',
      startDate: DateTime.now(),
      expirationDate: expirationDate,
      willRenew: entitlement?.willRenew ?? false,
      revenueCatId: customerInfo.originalAppUserId,
      updatedAt: DateTime.now(),
    );

    await SubscriptionService().saveSubscription(model);

    // Firestore 'users' koleksiyonunda isPremium alanını güncelle (Kullanıcı talebi)
    await _db
        .collection('users')
        .doc(userId)
        .update({'isPremium': planType != 'free'})
        .catchError((_) {});
  }

  // Uygulama açılışında RevenueCat ile Firestore'u senkronize eder
  Future<void> syncSubscription(String userId) async {
    try {
      CustomerInfo customerInfo = await Purchases.getCustomerInfo().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw Exception("RevenueCat API Zaman Aşımı"),
      );

      if (customerInfo.entitlements.all["NetMaliyet Premium"]?.isActive ==
              true ||
          customerInfo.entitlements.all["Mütait Hesabım Premium"]?.isActive ==
              true ||
          customerInfo.entitlements.all["premium"]?.isActive == true) {
        // Aktif aboneliği paket adına göre sınıflandır
        String planType = 'premium';
        if (customerInfo.activeSubscriptions.isNotEmpty) {
          final activeSub = customerInfo.activeSubscriptions.first;
          if (activeSub.contains('weekly'))
            planType = 'weekly';
          else if (activeSub.contains('monthly'))
            planType = 'monthly';
          else if (activeSub.contains('annual') || activeSub.contains('yearly'))
            planType = 'yearly';
        }
        await saveSubscriptionToFirestore(userId, planType, customerInfo);
      } else {
        await SubscriptionService().initializeSubscription(userId);
      }
    } catch (_) {}
  }
}

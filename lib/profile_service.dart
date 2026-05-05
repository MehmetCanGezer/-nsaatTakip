import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  String firstName;
  String lastName;
  String title;
  String companyName;
  String taxOffice;
  String taxNumber;
  String currency;
  String language;
  bool notificationsEnabled;
  bool biometricsEnabled;
  String subscriptionPlan;
  String currencySymbol;
  bool isRTL;
  String numberFormat;
  String dateFormat;

  UserProfile({
    required this.firstName,
    required this.lastName,
    required this.title,
    required this.companyName,
    required this.taxOffice,
    required this.taxNumber,
    required this.currency,
    required this.language,
    required this.notificationsEnabled,
    required this.biometricsEnabled,
    required this.subscriptionPlan,
    this.currencySymbol = '₺',
    this.isRTL = false,
    this.numberFormat = '1.000,00',
    this.dateFormat = 'GG.AA.YYYY',
  });

  String get fullName => "$firstName $lastName";
  String get initials =>
      "${firstName.isNotEmpty ? firstName[0] : ''}${lastName.isNotEmpty ? lastName[0] : ''}";
}

class ProfileService extends ChangeNotifier {
  // Başlangıç Mock Verileri
  UserProfile _profile = UserProfile(
    firstName: "Ahmet",
    lastName: "Yılmaz",
    title: "Yönetici / Şantiye Şefi",
    companyName: "NetMaliyet İnşaat A.Ş.",
    taxOffice: "Maslak V.D.",
    taxNumber: "1234567890",
    currency: "₺ (TRY)",
    language: "Türkçe",
    notificationsEnabled: true,
    biometricsEnabled: false,
    subscriptionPlan: "NetMaliyet Premium (Aylık)",
  );

  UserProfile get profile => _profile;

  void updateProfile(UserProfile newProfile) {
    _profile = newProfile;
    notifyListeners();
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _profile.currency = prefs.getString('currency') ?? _profile.currency;
    _profile.currencySymbol =
        prefs.getString('currencySymbol') ?? _profile.currencySymbol;
    _profile.language = prefs.getString('language') ?? _profile.language;
    _profile.isRTL = prefs.getBool('isRTL') ?? _profile.isRTL;
    _profile.numberFormat =
        prefs.getString('numberFormat') ?? _profile.numberFormat;
    _profile.dateFormat = prefs.getString('dateFormat') ?? _profile.dateFormat;
    notifyListeners();
  }

  Future<void> saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency', _profile.currency);
    await prefs.setString('currencySymbol', _profile.currencySymbol);
    await prefs.setString('language', _profile.language);
    await prefs.setBool('isRTL', _profile.isRTL);
    await prefs.setString('numberFormat', _profile.numberFormat);
    await prefs.setString('dateFormat', _profile.dateFormat);
    notifyListeners();
  }

  // İleride Firebase Storage'a resim yükleme işlemleri burada yapılacak.
  Future<void> uploadProfilePicture() async {
    await Future.delayed(const Duration(seconds: 1)); // Simülasyon
  }
}

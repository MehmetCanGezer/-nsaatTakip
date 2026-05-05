import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// Sistemden anlık olarak izin durumlarını sorgular.
  /// Yalnızca izin verilmemiş (isDenied) kritik izinler varsa onboarding ekranını göstermeye karar verir.
  static Future<bool> shouldShowOnboarding() async {
    try {
      return await Future(() async {
        final notification = await Permission.notification.status;
        final storage = await Permission.storage.status;
        final photos = await Permission.photos.status;

        return notification.isDenied || storage.isDenied || photos.isDenied;
      }).timeout(const Duration(seconds: 3));
    } catch (e) {
      // Manifest uyumsuzluğu veya platform hatası durumunda donmayı önlemek için sessizce atla
      return false;
    }
  }

  /// Gerekli izin pencerelerini sırayla ekrana getirir.
  static Future<Map<String, bool>> requestPermissions() async {
    try {
      // Android 13 (API 33) ve sonrası için uyumlu toplu izin isteği
      Map<Permission, PermissionStatus> statuses = await [
        Permission.notification,
        Permission.photos,
        Permission
            .storage, // Eski sürümler için storage gereklidir, yeni sürümlerde ignore edilebilir
      ].request();

      bool allGranted = true;
      bool anyPermanentlyDenied = false;

      statuses.forEach((permission, status) {
        if (!status.isGranted) {
          allGranted = false;
        }
        if (status.isPermanentlyDenied) {
          anyPermanentlyDenied = true;
        }
      });

      return {
        'allGranted': allGranted,
        'permanentlyDenied': anyPermanentlyDenied,
      };
    } catch (e) {
      // Hata durumunda uygulamayı dondurmak yerine güvenli (fallback) değer dönüyoruz
      return {'allGranted': false, 'permanentlyDenied': false};
    }
  }

  /// Kullanıcıyı doğrudan telefonun 'Uygulama Ayarları' menüsüne yönlendirir.
  static Future<void> openSettings() async {
    await openAppSettings();
  }
}

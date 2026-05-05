import 'package:flutter/material.dart';
import 'permission_service.dart';
import 'main.dart'; // AuthWrapper yönlendirmesi için

class PermissionView extends StatefulWidget {
  const PermissionView({super.key});

  @override
  State<PermissionView> createState() => _PermissionViewState();
}

class _PermissionViewState extends State<PermissionView> {
  bool _isLoading = false;
  bool _isDone = false;

  Future<void> _handlePermissions() async {
    setState(() => _isLoading = true);

    try {
      bool permanentlyDenied = false;
      final result = await PermissionService.requestPermissions();
      permanentlyDenied = result['permanentlyDenied'] ?? false;

      if (!mounted) return;

      if (permanentlyDenied) {
        setState(() => _isLoading = false);

        bool? goToSettings = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              "İzin Yönetimi",
              style: TextStyle(
                color: Color(0xFF1E3A8A),
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            content: const Text(
              "Cihazınızda bazı gerekli izinler kalıcı olarak kapalı durumda. Uygulamanın tam performansla çalışması için ayarlara giderek bu izinleri aktif edebilirsiniz.",
              style: TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 16,
                height: 1.5,
              ),
            ),
            actionsPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  "Şimdilik Geç",
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  "Ayarlara Git",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );

        if (goToSettings == true) {
          await PermissionService.openSettings();
        }
      }

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _isDone = true;
      });

      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;

      // Kullanıcıyı hiçbir koşulda bekleme ekranında bırakma, direkt Ana Ekrana at.
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const AuthWrapper()));
    } catch (e) {
      debugPrint("İzin isteme hatası: $e");
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AuthWrapper()),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(
        0xFFF8FAFC,
      ), // Ferah Beyaz/Açık Gri Arka Plan
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const AuthWrapper()),
              );
            },
            child: const Text(
              "Atla",
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const Text(
                "Erişim İzinleri",
                style: TextStyle(
                  color: Color(0xFF1E3A8A), // Modern Mavi
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                "Verilerinizin güvenliği ve raporlama özellikleri için erişim izni gereklidir. Uygulamanın sorunsuz çalışması için:\n\n"
                "• Profil fotoğrafınız için Galeri\n"
                "• Maliyet raporlarınızı (PDF) cihazınıza güvenle kaydetmek için Depolama\n"
                "• Deneme süresi uyarıları ve güncellemeler için Bildirimler\n\n"
                "izinlerine ihtiyaç duyuyoruz. Sistem bu izinleri yalnızca onayınız dahilinde kullanır.",
                style: TextStyle(
                  color: Color(0xFF1E293B), // Koyu Lacivert/Füme Metin
                  fontSize: 16,
                  height: 1.6,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: (_isLoading || _isDone)
                      ? null
                      : _handlePermissions,
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _isDone ? "Hadi Başlayalım" : "Anladım, İzin Ver",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

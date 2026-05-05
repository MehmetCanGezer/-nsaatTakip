import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'main.dart'; // showGlassConfirmDialog ve SettingsProvider için
import 'plans_view.dart';
import 'app_models.dart';
import 'permission_service.dart';
import 'terms_of_service_screen.dart';
import 'about_us_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  // --- PROFIL DÜZENLEME MODALI ---
  void _showEditProfileModal(BuildContext context, UserModel currentUser) {
    final nameCtrl = TextEditingController(text: currentUser.name);
    final phoneCtrl = TextEditingController(text: currentUser.phone);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Profil Düzenle",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: nameCtrl,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: const InputDecoration(
                  labelText: "Ad Soyad",
                  labelStyle: TextStyle(color: Colors.grey),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF1E3A8A)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: const InputDecoration(
                  labelText: "Telefon Numarası",
                  labelStyle: TextStyle(color: Colors.grey),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF1E3A8A)),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  // Firestore Gerçek Zamanlı Senkronizasyon
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(currentUser.uid)
                      .update({
                        'n': nameCtrl.text.trim(),
                        'p': phoneCtrl.text.trim(),
                      });
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Profil bilgileriniz güncellendi."),
                      ),
                    );
                  }
                },
                child: const Text(
                  "KAYDET",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  // --- DESTEK VE E-POSTA ---
  Future<void> _launchSupportEmail() async {
    String? encodeQueryParameters(Map<String, String> params) {
      return params.entries
          .map(
            (MapEntry<String, String> e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
          )
          .join('&');
    }

    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'destek@netmaliyet.com',
      query: encodeQueryParameters(<String, String>{
        'subject': 'NetMaliyet Destek Talebi',
      }),
    );

    try {
      if (await canLaunchUrl(emailLaunchUri)) {
        await launchUrl(emailLaunchUri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "E-posta uygulaması bulunamadı. Lütfen destek@netmaliyet.com adresine yazın.",
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("E-posta uygulaması açılırken hata oluştu."),
          ),
        );
      }
    }
  }

  // --- SSS MODALI ---
  void _showFaqModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (_, controller) => Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "Sıkça Sorulan Sorular",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    controller: controller,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildFaqItem(
                        "Şifremi nasıl sıfırlayabilirim?",
                        "Giriş ekranında bulunan 'Şifremi Unuttum' bağlantısına tıklayarak kayıtlı e-posta adresinize sıfırlama bağlantısı gönderebilirsiniz.",
                        textColor,
                      ),
                      _buildFaqItem(
                        "Ekibime nasıl üye eklerim?",
                        "Şantiyeler sayfasından ilgili projenin detaylarına girip 'Ekip' sekmesinden yeni personel ataması yapabilirsiniz.",
                        textColor,
                      ),
                      _buildFaqItem(
                        "Aboneliğimi nasıl iptal edebilirim?",
                        "Abonelik iptal işlemleri App Store veya Google Play Store üzerinden yapılmaktadır. Ayarlar > Premium Paketimi Yönet kısmından ilgili mağazaya yönlendirilirsiniz.",
                        textColor,
                      ),
                      _buildFaqItem(
                        "Uygulama internetsiz çalışır mı?",
                        "Verilerinizin güvenliği ve ekip üyeleriyle anlık senkronizasyon için aktif bir internet bağlantısı gereklidir.",
                        textColor,
                      ),
                      _buildFaqItem(
                        "Silinen verileri geri alabilir miyim?",
                        "Sildiğiniz işlemler 'Çöp Kutusu'na taşınır ve 24 saat içerisinde geri alınabilir. 24 saati aşan veriler kalıcı olarak silinir.",
                        textColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFaqItem(String question, String answer, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: ExpansionTile(
        title: Text(
          question,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: textColor,
            fontSize: 15,
          ),
        ),
        iconColor: const Color(0xFF1E3A8A),
        collapsedIconColor: Colors.grey,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.withOpacity(0.2)),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
        ),
        children: [
          Text(answer, style: const TextStyle(color: Colors.grey, height: 1.5)),
        ],
      ),
    );
  }

  // --- HESAP SİLME GÜVENLİK MODALI ---
  void _showDeleteAccountDialog(BuildContext context, AuthProvider auth) {
    final passCtrl = TextEditingController();
    bool isLoading = false;
    bool obscureText = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red,
                    size: 28,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Hesabı Sil",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Hesabınızı silmek istediğinizden emin misiniz? Bu işlem geri alınamaz ve tüm şantiye verileriniz, gelir-gider kayıtlarınız ve abonelik bilgileriniz kalıcı olarak silinecektir.",
                      style: TextStyle(fontSize: 14),
                    ),
                    if (auth.isPatron) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.orangeAccent.withOpacity(0.5),
                          ),
                        ),
                        child: const Text(
                          "DİKKAT: Ana hesap olduğunuz için, hesabınızı sildiğinizde size bağlı olan Muhasebeci ve Şantiye Şefi hesapları tüm projelere erişimini kaybedecektir.",
                          style: TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      "KVKK Bildirimi: İlgili kanunlar gereği kişisel verileriniz güvenli bir şekilde tamamen imha edilecektir.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: passCtrl,
                      obscureText: obscureText,
                      decoration: InputDecoration(
                        labelText: "Güvenlik İçin Şifrenizi Girin",
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureText
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () =>
                              setStateDialog(() => obscureText = !obscureText),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (!isLoading)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text(
                      "Vazgeç",
                      style: TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          if (passCtrl.text.isEmpty) return;
                          setStateDialog(() => isLoading = true);
                          try {
                            await auth.deleteAccount(passCtrl.text);
                            if (ctx.mounted) {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const AuthWrapper(),
                                ),
                                (route) => false,
                              );
                            }
                          } catch (e) {
                            setStateDialog(() => isLoading = false);
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceAll("Exception: ", ""),
                                ),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "Evet, Hesabımı Sil",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final currentUser = auth.userModel;

    final isDark = settings.themeMode == ThemeMode.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;

    // Abonelik durumu metni
    String subTitleText = "Premium Paketimi Yönet";
    String subText = "Ücretsiz Plan";

    if (!auth.isPatron) {
      subTitleText = "Kurumsal Kullanıcı";
      subText = "Bağlı Hesap (Patron Yetkisiyle)";
    } else {
      if (auth.isPremium) {
        subText = "Premium Aktif";
      } else if (auth.isWithinTrial) {
        subText = "Deneme: ${auth.remainingTrialDays} gün kaldı";
      } else {
        subText = "Süresi Doldu";
      }
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: currentUser == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                // 2. Profil Düzenleme Modülü (Header)
                Row(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: const Color(
                        0xFF1E3A8A,
                      ).withValues(alpha: 0.1),
                      child: (currentUser.photoUrl?.isEmpty ?? true)
                          ? Text(
                              currentUser.name.isNotEmpty
                                  ? currentUser.name[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                color: Color(0xFF1E3A8A),
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : ClipOval(
                              child: Image.network(
                                currentUser.photoUrl ?? '',
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentUser.name,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currentUser.email,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // 1. ABONELİK DURUMU (EN ÜSTTE)
                const Text(
                  "Abonelik Durumu",
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: auth.isPatron
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PlansView(isForced: false),
                            ),
                          );
                        }
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Color(0xFF1E3A8A),
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subTitleText,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                subText,
                                style: const TextStyle(
                                  color: Color(0xFF1E3A8A),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (auth.isPatron)
                          const Icon(
                            Icons.chevron_right,
                            color: Color(0xFF1E3A8A),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // 2. Görsel Tasarım ve Tema Kontrolü
                Text(
                  "Görünüm",
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => settings.setThemeMode(ThemeMode.light),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: !isDark
                                ? const Color(0xFF1E3A8A)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: !isDark
                                  ? const Color(0xFF1E3A8A)
                                  : Colors.grey.withValues(alpha: 0.3),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            "Açık",
                            style: TextStyle(
                              color: !isDark ? Colors.white : textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => settings.setThemeMode(ThemeMode.dark),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E3A8A)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF1E3A8A)
                                  : Colors.grey.withValues(alpha: 0.3),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            "Koyu",
                            style: TextStyle(
                              color: isDark ? Colors.white : textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // 3. Modern Liste Yapısı (İkonsuz)
                Text(
                  "Ayarlar",
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                _buildIconlessTile(
                  title: "Profil Bilgilerim",
                  textColor: textColor,
                  onTap: () => _showEditProfileModal(context, currentUser),
                ),
                _buildIconlessTile(
                  title: "FaceID / Parmak İzi ile Giriş",
                  subtitle: auth.biometricEnabled ? "Aktif" : "Pasif",
                  textColor: textColor,
                  onTap: () async =>
                      await auth.toggleBiometric(!auth.biometricEnabled),
                ),
                _buildIconlessTile(
                  title: "Kullanım Koşulları",
                  textColor: textColor,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TermsOfServiceScreen(),
                      ),
                    );
                  },
                ),
                _buildIconlessTile(
                  title: "Hakkımızda",
                  textColor: textColor,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AboutUsScreen()),
                    );
                  },
                ),
                _buildIconlessTile(
                  title: "Sıkça Sorulan Sorular",
                  textColor: textColor,
                  onTap: () => _showFaqModal(context),
                ),
                _buildIconlessTile(
                  title: "Bize Ulaşın",
                  subtitle: "destek@netmaliyet.com",
                  textColor: textColor,
                  onTap: _launchSupportEmail,
                ),
                _buildIconlessTile(
                  title: "Uygulama İzinlerini Yönet",
                  textColor: textColor,
                  onTap: () async => await PermissionService.openSettings(),
                ),
                const SizedBox(height: 24),

                const SizedBox(height: 48),

                // Çıkış Yap (İkonsuz, Sade, Kırmızı Metin)
                Center(
                  child: GestureDetector(
                    onTap: () async {
                      bool? confirm = await showGlassConfirmDialog(
                        context,
                        "Çıkış Yap",
                        "Hesabınızdan çıkış yapmak istediğinize emin misiniz?",
                      );
                      if (confirm == true) {
                        await auth.signOut();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 24,
                      ),
                      child: Text(
                        "Çıkış Yap",
                        style: const TextStyle(
                          color: Color(0xFFFF3131),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // HESABI KALICI OLARAK SİL (Tehlike Bölgesi)
                const Divider(),
                const SizedBox(height: 12),
                Center(
                  child: GestureDetector(
                    onTap: () => _showDeleteAccountDialog(context, auth),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 24,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.delete_forever,
                            color: Colors.red,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            "Hesabı Kalıcı Olarak Sil",
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
    );
  }

  // Modern İkonsuz Liste Yapısı Yardımcı Metodu
  Widget _buildIconlessTile({
    required String title,
    String? subtitle,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
        child: Row(
          children: [
            const SizedBox(width: 8), // Hafif sol boşluk
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
          ],
        ),
      ),
    );
  }
}

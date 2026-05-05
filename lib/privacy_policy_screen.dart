import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("KVKK ve Gizlilik Politikası"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "NetMaliyet KVKK ve Gizlilik Aydınlatma Metni",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            _buildSection(
              "1. Veri Sorumlusu",
              "Kişisel verileriniz, 'NetMaliyet Yönetimi' tarafından veri sorumlusu sıfatıyla, 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) uyarınca işlenmektedir.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "2. İşlenen Kişisel Verileriniz",
              "Uygulamamız kapsamında aşağıdaki verileriniz işlenmektedir:\n\n"
                  "• Kimlik ve İletişim Verileri: Ad, soyad, e-posta adresi, telefon numarası.\n"
                  "• Finansal Veriler: Uygulama içerisine eklediğiniz gelir, gider, bütçe, işçi hakedişleri ve şantiye finansal kayıtları.\n"
                  "• İşlem Güvenliği (Log) Kayıtları: Uygulama içi aktiviteleriniz (ekleme, silme, düzenleme) log olarak tutulmaktadır.\n"
                  "• Biyometrik Veriler (Opsiyonel): FaceID veya parmak izi tercihiniz. Bu veriler KESİNLİKLE sunucularımıza aktarılmaz, yalnızca cihazınızın yerel güvenli alanında (Local Auth) saklanır ve cihazınızda işlenir.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "3. Kişisel Verilerin İşlenme Amaçları",
              "Toplanan verileriniz;\n\n"
                  "• İnşaat maliyet ve şantiye yönetiminizin dijital ortamda sağlanması,\n"
                  "• Ekip içi yetkilendirme (Patron, Şantiye Şefi, Muhasebeci vb.) ve süreç takibinin yapılması,\n"
                  "• Abonelik, satın alma (Premium plan) hizmetlerinin sunulması ve faturalandırma süreçlerinin yürütülmesi,\n"
                  "• Uygulama güvenliğinin sağlanması ve olası yetkisiz erişimlerin engellenmesi\n\n"
                  "amaçlarıyla işlenmektedir.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "4. Kişisel Verilerin Üçüncü Taraflarla Paylaşımı",
              "Kişisel verileriniz, yüksek güvenlik standartlarına sahip küresel altyapı sağlayıcıları ile paylaşılmaktadır:\n\n"
                  "• Veritabanı ve Sunucu Barındırma: Google LLC (Firebase ve Cloud Firestore) altyapısında güvenle şifrelenerek saklanmaktadır.\n"
                  "• Ödeme ve Abonelik Yönetimi: Uygulama içi satın alımlarınız RevenueCat altyapısı kullanılarak güvenli bir şekilde işlenmektedir.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "5. Kullanıcı Hakları ve Veri Silme Talebi",
              "KVKK'nın 11. maddesi gereğince;\n\n"
                  "• Kişisel verilerinizin işlenip işlenmediğini öğrenme, işlenmişse buna ilişkin bilgi talep etme,\n"
                  "• İşlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme,\n"
                  "• Eksik veya yanlış işlenmişse düzeltilmesini isteme haklarına sahipsiniz.\n\n"
                  "Hesabınızı Silme Hakkı:\n"
                  "Verilerinizin tamamen silinmesini dilediğiniz zaman talep edebilirsiniz. Uygulama içerisindeki Ayarlar menüsünde yer alan 'Hesabı Sil' seçeneği ile veya destek kanallarımız aracılığıyla hesabınızın silinmesini talep ettiğinizde, sistemimizdeki tüm kişisel verileriniz ve şantiye kayıtlarınız kalıcı olarak yok edilecektir.",
              textColor,
              subtitleColor,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              "Bu metin, NetMaliyet uygulamasını kullandığınız ve üye olduğunuz andan itibaren onaylanmış sayılır.",
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: subtitleColor,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    String title,
    String content,
    Color titleColor,
    Color contentColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(fontSize: 14, color: contentColor, height: 1.5),
          ),
        ],
      ),
    );
  }
}

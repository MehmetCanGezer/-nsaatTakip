import 'package:flutter/material.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Kullanım Koşulları"),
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
              "Kullanım Şartları ve Mesafeli Satış Sözleşmesi",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            _buildSection(
              "1. Hizmet Tanımı ve Deneme Süresi",
              "NetMaliyet, inşaat projelerinin finansal takibini kolaylaştıran dijital bir platformdur. Kayıt olan kullanıcılarımıza sistemi deneyimleyebilmeleri için 3 günlük ücretsiz deneme süresi sunulmaktadır. Deneme süresinin bitiminde servise devam edebilmek için ücretli abonelik modeline (Premium) geçiş yapılması zorunludur.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "2. Ödeme, Yenileme ve İade Koşulları",
              "Tüm abonelik ödemeleri, cihazınızın işletim sistemine bağlı olarak Apple App Store veya Google Play Store altyapısı üzerinden güvenle gerçekleştirilmektedir. Aboneliğiniz, yenileme tarihinden 24 saat öncesine kadar iptal edilmediği sürece otomatik olarak yenilenir. İptal ve iade süreçleri tamamen ödemenin yapıldığı ilgili mağazanın (Apple veya Google) resmi kurallarına ve politikalarına tabidir.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "3. Sorumlulukların Sınırlandırılması",
              "NetMaliyet bir hesaplama ve veri kayıt (finansal takip) aracıdır. Kullanıcıların uygulamaya girdiği verilerin doğruluğu tamamen kullanıcının kendi sorumluluğundadır. Hatalı veya eksik veri girişi, yanlış hesaplamalar ve olası sistemsel kesintiler nedeniyle oluşabilecek doğrudan, dolaylı veya ticari hiçbir zarardan NetMaliyet yönetimi ve geliştiricileri sorumlu tutulamaz.",
              textColor,
              subtitleColor,
            ),
            _buildSection(
              "4. Hesap ve Veri Güvenliği",
              "Uygulamanın çoklu kullanıcı (Şantiye Şefi, Muhasebeci vb.) özelliği kullanılırken; sisteme eklenen personellerin yetkilendirmesi, şifre güvenliği ve bu personellerin gerçekleştirdiği tüm işlemlerden doğacak hukuki ve finansal sorumluluk, ilgili şantiyenin ana hesap sahibine (Patron/Owner) aittir. Hesap erişim bilgilerinin güvenliğinden bizzat hesap sahibi sorumludur.",
              textColor,
              subtitleColor,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              "Uygulama içi paket satın alma işlemi yaparak veya hizmeti kullanmaya devam ederek bu koşulları okumuş, anlamış ve onaylamış kabul edilirsiniz.",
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

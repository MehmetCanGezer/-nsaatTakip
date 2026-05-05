import 'package:flutter/material.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Hakkımızda"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.apartment_rounded,
                size: 80,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "NetMaliyet",
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: primaryColor,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Şantiyenizin Dijital Asistanı",
              style: TextStyle(
                fontSize: 16,
                color: subtitleColor,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 48),
            _buildSection(
              "Vizyon",
              "Şantiyeleri dijitalleştirerek inşaat sektöründe şeffaf, takip edilebilir ve hatasız bir finansal yönetim standardı oluşturmak.",
              primaryColor,
              textColor,
              subtitleColor,
              Icons.visibility_rounded,
            ),
            _buildSection(
              "Misyon",
              "Patron, Muhasebeci ve Şantiye Şefi arasındaki iletişim ve veri akışını modernize etmek; zaman ve maliyet kayıplarını en aza indirerek projenin karlılığını artırmak.",
              primaryColor,
              textColor,
              subtitleColor,
              Icons.flag_rounded,
            ),
            _buildSection(
              "Öne Çıkan Özellikler",
              "• Gelişmiş PDF Raporlama\n• Gerçek Zamanlı Finansal Grafikler\n• İşçi ve Taşeron Ödeme Takibi\n• Biyometrik Veri Güvenliği (FaceID / Parmak İzi)",
              primaryColor,
              textColor,
              subtitleColor,
              Icons.star_rounded,
            ),
            const SizedBox(height: 48),
            const Divider(),
            const SizedBox(height: 24),
            Text(
              "Versiyon 1.0.0+1",
              style: TextStyle(
                color: subtitleColor,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    String title,
    String content,
    Color primaryColor,
    Color titleColor,
    Color contentColor,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: primaryColor, size: 24),
              ),
              const SizedBox(width: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            content,
            style: TextStyle(fontSize: 15, color: contentColor, height: 1.6),
          ),
        ],
      ),
    );
  }
}

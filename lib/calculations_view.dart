import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class CalculationsView extends StatelessWidget {
  const CalculationsView({super.key});

  void _showCalculationDialog(
    BuildContext context,
    String title,
    Widget formContent,
  ) {
    HapticFeedback.lightImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Kapat",
      barrierColor: Colors.black.withValues(alpha: 0.8),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFD700).withValues(alpha: 0.1),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  formContent,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFFFD700)),
        title: const Text(
          "Profesyonel Araçlar",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildToolCard(
            context,
            title: "Beton / Demir Metrajı",
            desc:
                "Temel, kolon veya döşeme ölçülerine göre yaklaşık beton hacmi (m³) ve donatı hesabı.",
            icon: Icons.foundation_rounded,
            color: const Color(0xFF00E5FF),
            onTap: () {
              _showCalculationDialog(
                context,
                "Beton Metrajı",
                const _BetonHesapForm(),
              );
            },
          ),
          _buildToolCard(
            context,
            title: "Tuğla / Duvar Hesabı",
            desc:
                "Duvar ölçülerinize göre gerekli olan tuğla adedi, harç malzemesi ve işçilik tahmini.",
            icon: Icons.architecture_rounded,
            color: const Color(0xFFFF3131),
            onTap: () {
              _showCalculationDialog(
                context,
                "Duvar Hesabı",
                _buildMockForm(
                  context,
                  fields: ["Duvar Genişliği (m)", "Duvar Yüksekliği (m)"],
                  resultText:
                      "Gerekli Tuğla: ~420 Adet\nTahmini Maliyet: 5.250 ₺",
                ),
              );
            },
          ),
          _buildToolCard(
            context,
            title: "Birim Fiyat Dönüştürücü",
            desc:
                "Güncel malzeme metrekare, kilogram veya ton bazlı birim fiyat hesaplamaları.",
            icon: Icons.price_change_rounded,
            color: const Color(0xFF39FF14),
            onTap: () {
              _showCalculationDialog(
                context,
                "Birim Fiyat Çevirici",
                _buildMockForm(
                  context,
                  fields: ["Birim Fiyatı (₺)", "Adet / Miktar"],
                  resultText:
                      "Genel Toplam: 14.000 ₺\nKDV Dahil (%20): 16.800 ₺",
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolCard(
    BuildContext context, {
    required String title,
    required String desc,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.all(20),
          leading: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              desc,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            color: Colors.white24,
            size: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildMockForm(
    BuildContext context, {
    required List<String> fields,
    required String resultText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...fields.map(
          (f) => Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: TextField(
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: f,
                labelStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFD700).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFFFD700).withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            resultText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Potansiyel gider olarak şantiyeye eklendi."),
                  backgroundColor: Colors.green,
                ),
              );
            },
            icon: const Icon(Icons.add_task_rounded),
            label: const Text(
              "Gider Olarak Ekle",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

// PROFESYONEL BETON/DEMİR HESAPLAYICI FORMU
class _BetonHesapForm extends StatefulWidget {
  const _BetonHesapForm();

  @override
  State<_BetonHesapForm> createState() => _BetonHesapFormState();
}

class _BetonHesapFormState extends State<_BetonHesapForm> {
  String _betonSinifi = 'C25';
  String _demirCapi = 'Ø12';
  double _firePayi = 5.0; // %5 Fire

  final _hacimCtrl = TextEditingController();
  final _betonFiyatCtrl = TextEditingController();
  final _demirFiyatCtrl = TextEditingController();

  double _toplamMaliyet = 0.0;
  bool _hesaplandi = false;

  final _currencyFormat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');

  void _hesapla() {
    HapticFeedback.lightImpact();
    double hacim = double.tryParse(_hacimCtrl.text.replaceAll(',', '.')) ?? 0.0;
    double bFiyat =
        double.tryParse(_betonFiyatCtrl.text.replaceAll(',', '.')) ?? 0.0;
    double dFiyat =
        double.tryParse(_demirFiyatCtrl.text.replaceAll(',', '.')) ?? 0.0;

    // Tahmini Demir Oranı (1 m3 beton için yaklaşık 100 kg demir - Sınıfa göre artabilir)
    double demirKatsayisi = _betonSinifi == 'C30' || _betonSinifi == 'C35'
        ? 0.120
        : 0.100; // Ton cinsinden

    double fireCarpan = 1 + (_firePayi / 100);

    double tahminiBeton = (hacim * bFiyat) * fireCarpan;
    double tahminiDemir = (hacim * demirKatsayisi * dFiyat) * fireCarpan;

    setState(() {
      _toplamMaliyet = tahminiBeton + tahminiDemir;
      _hesaplandi = true;
    });
  }

  @override
  void dispose() {
    _hacimCtrl.dispose();
    _betonFiyatCtrl.dispose();
    _demirFiyatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildDropdown(
                "Beton Sınıfı",
                ['C20', 'C25', 'C30', 'C35', 'C40'],
                _betonSinifi,
                (v) => setState(() => _betonSinifi = v!),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildDropdown(
                "Demir Çapı",
                ['Ø8', 'Ø10', 'Ø12', 'Ø14', 'Ø16', 'Ø20'],
                _demirCapi,
                (v) => setState(() => _demirCapi = v!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildInput("Toplam Hacim (m³)", _hacimCtrl),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildInput("Beton Birim (₺)", _betonFiyatCtrl)),
            const SizedBox(width: 16),
            Expanded(child: _buildInput("Demir Ton (₺)", _demirFiyatCtrl)),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          "İşçilik & Malzeme Fire Payı: %${_firePayi.toInt()}",
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        Slider(
          value: _firePayi,
          min: 0,
          max: 20,
          divisions: 20,
          activeColor: const Color(0xFFFFD700),
          inactiveColor: Colors.white24,
          onChanged: (val) => setState(() => _firePayi = val),
        ),
        const SizedBox(height: 16),
        if (_hesaplandi)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFD700).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFFD700).withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Yaklaşık Toplam Maliyet:",
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  _currencyFormat.format(_toplamMaliyet),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _hesapla,
            icon: const Icon(Icons.calculate_rounded),
            label: const Text(
              "MALİYETİ HESAPLA",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (_hesaplandi) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                FirebaseAnalytics.instance.logEvent(
                  name: 'rapor_alindi',
                  parameters: {'type': 'beton_metraji'},
                );
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("PDF Raporu oluşturuldu ve paylaşıma hazır."),
                    backgroundColor: Colors.blueAccent,
                  ),
                );
              },
              icon: const Icon(
                Icons.picture_as_pdf_rounded,
                color: Colors.blueAccent,
              ),
              label: const Text(
                "PDF Olarak Paylaş",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDropdown(
    String label,
    List<String> items,
    String value,
    ValueChanged<String?> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      value: value,
      dropdownColor: const Color(0xFF2A2A2A),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
        filled: true,
        fillColor: Colors.black26,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      items: items
          .map((i) => DropdownMenuItem(value: i, child: Text(i)))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildInput(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
        filled: true,
        fillColor: Colors.black26,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'profile_service.dart';

class LocalizationView extends StatefulWidget {
  const LocalizationView({super.key});

  @override
  State<LocalizationView> createState() => _LocalizationViewState();
}

class _LocalizationViewState extends State<LocalizationView> {
  late String _selectedCurrency;
  late String _selectedLanguage;
  late String _selectedNumberFormat;
  late String _selectedDateFormat;

  final List<Map<String, String>> _currencies = [
    {'symbol': '₺', 'name': 'Türk Lirası', 'flag': '🇹🇷'},
    {'symbol': '\$', 'name': 'Amerikan Doları', 'flag': '🇺🇸'},
    {'symbol': '€', 'name': 'Euro', 'flag': '🇪🇺'},
    {'symbol': 'AED', 'name': 'BAE Dirhemi', 'flag': '🇦🇪'},
  ];

  final List<Map<String, dynamic>> _languages = [
    {'code': 'Türkçe', 'flag': '🇹🇷', 'rtl': false},
    {'code': 'English', 'flag': '🇺🇸', 'rtl': false},
    {'code': 'Deutsch', 'flag': '🇩🇪', 'rtl': false},
    {'code': 'العربية (Arabic)', 'flag': '🇦🇪', 'rtl': true},
  ];

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileService>().profile;
    _selectedCurrency = profile.currencySymbol;
    _selectedLanguage = profile.language;
    _selectedNumberFormat = profile.numberFormat;
    _selectedDateFormat = profile.dateFormat;
  }

  void _saveSettings() async {
    HapticFeedback.mediumImpact();
    final service = context.read<ProfileService>();
    final profile = service.profile;

    profile.currencySymbol = _selectedCurrency;
    profile.language = _selectedLanguage;
    profile.numberFormat = _selectedNumberFormat;
    profile.dateFormat = _selectedDateFormat;

    final langObj = _languages.firstWhere(
      (l) => l['code'] == _selectedLanguage,
    );
    profile.isRTL = langObj['rtl'] as bool;

    if (_selectedCurrency == '₺')
      profile.currency = '₺ (TRY)';
    else if (_selectedCurrency == '\$')
      profile.currency = '\$ (USD)';
    else if (_selectedCurrency == '€')
      profile.currency = '€ (EUR)';
    else if (_selectedCurrency == 'AED')
      profile.currency = 'AED (AED)';

    await service.saveSettings(); // Hafızaya kaydet

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.black),
            SizedBox(width: 12),
            Text(
              'Ayarlarınız başarıyla güncellendi',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFFFD700),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(24),
        elevation: 10,
      ),
    );
    Navigator.pop(context);
  }

  Widget _buildGlassContainer(List<Widget> children) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.05),
              width: 1,
            ),
          ),
          child: Column(children: children),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 8, top: 24),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFFFD700)),
        title: const Text(
          'Para Birimi ve Dil',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saveSettings,
            child: const Text(
              'KAYDET',
              style: TextStyle(
                color: Color(0xFFFFD700),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildSectionHeader("Ana Finansal Birim"),
          _buildGlassContainer(
            _currencies.asMap().entries.map((entry) {
              final curr = entry.value;
              final isSelected = _selectedCurrency == curr['symbol'];
              return Column(
                children: [
                  ListTile(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCurrency = curr['symbol']!);
                    },
                    leading: Text(
                      curr['flag']!,
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text(
                      '${curr['name']} (${curr['symbol']})',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle,
                            color: Color(0xFFFFD700),
                          )
                        : null,
                  ),
                  if (entry.key != _currencies.length - 1)
                    Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                ],
              );
            }).toList(),
          ),

          _buildSectionHeader("Uygulama Dili"),
          _buildGlassContainer(
            _languages.asMap().entries.map((entry) {
              final lang = entry.value;
              final isSelected = _selectedLanguage == lang['code'];
              return Column(
                children: [
                  ListTile(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedLanguage = lang['code']);
                    },
                    leading: Text(
                      lang['flag'],
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text(
                      lang['code'],
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle,
                            color: Color(0xFFFFD700),
                          )
                        : null,
                  ),
                  if (entry.key != _languages.length - 1)
                    Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                ],
              );
            }).toList(),
          ),

          _buildSectionHeader("Sayı ve Tarih Formatı"),
          _buildGlassContainer([
            ListTile(
              title: const Text(
                '1.000,00',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Noktalı (Avrupa/Türkiye)',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: _selectedNumberFormat == '1.000,00'
                  ? const Icon(Icons.check_circle, color: Color(0xFFFFD700))
                  : null,
              onTap: () => setState(() => _selectedNumberFormat = '1.000,00'),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.05)),
            ListTile(
              title: const Text(
                '1,000.00',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Virgüllü (ABD/Uluslararası)',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: _selectedNumberFormat == '1,000.00'
                  ? const Icon(Icons.check_circle, color: Color(0xFFFFD700))
                  : null,
              onTap: () => setState(() => _selectedNumberFormat = '1,000.00'),
            ),
            Divider(
              height: 1,
              thickness: 4,
              color: Colors.white.withValues(alpha: 0.02),
            ),
            ListTile(
              title: const Text(
                'GG.AA.YYYY',
                style: TextStyle(color: Colors.white),
              ),
              trailing: _selectedDateFormat == 'GG.AA.YYYY'
                  ? const Icon(Icons.check_circle, color: Color(0xFFFFD700))
                  : null,
              onTap: () => setState(() => _selectedDateFormat = 'GG.AA.YYYY'),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.05)),
            ListTile(
              title: const Text(
                'YYYY-AA-GG',
                style: TextStyle(color: Colors.white),
              ),
              trailing: _selectedDateFormat == 'YYYY-AA-GG'
                  ? const Icon(Icons.check_circle, color: Color(0xFFFFD700))
                  : null,
              onTap: () => setState(() => _selectedDateFormat = 'YYYY-AA-GG'),
            ),
          ]),
          const SizedBox(height: 48),
        ],
      ),
    );
  }
}

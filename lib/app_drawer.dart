import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_service.dart';
import 'main.dart'; // For showGlassConfirmDialog
import 'settings_view.dart';
import 'workers_view.dart';
import 'monthly_reports_view.dart';
import 'app_models.dart';
import 'plans_view.dart';
import 'calculations_view.dart';
import 'recycle_bin_view.dart';

class AppDrawer extends StatelessWidget {
  final String activePage;

  const AppDrawer({super.key, this.activePage = 'Aktif Şantiyeler'});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.userModel;

    return Drawer(
      backgroundColor: Colors.white,
      elevation: 0,
      child: Column(
        children: [
          _buildDrawerHeader(user),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _buildDrawerItem(
                  context,
                  title: 'Aktif Şantiyeler',
                  isActive: activePage == 'Aktif Şantiyeler',
                  onTap: () {
                    Navigator.pop(context);
                  },
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionHeader("Yönetim Araçları"),
                    _buildDrawerItem(
                      context,
                      title: 'Maliyet Hesaplayıcı',
                      isActive: activePage == 'Maliyet Hesaplayıcı',
                      onTap: () {
                        Navigator.pop(context);
                        if (!auth.hasAccess) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Deneme süreniz doldu, devam etmek için paket seçin.",
                              ),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PlansView(),
                            ),
                          );
                          return;
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CalculationsView(),
                          ),
                        );
                      },
                    ),
                    _buildDrawerItem(
                      context,
                      title: 'Raporlar',
                      isActive: activePage == 'Raporlar',
                      onTap: () {
                        Navigator.pop(context);
                        if (!auth.hasAccess) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Deneme süreniz doldu, devam etmek için paket seçin.",
                              ),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PlansView(),
                            ),
                          );
                          return;
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MonthlyReportsView(),
                          ),
                        );
                      },
                    ),
                    Visibility(
                      visible: auth.isPatron,
                      child: _buildDrawerItem(
                        context,
                        title: 'Çöp Kutusu',
                        isActive: activePage == 'Çöp Kutusu',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RecycleBinView(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                _buildSectionHeader("Diğer"),
                _buildDrawerItem(
                  context,
                  title: 'Hakkımızda',
                  isActive: activePage == 'Hakkımızda',
                  onTap: () {
                    Navigator.pop(context);
                    showAboutDialog(
                      context: context,
                      applicationName: 'Mütait Hesabım',
                      applicationVersion: '1.0.0',
                      applicationIcon: const Icon(
                        Icons.apartment,
                        size: 50,
                        color: Color(0xFF1E3A8A),
                      ),
                      children: [
                        const Text(
                          "Mütait Hesabım, şantiye süreçlerinizi ve finansal akışınızı kolayca yönetmenizi sağlayan profesyonel bir araçtır.",
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          _buildFooter(context, auth),
        ],
      ),
    );
  }

  Widget _buildDrawerHeader(UserModel? user) {
    final userName = user?.name ?? 'Kullanıcı';
    final userEmail = user?.email ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
      color: const Color(0xFF1E3A8A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            userName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            userEmail.isNotEmpty ? userEmail : 'Çalışan / Yetkili',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required String title,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: isActive ? const Color(0xFF1E3A8A) : Colors.transparent,
              width: 4.0,
            ),
            bottom: const BorderSide(
              color: Color(0xFFF1F5F9), // İnce açık gri ayırıcı
              width: 1.0,
            ),
          ),
          color: isActive
              ? const Color(0xFF1E3A8A).withOpacity(0.04)
              : Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: isActive
                      ? const Color(0xFF1E3A8A)
                      : const Color(0xFF334155),
                  fontSize: 16,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 24, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF64748B),
          fontSize: 12,
          letterSpacing: 1.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, AuthProvider auth) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              Navigator.pop(context);
              auth.signOut();
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Text(
                "Çıkış Yap",
                style: TextStyle(
                  color: Color(0xFFDC2626), // Modern Kırmızı
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Versiyon 1.0.0+1",
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

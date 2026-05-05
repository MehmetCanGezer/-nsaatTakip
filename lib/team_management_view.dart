import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'auth_service.dart';
import 'app_models.dart';
import 'project_service.dart';
import 'main.dart'; // showSuccessAnimation vb. UI araçları için

class TeamManagementView extends StatefulWidget {
  final ProjectModel project;
  const TeamManagementView({super.key, required this.project});

  @override
  State<TeamManagementView> createState() => _TeamManagementViewState();
}

class _TeamManagementViewState extends State<TeamManagementView> {
  final ProjectService _projectService = ProjectService();
  final TextEditingController _searchCtrl = TextEditingController();
  List<UserModel> _searchResults = [];
  bool _isSearching = false;

  void _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    final results = await _projectService.searchUsers(query.trim());
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  void _addUserToProject(UserModel user, AuthProvider auth) async {
    HapticFeedback.mediumImpact();

    // Firebase'e kullanıcıyı ekler
    await _projectService.addMemberToProject(widget.project.id, user);

    // Patronun bu eylemini geçmişe kaydet
    if (auth.userModel != null) {
      await _projectService.logActivity(
        widget.project.id,
        auth.userModel!,
        "Yeni Üye Eklendi",
        "${user.name} kullanıcısını projeye '${user.role}' olarak ekledi.",
      );
    }

    if (!mounted) return;
    await showSuccessAnimation(context, const Color(0xFF39FF14));

    setState(() {
      _searchCtrl.clear();
      _searchResults.clear();
      // UI Simülasyonu için geçici olarak team listesine ekleyelim
      widget.project.team.add(user.uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final color = Color(
      int.parse(widget.project.colorHex.replaceAll('#', '0xFF')),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: color),
        title: Text(
          "Proje Ekibi & Loglar",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        physics: const BouncingScrollPhysics(),
        children: [
          // --- 1. KULLANICI ARAMA (SADECE PATRON GÖREBİLİR) ---
          Visibility(
            visible: auth.isPatron,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Yeni Ekip Üyesi Ekle",
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                _buildSearchBar(color),
                if (_isSearching)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFFFD700),
                      ),
                    ),
                  ),
                if (_searchResults.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ..._searchResults.map(
                    (u) => _buildUserResultCard(u, auth, color),
                  ),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),

          // --- 2. ROL BAZLI KONTROLLER (MUHASEBECİ VE ŞEF GÖRÜNÜMÜ) ---
          Visibility(
            visible: auth.isMuhasebeci || auth.isPatron,
            child: _buildRoleActionButton(
              "Maliyet / Fatura İşlemleri (Muhasebe)",
              Icons.receipt_long_rounded,
              const Color(0xFF39FF14),
              () async {
                HapticFeedback.lightImpact();
                // Finans işlem sayfası simülasyonu
                if (auth.userModel != null) {
                  await _projectService.logActivity(
                    widget.project.id,
                    auth.userModel!,
                    "Fatura İşlemi",
                    "Finansal verilere yeni fatura girişi sağladı.",
                  );
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Fatura İşlem Logu Kaydedildi')),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          Visibility(
            visible: auth.isSefi || auth.isPatron,
            child: _buildRoleActionButton(
              "Günlük Rapor / Malzeme Girişi (Şantiye Şefi)",
              Icons.engineering_rounded,
              const Color(0xFFFF9500),
              () async {
                HapticFeedback.lightImpact();
                // Günlük rapor sayfası simülasyonu
                if (auth.userModel != null) {
                  await _projectService.logActivity(
                    widget.project.id,
                    auth.userModel!,
                    "Malzeme Girişi",
                    "Şantiyeye yeni malzeme (Demir) girişi bildirdi.",
                  );
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Malzeme İşlem Logu Kaydedildi'),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 48),

          // --- 3. İŞLEM GEÇMİŞİ (SADECE PATRON GÖREBİLİR) ---
          Visibility(
            visible: auth.isPatron,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_rounded, color: color),
                    const SizedBox(width: 8),
                    Text(
                      "Aktivite Günlüğü (Loglar)",
                      style: TextStyle(
                        color: color,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildActivityLogs(auth),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: TextField(
        controller: _searchCtrl,
        style: const TextStyle(color: Colors.white),
        onChanged: _performSearch,
        decoration: InputDecoration(
          hintText: "İsim veya E-posta ile ara...",
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
          prefixIcon: Icon(Icons.search, color: color),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildUserResultCard(UserModel user, AuthProvider auth, Color color) {
    final bool isAlreadyInTeam = widget.project.team.contains(user.uid);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.2),
            child: Text(
              user.name[0],
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  user.role,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
          isAlreadyInTeam
              ? const Icon(Icons.check_circle, color: Color(0xFF39FF14))
              : ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => _addUserToProject(user, auth),
                  child: const Text(
                    "EKLE",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildRoleActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.5), width: 1.5),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityLogs(AuthProvider auth) {
    return StreamBuilder<List<ActivityLogModel>>(
      stream: _projectService.streamActivityLogs(
        widget.project.id,
        auth.user!.uid,
        widget.project.team,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFFFD700)),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Text(
            "Henüz bir işlem kaydı bulunmuyor.",
            style: TextStyle(color: Colors.white54),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final log = snapshot.data![index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.02),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.userName,
                    style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    log.action,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    DateFormat(
                      'dd MMM yyyy - HH:mm',
                      'tr_TR',
                    ).format(log.timestamp),
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

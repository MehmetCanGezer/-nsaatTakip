import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'auth_service.dart';
import 'app_models.dart';
import 'project_service.dart';

class EmployeeSearchSheet extends StatefulWidget {
  final String projectId;
  final List<String> currentTeam;
  final Color projectColor;

  const EmployeeSearchSheet({
    super.key,
    required this.projectId,
    required this.currentTeam,
    required this.projectColor,
  });

  @override
  State<EmployeeSearchSheet> createState() => _EmployeeSearchSheetState();
}

class _EmployeeSearchSheetState extends State<EmployeeSearchSheet> {
  final ProjectService _projectService = ProjectService();
  final TextEditingController _searchCtrl = TextEditingController();
  List<UserModel> _searchResults = [];
  bool _isSearching = false;
  bool _isAdding = false; // Yükleme durumu için

  void _performSearch(String query) async {
    final cleanedText = query.trim();
    if (cleanedText.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);

    try {
      final results = await _projectService.searchUsers(cleanedText);
      if (mounted) {
        setState(() {
          _searchResults = results;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _searchResults = []);
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  void _addUserToProject(UserModel user, AuthProvider auth) async {
    if (_isAdding) return;
    HapticFeedback.mediumImpact();
    setState(() => _isAdding = true);

    try {
      await _projectService.addMemberToProject(widget.projectId, user);

      // 2. OTOMATİK LOG KAYDI
      if (auth.userModel != null) {
        await _projectService.logActivity(
          widget.projectId,
          auth.userModel!,
          "Yeni Üye Eklendi",
          "${user.name} kullanıcısını projeye '${user.role}' olarak ekledi.",
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true); // Başarı durumunu sayfaya geri bildir
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("İşlem Başarılı"),
          backgroundColor: Color(0xFF39FF14),
        ),
      );
    } catch (e) {
      debugPrint("Kullanıcı eklenirken hata: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Ekleme başarısız: $e",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFFFF3131),
        ),
      );
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.75,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E).withOpacity(0.85),
            border: Border(
              top: BorderSide(
                color: widget.projectColor.withOpacity(0.5),
                width: 1.5,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Projeye Personel Ata",
                style: TextStyle(
                  color: widget.projectColor,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              _buildSearchBar(widget.projectColor),
              const SizedBox(height: 16),
              if (_isSearching)
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFFFFD700)),
                  ),
                )
              else if (_searchResults.isEmpty && _searchCtrl.text.isNotEmpty)
                const Expanded(
                  child: Center(
                    child: Text(
                      "Kullanıcı bulunamadı. Lütfen e-posta adresini kontrol edin.",
                      style: TextStyle(color: Colors.white54),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    children: _searchResults
                        .map((u) => _buildUserResultCard(u, auth))
                        .toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(Color color) {
    return TextField(
      controller: _searchCtrl,
      style: const TextStyle(color: Colors.white),
      onChanged: _performSearch,
      autofocus: true,
      decoration: InputDecoration(
        hintText: "İsim veya E-posta ile ara...",
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
        prefixIcon: Icon(Icons.search, color: color),
        filled: true,
        fillColor: Colors.white.withOpacity(0.03),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildUserResultCard(UserModel user, AuthProvider auth) {
    final bool isAlreadyInTeam = widget.currentTeam.contains(user.uid);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.projectColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: widget.projectColor.withOpacity(0.2),
            child: Text(
              user.name.isNotEmpty ? user.name[0] : '?',
              style: TextStyle(
                color: widget.projectColor,
                fontWeight: FontWeight.bold,
              ),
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
                    backgroundColor: widget.projectColor,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: _isAdding
                      ? null
                      : () => _addUserToProject(user, auth),
                  child: const Text(
                    "EKLE",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
        ],
      ),
    );
  }
}

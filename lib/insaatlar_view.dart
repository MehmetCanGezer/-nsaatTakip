import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'main.dart';
import 'project_detail_view.dart';
import 'auth_service.dart';
import 'santiye_service.dart';
import 'project_add_view.dart';
import 'plans_view.dart';
import 'firestore_service.dart';
import 'app_models.dart';

class InsaatlarView extends StatefulWidget {
  const InsaatlarView({super.key});

  @override
  State<InsaatlarView> createState() => _InsaatlarViewState();
}

class _InsaatlarViewState extends State<InsaatlarView> {
  ProjectStatus? _selectedStatus; // null değeri 'Hepsi' anlamına gelir
  late Stream<List<ProjectModel>> _projectsStream;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final uid = auth.userModel!.uid;
    final role = auth.userModel!.role;
    _projectsStream = FirestoreService().streamProjects(uid, role).handleError((
      error,
    ) {
      debugPrint("🔥 Şantiyeler çekilirken hata: $error");
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1E3A8A)),
        title: const Text(
          "Aktif Şantiyeler",
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: auth.isPatron
          ? FloatingActionButton(
              backgroundColor: const Color(0xFF1E3A8A),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 28),
              onPressed: () {
                final auth = context.read<AuthProvider>();
                if (!auth.hasAccess) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PlansView()),
                  );
                  return;
                }
                HapticFeedback.lightImpact();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProjectAddView()),
                );
              },
            )
          : null,
      body: Column(
        children: [
          const SizedBox(height: 16),
          _buildFilterBar(),
          const SizedBox(height: 16),
          Expanded(
            child: Consumer<AuthProvider>(
              builder: (context, auth, _) {
                final currentUser = auth.userModel;
                if (currentUser == null)
                  return const Center(child: CircularProgressIndicator());

                return StreamBuilder<List<ProjectModel>>(
                  stream: _projectsStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          "Şantiyeler yüklenemedi.\nHata: ${snapshot.error}",
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF1E3A8A),
                        ),
                      );
                    }

                    final projectModels = snapshot.data ?? [];
                    final filteredProjects = projectModels.where((p) {
                      ProjectStatus pStatus = ProjectStatus.values.firstWhere(
                        (e) => e.name == p.status,
                        orElse: () => ProjectStatus.planlama,
                      );
                      if (_selectedStatus == null) return true;
                      return pStatus == _selectedStatus;
                    }).toList();

                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder:
                          (Widget child, Animation<double> animation) {
                            return SlideTransition(
                              position:
                                  Tween<Offset>(
                                    begin: const Offset(0.0, 0.2),
                                    end: Offset.zero,
                                  ).animate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeOutCubic,
                                    ),
                                  ),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            );
                          },
                      child: filteredProjects.isEmpty
                          ? Center(
                              key: ValueKey('empty_$_selectedStatus'),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.business_rounded,
                                    size: 64,
                                    color: Color(0xFFE2E8F0),
                                  ),
                                  const SizedBox(height: 24),
                                  const Text(
                                    "Henüz şantiye bulunamadı.",
                                    style: TextStyle(
                                      color: Color(0xFF1E293B),
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    "Yeni bir şantiye projesi ekleyerek\nsüreci takip etmeye başlayın.",
                                    style: TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 14,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              key: ValueKey('list_$_selectedStatus'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 8,
                              ),
                              itemCount: filteredProjects.length,
                              itemBuilder: (context, index) {
                                final project = filteredProjects[index];
                                return _buildProjectCard(project);
                              },
                            ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Akıllı Filtreleme (Durum Çubukları)
  Widget _buildFilterBar() {
    final filters = [
      {'label': 'Hepsi', 'status': null},
      {'label': 'Planlama', 'status': ProjectStatus.planlama},
      {'label': 'Devam Ediyor', 'status': ProjectStatus.devamEdiyor},
      {'label': 'Tamamlandı', 'status': ProjectStatus.tamamlandi},
      {'label': 'Durduruldu', 'status': ProjectStatus.durduruldu},
    ];

    return SizedBox(
      height: 48,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        physics: const BouncingScrollPhysics(),
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final label = filter['label'] as String;
          final status = filter['status'] as ProjectStatus?;
          final isSelected = _selectedStatus == status;

          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ChoiceChip(
              label: Text(label),
              selected: isSelected,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF1E3A8A),
                fontWeight: FontWeight.bold,
              ),
              backgroundColor: Colors.white,
              selectedColor: const Color(0xFF1E3A8A),
              showCheckmark: false,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected
                      ? Colors.transparent
                      : const Color(0xFF1E3A8A),
                  width: 1.2,
                ),
              ),
              onSelected: (bool selected) {
                HapticFeedback.lightImpact();
                setState(() => _selectedStatus = status);
              },
            ),
          );
        },
      ),
    );
  }

  // Parlayan Lüks Proje Kartları
  Widget _buildProjectCard(ProjectModel project) {
    final auth = context.watch<AuthProvider>();
    final pColor = Color(int.parse(project.colorHex.replaceFirst('#', '0xFF')));
    final pStatus = ProjectStatus.values.firstWhere(
      (e) => e.name == project.status,
      orElse: () => ProjectStatus.planlama,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Dismissible(
        key: Key(project.id),
        direction: auth.isPatron
            ? DismissDirection.endToStart
            : DismissDirection.none, // Sadece Patron Silebilir
        confirmDismiss: (_) async {
          HapticFeedback.mediumImpact();
          bool? confirm = await showGlassConfirmDialog(
            context,
            "İnşaatı Sil",
            "${project.title} inşaatını silmek istediğinize emin misiniz?",
          );
          if (confirm == true) {
            HapticFeedback.heavyImpact();
            final auth = context.read<AuthProvider>();
            try {
              await SantiyeService().deleteSantiye(
                project.id,
                userRole: auth.userRole ?? '',
              );
              if (context.mounted)
                await showSuccessAnimation(context, const Color(0xFF39FF14));
              return true;
            } catch (e) {
              debugPrint("Silme hatası: $e");
              return false;
            }
          }
          return false;
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: const BoxDecoration(
            color: Color(0xFFFF3131),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              bottomLeft: Radius.circular(24),
              topRight: Radius.zero,
              bottomRight: Radius.zero,
            ),
          ),
          child: const Icon(Icons.delete_sweep, color: Colors.white, size: 32),
        ),
        child: StatefulBuilder(
          builder: (context, setLocalState) {
            bool isPressed = false;
            return GestureDetector(
              onTapDown: (_) => setLocalState(() => isPressed = true),
              onTapUp: (_) => setLocalState(() => isPressed = false),
              onTapCancel: () => setLocalState(() => isPressed = false),
              onTap: () {
                HapticFeedback.selectionClick();
                // Detay görünümü için modeli ProjectItem'a çeviriyoruz
                final projectItem = ProjectItem(
                  id: project.id,
                  title: project.title,
                  startDate: project.startDate,
                  endDate: project.endDate,
                  color: pColor,
                  status: pStatus,
                );
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    transitionDuration: const Duration(milliseconds: 700),
                    reverseTransitionDuration: const Duration(
                      milliseconds: 600,
                    ),
                    pageBuilder: (_, __, ___) => ProjectDetailView(
                      tag:
                          'insaat_list_${project.id}', // Detay sayfasına geçiş için özgün tag
                      project: projectItem,
                    ),
                    transitionsBuilder: (_, animation, __, child) {
                      return FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeInOutCubic,
                        ),
                        child: child,
                      );
                    },
                  ),
                );
              },
              child: AnimatedScale(
                scale: isPressed ? 0.96 : 1.0,
                duration: const Duration(milliseconds: 150),
                child: Hero(
                  tag: 'insaat_list_${project.id}',
                  child: Material(
                    color: Colors.transparent,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: pColor.withOpacity(isPressed ? 0.2 : 0.05),
                            blurRadius: isPressed ? 30 : 20,
                            spreadRadius: isPressed ? 2 : 0,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  project.title,
                                  style: const TextStyle(
                                    color: Color(0xFF1E293B),
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.location_on,
                                      size: 16,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      "Lokasyon Tanımsız", // Dinamik eklenebilir
                                      style: TextStyle(
                                        color: const Color(0xFF64748B),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: pColor.withOpacity(0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: pColor.withOpacity(0.3),
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_ios,
                              color: pColor,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

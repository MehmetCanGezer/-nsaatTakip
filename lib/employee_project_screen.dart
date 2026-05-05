import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import 'app_models.dart';
import 'main.dart'; // ProjectStatus, ProjectItem
import 'settings_view.dart';
import 'app_drawer.dart';
import 'project_detail_view.dart';

class EmployeeProjectScreen extends StatelessWidget {
  const EmployeeProjectScreen({super.key});

  ProjectStatus _mapStatus(String status) {
    switch (status.toLowerCase()) {
      case 'planlama':
        return ProjectStatus.planlama;
      case 'tamamlandi':
        return ProjectStatus.tamamlandi;
      case 'durduruldu':
        return ProjectStatus.durduruldu;
      default:
        return ProjectStatus.devamEdiyor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.user == null) return const SizedBox.shrink();
    final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: const Color(0xFF121212),
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Color(0xFFFFD700)),
          onPressed: () => scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(
          "Atandığım Projeler",
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person, color: Color(0xFFFFD700)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const Scaffold(
                    backgroundColor: Color(0xFF121212),
                    body: SettingsView(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<ProjectModel>>(
        stream: FirestoreService().streamProjects(
          auth.user!.uid,
          auth.userRole ?? '',
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD700)),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                "Bir hata oluştu: ${snapshot.error}",
                style: const TextStyle(color: Colors.white54),
              ),
            );
          }

          final projects = snapshot.data ?? [];
          if (projects.isEmpty) {
            return const Center(
              child: Text(
                "Henüz atandığınız bir şantiye bulunmuyor.",
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            itemCount: projects.length,
            itemBuilder: (context, index) {
              final projectModel = projects[index];
              final color = Color(
                int.parse(projectModel.colorHex.replaceAll('#', '0xFF')),
              );

              // Model Haritalama (Mevcut Lüks Proje Detayı ekranınıza paslamak için)
              final projectItem = ProjectItem(
                id: projectModel.id,
                title: projectModel.title,
                startDate: projectModel.startDate,
                endDate: projectModel.endDate,
                color: color,
                status: _mapStatus(projectModel.status),
              );

              return _buildProjectCard(context, projectItem);
            },
          );
        },
      ),
    );
  }

  Widget _buildProjectCard(BuildContext context, ProjectItem project) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            PageRouteBuilder(
              transitionDuration: const Duration(milliseconds: 600),
              pageBuilder: (_, __, ___) => ProjectDetailView(
                tag: 'employee_proj_${project.id}',
                project: project,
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
        child: Hero(
          tag: 'employee_proj_${project.id}',
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: project.color.withOpacity(0.4),
                      width: 1.5,
                    ),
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
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: project.color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: project.color.withOpacity(0.3),
                                ),
                              ),
                              child: Text(
                                project.status.displayName,
                                style: TextStyle(
                                  color: project.color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        color: project.color,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

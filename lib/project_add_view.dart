import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'main.dart';
import 'workers_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'app_models.dart';

class ProjectAddView extends StatefulWidget {
  const ProjectAddView({super.key});

  @override
  State<ProjectAddView> createState() => _ProjectAddViewState();
}

class _ProjectAddViewState extends State<ProjectAddView> {
  final _titleCtrl = TextEditingController();

  final Color _primaryBlue = const Color(0xFF1E3A8A); // İnşaat Mavisi
  ProjectStatus _status = ProjectStatus.planlama;
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context, bool isStart) async {
    final date = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : (_endDate ?? DateTime.now()),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _primaryBlue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: const Color(0xFF1E293B),
            ),
          ),
          child: child!,
        );
      },
    );
    if (date != null) {
      setState(() {
        if (isStart)
          _startDate = date;
        else
          _endDate = date;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: _primaryBlue),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            "Yeni Şantiye",
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Proje bilgilerini girin",
            style: TextStyle(color: const Color(0xFF64748B), fontSize: 16),
          ),
          const SizedBox(height: 32),

          LuxuryInput(
            hint: "Şantiye Adı",
            controller: _titleCtrl,
            focusColor: _primaryBlue,
          ),

          const SizedBox(height: 16),
          // DURUM SEÇİMİ
          const Text(
            "Proje Durumu",
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<ProjectStatus>(
                value: _status,
                dropdownColor: Colors.white,
                icon: Icon(Icons.keyboard_arrow_down, color: _primaryBlue),
                isExpanded: true,
                items: ProjectStatus.values
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(
                          s.displayName,
                          style: TextStyle(
                            color: _status == s
                                ? _primaryBlue
                                : const Color(0xFF1E293B),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _status = val;
                      if (val == ProjectStatus.planlama ||
                          val == ProjectStatus.devamEdiyor)
                        _endDate = null;
                    });
                  }
                },
              ),
            ),
          ),

          const SizedBox(height: 24),
          // DİNAMİK TARİHLER
          Row(
            children: [
              Expanded(
                child: _buildDateBox("Başlangıç Tarihi", _startDate, true),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                child:
                    (_status == ProjectStatus.tamamlandi ||
                        _status == ProjectStatus.durduruldu)
                    ? Row(
                        children: [
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 150,
                            child: _buildDateBox(
                              "Bitiş Tarihi",
                              _endDate ?? DateTime.now(),
                              false,
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),

          const SizedBox(height: 48),
          // GLASSMORPHISM AKSİYON BUTONLARI
          Row(
            children: [
              _buildGlassButton(
                "VAZGEÇ",
                () => Navigator.pop(context),
                isPrimary: false,
              ),
              const SizedBox(width: 16),
              _buildGlassButton("OLUŞTUR", () async {
                if (_titleCtrl.text.isEmpty) return;
                bool? confirm = await showGlassConfirmDialog(
                  context,
                  "Şantiyeyi Kaydet",
                  "Yeni şantiye sisteme kaydedilecek. Onaylıyor musunuz?",
                );
                if (confirm == true) {
                  if (!mounted) return;

                  final auth = context.read<AuthProvider>();
                  final newId = DateTime.now().millisecondsSinceEpoch
                      .toString();
                  // Tema rengi sabit mavi olarak ayarlandı
                  final colorHex = '#1E3A8A';

                  // Optimize edilmiş modeli oluştur
                  final newProject = ProjectModel(
                    id: newId,
                    title: _titleCtrl.text,
                    startDate: _startDate,
                    endDate: _endDate,
                    colorHex: colorHex,
                    status: _status.name,
                    team: [auth.user!.uid], // Patronu takıma ekle
                    permissions: {auth.user!.uid: auth.userRole ?? 'patron'},
                  );

                  // 1. FİRESTORE'A KAYDET (Optimize edilmiş veri ile)
                  try {
                    final Map<String, dynamic> projectData = newProject
                        .toFirestore();
                    // FİLTRELEME HATASINI GİDERMEK İÇİN uID EKLENİYOR
                    projectData['uID'] = auth.user!.uid;
                    projectData['createdBy'] = auth.user!.uid;

                    await FirebaseFirestore.instance
                        .collection('projects')
                        .doc(newId)
                        .set(projectData);
                  } catch (e) {
                    debugPrint("Proje Firebase'e kaydedilemedi: $e");
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Firebase Hatası: $e')),
                    );
                  }

                  // 2. YEREL STATE'İ GÜNCELLE
                  context.read<FinanceProvider>().addProject(
                    ProjectItem(
                      id: newId,
                      title: _titleCtrl.text,
                      startDate: _startDate,
                      endDate: _endDate,
                      color: _primaryBlue,
                      status: _status,
                    ),
                  );
                  await showSuccessAnimation(context, _primaryBlue);
                  if (!mounted) return;
                  Navigator.pop(context);
                }
              }, isPrimary: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateBox(String title, DateTime date, bool isStart) {
    return GestureDetector(
      onTap: () => _pickDate(context, isStart),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              DateFormat('dd MMM yyyy', 'tr_TR').format(date),
              style: TextStyle(
                color: _primaryBlue,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassButton(
    String text,
    VoidCallback onTap, {
    required bool isPrimary,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: isPrimary ? _primaryBlue : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isPrimary ? _primaryBlue : const Color(0xFFE2E8F0),
              width: 1.5,
            ),
            boxShadow: [
              if (isPrimary)
                BoxShadow(
                  color: _primaryBlue.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                color: isPrimary ? Colors.white : const Color(0xFF1E293B),
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LuxuryInput extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final Color focusColor;

  const LuxuryInput({
    super.key,
    required this.hint,
    required this.controller,
    required this.focusColor,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Color(0xFF1E293B)),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: const TextStyle(color: Color(0xFF64748B)),
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: focusColor, width: 2),
        ),
      ),
    );
  }
}

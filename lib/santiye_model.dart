import 'package:cloud_firestore/cloud_firestore.dart';

// 3. INTEGER ENUMS: Durumlar metin yerine index (0, 1, 2) olarak saklanacak.
enum SantiyeStatus { aktif, pasif, tamamlandi }

class SantiyeModel {
  String? id;
  String name;
  String? location;
  String? description;
  SantiyeStatus status;
  DateTime createdAt;
  List<String> team;
  String? createdBy;
  String? authorRole;

  SantiyeModel({
    this.id,
    required this.name,
    this.location,
    this.description,
    required this.status,
    required this.createdAt,
    required this.team,
    this.createdBy,
    this.authorRole,
  });

  // 2. DATA MAPPING (Firestore'dan Okuma)
  factory SantiyeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return SantiyeModel(
      id: doc.id,
      name: data['n']?.toString() ?? data['name']?.toString() ?? 'İsimsiz',
      location: data['l']?.toString() ?? data['location']?.toString(),
      description: data['d']?.toString() ?? data['description']?.toString(),
      status: _parseStatus(data['s']), // String veya Int güvenli parse
      createdAt:
          (data['t'] as Timestamp?)?.toDate() ??
          (data['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.now(), // t -> createdAt
      team: List<String>.from(
        data['u'] ?? data['team'] ?? [],
      ), // u -> team uids
      createdBy:
          data['uID']?.toString() ??
          data['uid']?.toString() ??
          data['createdBy']?.toString() ??
          '',
      authorRole:
          data['r']?.toString() ??
          data['role']?.toString() ??
          data['authorRole']?.toString() ??
          '',
    );
  }

  static SantiyeStatus _parseStatus(dynamic s) {
    if (s is int && s >= 0 && s < SantiyeStatus.values.length) {
      return SantiyeStatus.values[s];
    } else if (s is String) {
      switch (s) {
        case 'planlama':
          return SantiyeStatus.aktif;
        case 'devamEdiyor':
          return SantiyeStatus.aktif;
        case 'tamamlandi':
          return SantiyeStatus.tamamlandi;
        case 'durduruldu':
          return SantiyeStatus.pasif;
      }
    }
    return SantiyeStatus.aktif;
  }

  // 1 & 4. KEY SHORTENING ve NULL EXCLUSION (Firestore'a Yazma)
  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {};

    // Mutlaka olan alanlar
    if (id != null) data['pID'] = id;
    data['n'] = name;
    data['s'] = status.name
        .toLowerCase(); // Enum değerini string ve küçük harf olarak (örn: planlama) kaydet
    data['t'] = Timestamp.fromDate(createdAt); // 6. TIMESTAMP Formatı

    // 4. Null veya boş değilse map'e ekle (Aksi halde key hiç oluşmaz)
    if (location != null && location?.trim().isNotEmpty == true) {
      data['l'] = location?.trim();
    }
    if (description != null && description?.trim().isNotEmpty == true) {
      data['d'] = description?.trim();
    }

    // GÜVENLİK VE LİSTELEME DÜZELTMESİ:
    // team listesi boş olsa bile oluşturan kişinin id'sini mutlaka ekle
    final List<String> finalTeam = List.from(team);
    if (createdBy != null && !finalTeam.contains(createdBy))
      finalTeam.add(createdBy!);
    if (finalTeam.isNotEmpty) data['team'] = finalTeam;

    data['uID'] = createdBy ?? '';
    if (authorRole != null) data['r'] = authorRole;

    return data;
  }
}

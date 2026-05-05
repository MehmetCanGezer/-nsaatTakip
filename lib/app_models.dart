import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String phone;
  final String? photoUrl;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.name,
    this.email = '',
    this.role = 'sefi',
    this.phone = '',
    this.photoUrl,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      uid: doc.id,
      // Geriye dönük uyumluluk: Yeni kısa key ('n') yoksa eski uzun key ('name') kullanılır
      name: data['n'] ?? data['name'] ?? 'Bilinmeyen Kullanıcı',
      email: data['e'] ?? data['email'] ?? '',
      role: data['r'] ?? data['role'] ?? 'sefi',
      phone: data['p'] ?? data['phone'] ?? '',
      photoUrl: data['photoUrl'] ?? data['photo'],
      createdAt:
          (data['c'] ?? data['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'n': name,
      'e': email,
      'r': role,
      'p': phone,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'c':
          FieldValue.serverTimestamp(), // Kayıtta sunucu saatini kullanmak daha doğru
    };
  }
}

class ActivityLogModel {
  final String id;
  final String userId;
  final String userName;
  final String action;
  final DateTime timestamp;

  ActivityLogModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.action,
    required this.timestamp,
  });

  factory ActivityLogModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ActivityLogModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      action: data['action'] ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'action': action,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}

class ProjectModel {
  final String id;
  final String title;
  final DateTime startDate;
  final DateTime? endDate;
  final String colorHex;
  final String status;
  final List<String> team;
  final Map<String, dynamic> permissions;
  final String? createdBy;
  final String? authorRole;
  // 2. FİNANSAL TABLO YAPISI (YENİ ALANLAR)
  final double totalIncome;
  final double totalExpense;
  final double totalLabor;
  final double netBalance;
  final bool isDeleted;
  final DateTime? deletedAt;

  ProjectModel({
    required this.id,
    required this.title,
    required this.startDate,
    this.endDate,
    required this.colorHex,
    required this.status,
    required this.team,
    required this.permissions,
    this.createdBy,
    this.authorRole,
    this.totalIncome = 0.0,
    this.totalExpense = 0.0,
    this.totalLabor = 0.0,
    this.netBalance = 0.0,
    this.isDeleted = false,
    this.deletedAt,
  });

  factory ProjectModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ProjectModel(
      id: doc.id,
      // ANAHTAR UYUŞMAZLIĞI ÇÖZÜMÜ (Fallback)
      title:
          data['n']?.toString() ??
          data['nuf']?.toString() ??
          data['title']?.toString() ??
          (data['t'] is String ? data['t'].toString() : null) ??
          'İsimsiz',
      startDate:
          (data['sd'] is Timestamp
                  ? data['sd'] as Timestamp
                  : data['startDate'] as Timestamp?)
              ?.toDate() ??
          DateTime.now(),
      endDate:
          (data['ed'] is Timestamp
                  ? data['ed'] as Timestamp
                  : data['endDate'] as Timestamp?)
              ?.toDate(),
      colorHex:
          data['c']?.toString() ??
          data['colorHex']?.toString() ??
          '#1E3A8A', // Varsayılan Şantiye Rengi Mavi
      status: _parseProjectStatus(data['s'] ?? data['status']),
      team: List<String>.from(data['u'] ?? data['team'] ?? []),
      permissions: Map<String, dynamic>.from(
        data['p'] ?? data['permissions'] ?? {},
      ),
      // BÜYÜK/KÜÇÜK HARF DUYARLILIĞI VE NULL KORUMASI EKLENDİ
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
      totalIncome: (data['ti'] as num?)?.toDouble() ?? 0.0,
      totalExpense: (data['te'] as num?)?.toDouble() ?? 0.0,
      totalLabor: (data['tl'] as num?)?.toDouble() ?? 0.0,
      netBalance: (data['nb'] as num?)?.toDouble() ?? 0.0,
      isDeleted: data['isDeleted'] ?? false,
      deletedAt: (data['deletedAt'] as Timestamp?)?.toDate(),
    );
  }

  static String _parseProjectStatus(dynamic s) {
    if (s is int) {
      switch (s) {
        case 0:
          return 'aktif';
        case 1:
          return 'pasif';
        case 2:
          return 'tamamlandi';
        default:
          return 'planlama';
      }
    }
    return s?.toString() ?? 'planlama';
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {
      'pID': id, // Kurallar için zorunlu Project ID eklendi
      't': FieldValue.serverTimestamp(), // Tarih (t) zorunluluğu için eklendi
      'n':
          title, // Şantiye analizi ve Patron sayfası için 'n' kısa key'ine optimize edildi
      'sd': Timestamp.fromDate(startDate),
      'c': colorHex,
      's': status,
      'ti': totalIncome,
      'te': totalExpense,
      'tl': totalLabor,
      'nb': netBalance,
      'isDeleted': isDeleted,
    };

    if (endDate != null) data['ed'] = Timestamp.fromDate(endDate!);

    final List<String> sureTeam = List.from(team);
    if (createdBy != null &&
        createdBy!.isNotEmpty &&
        !sureTeam.contains(createdBy))
      sureTeam.add(createdBy!);
    if (sureTeam.isNotEmpty) data['team'] = sureTeam;

    if (permissions.isNotEmpty) data['p'] = permissions;

    // AUTHOR TRACKING: Güvenlik ve İşlem Takip Bilgileri
    data['uID'] =
        createdBy ?? ''; // Firestore kuralları için asla null kalmamalı
    if (authorRole != null) data['r'] = authorRole;
    if (deletedAt != null) data['deletedAt'] = Timestamp.fromDate(deletedAt!);

    return data;
  }
}

// --- YENİ: İŞÇİ ÖDEME TAKİP MODELİ (worker_payments) ---
class WorkerPaymentModel {
  final String id;
  final String pID;
  final String workerName;
  final String role;
  final double totalHakedis;
  final double paidAmount;
  final DateTime date;
  final String notes;
  final String uID;
  final bool isDeleted;
  final DateTime? deletedAt;

  WorkerPaymentModel({
    required this.id,
    required this.pID,
    required this.workerName,
    required this.role,
    required this.totalHakedis,
    required this.paidAmount,
    required this.date,
    this.notes = '',
    required this.uID,
    this.isDeleted = false,
    this.deletedAt,
  });

  bool get isPaid => paidAmount >= totalHakedis && totalHakedis > 0;
  double get balance => totalHakedis - paidAmount;

  factory WorkerPaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return WorkerPaymentModel(
      id: doc.id,
      pID: data['pID']?.toString() ?? data['pid']?.toString() ?? '',
      workerName: data['workerName']?.toString() ?? '',
      role: data['role']?.toString() ?? '',
      totalHakedis: (data['totalHakedis'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (data['paidAmount'] as num?)?.toDouble() ?? 0.0,
      date:
          (data['date'] as Timestamp?)?.toDate() ??
          (data['t'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      notes: data['notes']?.toString() ?? '',
      uID: data['uID']?.toString() ?? data['uid']?.toString() ?? '',
      isDeleted: data['isDeleted'] ?? false,
      deletedAt: (data['deletedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'pID': pID,
      'workerName': workerName,
      'role': role,
      'totalHakedis': totalHakedis,
      'paidAmount': paidAmount,
      'date': Timestamp.fromDate(date),
      'notes': notes,
      'uID': uID,
      'isDeleted': isDeleted,
      if (deletedAt != null) 'deletedAt': Timestamp.fromDate(deletedAt!),
    };
  }
}

// --- YENİ: İŞÇİ ALT ÖDEME GEÇMİŞİ (payment_history) ---
class PaymentHistoryModel {
  final String id;
  final DateTime paymentDate;
  final double amount;
  final DateTime? nextPaymentDate;
  final String status;
  final DateTime? creationDate;
  final String? createdBy;

  PaymentHistoryModel({
    required this.id,
    required this.paymentDate,
    required this.amount,
    this.nextPaymentDate,
    required this.status,
    this.creationDate,
    this.createdBy,
  });

  factory PaymentHistoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return PaymentHistoryModel(
      id: doc.id,
      paymentDate:
          (data['paymentDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      nextPaymentDate: (data['nextPaymentDate'] as Timestamp?)?.toDate(),
      status: data['status'] ?? 'Bekliyor',
      creationDate:
          (data['creationDate'] as Timestamp?)?.toDate() ??
          (data['paymentDate'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      createdBy: data['createdBy'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'paymentDate': Timestamp.fromDate(paymentDate),
      'amount': amount,
      if (nextPaymentDate != null)
        'nextPaymentDate': Timestamp.fromDate(nextPaymentDate!),
      'status': status,
      'creationDate': creationDate != null
          ? Timestamp.fromDate(creationDate!)
          : FieldValue.serverTimestamp(),
      if (createdBy != null) 'createdBy': createdBy,
    };
  }
}

class TransactionModel {
  final String id;
  final String projectId;
  final String title;
  final double amount;
  final String type; // 'income', 'expense', 'labor'
  final DateTime date;
  final String? createdBy;
  final String? authorRole;

  final String? category;
  final String? subCategory;
  final double? quantity;
  final String? unit;
  final double? unitPrice;
  final double? taxRate;
  final String? incomeType;
  final String? hakedisNo;
  final double? deductionRate;
  final String? notes;

  final bool isPaid; // Taksit/Tahsilat durumu
  final int? installmentNo;
  final int? totalInstallments;
  final bool isDeleted;
  final DateTime? deletedAt;

  bool get isIncome => type == 'income';

  TransactionModel({
    required this.id,
    required this.projectId,
    required this.title,
    required this.amount,
    required this.type,
    required this.date,
    this.createdBy,
    this.authorRole,
    this.category,
    this.subCategory,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.taxRate,
    this.incomeType,
    this.hakedisNo,
    this.deductionRate,
    this.notes,
    this.isPaid = true,
    this.installmentNo,
    this.totalInstallments,
    this.isDeleted = false,
    this.deletedAt,
  });

  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // Geriye dönük uyumluluk
    String resolvedType = 'expense';
    if (data.containsKey('type')) {
      resolvedType = data['type'];
    } else if (data['isIncome'] == true || data['i'] == true) {
      resolvedType = 'income';
    }

    return TransactionModel(
      id: doc.id,
      projectId: data['pID'] ?? '',
      title:
          data['desc'] ??
          data['n'] ??
          data['title'] ??
          'İşlem', // 'desc' zorunluluğu
      amount: (data['amount'] ?? data['a'] as num?)?.toDouble() ?? 0.0,
      type: resolvedType,
      date:
          (data['t'] as Timestamp?)?.toDate() ??
          (data['date'] as Timestamp?)?.toDate() ??
          DateTime.now(),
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
      category: data['category']?.toString(),
      subCategory: data['subCategory']?.toString(),
      quantity: (data['quantity'] as num?)?.toDouble(),
      unit: data['unit'],
      unitPrice: (data['unitPrice'] as num?)?.toDouble(),
      taxRate: (data['taxRate'] as num?)?.toDouble(),
      incomeType: data['incomeType'],
      hakedisNo: data['hakedisNo'],
      deductionRate: (data['deductionRate'] as num?)?.toDouble(),
      notes: data['notes'],
      isPaid: data['isPaid'] ?? true, // Eski veriler varsayılan ödendi sayılır
      installmentNo: data['installmentNo'],
      totalInstallments: data['totalInstallments'],
      isDeleted: data['isDeleted'] ?? false,
      deletedAt: (data['deletedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {
      'pID': projectId,
      'desc': title, // Başlık (Açıklama) artık 'desc'
      'amount': amount,
      'type': type, // YENİ MERKEZİ YAPI
      't': Timestamp.fromDate(date), // Kural hatasını önlemek için 't' zorunlu
      'uID': createdBy ?? '', // Firebase Rule validation safe
      'r': authorRole ?? '',
      'isPaid': isPaid,
      'isDeleted': isDeleted,
    };
    if (category != null) data['category'] = category;
    if (subCategory != null) data['subCategory'] = subCategory;
    if (quantity != null) data['quantity'] = quantity;
    if (unit != null) data['unit'] = unit;
    if (unitPrice != null) data['unitPrice'] = unitPrice;
    if (taxRate != null) data['taxRate'] = taxRate;
    if (incomeType != null) data['incomeType'] = incomeType;
    if (hakedisNo != null) data['hakedisNo'] = hakedisNo;
    if (deductionRate != null) data['deductionRate'] = deductionRate;
    if (notes != null) data['notes'] = notes;
    if (installmentNo != null) data['installmentNo'] = installmentNo;
    if (totalInstallments != null)
      data['totalInstallments'] = totalInstallments;
    if (deletedAt != null) data['deletedAt'] = Timestamp.fromDate(deletedAt!);
    return data;
  }
}

// --- YENİ: ABONELİK (SUBSCRIPTION) MODELİ ---
class SubscriptionModel {
  final String userId;
  final String planType; // 'free', 'premium', 'enterprise'
  final String status; // 'active', 'expired', 'trialing'
  final DateTime? startDate;
  final DateTime? expirationDate;
  final bool willRenew;
  final String? revenueCatId;
  final DateTime? updatedAt;

  SubscriptionModel({
    required this.userId,
    required this.planType,
    required this.status,
    this.startDate,
    this.expirationDate,
    required this.willRenew,
    this.revenueCatId,
    this.updatedAt,
  });

  factory SubscriptionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return SubscriptionModel(
      userId: data['userId'] ?? doc.id,
      planType: data['planType'] ?? 'free',
      status: data['status'] ?? 'active',
      startDate: (data['startDate'] as Timestamp?)?.toDate(),
      expirationDate: (data['expirationDate'] as Timestamp?)?.toDate(),
      willRenew: data['willRenew'] ?? false,
      revenueCatId: data['revenueCatId'],
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {
      'userId': userId,
      'planType': planType,
      'status': status,
      'willRenew': willRenew,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (startDate != null) data['startDate'] = Timestamp.fromDate(startDate!);
    if (expirationDate != null)
      data['expirationDate'] = Timestamp.fromDate(expirationDate!);
    if (revenueCatId != null) data['revenueCatId'] = revenueCatId;

    return data;
  }
}

// --- YENİ: GÖREV (TASK) MODELİ ---
class TaskModel {
  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final bool isCompleted;
  final String uID;
  final double? amount; // Finansal bağlantı için eklendi

  TaskModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.isCompleted = false,
    required this.uID,
    this.amount,
  });

  factory TaskModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return TaskModel(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      dueDate: (data['dueDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isCompleted: data['isCompleted'] ?? false,
      uID: data['uID'] ?? '',
      amount: (data['amount'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'dueDate': Timestamp.fromDate(dueDate),
      'isCompleted': isCompleted,
      'uID': uID,
      if (amount != null) 'amount': amount,
    };
  }
}

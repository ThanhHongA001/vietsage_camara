enum IdentityDocumentType {
  cccd,
  vneid,
  passport,
  other;

  String get displayLabel {
    switch (this) {
      case IdentityDocumentType.cccd:
        return 'CCCD gắn chip';
      case IdentityDocumentType.vneid:
        return 'VNeID';
      case IdentityDocumentType.passport:
        return 'Hộ chiếu';
      case IdentityDocumentType.other:
        return 'Giấy tờ khác';
    }
  }

  static IdentityDocumentType fromName(String? value) {
    for (final item in IdentityDocumentType.values) {
      if (item.name == value) return item;
    }
    return IdentityDocumentType.other;
  }
}

enum IdentityProfileStatus {
  registered,
  checkedIn,
  checkedOut,
  vip,
  blacklisted;

  String get displayLabel {
    switch (this) {
      case IdentityProfileStatus.registered:
        return 'Đã đăng ký';
      case IdentityProfileStatus.checkedIn:
        return 'Đang lưu trú / Đã vào';
      case IdentityProfileStatus.checkedOut:
        return 'Đã rời đi';
      case IdentityProfileStatus.vip:
        return 'VIP / Người quen';
      case IdentityProfileStatus.blacklisted:
        return 'Danh sách đen';
    }
  }

  static IdentityProfileStatus fromName(String? value) {
    for (final item in IdentityProfileStatus.values) {
      if (item.name == value) return item;
    }
    return IdentityProfileStatus.registered;
  }
}

enum VerificationLevel {
  passed,
  warning,
  blocked;

  String get displayLabel {
    switch (this) {
      case VerificationLevel.passed:
        return 'Hợp lệ';
      case VerificationLevel.warning:
        return 'Cần chú ý';
      case VerificationLevel.blocked:
        return 'Cảnh báo / Từ chối';
    }
  }

  static VerificationLevel fromName(String? value) {
    for (final item in VerificationLevel.values) {
      if (item.name == value) return item;
    }
    return VerificationLevel.passed;
  }
}

class ParsedIdentityDocument {
  const ParsedIdentityDocument({
    required this.documentType,
    required this.documentNumber,
    required this.fullName,
    this.oldIdNumber = '',
    this.dateOfBirth,
    this.gender = '',
    this.nationality = 'VNM',
    this.address = '',
    this.issueDate,
    this.expiryDate,
    this.rawSource = '',
    this.checksumValid,
    this.sourceMethod = 'QR',
  });

  final IdentityDocumentType documentType;
  final String documentNumber;
  final String fullName;
  final String oldIdNumber;
  final DateTime? dateOfBirth;
  final String gender;
  final String nationality;
  final String address;
  final DateTime? issueDate;
  final DateTime? expiryDate;
  final String rawSource;
  final bool? checksumValid;
  final String sourceMethod;

  int? computeAge([DateTime? now]) {
    final dob = dateOfBirth;
    if (dob == null) return null;
    final ref = now ?? DateTime.now();
    var age = ref.year - dob.year;
    if (ref.month < dob.month ||
        (ref.month == dob.month && ref.day < dob.day)) {
      age--;
    }
    return age;
  }

  String get formattedDob => _formatDate(dateOfBirth);
  String get formattedIssueDate => _formatDate(issueDate);
  String get formattedExpiryDate => _formatDate(expiryDate);

  static String _formatDate(DateTime? d) {
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class VerificationIssue {
  const VerificationIssue({
    required this.code,
    required this.title,
    required this.detail,
    required this.level,
  });

  final String code;
  final String title;
  final String detail;
  final VerificationLevel level;
}

class IdentityProfileModel {
  const IdentityProfileModel({
    required this.id,
    required this.documentType,
    required this.documentNumber,
    required this.fullName,
    required this.createdAt,
    this.oldIdNumber = '',
    this.dateOfBirth,
    this.gender = '',
    this.nationality = 'VNM',
    this.address = '',
    this.issueDate,
    this.expiryDate,
    this.status = IdentityProfileStatus.registered,
    this.roomOrGroup = '',
    this.note = '',
    this.faceImagePath = '',
    this.faceSignature = const [],
    this.lastSeenAt,
    this.lastCheckInAt,
    this.lastCheckOutAt,
  });

  final String id;
  final IdentityDocumentType documentType;
  final String documentNumber;
  final String oldIdNumber;
  final String fullName;
  final DateTime? dateOfBirth;
  final String gender;
  final String nationality;
  final String address;
  final DateTime? issueDate;
  final DateTime? expiryDate;
  final IdentityProfileStatus status;
  final String roomOrGroup;
  final String note;
  final String faceImagePath;
  final List<double> faceSignature;
  final DateTime createdAt;
  final DateTime? lastSeenAt;
  final DateTime? lastCheckInAt;
  final DateTime? lastCheckOutAt;

  bool get hasFaceSignature => faceSignature.isNotEmpty;

  IdentityProfileModel copyWith({
    IdentityDocumentType? documentType,
    String? documentNumber,
    String? oldIdNumber,
    String? fullName,
    DateTime? dateOfBirth,
    String? gender,
    String? nationality,
    String? address,
    DateTime? issueDate,
    DateTime? expiryDate,
    IdentityProfileStatus? status,
    String? roomOrGroup,
    String? note,
    String? faceImagePath,
    List<double>? faceSignature,
    DateTime? lastSeenAt,
    DateTime? lastCheckInAt,
    DateTime? lastCheckOutAt,
  }) {
    return IdentityProfileModel(
      id: id,
      documentType: documentType ?? this.documentType,
      documentNumber: documentNumber ?? this.documentNumber,
      oldIdNumber: oldIdNumber ?? this.oldIdNumber,
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      nationality: nationality ?? this.nationality,
      address: address ?? this.address,
      issueDate: issueDate ?? this.issueDate,
      expiryDate: expiryDate ?? this.expiryDate,
      status: status ?? this.status,
      roomOrGroup: roomOrGroup ?? this.roomOrGroup,
      note: note ?? this.note,
      faceImagePath: faceImagePath ?? this.faceImagePath,
      faceSignature: faceSignature ?? this.faceSignature,
      createdAt: createdAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      lastCheckInAt: lastCheckInAt ?? this.lastCheckInAt,
      lastCheckOutAt: lastCheckOutAt ?? this.lastCheckOutAt,
    );
  }

  factory IdentityProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSig = json['faceSignature'];
    return IdentityProfileModel(
      id: (json['id'] ?? '').toString(),
      documentType:
          IdentityDocumentType.fromName(json['documentType']?.toString()),
      documentNumber: (json['documentNumber'] ?? '').toString(),
      oldIdNumber: (json['oldIdNumber'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      dateOfBirth: DateTime.tryParse((json['dateOfBirth'] ?? '').toString()),
      gender: (json['gender'] ?? '').toString(),
      nationality: (json['nationality'] ?? 'VNM').toString(),
      address: (json['address'] ?? '').toString(),
      issueDate: DateTime.tryParse((json['issueDate'] ?? '').toString()),
      expiryDate: DateTime.tryParse((json['expiryDate'] ?? '').toString()),
      status: IdentityProfileStatus.fromName(json['status']?.toString()),
      roomOrGroup: (json['roomOrGroup'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      faceImagePath: (json['faceImagePath'] ?? '').toString(),
      faceSignature: rawSig is List
          ? rawSig.map((e) => (e as num).toDouble()).toList()
          : const [],
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      lastSeenAt: DateTime.tryParse((json['lastSeenAt'] ?? '').toString()),
      lastCheckInAt:
          DateTime.tryParse((json['lastCheckInAt'] ?? '').toString()),
      lastCheckOutAt:
          DateTime.tryParse((json['lastCheckOutAt'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'documentType': documentType.name,
        'documentNumber': documentNumber,
        'oldIdNumber': oldIdNumber,
        'fullName': fullName,
        'dateOfBirth': dateOfBirth?.toIso8601String(),
        'gender': gender,
        'nationality': nationality,
        'address': address,
        'issueDate': issueDate?.toIso8601String(),
        'expiryDate': expiryDate?.toIso8601String(),
        'status': status.name,
        'roomOrGroup': roomOrGroup,
        'note': note,
        'faceImagePath': faceImagePath,
        'faceSignature': faceSignature,
        'createdAt': createdAt.toIso8601String(),
        'lastSeenAt': lastSeenAt?.toIso8601String(),
        'lastCheckInAt': lastCheckInAt?.toIso8601String(),
        'lastCheckOutAt': lastCheckOutAt?.toIso8601String(),
      };
}

class IdentityVerificationReport {
  const IdentityVerificationReport({
    required this.document,
    required this.overallLevel,
    required this.issues,
    this.matchedProfile,
    this.age,
    this.faceMatchScore,
    this.faceMatched,
  });

  final ParsedIdentityDocument document;
  final VerificationLevel overallLevel;
  final List<VerificationIssue> issues;
  final IdentityProfileModel? matchedProfile;
  final int? age;
  final double? faceMatchScore;
  final bool? faceMatched;
}

class AccessLogEntry {
  const AccessLogEntry({
    required this.id,
    required this.timestamp,
    required this.action,
    required this.level,
    required this.summary,
    this.cameraId = '',
    this.cameraName = '',
    this.profileId = '',
    this.documentNumber = '',
    this.fullName = '',
    this.faceScore,
  });

  final String id;
  final DateTime timestamp;
  final String action;
  final VerificationLevel level;
  final String summary;
  final String cameraId;
  final String cameraName;
  final String profileId;
  final String documentNumber;
  final String fullName;
  final double? faceScore;

  factory AccessLogEntry.fromJson(Map<String, dynamic> json) {
    return AccessLogEntry(
      id: (json['id'] ?? '').toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      action: (json['action'] ?? 'Kiểm tra').toString(),
      level: VerificationLevel.fromName(json['level']?.toString()),
      summary: (json['summary'] ?? '').toString(),
      cameraId: (json['cameraId'] ?? '').toString(),
      cameraName: (json['cameraName'] ?? '').toString(),
      profileId: (json['profileId'] ?? '').toString(),
      documentNumber: (json['documentNumber'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      faceScore: (json['faceScore'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'action': action,
        'level': level.name,
        'summary': summary,
        'cameraId': cameraId,
        'cameraName': cameraName,
        'profileId': profileId,
        'documentNumber': documentNumber,
        'fullName': fullName,
        'faceScore': faceScore,
      };
}

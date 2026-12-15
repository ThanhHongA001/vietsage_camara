import 'dart:typed_data';

import '../ai/motion_and_face_utils.dart';
import 'identity_models.dart';

class IdentityFaceMatch {
  const IdentityFaceMatch({
    required this.profile,
    required this.score,
  });

  final IdentityProfileModel profile;
  final double score;
}

/// Bo may kiem tra tinh hop le cua CCCD / VNeID / Ho chieu va doi chieu ho so + khuon mat.
class IdentityVerifier {
  IdentityVerifier._();

  static IdentityVerificationReport verify({
    required ParsedIdentityDocument document,
    required List<IdentityProfileModel> existingProfiles,
    Uint8List? liveFaceCropBytes,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final issues = <VerificationIssue>[];

    // 1) Kiem tra cau truc so CCCD 12 so (ma tinh, ma the ky/gioi tinh, nam sinh)
    if (document.documentType == IdentityDocumentType.cccd ||
        document.documentType == IdentityDocumentType.vneid) {
      _checkVietnamCccdStructure(document, issues);
    }

    // 2) Kiem tra checksum MRZ Ho chieu (ICAO 9303)
    if (document.documentType == IdentityDocumentType.passport &&
        document.checksumValid == false) {
      issues.add(
        const VerificationIssue(
          code: 'MRZ_CHECKSUM_FAIL',
          title: 'Mã kiểm tra MRZ hộ chiếu không khớp',
          detail:
              'Có thể camera đọc nhầm ký tự ở dòng MRZ. Hãy giữ hộ chiếu phẳng, đủ sáng và quét lại.',
          level: VerificationLevel.warning,
        ),
      );
    }

    // 3) Kiem tra han su dung
    if (document.expiryDate != null) {
      final exp = document.expiryDate!;
      final daysLeft = exp.difference(refNow).inDays;
      if (daysLeft < 0) {
        issues.add(
          VerificationIssue(
            code: 'DOC_EXPIRED',
            title: 'Giấy tờ đã hết hạn',
            detail:
                'Hết hạn từ ngày ${document.formattedExpiryDate} (quá hạn ${-daysLeft} ngày).',
            level: VerificationLevel.blocked,
          ),
        );
      } else if (document.documentType == IdentityDocumentType.passport &&
          daysLeft < 180) {
        issues.add(
          VerificationIssue(
            code: 'PASSPORT_EXPIRING_SOON',
            title: 'Hộ chiếu còn hạn dưới 6 tháng',
            detail:
                'Hết hạn ngày ${document.formattedExpiryDate} (còn $daysLeft ngày).',
            level: VerificationLevel.warning,
          ),
        );
      } else if (daysLeft < 30) {
        issues.add(
          VerificationIssue(
            code: 'DOC_EXPIRING_SOON',
            title: 'Giấy tờ sắp hết hạn',
            detail:
                'Hết hạn ngày ${document.formattedExpiryDate} (còn $daysLeft ngày).',
            level: VerificationLevel.warning,
          ),
        );
      }
    }

    // 4) Kiem tra do tuoi
    final age = document.computeAge(refNow);
    if (age != null) {
      if (age < 14) {
        issues.add(
          VerificationIssue(
            code: 'UNDER_14',
            title: 'Trẻ em dưới 14 tuổi ($age tuổi)',
            detail: 'Cần có cha/mẹ hoặc người giám hộ hợp pháp đi cùng.',
            level: VerificationLevel.warning,
          ),
        );
      } else if (age < 18) {
        issues.add(
          VerificationIssue(
            code: 'UNDER_18',
            title: 'Người dưới 18 tuổi ($age tuổi)',
            detail:
                'Lưu ý kiểm tra quy định lưu trú / người giám hộ đối với người chưa thành niên.',
            level: VerificationLevel.warning,
          ),
        );
      }
    }

    // 5) Doi chieu voi kho ho so hien co (Blacklist / VIP / Trung lap / Dang luu tru)
    IdentityProfileModel? matched;
    final cleanNum = document.documentNumber.trim().toUpperCase();
    for (final profile in existingProfiles) {
      if (profile.documentNumber.trim().toUpperCase() == cleanNum &&
          cleanNum.isNotEmpty) {
        matched = profile;
        break;
      }
    }

    if (matched != null) {
      switch (matched.status) {
        case IdentityProfileStatus.blacklisted:
          issues.add(
            VerificationIssue(
              code: 'BLACKLISTED',
              title: 'CẢNH BÁO: Thuộc Danh sách đen!',
              detail: matched.note.isNotEmpty
                  ? 'Lý do: ${matched.note}'
                  : 'Hồ sơ này đang bị gắn cờ cảnh báo trong hệ thống.',
              level: VerificationLevel.blocked,
            ),
          );
        case IdentityProfileStatus.checkedIn:
          issues.add(
            VerificationIssue(
              code: 'ALREADY_CHECKED_IN',
              title: 'Hồ sơ đang ở trạng thái Đang lưu trú / Đã vào',
              detail: matched.roomOrGroup.isNotEmpty
                  ? 'Phòng / Nhóm hiện tại: ${matched.roomOrGroup}.'
                  : 'Đã check-in trước đó, kiểm tra xem có trùng lượt hay cần Check-out.',
              level: VerificationLevel.warning,
            ),
          );
        case IdentityProfileStatus.vip:
          issues.add(
            VerificationIssue(
              code: 'VIP_MATCH',
              title: 'Khách VIP / Người quen đã đăng ký',
              detail: matched.note.isNotEmpty
                  ? matched.note
                  : 'Đã có sẵn trong danh sách ưu tiên.',
              level: VerificationLevel.passed,
            ),
          );
        case IdentityProfileStatus.registered:
        case IdentityProfileStatus.checkedOut:
          issues.add(
            VerificationIssue(
              code: 'PROFILE_EXISTS',
              title: 'Đã có hồ sơ cũ trong hệ thống',
              detail: matched.roomOrGroup.isNotEmpty
                  ? 'Lần gần nhất: ${matched.roomOrGroup}.'
                  : 'Có thể cập nhật nhanh trạng thái Check-in.',
              level: VerificationLevel.passed,
            ),
          );
      }
    }

    // 6) Doi chieu khuon mat truc tiep tren camera vs khuon mat luu trong ho so
    double? faceScore;
    bool? faceMatched;
    if (liveFaceCropBytes != null &&
        matched != null &&
        matched.hasFaceSignature) {
      final liveSig =
          FaceDescriptorUtils.extractSignatureFromBytes(liveFaceCropBytes);
      if (liveSig != null && liveSig.length == matched.faceSignature.length) {
        faceScore =
            FaceDescriptorUtils.cosineSimilarity(liveSig, matched.faceSignature);
        faceMatched = faceScore >= 0.82;
        if (!faceMatched) {
          issues.add(
            VerificationIssue(
              code: 'FACE_MISMATCH',
              title:
                  'Khuôn mặt trước camera chưa khớp hồ sơ (${(faceScore * 100).round()}%)',
              detail:
                  'Cần nhân viên kiểm tra trực tiếp xem có đúng chính chủ giấy tờ không.',
              level: VerificationLevel.warning,
            ),
          );
        } else {
          issues.add(
            VerificationIssue(
              code: 'FACE_MATCHED',
              title: 'Khớp khuôn mặt chính chủ (${(faceScore * 100).round()}%)',
              detail: 'Khuôn mặt trực tiếp khớp với hồ sơ đã đăng ký.',
              level: VerificationLevel.passed,
            ),
          );
        }
      }
    }

    var overall = VerificationLevel.passed;
    for (final issue in issues) {
      if (issue.level == VerificationLevel.blocked) {
        overall = VerificationLevel.blocked;
        break;
      }
      if (issue.level == VerificationLevel.warning) {
        overall = VerificationLevel.warning;
      }
    }

    return IdentityVerificationReport(
      document: document,
      overallLevel: overall,
      issues: issues,
      matchedProfile: matched,
      age: age,
      faceMatchScore: faceScore,
      faceMatched: faceMatched,
    );
  }

  /// So khop khuon mat cat tu camera voi tat ca ho so giay to da luu anh khuon mat.
  static IdentityFaceMatch? matchLiveFaceToProfiles({
    required Uint8List liveFaceCropBytes,
    required List<IdentityProfileModel> profiles,
    double threshold = 0.84,
  }) {
    final candidates = profiles.where((p) => p.hasFaceSignature).toList();
    if (candidates.isEmpty) return null;

    final liveSig =
        FaceDescriptorUtils.extractSignatureFromBytes(liveFaceCropBytes);
    if (liveSig == null || liveSig.isEmpty) return null;

    IdentityProfileModel? best;
    var bestScore = -1.0;

    for (final profile in candidates) {
      if (profile.faceSignature.length != liveSig.length) continue;
      final score =
          FaceDescriptorUtils.cosineSimilarity(liveSig, profile.faceSignature);
      if (score > bestScore) {
        bestScore = score;
        best = profile;
      }
    }

    if (best != null && bestScore >= threshold) {
      return IdentityFaceMatch(profile: best, score: bestScore);
    }
    return null;
  }

  static void _checkVietnamCccdStructure(
    ParsedIdentityDocument doc,
    List<VerificationIssue> issues,
  ) {
    final num = doc.documentNumber.trim();
    if (!RegExp(r'^\d{12}$').hasMatch(num)) {
      issues.add(
        const VerificationIssue(
          code: 'INVALID_CCCD_LENGTH',
          title: 'Số CCCD không đủ 12 chữ số',
          detail: 'Số CCCD chuẩn Việt Nam gồm đúng 12 chữ số.',
          level: VerificationLevel.warning,
        ),
      );
      return;
    }

    final provinceCode = int.tryParse(num.substring(0, 3)) ?? 0;
    if (provinceCode < 1 || provinceCode > 96) {
      issues.add(
        VerificationIssue(
          code: 'INVALID_PROVINCE_CODE',
          title: 'Mã tỉnh trên số CCCD bất thường ($provinceCode)',
          detail: 'Mã tỉnh chuẩn Việt Nam nằm trong khoảng 001–096.',
          level: VerificationLevel.warning,
        ),
      );
    }

    // Chu so thu 4: ma the ky + gioi tinh; chu so 5-6: 2 so cuoi nam sinh
    if (doc.dateOfBirth != null) {
      final expectedYear2 = (doc.dateOfBirth!.year % 100).toString().padLeft(2, '0');
      final codeYear2 = num.substring(4, 6);
      if (expectedYear2 != codeYear2) {
        issues.add(
          VerificationIssue(
            code: 'CCCD_YEAR_MISMATCH',
            title: 'Năm sinh không khớp với mã trên số CCCD',
            detail:
                'Số CCCD ghi năm $codeYear2 nhưng ngày sinh ghi ${doc.formattedDob}.',
            level: VerificationLevel.warning,
          ),
        );
      }
    }
  }
}

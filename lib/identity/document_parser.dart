import 'dart:convert';

import 'identity_models.dart';

/// Bo boc tach du lieu giay to tuy than 100% Offline:
/// 1) QR CCCD gan chip Viet Nam & VNeID (dinh dang 7 truong ngan cach bang '|')
/// 2) MRZ Ho chieu quoc te chuan ICAO 9303 TD3 (2 dong x 44 ky tu + checksum 7-3-1)
/// 3) OCR du phong mat truoc CCCD neu QR bi mo/khong co QR.
class IdentityDocumentParser {
  IdentityDocumentParser._();

  /// Thu boc tach tu danh sach ma QR/Barcode va chuoi OCR thu duoc tu camera.
  static ParsedIdentityDocument? parseFromCameraScan({
    List<String> barcodes = const [],
    List<String> ocrTexts = const [],
  }) {
    // 1) Uu tien QR CCCD / VNeID vi do chinh xac tuyet doi
    for (final code in barcodes) {
      final parsed = parseQrPayload(code);
      if (parsed != null) return parsed;
    }

    // 2) Kiem tra MRZ Ho chieu tu OCR
    final fullText = ocrTexts.join('\n');
    final passport = parsePassportMrz(fullText);
    if (passport != null) return passport;

    // 3) Du phong: OCR mat truoc CCCD (so 12 chu so + ngay sinh)
    return parseCccdFromOcr(fullText);
  }

  /// Parse chuoi bat ky do nguoi dung dan vao cong cu Kiem tra nhanh.
  static ParsedIdentityDocument? parseAnyText(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    return parseQrPayload(trimmed) ??
        parsePassportMrz(trimmed) ??
        parseCccdFromOcr(trimmed);
  }

  /// Parse QR CCCD gan chip Viet Nam hoac VNeID:
  /// VD: 001099012345|012345678|NGUYEN VAN A|15051999|Nam|Phuong Dich Vong, Cau Giay, Ha Noi|10012022
  static ParsedIdentityDocument? parseQrPayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // Ho tro truong hop QR VNeID dang JSON
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final map = jsonDecode(trimmed);
        if (map is Map<String, dynamic>) {
          final idNum = (map['cccd'] ??
                  map['idNumber'] ??
                  map['documentNumber'] ??
                  map['soDinhDanh'] ??
                  '')
              .toString()
              .trim();
          final name =
              (map['fullName'] ?? map['hoTen'] ?? map['name'] ?? '')
                  .toString()
                  .trim();
          if (idNum.length >= 9 && name.isNotEmpty) {
            final dob = _parseFlexibleDate(
              (map['dob'] ?? map['ngaySinh'] ?? map['dateOfBirth'] ?? '')
                  .toString(),
            );
            final issue = _parseFlexibleDate(
              (map['issueDate'] ?? map['ngayCap'] ?? '').toString(),
            );
            return ParsedIdentityDocument(
              documentType: IdentityDocumentType.vneid,
              documentNumber: idNum,
              fullName: name,
              oldIdNumber: (map['cmnd'] ?? map['oldId'] ?? '').toString().trim(),
              dateOfBirth: dob,
              gender: (map['gender'] ?? map['gioiTinh'] ?? '').toString().trim(),
              address: (map['address'] ?? map['diaChi'] ?? '').toString().trim(),
              issueDate: issue,
              expiryDate: estimateVietnamCccdExpiry(dob, issue),
              rawSource: trimmed,
              checksumValid: true,
              sourceMethod: 'QR VNeID',
            );
          }
        }
      } catch (_) {}
    }

    final parts = trimmed.split('|');
    if (parts.length < 6) return null;

    final cccdNumber = parts[0].replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^\d{12}$').hasMatch(cccdNumber)) return null;

    final oldCmnd = parts[1].trim();
    final fullName = parts[2].trim();
    if (fullName.isEmpty) return null;

    final dob = _parseDdMmYyyy(parts[3].trim());
    final gender = parts[4].trim();
    final address = parts[5].trim();
    final issueDate = parts.length >= 7 ? _parseDdMmYyyy(parts[6].trim()) : null;
    final isVneid = parts.length >= 8;

    return ParsedIdentityDocument(
      documentType:
          isVneid ? IdentityDocumentType.vneid : IdentityDocumentType.cccd,
      documentNumber: cccdNumber,
      oldIdNumber: oldCmnd,
      fullName: fullName,
      dateOfBirth: dob,
      gender: gender,
      nationality: 'VNM',
      address: address,
      issueDate: issueDate,
      expiryDate: estimateVietnamCccdExpiry(dob, issueDate),
      rawSource: trimmed,
      checksumValid: true,
      sourceMethod: isVneid ? 'QR VNeID' : 'QR CCCD',
    );
  }

  /// Parse 2 dong MRZ Ho chieu quoc te (ICAO 9303 TD3 - 44 ky tu/dong).
  static ParsedIdentityDocument? parsePassportMrz(String rawText) {
    if (rawText.trim().isEmpty) return null;

    final candidateLines = rawText
        .toUpperCase()
        .replaceAll('«', '<')
        .replaceAll(' ', '')
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.replaceAll(RegExp(r'[^A-Z0-9<]'), ''))
        .where((l) => l.length >= 36)
        .toList();

    if (candidateLines.length < 2) return null;

    for (var i = 0; i < candidateLines.length - 1; i++) {
      final l1 = candidateLines[i];
      final l2 = candidateLines[i + 1];
      if (!l1.startsWith('P')) continue;
      if (l1.length < 40 || l2.length < 40) continue;

      final line1 = l1.padRight(44, '<').substring(0, 44);
      final line2 = l2.padRight(44, '<').substring(0, 44);

      final issuingCountry = line1.substring(2, 5).replaceAll('<', '');
      final nameField = line1.substring(5);
      final nameParts = nameField.split('<<');
      final surname = nameParts.first.replaceAll('<', ' ').trim();
      final givenNames = nameParts.length > 1
          ? nameParts.sublist(1).join(' ').replaceAll('<', ' ').trim()
          : '';
      final fullName =
          '$surname $givenNames'.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (fullName.isEmpty) continue;

      final passportRaw = line2.substring(0, 9);
      final passportNum = passportRaw.replaceAll('<', '');
      final passportCheck = line2[9];
      final nationality = line2.substring(10, 13).replaceAll('<', '');
      final dobRaw = line2.substring(13, 19);
      final dobCheck = line2[19];
      final sexCode = line2[20];
      final expRaw = line2.substring(21, 27);
      final expCheck = line2[27];

      if (!RegExp(r'^\d{6}$').hasMatch(dobRaw) ||
          !RegExp(r'^\d{6}$').hasMatch(expRaw)) {
        continue;
      }

      final dob = _parseMrzDate(dobRaw, isExpiry: false);
      final expiry = _parseMrzDate(expRaw, isExpiry: true);
      final checkOk = _verifyMrzCheckDigit(passportRaw, passportCheck) &&
          _verifyMrzCheckDigit(dobRaw, dobCheck) &&
          _verifyMrzCheckDigit(expRaw, expCheck);

      final gender = switch (sexCode) {
        'M' => 'Nam',
        'F' => 'Nữ',
        _ => 'Khác',
      };

      return ParsedIdentityDocument(
        documentType: IdentityDocumentType.passport,
        documentNumber: passportNum,
        fullName: fullName,
        dateOfBirth: dob,
        gender: gender,
        nationality: nationality.isNotEmpty ? nationality : issuingCountry,
        expiryDate: expiry,
        rawSource: '$line1\n$line2',
        checksumValid: checkOk,
        sourceMethod: 'MRZ Hộ chiếu',
      );
    }

    return null;
  }

  /// OCR du phong mat truoc CCCD (bat so 12 chu so, ngay sinh, ten in hoa).
  static ParsedIdentityDocument? parseCccdFromOcr(String rawText) {
    if (rawText.trim().isEmpty) return null;

    final idMatch = RegExp(r'\b(0\d{11})\b').firstMatch(rawText);
    if (idMatch == null) return null;

    final cccdNumber = idMatch.group(1)!;
    final dateMatches = RegExp(r'\b(\d{2}[/-]\d{2}[/-]\d{4})\b')
        .allMatches(rawText)
        .map((m) => _parseFlexibleDate(m.group(1)!))
        .whereType<DateTime>()
        .toList();

    dateMatches.sort();
    final dob = dateMatches.isNotEmpty ? dateMatches.first : null;
    final expiry = dateMatches.length >= 2 && dateMatches.last.year >= 2020
        ? dateMatches.last
        : estimateVietnamCccdExpiry(dob, null);

    // Tim dong ten in hoa (VD: NGUYEN VAN A)
    var fullName = '';
    for (final line in rawText.split(RegExp(r'[\r\n]+'))) {
      final clean = line.trim();
      if (clean.length < 5 || clean.length > 45) continue;
      if (clean.contains('CONG HOA') ||
          clean.contains('CỘNG HÒA') ||
          clean.contains('CAN CUOC') ||
          clean.contains('CĂN CƯỚC') ||
          clean.contains('SOCIALIST') ||
          clean.contains('CITIZEN') ||
          clean.contains('IDENTITY')) {
        continue;
      }
      if (RegExp(r'^[A-ZÀ-Ỹ\s]+$').hasMatch(clean) &&
          clean.split(RegExp(r'\s+')).length >= 2) {
        fullName = clean;
        break;
      }
    }

    final lower = rawText.toLowerCase();
    final gender = lower.contains('nữ') || lower.contains('female')
        ? 'Nữ'
        : (lower.contains('nam') || lower.contains('male') ? 'Nam' : '');

    return ParsedIdentityDocument(
      documentType: IdentityDocumentType.cccd,
      documentNumber: cccdNumber,
      fullName: fullName.isNotEmpty ? fullName : 'CCCD $cccdNumber',
      dateOfBirth: dob,
      gender: gender,
      nationality: 'VNM',
      expiryDate: expiry,
      rawSource: rawText.trim(),
      checksumValid: null,
      sourceMethod: 'OCR Mặt trước',
    );
  }

  /// Tinh moc het han CCCD Viet Nam theo quy dinh do tuoi 25 / 40 / 60.
  static DateTime? estimateVietnamCccdExpiry(
    DateTime? dob,
    DateTime? issueDate,
  ) {
    if (dob == null) return null;
    final ref = issueDate ?? DateTime.now();
    var ageAtIssue = ref.year - dob.year;
    if (ref.month < dob.month ||
        (ref.month == dob.month && ref.day < dob.day)) {
      ageAtIssue--;
    }

    // Luat Can cuoc: cap trong vong 2 nam truoc moc tuoi thi dung den moc ke tiep.
    if (ageAtIssue < 23) {
      return DateTime(dob.year + 25, dob.month, dob.day);
    }
    if (ageAtIssue < 38) {
      return DateTime(dob.year + 40, dob.month, dob.day);
    }
    if (ageAtIssue < 58) {
      return DateTime(dob.year + 60, dob.month, dob.day);
    }
    return null; // Tu 58 tuoi tro len: khong thoi han
  }

  static bool _verifyMrzCheckDigit(String field, String expectedChar) {
    final expected = int.tryParse(expectedChar);
    if (expected == null) return false;
    const weights = [7, 3, 1];
    var sum = 0;
    for (var i = 0; i < field.length; i++) {
      final ch = field.codeUnitAt(i);
      int val;
      if (ch >= 48 && ch <= 57) {
        val = ch - 48; // '0'-'9'
      } else if (ch >= 65 && ch <= 90) {
        val = ch - 55; // 'A'=10 .. 'Z'=35
      } else {
        val = 0; // '<'
      }
      sum += val * weights[i % 3];
    }
    return (sum % 10) == expected;
  }

  static DateTime? _parseDdMmYyyy(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 8) return null;
    final day = int.tryParse(digits.substring(0, 2));
    final month = int.tryParse(digits.substring(2, 4));
    final year = int.tryParse(digits.substring(4, 8));
    if (day == null || month == null || year == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime(year, month, day);
  }

  static DateTime? _parseFlexibleDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final ddMm = _parseDdMmYyyy(trimmed);
    if (ddMm != null) return ddMm;

    final match = RegExp(r'^(\d{2})[/-](\d{2})[/-](\d{4})$').firstMatch(trimmed);
    if (match != null) {
      return DateTime(
        int.parse(match.group(3)!),
        int.parse(match.group(2)!),
        int.parse(match.group(1)!),
      );
    }
    return DateTime.tryParse(trimmed);
  }

  static DateTime? _parseMrzDate(String yymmdd, {required bool isExpiry}) {
    final yy = int.tryParse(yymmdd.substring(0, 2));
    final mm = int.tryParse(yymmdd.substring(2, 4));
    final dd = int.tryParse(yymmdd.substring(4, 6));
    if (yy == null || mm == null || dd == null) return null;
    if (mm < 1 || mm > 12 || dd < 1 || dd > 31) return null;

    final currentYear2 = DateTime.now().year % 100;
    final year = isExpiry
        ? 2000 + yy
        : (yy <= currentYear2 ? 2000 + yy : 1900 + yy);
    return DateTime(year, mm, dd);
  }
}

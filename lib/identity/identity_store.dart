import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/motion_and_face_utils.dart';
import 'identity_models.dart';

/// Kho luu tru Ho so CCCD/VNeID/Ho chieu + Nhat ky Ra vao + Xuat file CSV (Excel).
class IdentityStore {
  IdentityStore._();

  static final IdentityStore instance = IdentityStore._();

  static const String _keyProfiles = 'vs_cam_identity_profiles_v1';
  static const String _keyAccessLogs = 'vs_cam_access_logs_v1';
  static const int _maxLogs = 200;

  Future<List<IdentityProfileModel>> loadProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyProfiles);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(IdentityProfileModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveProfiles(List<IdentityProfileModel> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyProfiles,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
  }

  /// Luu moi hoac cap nhat ho so theo so giay to (kem anh khuon mat neu co).
  Future<IdentityProfileModel> upsertFromDocument({
    required ParsedIdentityDocument document,
    IdentityProfileStatus? status,
    String? roomOrGroup,
    String? note,
    Uint8List? faceCropBytes,
  }) async {
    final profiles = await loadProfiles();
    final cleanNum = document.documentNumber.trim().toUpperCase();
    final existingIndex = profiles.indexWhere(
      (p) => p.documentNumber.trim().toUpperCase() == cleanNum && cleanNum.isNotEmpty,
    );

    final now = DateTime.now();
    var facePath = existingIndex >= 0 ? profiles[existingIndex].faceImagePath : '';
    var faceSig = existingIndex >= 0
        ? profiles[existingIndex].faceSignature
        : const <double>[];

    if (faceCropBytes != null && faceCropBytes.isNotEmpty) {
      final dir = await getApplicationDocumentsDirectory();
      final facesDir =
          Directory('${dir.path}${Platform.pathSeparator}identity_faces');
      if (!await facesDir.exists()) {
        await facesDir.create(recursive: true);
      }
      final safeId = cleanNum.replaceAll(RegExp(r'[^A-Z0-9_-]'), '_');
      facePath =
          '${facesDir.path}${Platform.pathSeparator}id_${safeId}_${now.millisecondsSinceEpoch}.jpg';
      await File(facePath).writeAsBytes(faceCropBytes, flush: true);
      faceSig = FaceDescriptorUtils.extractSignatureFromBytes(faceCropBytes) ??
          faceSig;
    }

    final effectiveStatus = status ??
        (existingIndex >= 0
            ? profiles[existingIndex].status
            : IdentityProfileStatus.registered);

    final IdentityProfileModel saved;
    if (existingIndex >= 0) {
      final old = profiles[existingIndex];
      saved = old.copyWith(
        documentType: document.documentType,
        fullName:
            document.fullName.isNotEmpty ? document.fullName : old.fullName,
        oldIdNumber: document.oldIdNumber.isNotEmpty
            ? document.oldIdNumber
            : old.oldIdNumber,
        dateOfBirth: document.dateOfBirth ?? old.dateOfBirth,
        gender: document.gender.isNotEmpty ? document.gender : old.gender,
        nationality: document.nationality.isNotEmpty
            ? document.nationality
            : old.nationality,
        address: document.address.isNotEmpty ? document.address : old.address,
        issueDate: document.issueDate ?? old.issueDate,
        expiryDate: document.expiryDate ?? old.expiryDate,
        status: effectiveStatus,
        roomOrGroup: roomOrGroup ?? old.roomOrGroup,
        note: note ?? old.note,
        faceImagePath: facePath,
        faceSignature: faceSig,
        lastSeenAt: now,
        lastCheckInAt: effectiveStatus == IdentityProfileStatus.checkedIn
            ? now
            : old.lastCheckInAt,
        lastCheckOutAt: effectiveStatus == IdentityProfileStatus.checkedOut
            ? now
            : old.lastCheckOutAt,
      );
      profiles[existingIndex] = saved;
    } else {
      saved = IdentityProfileModel(
        id: 'idp_${now.millisecondsSinceEpoch}',
        documentType: document.documentType,
        documentNumber: document.documentNumber.trim(),
        oldIdNumber: document.oldIdNumber.trim(),
        fullName: document.fullName.trim(),
        dateOfBirth: document.dateOfBirth,
        gender: document.gender.trim(),
        nationality: document.nationality.trim(),
        address: document.address.trim(),
        issueDate: document.issueDate,
        expiryDate: document.expiryDate,
        status: effectiveStatus,
        roomOrGroup: (roomOrGroup ?? '').trim(),
        note: (note ?? '').trim(),
        faceImagePath: facePath,
        faceSignature: faceSig,
        createdAt: now,
        lastSeenAt: now,
        lastCheckInAt:
            effectiveStatus == IdentityProfileStatus.checkedIn ? now : null,
      );
      profiles.insert(0, saved);
    }

    await _saveProfiles(profiles);
    return saved;
  }

  Future<void> updateProfile(IdentityProfileModel updated) async {
    final profiles = await loadProfiles();
    final idx = profiles.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      profiles[idx] = updated;
      await _saveProfiles(profiles);
    }
  }

  Future<void> deleteProfile(String id) async {
    final profiles = await loadProfiles();
    for (final p in profiles) {
      if (p.id == id && p.faceImagePath.isNotEmpty) {
        final file = File(p.faceImagePath);
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    }
    await _saveProfiles(profiles.where((p) => p.id != id).toList());
  }

  Future<List<AccessLogEntry>> loadAccessLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyAccessLogs);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AccessLogEntry.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> recordAccessLog(AccessLogEntry entry) async {
    final logs = await loadAccessLogs();
    final updated = [entry, ...logs].take(_maxLogs).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyAccessLogs,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearAccessLogs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccessLogs, '[]');
  }

  /// Xuat danh sach ho so ra file CSV (UTF-8 co BOM de mo tren Excel khong loi tieng Viet).
  Future<String> exportProfilesCsv(List<IdentityProfileModel> profiles) async {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      'Loại giấy tờ,Số giấy tờ,CMND cũ,Họ và tên,Ngày sinh,Giới tính,Quốc tịch,Địa chỉ,Hạn sử dụng,Trạng thái,Phòng/Nhóm,Ghi chú,Check-in gần nhất',
    );
    for (final p in profiles) {
      buffer.writeln([
        p.documentType.displayLabel,
        p.documentNumber,
        p.oldIdNumber,
        p.fullName,
        _fmtDate(p.dateOfBirth),
        p.gender,
        p.nationality,
        p.address,
        _fmtDate(p.expiryDate),
        p.status.displayLabel,
        p.roomOrGroup,
        p.note,
        _fmtDateTime(p.lastCheckInAt),
      ].map(_csvEscape).join(','));
    }

    return _writeCsvFile('ho_so_giay_to', buffer.toString());
  }

  Future<String> exportAccessLogsCsv(List<AccessLogEntry> logs) async {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      'Thời gian,Hành động,Mức độ,Họ và tên,Số giấy tờ,Camera,Tóm tắt',
    );
    for (final e in logs) {
      buffer.writeln([
        _fmtDateTime(e.timestamp),
        e.action,
        e.level.displayLabel,
        e.fullName,
        e.documentNumber,
        e.cameraName,
        e.summary,
      ].map(_csvEscape).join(','));
    }

    return _writeCsvFile('nhat_ky_ra_vao', buffer.toString());
  }

  Future<String> _writeCsvFile(String prefix, String content) async {
    final dir = await getApplicationDocumentsDirectory();
    final exportsDir =
        Directory('${dir.path}${Platform.pathSeparator}exports');
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = '${exportsDir.path}${Platform.pathSeparator}${prefix}_$ts.csv';
    await File(path).writeAsString(content, encoding: utf8, flush: true);
    return path;
  }

  static String _csvEscape(String value) {
    final safe = value.replaceAll('"', '""').replaceAll('\n', ' ');
    return '"$safe"';
  }

  static String _fmtDate(DateTime? d) {
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  static String _fmtDateTime(DateTime? d) {
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${_fmtDate(d)}';
  }
}

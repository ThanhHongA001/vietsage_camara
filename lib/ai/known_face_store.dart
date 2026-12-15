import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'motion_and_face_utils.dart';

class KnownFaceModel {
  const KnownFaceModel({
    required this.id,
    required this.name,
    required this.imagePath,
    required this.signature,
    required this.createdAt,
    this.note = '',
  });

  final String id;
  final String name;
  final String imagePath;
  final List<double> signature;
  final DateTime createdAt;
  final String note;

  factory KnownFaceModel.fromJson(Map<String, dynamic> json) {
    final rawSig = json['signature'];
    final sig = <double>[
      if (rawSig is List)
        for (final item in rawSig) (item as num).toDouble(),
    ];
    return KnownFaceModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      signature: sig,
      note: (json['note'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'signature': signature,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
      };
}

class FaceMatchResult {
  const FaceMatchResult({required this.face, required this.score});
  final KnownFaceModel face;
  final double score;
}

class KnownFaceStore {
  KnownFaceStore._();

  static final KnownFaceStore instance = KnownFaceStore._();
  static const String _keyKnownFaces = 'vs_cam_known_faces_v1';

  Future<List<KnownFaceModel>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKnownFaces);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(KnownFaceModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveAll(List<KnownFaceModel> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyKnownFaces,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<KnownFaceModel> addKnownFace({
    required String name,
    required Uint8List faceJpegBytes,
    String note = '',
  }) async {
    final signature =
        FaceDescriptorUtils.extractSignatureFromBytes(faceJpegBytes) ??
            const <double>[];

    final dir = await getApplicationDocumentsDirectory();
    final facesDir = Directory('${dir.path}${Platform.pathSeparator}known_faces');
    if (!await facesDir.exists()) {
      await facesDir.create(recursive: true);
    }

    final id = 'face_${DateTime.now().millisecondsSinceEpoch}';
    final filePath = '${facesDir.path}${Platform.pathSeparator}$id.jpg';
    await File(filePath).writeAsBytes(faceJpegBytes, flush: true);

    final entry = KnownFaceModel(
      id: id,
      name: name.trim(),
      note: note.trim(),
      imagePath: filePath,
      signature: signature,
      createdAt: DateTime.now(),
    );

    final existing = await loadAll();
    await _saveAll([entry, ...existing]);
    return entry;
  }

  Future<void> deleteKnownFace(String id) async {
    final existing = await loadAll();
    for (final item in existing) {
      if (item.id == id && item.imagePath.isNotEmpty) {
        final file = File(item.imagePath);
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    }
    await _saveAll(existing.where((e) => e.id != id).toList());
  }

  static FaceMatchResult? matchSignature(
    List<double> candidate,
    List<KnownFaceModel> knownFaces, {
    double threshold = 0.84,
  }) {
    if (candidate.isEmpty || knownFaces.isEmpty) return null;
    KnownFaceModel? best;
    var bestScore = -1.0;

    for (final item in knownFaces) {
      if (item.signature.length != candidate.length) continue;
      final score =
          FaceDescriptorUtils.cosineSimilarity(candidate, item.signature);
      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }

    if (best != null && bestScore >= threshold) {
      return FaceMatchResult(face: best, score: bestScore);
    }
    return null;
  }
}

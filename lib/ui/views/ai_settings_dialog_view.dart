import 'dart:io';

import 'package:flutter/material.dart';

import '../../ai/ai_models.dart';
import '../../ai/known_face_store.dart';
import '../resources/app_resources.dart';

class AiSettingsDialogView extends StatefulWidget {
  const AiSettingsDialogView({
    super.key,
    required this.initialSettings,
    required this.knownFaces,
    required this.onDeleteKnownFace,
  });

  final AiSettings initialSettings;
  final List<KnownFaceModel> knownFaces;
  final Future<void> Function(String id) onDeleteKnownFace;

  @override
  State<AiSettingsDialogView> createState() => _AiSettingsDialogViewState();
}

class _AiSettingsDialogViewState extends State<AiSettingsDialogView> {
  late AiProcessingMode _mode;
  late Set<DetectionCapability> _capabilities;
  late int _scanInterval;
  late double _motionThreshold;
  late int _cloudCooldown;
  late bool _saveEvents;
  late List<KnownFaceModel> _faces;

  late final TextEditingController _geminiKeyController;
  late final TextEditingController _geminiModelController;
  late final TextEditingController _customEndpointController;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSettings;
    _mode = s.mode;
    _capabilities = Set<DetectionCapability>.from(s.capabilities);
    _scanInterval = s.scanIntervalSeconds;
    _motionThreshold = s.motionThreshold;
    _cloudCooldown = s.cloudCooldownSeconds;
    _saveEvents = s.saveEventsAutomatically;
    _faces = List<KnownFaceModel>.from(widget.knownFaces);

    _geminiKeyController = TextEditingController(text: s.geminiApiKey);
    _geminiModelController = TextEditingController(text: s.geminiModel);
    _customEndpointController = TextEditingController(text: s.customAiEndpoint);
  }

  @override
  void dispose() {
    _geminiKeyController.dispose();
    _geminiModelController.dispose();
    _customEndpointController.dispose();
    super.dispose();
  }

  Future<void> _removeFace(KnownFaceModel face) async {
    await widget.onDeleteKnownFace(face.id);
    if (!mounted) return;
    setState(() {
      _faces = _faces.where((f) => f.id != face.id).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(AppIcons.aiSpark, color: AppColors.brand),
          SizedBox(width: 8),
          Text('Cài đặt AI Quét & Nhận diện', style: TextStyle(fontSize: 17)),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Chế độ xử lý AI', style: AppStyles.cardTitle),
              const SizedBox(height: 6),
              DropdownButtonFormField<AiProcessingMode>(
                initialValue: _mode,
                items: AiProcessingMode.values
                    .map(
                      (m) => DropdownMenuItem(
                        value: m,
                        child: Text(m.displayLabel),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _mode = v);
                },
              ),
              const SizedBox(height: 12),
              const Text('Các module quét bật sẵn', style: AppStyles.cardTitle),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: DetectionCapability.values.map((cap) {
                  final selected = _capabilities.contains(cap);
                  return FilterChip(
                    label: Text(
                      cap.displayLabel,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: selected,
                    selectedColor: AppColors.brandLight,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _capabilities.add(cap);
                        } else if (_capabilities.length > 1) {
                          _capabilities.remove(cap);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Chu kỳ tự quét: ${_scanInterval}s',
                      style: AppStyles.body,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _scanInterval.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                activeColor: AppColors.brand,
                label: '${_scanInterval}s',
                onChanged: (v) => setState(() => _scanInterval = v.round()),
              ),
              Text(
                'Ngưỡng chuyển động: ${_motionThreshold.toStringAsFixed(0)}%',
                style: AppStyles.body,
              ),
              Slider(
                value: _motionThreshold,
                min: 2,
                max: 30,
                divisions: 14,
                activeColor: AppColors.brand,
                label: '${_motionThreshold.toStringAsFixed(0)}%',
                onChanged: (v) => setState(() => _motionThreshold = v),
              ),
              const Divider(height: 20),
              const Text('Cloud AI (Gemini / Server riêng)',
                  style: AppStyles.cardTitle),
              const SizedBox(height: 8),
              TextField(
                controller: _geminiKeyController,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'Gemini API Key',
                  hintText: 'AIza...',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _geminiModelController,
                decoration: const InputDecoration(
                  labelText: 'Model Gemini',
                  hintText: 'gemini-2.5-flash',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _customEndpointController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Hoặc Custom AI Endpoint (tùy chọn)',
                  hintText: 'https://your-server.com/api/vision',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Giãn cách gọi Cloud AI (Cooldown): ${_cloudCooldown}s',
                style: AppStyles.caption,
              ),
              Slider(
                value: _cloudCooldown.toDouble(),
                min: 5,
                max: 60,
                divisions: 11,
                activeColor: AppColors.brand,
                label: '${_cloudCooldown}s',
                onChanged: (v) => setState(() => _cloudCooldown = v.round()),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Tự động lưu Nhật ký khi phát hiện sự kiện',
                  style: AppStyles.body,
                ),
                value: _saveEvents,
                activeThumbColor: AppColors.brand,
                onChanged: (v) => setState(() => _saveEvents = v),
              ),
              const Divider(height: 20),
              Text(
                'Danh bạ Khuôn mặt Người quen (${_faces.length})',
                style: AppStyles.cardTitle,
              ),
              const SizedBox(height: 6),
              if (_faces.isEmpty)
                const Text(
                  'Chưa có khuôn mặt nào. Khi xem trực tiếp camera và phát hiện mặt, bấm "Lưu người quen" để đăng ký.',
                  style: AppStyles.caption,
                )
              else
                ..._faces.map(
                  (face) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.brandLight,
                      backgroundImage: face.imagePath.isNotEmpty &&
                              File(face.imagePath).existsSync()
                          ? FileImage(File(face.imagePath))
                          : null,
                      child: face.imagePath.isEmpty
                          ? const Icon(AppIcons.face, color: AppColors.brand)
                          : null,
                    ),
                    title: Text(face.name),
                    subtitle: Text(
                      face.note.isNotEmpty ? face.note : 'Người quen đã lưu',
                      style: AppStyles.caption,
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        AppIcons.delete,
                        color: AppColors.danger,
                        size: 20,
                      ),
                      onPressed: () => _removeFace(face),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.actionCancel),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(context).pop(
              widget.initialSettings.copyWith(
                mode: _mode,
                capabilities: _capabilities,
                scanIntervalSeconds: _scanInterval,
                motionThreshold: _motionThreshold,
                geminiApiKey: _geminiKeyController.text.trim(),
                geminiModel: _geminiModelController.text.trim().isEmpty
                    ? 'gemini-2.5-flash'
                    : _geminiModelController.text.trim(),
                customAiEndpoint: _customEndpointController.text.trim(),
                cloudCooldownSeconds: _cloudCooldown,
                saveEventsAutomatically: _saveEvents,
              ),
            );
          },
          child: const Text(AppStrings.actionSave),
        ),
      ],
    );
  }
}

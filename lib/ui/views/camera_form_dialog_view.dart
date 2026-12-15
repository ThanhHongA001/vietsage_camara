import 'package:flutter/material.dart';

import '../../api/model/camera_model.dart';
import '../../rtsp/lan_camera_scanner.dart';
import '../../rtsp/rtsp_presets.dart';
import '../resources/app_resources.dart';

class CameraFormDialogView extends StatefulWidget {
  const CameraFormDialogView({
    super.key,
    this.initialCamera,
    this.discoveredCamera,
  });

  final CameraModel? initialCamera;
  final DiscoveredCamera? discoveredCamera;

  @override
  State<CameraFormDialogView> createState() => _CameraFormDialogViewState();
}

class _CameraFormDialogViewState extends State<CameraFormDialogView> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _locationController;

  // Che do nhanh theo hang (RTSP gia dinh)
  late CameraBrand _selectedBrand;
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _channelController;
  late final TextEditingController _customPathController;

  // Che do nhap URL thu cong
  late final TextEditingController _mainUrlController;
  late final TextEditingController _subUrlController;

  late CameraStreamType _streamType;
  late bool _isOnline;
  late bool _useBrandWizard;
  bool _obscurePassword = true;

  bool _isProbing = false;
  RtspProbeResult? _probeResult;

  bool get _isEditing => widget.initialCamera != null;

  @override
  void initState() {
    super.initState();
    final cam = widget.initialCamera;
    final discovered = widget.discoveredCamera;

    _selectedBrand = discovered?.suggestedBrand ?? CameraBrand.ezviz;
    final preset = RtspBrandPreset.of(_selectedBrand);

    _nameController = TextEditingController(
      text: cam?.name ?? discovered?.displayTitle ?? '',
    );
    _locationController = TextEditingController(text: cam?.location ?? '');

    _hostController = TextEditingController(text: discovered?.ip ?? '');
    _portController = TextEditingController(
      text: (discovered?.rtspPort ?? preset.defaultPort).toString(),
    );
    _usernameController = TextEditingController(text: preset.defaultUsername);
    _passwordController = TextEditingController();
    _channelController = TextEditingController(text: '1');
    _customPathController = TextEditingController(text: '/stream1');

    _mainUrlController = TextEditingController(text: cam?.streamUrl ?? '');
    _subUrlController = TextEditingController(text: cam?.subStreamUrl ?? '');

    _streamType = cam?.streamType ?? CameraStreamType.rtsp;
    _isOnline = cam?.isOnline ?? true;

    // Neu dang sua camera cu -> mo tab URL thu cong; neu them moi / tu LAN scan -> mo tab theo hang
    _useBrandWizard = !_isEditing;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _hostController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _channelController.dispose();
    _customPathController.dispose();
    _mainUrlController.dispose();
    _subUrlController.dispose();
    super.dispose();
  }

  String get _generatedMainUrl {
    final preset = RtspBrandPreset.of(_selectedBrand);
    return preset.buildUrl(
      host: _hostController.text,
      port: int.tryParse(_portController.text.trim()) ?? preset.defaultPort,
      username: _usernameController.text,
      password: _passwordController.text,
      channel: int.tryParse(_channelController.text.trim()) ?? 1,
      subStream: false,
      customPath: _customPathController.text,
    );
  }

  String get _generatedSubUrl {
    final preset = RtspBrandPreset.of(_selectedBrand);
    return preset.buildUrl(
      host: _hostController.text,
      port: int.tryParse(_portController.text.trim()) ?? preset.defaultPort,
      username: _usernameController.text,
      password: _passwordController.text,
      channel: int.tryParse(_channelController.text.trim()) ?? 1,
      subStream: true,
      customPath: _customPathController.text,
    );
  }

  String get _effectiveMainUrl =>
      _useBrandWizard ? _generatedMainUrl : _mainUrlController.text.trim();

  String get _effectiveSubUrl =>
      _useBrandWizard ? _generatedSubUrl : _subUrlController.text.trim();

  void _onUrlChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    final detected = CameraStreamType.detectFromUrl(trimmed);
    if (detected != _streamType) {
      setState(() => _streamType = detected);
    }
  }

  Future<void> _testRtspConnection() async {
    final url = _effectiveMainUrl;
    if (url.isEmpty || !url.toLowerCase().startsWith('rtsp://')) {
      setState(() {
        _probeResult = const RtspProbeResult(
          isReachable: false,
          isRtsp: false,
          requiresAuth: false,
          message: 'Hãy nhập IP camera hoặc link bắt đầu bằng rtsp:// để kiểm tra.',
        );
      });
      return;
    }

    setState(() {
      _isProbing = true;
      _probeResult = null;
    });

    final result = await probeRtspConnection(url);
    if (!mounted) return;
    setState(() {
      _isProbing = false;
      _probeResult = result;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final existing = widget.initialCamera;
    final mainUrl = _effectiveMainUrl;
    final subUrl = _effectiveSubUrl;

    final result = CameraModel(
      id: existing?.id ?? 'local_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameController.text.trim(),
      location: _locationController.text.trim(),
      streamUrl: mainUrl,
      subStreamUrl: subUrl,
      streamType: _useBrandWizard ? CameraStreamType.rtsp : _streamType,
      isOnline: _isOnline,
      isLocal: true,
    );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final preset = RtspBrandPreset.of(_selectedBrand);

    return AlertDialog(
      title: Text(
        _isEditing ? AppStrings.formEditTitle : AppStrings.formAddTitle,
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('RTSP Theo hãng', style: TextStyle(fontSize: 12)),
                      icon: Icon(AppIcons.camera, size: 16),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Nhập URL', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.link_rounded, size: 16),
                    ),
                  ],
                  selected: {_useBrandWizard},
                  onSelectionChanged: (set) {
                    setState(() {
                      _useBrandWizard = set.first;
                      _probeResult = null;
                      if (!_useBrandWizard &&
                          _mainUrlController.text.trim().isEmpty &&
                          _generatedMainUrl.isNotEmpty) {
                        _mainUrlController.text = _generatedMainUrl;
                        _subUrlController.text = _generatedSubUrl;
                        _streamType = CameraStreamType.rtsp;
                      }
                    });
                  },
                ),
                const SizedBox(height: AppDimens.paddingSm),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.fieldNameLabel,
                    hintText: AppStrings.fieldNameHint,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return AppStrings.validationRequiredName;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppDimens.paddingSm),
                TextFormField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.fieldLocationLabel,
                    hintText: AppStrings.fieldLocationHint,
                  ),
                ),
                const SizedBox(height: AppDimens.paddingSm),
                if (_useBrandWizard)
                  ..._buildBrandWizardFields(preset)
                else
                  ..._buildManualUrlFields(),
                const SizedBox(height: AppDimens.paddingSm),
                OutlinedButton.icon(
                  onPressed: _isProbing ? null : _testRtspConnection,
                  icon: _isProbing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_rounded, size: 18),
                  label: Text(
                    _isProbing
                        ? 'Đang kiểm tra cổng RTSP...'
                        : 'Kiểm tra kết nối RTSP',
                  ),
                ),
                if (_probeResult != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _probeResult!.isRtsp
                          ? AppColors.successLight
                          : (_probeResult!.isReachable
                              ? AppColors.warningLight
                              : AppColors.dangerLight),
                      borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                    ),
                    child: Text(
                      _probeResult!.message,
                      style: AppStyles.caption.copyWith(
                        color: _probeResult!.isRtsp
                            ? AppColors.success
                            : (_probeResult!.isReachable
                                ? AppColors.warning
                                : AppColors.danger),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppDimens.paddingXs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    AppStrings.fieldOnlineLabel,
                    style: AppStyles.body,
                  ),
                  value: _isOnline,
                  activeThumbColor: AppColors.brand,
                  onChanged: (value) => setState(() => _isOnline = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.actionCancel),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text(AppStrings.actionSave),
        ),
      ],
    );
  }

  List<Widget> _buildBrandWizardFields(RtspBrandPreset preset) {
    final previewMain = _generatedMainUrl;
    return [
      DropdownButtonFormField<CameraBrand>(
        initialValue: _selectedBrand,
        decoration: const InputDecoration(labelText: 'Hãng camera gia đình'),
        items: CameraBrand.values
            .map(
              (b) => DropdownMenuItem(
                value: b,
                child: Text(b.displayName),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value == null) return;
          final nextPreset = RtspBrandPreset.of(value);
          setState(() {
            _selectedBrand = value;
            if (_usernameController.text.trim().isEmpty ||
                _usernameController.text.trim() == 'admin') {
              _usernameController.text = nextPreset.defaultUsername;
            }
          });
        },
      ),
      const SizedBox(height: 6),
      Text(
        preset.helpNote,
        style: AppStyles.caption.copyWith(fontSize: 11.5),
      ),
      const SizedBox(height: AppDimens.paddingSm),
      Row(
        children: [
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: _hostController,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ IP Camera *',
                hintText: 'VD: 192.168.1.50',
              ),
              validator: (value) {
                if (!_useBrandWizard) return null;
                if (value == null || value.trim().isEmpty) {
                  return 'Nhập IP camera';
                }
                return null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: TextFormField(
              controller: _portController,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cổng',
                hintText: '554',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppDimens.paddingSm),
      Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: _usernameController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Tài khoản',
                hintText: 'admin',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: _channelController,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Kênh (Ch)',
                hintText: '1',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppDimens.paddingSm),
      TextFormField(
        controller: _passwordController,
        onChanged: (_) => setState(() {}),
        obscureText: _obscurePassword,
        decoration: InputDecoration(
          labelText: 'Mật khẩu / Mã xác thực',
          hintText: preset.passwordHint,
          suffixIcon: IconButton(
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
            ),
          ),
        ),
      ),
      if (_selectedBrand == CameraBrand.custom) ...[
        const SizedBox(height: AppDimens.paddingSm),
        TextFormField(
          controller: _customPathController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Đường dẫn RTSP Path',
            hintText: '/stream1 hoặc /live/ch0',
          ),
        ),
      ],
      if (previewMain.isNotEmpty) ...[
        const SizedBox(height: AppDimens.paddingSm),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.radiusSm),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Link RTSP tự tạo (Chính):',
                style: AppStyles.badge.copyWith(color: AppColors.brand),
              ),
              const SizedBox(height: 2),
              Text(
                previewMain,
                style: AppStyles.caption.copyWith(fontSize: 11),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildManualUrlFields() {
    return [
      TextFormField(
        controller: _mainUrlController,
        onChanged: _onUrlChanged,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: AppStrings.fieldMainUrlLabel,
          hintText: AppStrings.fieldMainUrlHint,
        ),
        validator: (value) {
          if (_useBrandWizard) return null;
          final text = (value ?? '').trim();
          if (text.isEmpty) {
            return AppStrings.validationRequiredUrl;
          }
          final lower = text.toLowerCase();
          final validScheme = lower.startsWith('http://') ||
              lower.startsWith('https://') ||
              lower.startsWith('rtsp://') ||
              lower.startsWith('rtsps://') ||
              lower.startsWith('rtmp://');
          if (!validScheme) {
            return AppStrings.validationInvalidUrl;
          }
          return null;
        },
      ),
      const SizedBox(height: AppDimens.paddingSm),
      TextFormField(
        controller: _subUrlController,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: AppStrings.fieldSubUrlLabel,
          hintText: AppStrings.fieldSubUrlHint,
        ),
      ),
      const SizedBox(height: AppDimens.paddingSm),
      DropdownButtonFormField<CameraStreamType>(
        initialValue: _streamType,
        decoration: const InputDecoration(
          labelText: AppStrings.fieldStreamTypeLabel,
        ),
        items: CameraStreamType.values
            .map(
              (type) => DropdownMenuItem(
                value: type,
                child: Text(type.displayLabel),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) {
            setState(() => _streamType = value);
          }
        },
      ),
    ];
  }
}

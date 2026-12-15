import 'package:flutter/material.dart';

import '../../ai/ai_models.dart';
import '../../ai/ai_settings_store.dart';
import '../../ai/known_face_store.dart';
import '../../api/api_client.dart';
import '../../api/camera_api_handler.dart';
import '../../api/camera_local_store.dart';
import '../../api/error/api_exception.dart';
import '../../api/model/camera_model.dart';
import '../../auth/auth_store.dart';
import '../../rtsp/lan_camera_scanner.dart';
import '../../updater/app_update_service.dart';
import '../resources/app_resources.dart';
import '../views/ai_settings_dialog_view.dart';
import '../views/camera_form_dialog_view.dart';
import '../views/detection_events_page.dart';
import '../views/home_view.dart';
import '../views/identity_hub_page.dart';
import '../views/lan_scanner_dialog_view.dart';
import '../views/server_settings_dialog_view.dart';
import '../views/update_dialog_view.dart';
import 'camera_grid_tile_logic.dart';
import 'camera_live_logic.dart';

class CameraHomePage extends StatefulWidget {
  const CameraHomePage({
    super.key,
    this.apiHandler,
    this.autoLoad = true,
    this.session,
    this.onLogout,
  });

  final CameraApiHandler? apiHandler;
  final bool autoLoad;
  final AuthSession? session;
  final VoidCallback? onLogout;

  @override
  State<CameraHomePage> createState() => _CameraHomePageState();
}

class _CameraHomePageState extends State<CameraHomePage> {
  final CameraLocalStore _localStore = CameraLocalStore.instance;
  final TextEditingController _searchController = TextEditingController();

  CameraApiHandler? _apiHandler;
  ServerSettings _serverSettings = const ServerSettings();
  AiSettings _aiSettings = const AiSettings();

  List<CameraModel> _localCameras = const [];
  List<CameraModel> _serverCameras = const [];
  bool _isLoading = false;
  bool _isGridView = false;
  String _selectedFilter = 'ALL';
  String _searchQuery = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _apiHandler = widget.apiHandler;
    if (widget.autoLoad) {
      _bootstrap();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (widget.apiHandler == null) {
      _apiHandler?.dispose();
    }
    super.dispose();
  }

  CameraApiHandler _ensureApiHandler() {
    if (widget.apiHandler != null) return widget.apiHandler!;
    _apiHandler?.dispose();
    _apiHandler = CameraApiHandler(
      client: ApiClient(
        baseUrl: _serverSettings.baseUrl,
        accessToken: _serverSettings.accessToken,
      ),
    );
    return _apiHandler!;
  }

  Future<void> _bootstrap() async {
    setState(() => _isLoading = true);

    final settings = await _localStore.loadServerSettings();
    final localCams = await _localStore.loadLocalCameras();
    final aiSettings = await AiSettingsStore.instance.load();

    if (!mounted) return;
    setState(() {
      _serverSettings = settings;
      _localCameras = localCams;
      _aiSettings = aiSettings;
      _isLoading = false;
    });

    if (settings.hasServerAuth) {
      await _syncFromServer(showToast: false);
    }

    // Tu dong kiem tra phien ban moi tu GitHub Releases o che do nen
    _checkForAppUpdate(silent: true);
  }

  Future<void> _checkForAppUpdate({required bool silent}) async {
    try {
      final info = await AppUpdateService.instance.checkForUpdate();
      if (!mounted) return;
      if (info.hasUpdate) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => UpdateDialogView(info: info),
        );
      } else if (!silent) {
        _showSnack(info.message);
      }
    } catch (e) {
      if (!silent && mounted) {
        _showSnack('Không thể kiểm tra cập nhật: $e');
      }
    }
  }

  Future<void> _syncFromServer({bool showToast = true}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final handler = _ensureApiHandler();
      final remote = await handler.fetchCameras(
        hotelId: _serverSettings.hotelId,
      );
      if (!mounted) return;
      setState(() {
        _serverCameras = remote;
        _isLoading = false;
      });
      if (showToast) {
        _showSnack(
          '${AppStrings.serverSyncSuccessPrefix}${remote.length}${AppStrings.serverSyncSuccessSuffix}',
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể đồng bộ danh sách camera từ VietSage.';
        _isLoading = false;
      });
    }
  }

  List<CameraModel> get _allCameras => [
        ..._serverCameras,
        ..._localCameras,
      ];

  List<CameraModel> get _filteredCameras {
    final query = _searchQuery.trim().toLowerCase();
    return _allCameras.where((cam) {
      if (_selectedFilter == 'ONLINE' && !cam.isOnline) return false;
      if (_selectedFilter == 'OFFLINE' && cam.isOnline) return false;
      if (query.isEmpty) return true;
      return cam.name.toLowerCase().contains(query) ||
          cam.location.toLowerCase().contains(query) ||
          cam.streamUrl.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openAddOrEditCamera({
    CameraModel? existing,
    DiscoveredCamera? discovered,
  }) async {
    final result = await showDialog<CameraModel>(
      context: context,
      builder: (_) => CameraFormDialogView(
        initialCamera: existing,
        discoveredCamera: discovered,
      ),
    );
    if (result == null) return;

    final updated = List<CameraModel>.from(_localCameras);
    final idx = updated.indexWhere((c) => c.id == result.id);
    if (idx >= 0) {
      updated[idx] = result;
    } else {
      updated.insert(0, result);
    }

    await _localStore.saveLocalCameras(updated);
    if (!mounted) return;
    setState(() {
      _localCameras = updated;
      _errorMessage = null;
    });
  }

  Future<void> _openLanScanner() async {
    final selected = await showDialog<DiscoveredCamera>(
      context: context,
      builder: (_) => const LanScannerDialogView(),
    );
    if (selected == null || !mounted) return;
    await _openAddOrEditCamera(discovered: selected);
  }

  Future<void> _openAiSettings() async {
    final knownFaces = await KnownFaceStore.instance.loadAll();
    if (!mounted) return;

    final updated = await showDialog<AiSettings>(
      context: context,
      builder: (_) => AiSettingsDialogView(
        initialSettings: _aiSettings,
        knownFaces: knownFaces,
        onDeleteKnownFace: KnownFaceStore.instance.deleteKnownFace,
      ),
    );
    if (updated == null) return;

    await AiSettingsStore.instance.save(updated);
    if (!mounted) return;
    setState(() => _aiSettings = updated);
    _showSnack('Đã lưu cấu hình AI (${updated.mode.displayLabel}).');
  }

  void _openEventHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DetectionEventsPage(),
      ),
    );
  }

  void _openIdentityHub() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const IdentityHubPage(),
      ),
    );
  }

  Future<void> _deleteLocalCamera(CameraModel camera) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa camera?'),
        content: Text('Bạn có chắc muốn xóa "${camera.name}" khỏi danh sách?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.actionCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.actionDelete),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final updated = _localCameras.where((c) => c.id != camera.id).toList();
    await _localStore.saveLocalCameras(updated);
    if (!mounted) return;
    setState(() => _localCameras = updated);
  }

  Future<void> _loadDemoCameras() async {
    final demos = CameraLocalStore.buildDemoCameras();
    final updated = List<CameraModel>.from(_localCameras);
    for (final demo in demos) {
      if (!updated.any((c) => c.id == demo.id)) {
        updated.add(demo);
      }
    }
    await _localStore.saveLocalCameras(updated);
    if (!mounted) return;
    setState(() {
      _localCameras = updated;
      _errorMessage = null;
    });
  }

  Future<void> _openServerSettings() async {
    final updated = await showDialog<ServerSettings>(
      context: context,
      builder: (_) => ServerSettingsDialogView(
        initialSettings: _serverSettings,
      ),
    );
    if (updated == null) return;

    await _localStore.saveServerSettings(updated);
    if (!mounted) return;
    setState(() => _serverSettings = updated);
    _showSnack(AppStrings.serverSavedNotice);

    if (updated.hasServerAuth) {
      await _syncFromServer();
    }
  }

  void _openCameraLive(CameraModel camera) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CameraLivePage(
          camera: camera,
          apiHandler: _ensureApiHandler(),
        ),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final all = _allCameras;
    final onlineCount = all.where((c) => c.isOnline).length;

    return HomeView(
      cameras: _filteredCameras,
      totalCount: all.length,
      onlineCount: onlineCount,
      isLoading: _isLoading,
      isGridView: _isGridView,
      selectedFilter: _selectedFilter,
      searchController: _searchController,
      errorMessage: _errorMessage,
      accountEmail: widget.session?.email,
      onLogout: widget.onLogout,
      onSearchChanged: (value) => setState(() => _searchQuery = value),
      onFilterChanged: (value) => setState(() => _selectedFilter = value),
      onToggleViewMode: () => setState(() => _isGridView = !_isGridView),
      onRefresh: () => _syncFromServer(showToast: true),
      onOpenLanScanner: _openLanScanner,
      onOpenIdentityHub: _openIdentityHub,
      onOpenAiSettings: _openAiSettings,
      onOpenEventHistory: _openEventHistory,
      onOpenServerSettings: _openServerSettings,
      onCheckUpdate: () => _checkForAppUpdate(silent: false),
      onAddCamera: () => _openAddOrEditCamera(),
      onLoadDemoCameras: _loadDemoCameras,
      onCameraTap: _openCameraLive,
      onCameraEdit: (cam) => _openAddOrEditCamera(existing: cam),
      onCameraDelete: _deleteLocalCamera,
      gridTileBuilder: (camera) => CameraGridTileLogic(
        key: ValueKey('grid_${camera.id}'),
        camera: camera,
        onTap: () => _openCameraLive(camera),
      ),
    );
  }
}

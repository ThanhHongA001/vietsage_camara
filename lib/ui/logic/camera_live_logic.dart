import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../ai/ai_models.dart';
import '../../ai/ai_settings_store.dart';
import '../../ai/camera_ai_scanner.dart';
import '../../ai/detection_event_store.dart';
import '../../ai/known_face_store.dart';
import '../../api/camera_api_handler.dart';
import '../../api/camera_recording_store.dart';
import '../../api/error/api_exception.dart';
import '../../api/model/camera_model.dart';
import '../../identity/document_parser.dart';
import '../../identity/identity_models.dart';
import '../../identity/identity_store.dart';
import '../../identity/identity_verifier.dart';
import '../../rtsp/onvif_ptz_service.dart';
import '../resources/app_resources.dart';
import '../views/ai_settings_dialog_view.dart';
import '../views/camera_live_view.dart';
import '../views/detection_events_page.dart';
import '../views/identity_hub_page.dart';
import '../views/playback_timeline_view.dart';

enum LiveBottomPanel { none, ptz, ai }

class CameraLivePage extends StatefulWidget {
  const CameraLivePage({
    super.key,
    required this.camera,
    this.apiHandler,
  });

  final CameraModel camera;
  final CameraApiHandler? apiHandler;

  @override
  State<CameraLivePage> createState() => _CameraLivePageState();
}

class _CameraLivePageState extends State<CameraLivePage> {
  static const List<int> _zoomStepsMinutes = [15, 30, 60, 180, 720, 1440];

  late final CameraApiHandler _apiHandler;
  late final bool _ownsApiHandler;
  final CameraAiScanner _aiScanner = CameraAiScanner();
  final OnvifPtzService _ptzService = OnvifPtzService();

  Player? _player;
  VideoController? _videoController;
  WebViewController? _webViewController;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<int?>? _widthSub;
  StreamSubscription<int?>? _heightSub;

  bool _isConnecting = false;
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isFullscreen = false;
  bool _useSubStream = false;

  String? _resolvedStreamUrl;
  CameraStreamType? _resolvedStreamType;
  Map<String, String> _resolvedHeaders = const <String, String>{};
  int? _videoWidth;
  int? _videoHeight;
  String? _errorMessage;

  // Timeline & Playback state
  DateTime _selectedDate = _dateOnly(DateTime.now());
  DateTime _timelineTime = DateTime.now();
  bool _isLiveMode = true;
  bool _isScrubbing = false;
  int _zoomIndex = 2; // 60 phut / man hinh (giong 17:58 - 18:50 trong anh mau)
  TimelineFilter _timelineFilter = TimelineFilter.all;
  List<CameraRecordingSegment> _timelineSegments = const [];
  CameraRecordingSegment? _activePlaybackSegment;
  Timer? _clockTimer;

  // Recording state (Nut Ghi)
  bool _isRecording = false;
  DateTime? _recordStartTime;
  String? _currentRecordPath;
  int _recordingSeconds = 0;

  // Panel duoi & PTZ state
  LiveBottomPanel _activePanel = LiveBottomPanel.none;
  double _ptzSpeed = 0.5;
  String? _ptzStatus;

  // AI Scan & Identity Verification state
  AiSettings _aiSettings = const AiSettings();
  List<KnownFaceModel> _knownFaces = const [];
  List<IdentityProfileModel> _identityProfiles = const [];
  bool _isAutoScanning = false;
  bool _isScanningFrame = false;
  FrameDetectionResult? _latestDetection;
  IdentityVerificationReport? _latestIdentityReport;
  Uint8List? _latestLiveFaceCrop;
  String? _accessControlAlert;
  Timer? _autoScanTimer;
  DateTime? _lastEventSavedAt;
  final Map<String, DateTime> _lastAccessLogAt = {};

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _ownsApiHandler = widget.apiHandler == null;
    _apiHandler = widget.apiHandler ?? CameraApiHandler();
    _loadAiState();
    _loadTimelineForDate(_selectedDate);
    _startClockTicker();
    _connectStream();
  }

  void _startClockTicker() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      var changed = false;

      if (_isLiveMode && !_isScrubbing) {
        final today = _dateOnly(now);
        if (_selectedDate == today) {
          _timelineTime = now;
          changed = true;
        }
      } else if (!_isLiveMode && _isPlaying && !_isScrubbing) {
        _timelineTime = _timelineTime.add(const Duration(seconds: 1));
        changed = true;
      }

      if (_isRecording && _recordStartTime != null) {
        _recordingSeconds = now.difference(_recordStartTime!).inSeconds;
        changed = true;
      }

      if (changed) {
        setState(() {});
      }
    });
  }

  Future<void> _loadAiState() async {
    final settings = await AiSettingsStore.instance.load();
    final faces = await KnownFaceStore.instance.loadAll();
    final profiles = await IdentityStore.instance.loadProfiles();
    if (!mounted) return;
    setState(() {
      _aiSettings = settings;
      _knownFaces = faces;
      _identityProfiles = profiles;
    });
  }

  Future<void> _loadTimelineForDate(DateTime date) async {
    final recordings = await CameraRecordingStore.instance.loadSegments(
      cameraId: widget.camera.id,
      date: date,
    );
    final aiEvents = await DetectionEventStore.instance
        .loadEvents(cameraId: widget.camera.id);

    final eventSegments = aiEvents
        .where(
          (e) =>
              e.timestamp.year == date.year &&
              e.timestamp.month == date.month &&
              e.timestamp.day == date.day,
        )
        .map(
          (e) => CameraRecordingSegment(
            id: 'ai_${e.id}',
            cameraId: widget.camera.id,
            startTime: e.timestamp,
            endTime: e.timestamp.add(const Duration(seconds: 25)),
            type: RecordingSegmentType.aiEvent,
            label: e.summary,
          ),
        )
        .toList();

    final merged = [...recordings, ...eventSegments]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (!mounted) return;
    setState(() {
      _timelineSegments = merged;
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _stopAutoScan();
    if (_isRecording) {
      _stopRecording(silent: true);
    }
    _restoreOrientation();
    _disposePlayer();
    _aiScanner.dispose();
    _ptzService.dispose();
    if (_ownsApiHandler) {
      _apiHandler.dispose();
    }
    super.dispose();
  }

  void _disposePlayer() {
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _errorSub?.cancel();
    _widthSub?.cancel();
    _heightSub?.cancel();
    _playingSub = null;
    _bufferingSub = null;
    _errorSub = null;
    _widthSub = null;
    _heightSub = null;
    _player?.dispose();
    _player = null;
    _videoController = null;
    _webViewController = null;
  }

  Future<void> _restoreOrientation() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _connectStream() async {
    if (!widget.camera.isOnline) return;

    if (_isRecording) {
      await _stopRecording(silent: true);
    }
    _stopAutoScan();
    _disposePlayer();
    _aiScanner.resetMotionBaseline();

    final now = DateTime.now();
    setState(() {
      _isLiveMode = true;
      _activePlaybackSegment = null;
      _selectedDate = _dateOnly(now);
      _timelineTime = now;
      _isConnecting = true;
      _isPlaying = false;
      _errorMessage = null;
      _videoWidth = null;
      _videoHeight = null;
      _latestDetection = null;
      _accessControlAlert = null;
    });

    try {
      var targetUrl = _useSubStream && widget.camera.hasSubStream
          ? widget.camera.subStreamUrl
          : widget.camera.streamUrl;
      var streamType = widget.camera.streamType;
      var headers = Map<String, String>.from(widget.camera.httpHeaders);

      if (targetUrl.trim().isEmpty) {
        final payload = await _apiHandler.fetchLiveStream(widget.camera.id);
        targetUrl = _useSubStream && payload.subStreamUrl.isNotEmpty
            ? payload.subStreamUrl
            : payload.streamUrl;
        if (payload.streamType != null) {
          streamType = payload.streamType!;
        }
        headers.addAll(payload.httpHeaders);
      }

      if (targetUrl.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _isConnecting = false;
          _errorMessage = AppStrings.streamEmptyUrlMessage;
        });
        return;
      }

      _resolvedStreamUrl = targetUrl.trim();
      _resolvedStreamType = streamType;
      _resolvedHeaders = headers;

      if (streamType.usesNativePlayer) {
        await _startNativePlayer(_resolvedStreamUrl!, _resolvedHeaders);
      } else {
        _startWebViewPlayer(_resolvedStreamUrl!, _resolvedHeaders);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isConnecting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể khởi tạo luồng phát camera: $e';
        _isConnecting = false;
      });
    }
  }

  Future<void> _startNativePlayer(
    String source,
    Map<String, String> headers, {
    Duration? startOffset,
  }) async {
    final player = Player(
      configuration: const PlayerConfiguration(
        logLevel: MPVLogLevel.error,
      ),
    );

    if (player.platform is NativePlayer) {
      final native = player.platform as NativePlayer;
      await native.setProperty('rtsp-transport', 'tcp');
      await native.setProperty('network-timeout', '15');
    }

    final controller = VideoController(player);
    _player = player;
    _videoController = controller;

    await player.setVolume(_isMuted ? 0 : 100);

    _playingSub = player.stream.playing.listen((playing) {
      if (!mounted) return;
      setState(() {
        _isPlaying = playing;
        if (playing) {
          _isConnecting = false;
        }
      });
    });

    _bufferingSub = player.stream.buffering.listen((buffering) {
      if (!mounted) return;
      setState(() {
        _isConnecting = buffering;
      });
    });

    _errorSub = player.stream.error.listen((error) {
      if (!mounted || error.trim().isEmpty) return;
      setState(() {
        _errorMessage = error;
        _isConnecting = false;
        _isPlaying = false;
      });
    });

    _widthSub = player.stream.width.listen((w) {
      if (!mounted) return;
      setState(() => _videoWidth = w);
    });

    _heightSub = player.stream.height.listen((h) {
      if (!mounted) return;
      setState(() => _videoHeight = h);
    });

    await player.open(
      Media(
        source,
        httpHeaders: headers,
        start: startOffset,
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  void _startWebViewPlayer(String url, Map<String, String> headers) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.playerBg)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _isConnecting = false;
              _isPlaying = true;
            });
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            setState(() {
              _isConnecting = false;
              _isPlaying = false;
              _errorMessage = error.description;
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(url), headers: headers);

    setState(() {
      _webViewController = controller;
    });
  }

  // ===== TIMELINE & PLAYBACK =====

  Future<void> _onSelectDate(DateTime date) async {
    final today = _dateOnly(DateTime.now());
    final isToday = date == today;

    setState(() {
      _selectedDate = date;
      _timelineTime = isToday
          ? DateTime.now()
          : DateTime(date.year, date.month, date.day, 12, 0);
    });

    await _loadTimelineForDate(date);

    if (isToday && !_isLiveMode) {
      await _connectStream();
    } else if (!isToday) {
      final firstPlayable =
          _timelineSegments.where((s) => s.isPlayable).firstOrNull;
      if (firstPlayable != null) {
        await _playSegmentAt(firstPlayable, firstPlayable.startTime);
      }
    }
  }

  void _onScrubTime(DateTime target) {
    setState(() {
      _isScrubbing = true;
      _timelineTime = target;
    });
  }

  Future<void> _onSeekCommitted(DateTime target) async {
    setState(() => _isScrubbing = false);

    final now = DateTime.now();
    if (_dateOnly(target) == _dateOnly(now) &&
        now.difference(target).inSeconds.abs() <= 10) {
      if (!_isLiveMode) {
        await _connectStream();
      }
      return;
    }

    // Tim ban ghi chua moc thoi gian vua keo toi
    CameraRecordingSegment? hit;
    for (final seg in _timelineSegments) {
      if (seg.isPlayable && seg.containsTime(target)) {
        hit = seg;
        break;
      }
    }

    if (hit != null) {
      await _playSegmentAt(hit, target);
    } else {
      _showSnack(
        'Chưa có video ghi lại tại ${_fmtTime(target)}. Bấm "Ghi" khi xem trực tiếp để lưu đoạn video xem lại.',
      );
    }
  }

  Future<void> _playSegmentAt(
    CameraRecordingSegment segment,
    DateTime seekTo,
  ) async {
    if (!segment.isPlayable) return;
    if (_isRecording) {
      await _stopRecording(silent: true);
    }
    _stopAutoScan();
    _disposePlayer();

    final offset = seekTo.difference(segment.startTime);
    setState(() {
      _isLiveMode = false;
      _activePlaybackSegment = segment;
      _timelineTime = seekTo;
      _isConnecting = true;
      _errorMessage = null;
    });

    await _startNativePlayer(
      segment.playbackSource,
      const <String, String>{},
      startOffset: offset.isNegative ? Duration.zero : offset,
    );
  }

  void _zoomInTimeline() {
    if (_zoomIndex > 0) {
      setState(() => _zoomIndex--);
    }
  }

  void _zoomOutTimeline() {
    if (_zoomIndex < _zoomStepsMinutes.length - 1) {
      setState(() => _zoomIndex++);
    }
  }

  // ===== GHI HINH (RECORD) =====

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    if (_player == null || _player!.platform is! NativePlayer) {
      _showSnack('Ghi hình trực tiếp chỉ hỗ trợ luồng Native (RTSP / HLS).');
      return;
    }
    if (!_isLiveMode) {
      _showSnack('Hãy chuyển về chế độ Trực tiếp (LIVE) để ghi hình.');
      return;
    }

    try {
      final path =
          await CameraRecordingStore.instance.allocateRecordingPath(widget.camera.id);
      final native = _player!.platform as NativePlayer;
      await native.setProperty('stream-record', path);

      setState(() {
        _isRecording = true;
        _recordStartTime = DateTime.now();
        _currentRecordPath = path;
        _recordingSeconds = 0;
      });
      _showSnack('Bắt đầu ghi hình luồng camera...');
    } catch (e) {
      _showSnack('Không thể bắt đầu ghi hình: $e');
    }
  }

  Future<void> _stopRecording({bool silent = false}) async {
    final start = _recordStartTime;
    final path = _currentRecordPath;

    try {
      if (_player?.platform is NativePlayer) {
        final native = _player!.platform as NativePlayer;
        await native.setProperty('stream-record', '');
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordStartTime = null;
        _currentRecordPath = null;
        _recordingSeconds = 0;
      });
    }

    if (start != null && path != null && path.isNotEmpty) {
      final end = DateTime.now();
      final exists = File(path).existsSync() && File(path).lengthSync() > 0;
      if (exists || end.difference(start).inSeconds >= 1) {
        await CameraRecordingStore.instance.addSegment(
          CameraRecordingSegment(
            id: 'rec_${start.millisecondsSinceEpoch}',
            cameraId: widget.camera.id,
            startTime: start,
            endTime: end.isAfter(start)
                ? end
                : start.add(const Duration(seconds: 2)),
            type: RecordingSegmentType.manualRecord,
            filePath: path,
            label: 'Bản ghi ${_fmtTime(start)} - ${_fmtTime(end)}',
          ),
        );
        await _loadTimelineForDate(_selectedDate);
        if (!silent) {
          _showSnack('Đã lưu bản ghi lên thanh Timeline phát lại!');
        }
      }
    }
  }

  // ===== PTZ =====

  Future<void> _sendPtzCommand(PtzDirection dir) async {
    final targetUrl = _resolvedStreamUrl ?? widget.camera.streamUrl;
    final res = await _ptzService.sendCommand(
      rtspUrl: targetUrl,
      direction: dir,
      speed: _ptzSpeed,
    );
    if (!mounted) return;
    setState(() => _ptzStatus = res.message);
  }

  // ===== DO PHAN GIAI (RESOLUTION SHEET) =====

  void _openResolutionSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171B24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chọn độ phân giải luồng phát',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_resolutionLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Độ phân giải đang phát: $_resolutionLabel (${widget.camera.streamType.displayLabel})',
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  tileColor: !_useSubStream
                      ? const Color(0xFF2563EB).withValues(alpha: 0.2)
                      : const Color(0xFF212633),
                  leading: const Icon(Icons.hd_rounded, color: Color(0xFF60A5FA)),
                  title: const Text(
                    'HD • Luồng chính (Sắc nét)',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Ưu tiên cho xem chi tiết, nhận diện khuôn mặt & biển số',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: !_useSubStream
                      ? const Icon(Icons.check_circle, color: Color(0xFF60A5FA))
                      : null,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (_useSubStream) {
                      setState(() => _useSubStream = false);
                      _connectStream();
                    }
                  },
                ),
                const SizedBox(height: 8),
                ListTile(
                  enabled: widget.camera.hasSubStream,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  tileColor: _useSubStream
                      ? const Color(0xFF2563EB).withValues(alpha: 0.2)
                      : const Color(0xFF212633),
                  leading: Icon(
                    Icons.sd_rounded,
                    color: widget.camera.hasSubStream
                        ? const Color(0xFF60A5FA)
                        : Colors.white30,
                  ),
                  title: Text(
                    'SD • Luồng phụ (Mượt & tiết kiệm mạng)',
                    style: TextStyle(
                      color: widget.camera.hasSubStream
                          ? Colors.white
                          : Colors.white38,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    widget.camera.hasSubStream
                        ? 'Phù hợp khi xem qua 4G hoặc mạng yếu'
                        : 'Camera này chưa cấu hình link luồng phụ SD',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  trailing: _useSubStream
                      ? const Icon(Icons.check_circle, color: Color(0xFF60A5FA))
                      : null,
                  onTap: widget.camera.hasSubStream
                      ? () {
                          Navigator.of(ctx).pop();
                          if (!_useSubStream) {
                            setState(() => _useSubStream = true);
                            _connectStream();
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ===== AI & IDENTITY SCANNER =====

  void _toggleAutoScan() {
    if (_player == null) {
      _showSnack('Quét AI trực tiếp hỗ trợ trình phát Native (RTSP / HLS).');
      return;
    }

    if (_isAutoScanning) {
      _stopAutoScan();
      setState(() {});
    } else {
      _startAutoScan();
    }
  }

  void _startAutoScan() {
    _autoScanTimer?.cancel();
    setState(() => _isAutoScanning = true);
    _scanSingleFrame(forceCloud: false);
    _autoScanTimer = Timer.periodic(
      Duration(seconds: _aiSettings.scanIntervalSeconds),
      (_) => _scanSingleFrame(forceCloud: false),
    );
  }

  void _stopAutoScan() {
    _autoScanTimer?.cancel();
    _autoScanTimer = null;
    _isAutoScanning = false;
  }

  bool _canLogKey(String key, {int cooldownSeconds = 15}) {
    final prev = _lastAccessLogAt[key];
    final now = DateTime.now();
    if (prev != null && now.difference(prev).inSeconds < cooldownSeconds) {
      return false;
    }
    _lastAccessLogAt[key] = now;
    return true;
  }

  Future<void> _scanSingleFrame({required bool forceCloud}) async {
    if (_player == null) {
      _showSnack('Chưa sẵn sàng khung hình video (chỉ hỗ trợ RTSP / HLS).');
      return;
    }
    if (_isScanningFrame || !mounted) return;

    setState(() => _isScanningFrame = true);

    try {
      final bytes = await _player!.screenshot(format: 'image/jpeg');
      if (bytes == null || bytes.isEmpty) {
        if (forceCloud) {
          _showSnack('Không lấy được khung hình hiện tại từ camera.');
        }
        return;
      }

      var result = await _aiScanner.analyzeFrame(
        frameBytes: bytes,
        settings: _aiSettings,
        cameraName: widget.camera.name,
        knownFaces: _knownFaces,
        forceCloud: forceCloud,
      );

      Uint8List? liveFaceCrop;
      String? accessAlert;
      if (result.faces.isNotEmpty) {
        liveFaceCrop = result.faces
            .map((f) => f.cropBytes)
            .whereType<Uint8List>()
            .firstOrNull;

        final enrichedFaces = <DetectedFaceSummary>[];
        final enrichedBoxes = List<DetectionBox>.from(result.boxes);
        var unregisteredCount = 0;

        for (final face in result.faces) {
          var updatedFace = face;
          if (!face.isKnown &&
              face.cropBytes != null &&
              _identityProfiles.isNotEmpty) {
            final profileMatch = IdentityVerifier.matchLiveFaceToProfiles(
              liveFaceCropBytes: face.cropBytes!,
              profiles: _identityProfiles,
            );
            if (profileMatch != null) {
              final p = profileMatch.profile;
              final tag = p.status == IdentityProfileStatus.blacklisted
                  ? 'CẢNH BÁO: ${p.fullName}'
                  : '${p.fullName} (${p.status.displayLabel})';
              updatedFace = DetectedFaceSummary(
                normalizedRect: face.normalizedRect,
                cropBytes: face.cropBytes,
                matchedName: tag,
                matchScore: profileMatch.score,
                smilingProbability: face.smilingProbability,
                trackingId: face.trackingId,
              );

              final boxIdx = enrichedBoxes.indexWhere(
                (b) => b.normalizedRect == face.normalizedRect,
              );
              if (boxIdx >= 0) {
                enrichedBoxes[boxIdx] = DetectionBox(
                  normalizedRect: face.normalizedRect,
                  label: tag,
                  confidence: profileMatch.score,
                  kind: p.status == IdentityProfileStatus.blacklisted
                      ? OverlayBoxKind.unknownFace
                      : OverlayBoxKind.knownFace,
                );
              }

              if (p.status == IdentityProfileStatus.blacklisted) {
                accessAlert =
                    'CẢNH BÁO DANH SÁCH ĐEN: Phát hiện "${p.fullName}" (${p.documentNumber}) trước camera!';
              }

              if (_canLogKey('face_${p.id}')) {
                await IdentityStore.instance.recordAccessLog(
                  AccessLogEntry(
                    id: 'log_${DateTime.now().millisecondsSinceEpoch}',
                    timestamp: DateTime.now(),
                    action: 'Nhận diện khuôn mặt',
                    level: p.status == IdentityProfileStatus.blacklisted
                        ? VerificationLevel.blocked
                        : VerificationLevel.passed,
                    summary:
                        'Khớp hồ sơ ${p.documentType.displayLabel} ${p.documentNumber} (${(profileMatch.score * 100).round()}%)',
                    cameraId: widget.camera.id,
                    cameraName: widget.camera.name,
                    profileId: p.id,
                    documentNumber: p.documentNumber,
                    fullName: p.fullName,
                    faceScore: profileMatch.score,
                  ),
                );
              }
            } else {
              unregisteredCount++;
            }
          } else if (!face.isKnown) {
            unregisteredCount++;
          }
          enrichedFaces.add(updatedFace);
        }

        if (accessAlert == null && unregisteredCount > 0) {
          final checkedInCount = _identityProfiles
              .where((p) => p.status == IdentityProfileStatus.checkedIn)
              .length;
          if (checkedInCount > 0 && result.faces.length > checkedInCount) {
            accessAlert =
                'Phát hiện ${result.faces.length} người trước camera (vượt quá $checkedInCount hồ sơ đang lưu trú).';
          } else {
            accessAlert =
                'Phát hiện $unregisteredCount khuôn mặt chưa khớp hồ sơ CCCD / người quen.';
          }
        }

        result = FrameDetectionResult(
          timestamp: result.timestamp,
          frameWidth: result.frameWidth,
          frameHeight: result.frameHeight,
          elapsedMs: result.elapsedMs,
          motionScore: result.motionScore,
          motionTriggered: result.motionTriggered,
          boxes: enrichedBoxes,
          labels: result.labels,
          faces: enrichedFaces,
          recognizedTexts: result.recognizedTexts,
          licensePlates: result.licensePlates,
          barcodes: result.barcodes,
          cloudAnalysis: result.cloudAnalysis,
          cloudError: result.cloudError,
          usedCloud: result.usedCloud,
        );
      }

      IdentityVerificationReport? newReport;
      final parsedDoc = IdentityDocumentParser.parseFromCameraScan(
        barcodes: result.barcodes,
        ocrTexts: result.recognizedTexts,
      );
      if (parsedDoc != null) {
        newReport = IdentityVerifier.verify(
          document: parsedDoc,
          existingProfiles: _identityProfiles,
          liveFaceCropBytes: liveFaceCrop,
        );
        if (_canLogKey('doc_${parsedDoc.documentNumber}')) {
          await IdentityStore.instance.recordAccessLog(
            AccessLogEntry(
              id: 'log_${DateTime.now().millisecondsSinceEpoch}',
              timestamp: DateTime.now(),
              action: 'Quét ${parsedDoc.documentType.displayLabel}',
              level: newReport.overallLevel,
              summary:
                  '${parsedDoc.documentNumber} • ${newReport.overallLevel.displayLabel}',
              cameraId: widget.camera.id,
              cameraName: widget.camera.name,
              profileId: newReport.matchedProfile?.id ?? '',
              documentNumber: parsedDoc.documentNumber,
              fullName: parsedDoc.fullName,
              faceScore: newReport.faceMatchScore,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _latestDetection = result;
        _accessControlAlert = accessAlert;
        if (liveFaceCrop != null) _latestLiveFaceCrop = liveFaceCrop;
        if (newReport != null) {
          _latestIdentityReport = newReport;
          _activePanel = LiveBottomPanel.ai;
        }
      });

      final canSaveEvent = _aiSettings.saveEventsAutomatically &&
          (result.hasNotableEvent || newReport != null) &&
          (_lastEventSavedAt == null ||
              DateTime.now().difference(_lastEventSavedAt!).inSeconds >= 8 ||
              forceCloud);

      if (canSaveEvent) {
        _lastEventSavedAt = DateTime.now();
        await DetectionEventStore.instance.recordEvent(
          cameraId: widget.camera.id,
          cameraName: widget.camera.name,
          result: result,
          frameBytes: bytes,
        );
        await _loadTimelineForDate(_selectedDate);
      }
    } catch (e) {
      if (forceCloud) {
        _showSnack('Lỗi quét AI: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isScanningFrame = false);
      }
    }
  }

  Future<void> _saveScannedIdentity({
    required IdentityProfileStatus targetStatus,
  }) async {
    final report = _latestIdentityReport;
    if (report == null) return;
    final doc = report.document;

    final roomController = TextEditingController(
      text: report.matchedProfile?.roomOrGroup ?? '',
    );
    final noteController = TextEditingController(
      text: report.matchedProfile?.note ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${targetStatus.displayLabel} • ${doc.fullName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_latestLiveFaceCrop != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _latestLiveFaceCrop!,
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: roomController,
              decoration: const InputDecoration(
                labelText: 'Phòng / Nhóm (tùy chọn)',
                hintText: 'VD: Phòng 201 / Khách vãng lai',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(labelText: 'Ghi chú'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.actionCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.actionSave),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final saved = await IdentityStore.instance.upsertFromDocument(
      document: doc,
      status: targetStatus,
      roomOrGroup: roomController.text.trim(),
      note: noteController.text.trim(),
      faceCropBytes: _latestLiveFaceCrop,
    );
    final refreshed = await IdentityStore.instance.loadProfiles();
    if (!mounted) return;
    setState(() {
      _identityProfiles = refreshed;
      _latestIdentityReport = IdentityVerifier.verify(
        document: doc,
        existingProfiles: refreshed,
        liveFaceCropBytes: _latestLiveFaceCrop,
      );
    });
    _showSnack('Đã lưu "${saved.fullName}" (${saved.status.displayLabel}).');
  }

  Future<void> _openIdentityHub() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const IdentityHubPage()),
    );
    final refreshed = await IdentityStore.instance.loadProfiles();
    if (!mounted) return;
    setState(() => _identityProfiles = refreshed);
  }

  Future<void> _changeAiMode(AiProcessingMode mode) async {
    final updated = _aiSettings.copyWith(mode: mode);
    await AiSettingsStore.instance.save(updated);
    if (!mounted) return;
    setState(() => _aiSettings = updated);
  }

  Future<void> _toggleCapability(DetectionCapability cap) async {
    final next = Set<DetectionCapability>.from(_aiSettings.capabilities);
    if (next.contains(cap)) {
      if (next.length == 1) return;
      next.remove(cap);
    } else {
      next.add(cap);
    }
    final updated = _aiSettings.copyWith(capabilities: next);
    await AiSettingsStore.instance.save(updated);
    if (!mounted) return;
    setState(() => _aiSettings = updated);
  }

  Future<void> _openAiSettings() async {
    final faces = await KnownFaceStore.instance.loadAll();
    if (!mounted) return;
    final updated = await showDialog<AiSettings>(
      context: context,
      builder: (_) => AiSettingsDialogView(
        initialSettings: _aiSettings,
        knownFaces: faces,
        onDeleteKnownFace: KnownFaceStore.instance.deleteKnownFace,
      ),
    );
    final refreshedFaces = await KnownFaceStore.instance.loadAll();
    if (!mounted) return;
    setState(() => _knownFaces = refreshedFaces);

    if (updated == null) return;
    await AiSettingsStore.instance.save(updated);
    if (!mounted) return;
    final wasAuto = _isAutoScanning;
    setState(() => _aiSettings = updated);
    if (wasAuto) _startAutoScan();
  }

  Future<void> _saveDetectedFace(DetectedFaceSummary face) async {
    final bytes = face.cropBytes;
    if (bytes == null || bytes.isEmpty) return;

    final nameController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Lưu khuôn mặt người quen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child:
                  Image.memory(bytes, width: 92, height: 92, fit: BoxFit.cover),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Tên người quen *',
                hintText: 'VD: Chủ khách sạn, Quản lý...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.actionCancel),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isEmpty) return;
              Navigator.of(context).pop(true);
            },
            child: const Text(AppStrings.actionSave),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await KnownFaceStore.instance.addKnownFace(
      name: nameController.text.trim(),
      faceJpegBytes: bytes,
    );
    final refreshed = await KnownFaceStore.instance.loadAll();
    if (!mounted) return;
    setState(() => _knownFaces = refreshed);
    _showSnack('Đã lưu "${nameController.text.trim()}".');
  }

  void _openCameraEvents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetectionEventsPage(cameraId: widget.camera.id),
      ),
    );
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnack('Đã sao chép $label: $text');
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    if (_player != null) {
      await _player!.setVolume(nextMuted ? 0 : 100);
    }
  }

  Future<void> _toggleFullscreen() async {
    final nextFullscreen = !_isFullscreen;
    setState(() => _isFullscreen = nextFullscreen);
    if (nextFullscreen) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await _restoreOrientation();
    }
  }

  Future<void> _captureSnapshot() async {
    if (_player == null) {
      _showSnack(AppStrings.snapshotUnsupported);
      return;
    }
    try {
      final bytes = await _player!.screenshot(format: 'image/png');
      if (bytes == null || bytes.isEmpty) {
        _showSnack(AppStrings.snapshotFailed);
        return;
      }
      final savedPath =
          await _apiHandler.saveSnapshot(bytes, widget.camera.name);
      _showSnack('${AppStrings.snapshotSavedPrefix}$savedPath');
    } catch (_) {
      _showSnack(AppStrings.snapshotFailed);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _fmtTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

  String? get _resolutionLabel {
    if (_videoWidth != null &&
        _videoHeight != null &&
        _videoWidth! > 0 &&
        _videoHeight! > 0) {
      return '${_videoWidth}x$_videoHeight';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveCamera = _resolvedStreamType != null
        ? widget.camera.copyWith(streamType: _resolvedStreamType)
        : widget.camera;

    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: CameraLiveView(
        camera: effectiveCamera,
        isConnecting: _isConnecting,
        isPlaying: _isPlaying,
        isMuted: _isMuted,
        isFullscreen: _isFullscreen,
        useSubStream: _useSubStream,
        isLiveMode: _isLiveMode,
        isRecording: _isRecording,
        recordingSeconds: _recordingSeconds,
        selectedDate: _selectedDate,
        timelineTime: _timelineTime,
        timelineSegments: _timelineSegments,
        activePlaybackSegment: _activePlaybackSegment,
        zoomMinutesPerScreen: _zoomStepsMinutes[_zoomIndex],
        timelineFilter: _timelineFilter,
        activePanel: _activePanel,
        ptzSpeed: _ptzSpeed,
        ptzStatus: _ptzStatus,
        videoController: _videoController,
        webViewController: _webViewController,
        resolutionLabel: _resolutionLabel,
        errorMessage: _errorMessage,
        aiSettings: _aiSettings,
        isAutoScanning: _isAutoScanning,
        isScanningFrame: _isScanningFrame,
        latestDetection: _latestDetection,
        latestIdentityReport: _latestIdentityReport,
        hasLiveFaceAttached: _latestLiveFaceCrop != null,
        accessControlAlert: _accessControlAlert,
        knownFaceCount: _knownFaces.length,
        identityProfileCount: _identityProfiles.length,
        onToggleMute: _toggleMute,
        onToggleFullscreen: _toggleFullscreen,
        onOpenResolution: _openResolutionSheet,
        onCaptureSnapshot: _captureSnapshot,
        onToggleRecording: _toggleRecording,
        onTogglePtzPanel: () => setState(() {
          _activePanel = _activePanel == LiveBottomPanel.ptz
              ? LiveBottomPanel.none
              : LiveBottomPanel.ptz;
        }),
        onToggleAiPanel: () => setState(() {
          _activePanel = _activePanel == LiveBottomPanel.ai
              ? LiveBottomPanel.none
              : LiveBottomPanel.ai;
        }),
        onPtzMoveStart: _sendPtzCommand,
        onPtzMoveStop: () => _sendPtzCommand(PtzDirection.stop),
        onPtzHome: () => _sendPtzCommand(PtzDirection.home),
        onPtzSpeedChanged: (v) => setState(() => _ptzSpeed = v),
        onSelectDate: _onSelectDate,
        onScrubTime: _onScrubTime,
        onSeekCommitted: _onSeekCommitted,
        onZoomInTimeline: _zoomInTimeline,
        onZoomOutTimeline: _zoomOutTimeline,
        onTimelineFilterChanged: (f) => setState(() => _timelineFilter = f),
        onJumpToLive: _connectStream,
        onPlaySegment: (seg) => _playSegmentAt(seg, seg.startTime),
        onReconnect: _connectStream,
        onToggleAutoScan: _toggleAutoScan,
        onScanNow: () => _scanSingleFrame(forceCloud: true),
        onChangeAiMode: _changeAiMode,
        onToggleCapability: _toggleCapability,
        onOpenAiSettings: _openAiSettings,
        onOpenEvents: _openCameraEvents,
        onOpenIdentityHub: _openIdentityHub,
        onIdentityCheckIn: () => _saveScannedIdentity(
          targetStatus: IdentityProfileStatus.checkedIn,
        ),
        onIdentityCheckOut: () => _saveScannedIdentity(
          targetStatus: IdentityProfileStatus.checkedOut,
        ),
        onIdentityMarkVip: () => _saveScannedIdentity(
          targetStatus: IdentityProfileStatus.vip,
        ),
        onIdentityMarkBlacklist: () => _saveScannedIdentity(
          targetStatus: IdentityProfileStatus.blacklisted,
        ),
        onDismissIdentityReport: () =>
            setState(() => _latestIdentityReport = null),
        onSaveFace: _saveDetectedFace,
        onCopyValue: _copyText,
      ),
    );
  }
}

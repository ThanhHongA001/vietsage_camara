import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../ai/ai_models.dart';
import '../../api/camera_recording_store.dart';
import '../../api/model/camera_model.dart';
import '../../identity/identity_models.dart';
import '../../rtsp/onvif_ptz_service.dart';
import '../logic/camera_live_logic.dart';
import '../resources/app_resources.dart';
import 'detection_overlay_painter.dart';
import 'identity_report_card_view.dart';
import 'playback_timeline_view.dart';
import 'ptz_control_panel.dart';

/// Giao dien xem Camera Dark Mode theo dung bo cuc VietSage (giong EZVIZ/Imou):
/// Video 16:9 -> Thanh ngay & Timeline Scrubber -> Vung trong / PTZ / AI -> 4 nut duoi cung
/// (Chup man hinh • Ghi • PTZ • Do phan giai).
class CameraLiveView extends StatelessWidget {
  const CameraLiveView({
    super.key,
    required this.camera,
    required this.isConnecting,
    required this.isPlaying,
    required this.isMuted,
    required this.isFullscreen,
    required this.useSubStream,
    required this.isLiveMode,
    required this.isRecording,
    required this.recordingSeconds,
    required this.selectedDate,
    required this.timelineTime,
    required this.timelineSegments,
    required this.zoomMinutesPerScreen,
    required this.timelineFilter,
    required this.activePanel,
    required this.ptzSpeed,
    required this.aiSettings,
    required this.isAutoScanning,
    required this.isScanningFrame,
    required this.knownFaceCount,
    required this.identityProfileCount,
    required this.onToggleMute,
    required this.onToggleFullscreen,
    required this.onOpenResolution,
    required this.onCaptureSnapshot,
    required this.onToggleRecording,
    required this.onTogglePtzPanel,
    required this.onToggleAiPanel,
    required this.onPtzMoveStart,
    required this.onPtzMoveStop,
    required this.onPtzHome,
    required this.onPtzSpeedChanged,
    required this.onSelectDate,
    required this.onScrubTime,
    required this.onSeekCommitted,
    required this.onZoomInTimeline,
    required this.onZoomOutTimeline,
    required this.onTimelineFilterChanged,
    required this.onJumpToLive,
    required this.onPlaySegment,
    required this.onReconnect,
    required this.onToggleAutoScan,
    required this.onScanNow,
    required this.onChangeAiMode,
    required this.onToggleCapability,
    required this.onOpenAiSettings,
    required this.onOpenEvents,
    required this.onOpenIdentityHub,
    required this.onIdentityCheckIn,
    required this.onIdentityCheckOut,
    required this.onIdentityMarkVip,
    required this.onIdentityMarkBlacklist,
    required this.onDismissIdentityReport,
    required this.onSaveFace,
    required this.onCopyValue,
    this.activePlaybackSegment,
    this.ptzStatus,
    this.videoController,
    this.webViewController,
    this.resolutionLabel,
    this.errorMessage,
    this.latestDetection,
    this.latestIdentityReport,
    this.hasLiveFaceAttached = false,
    this.accessControlAlert,
  });

  final CameraModel camera;
  final bool isConnecting;
  final bool isPlaying;
  final bool isMuted;
  final bool isFullscreen;
  final bool useSubStream;
  final bool isLiveMode;
  final bool isRecording;
  final int recordingSeconds;

  final DateTime selectedDate;
  final DateTime timelineTime;
  final List<CameraRecordingSegment> timelineSegments;
  final CameraRecordingSegment? activePlaybackSegment;
  final int zoomMinutesPerScreen;
  final TimelineFilter timelineFilter;

  final LiveBottomPanel activePanel;
  final double ptzSpeed;
  final String? ptzStatus;

  final VideoController? videoController;
  final WebViewController? webViewController;
  final String? resolutionLabel;
  final String? errorMessage;

  final AiSettings aiSettings;
  final bool isAutoScanning;
  final bool isScanningFrame;
  final FrameDetectionResult? latestDetection;
  final IdentityVerificationReport? latestIdentityReport;
  final bool hasLiveFaceAttached;
  final String? accessControlAlert;
  final int knownFaceCount;
  final int identityProfileCount;

  final VoidCallback onToggleMute;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenResolution;
  final VoidCallback onCaptureSnapshot;
  final VoidCallback onToggleRecording;
  final VoidCallback onTogglePtzPanel;
  final VoidCallback onToggleAiPanel;
  final ValueChanged<PtzDirection> onPtzMoveStart;
  final VoidCallback onPtzMoveStop;
  final VoidCallback onPtzHome;
  final ValueChanged<double> onPtzSpeedChanged;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onScrubTime;
  final ValueChanged<DateTime> onSeekCommitted;
  final VoidCallback onZoomInTimeline;
  final VoidCallback onZoomOutTimeline;
  final ValueChanged<TimelineFilter> onTimelineFilterChanged;
  final VoidCallback onJumpToLive;
  final ValueChanged<CameraRecordingSegment> onPlaySegment;
  final VoidCallback onReconnect;
  final VoidCallback onToggleAutoScan;
  final VoidCallback onScanNow;
  final ValueChanged<AiProcessingMode> onChangeAiMode;
  final ValueChanged<DetectionCapability> onToggleCapability;
  final VoidCallback onOpenAiSettings;
  final VoidCallback onOpenEvents;
  final VoidCallback onOpenIdentityHub;
  final VoidCallback onIdentityCheckIn;
  final VoidCallback onIdentityCheckOut;
  final VoidCallback onIdentityMarkVip;
  final VoidCallback onIdentityMarkBlacklist;
  final VoidCallback onDismissIdentityReport;
  final ValueChanged<DetectedFaceSummary> onSaveFace;
  final void Function(String value, String label) onCopyValue;

  static const Color _bgDark = Color(0xFF0E1014);
  static const Color _barDark = Color(0xFF14171E);
  static const Color _accentBlue = Color(0xFF4F8CF7);

  @override
  Widget build(BuildContext context) {
    if (isFullscreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildPlayerSurface(),
              _buildTopVideoBadges(),
              _buildVideoOverlayControls(showBack: true),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _barDark,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              camera.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              isLiveMode
                  ? (isPlaying ? 'Trực tiếp • ${camera.streamType.displayLabel}' : 'Đang kết nối...')
                  : 'Phát lại • ${activePlaybackSegment?.label ?? ''}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Quét AI / CCCD',
            onPressed: onToggleAiPanel,
            icon: Icon(
              AppIcons.aiSpark,
              color: activePanel == LiveBottomPanel.ai || isAutoScanning
                  ? _accentBlue
                  : Colors.white70,
            ),
          ),
          IconButton(
            tooltip: 'Hồ sơ CCCD / VNeID / Hộ chiếu',
            onPressed: onOpenIdentityHub,
            icon: const Icon(Icons.badge_outlined, color: Colors.white70),
          ),
          if (!isLiveMode)
            TextButton(
              onPressed: onJumpToLive,
              child: const Text(
                'LIVE',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // 1) Khung Video 16:9 nen den
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: Colors.black,
                  child: _buildPlayerSurface(),
                ),
                _buildTopVideoBadges(),
                _buildVideoOverlayControls(showBack: false),
              ],
            ),
          ),

          // 2) Thanh chon ngay + Timeline Scrubber (giong y anh mau)
          PlaybackTimelineView(
            selectedDate: selectedDate,
            currentTime: timelineTime,
            segments: timelineSegments,
            isLiveMode: isLiveMode,
            zoomMinutesPerScreen: zoomMinutesPerScreen,
            filter: timelineFilter,
            onSelectDate: onSelectDate,
            onScrubTime: onScrubTime,
            onSeekCommitted: onSeekCommitted,
            onZoomIn: onZoomInTimeline,
            onZoomOut: onZoomOutTimeline,
            onFilterChanged: onTimelineFilterChanged,
            onJumpToLive: onJumpToLive,
          ),

          // 3) Vung noi dung giua: PTZ / AI-CCCD / danh sach ban ghi trong ngay
          Expanded(
            child: _buildMiddleContent(),
          ),

          // 4) Thanh cong cu 4 nut co dinh duoi cung y het anh mau
          _buildBottomActionBar(),
        ],
      ),
    );
  }

  Widget _buildMiddleContent() {
    if (activePanel == LiveBottomPanel.ptz) {
      return SingleChildScrollView(
        child: PtzControlPanel(
          onMoveStart: onPtzMoveStart,
          onMoveStop: onPtzMoveStop,
          onHome: onPtzHome,
          speed: ptzSpeed,
          onSpeedChanged: onPtzSpeedChanged,
          statusMessage: ptzStatus,
        ),
      );
    }

    if (activePanel == LiveBottomPanel.ai ||
        latestIdentityReport != null ||
        accessControlAlert != null) {
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (accessControlAlert != null && accessControlAlert!.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accessControlAlert!.contains('DANH SÁCH ĐEN')
                    ? AppColors.danger.withValues(alpha: 0.22)
                    : AppColors.warning.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: accessControlAlert!.contains('DANH SÁCH ĐEN')
                      ? AppColors.danger
                      : AppColors.warning,
                ),
              ),
              child: Text(
                accessControlAlert!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (latestIdentityReport != null) ...[
            IdentityReportCardView(
              report: latestIdentityReport!,
              hasLiveFaceAttached: hasLiveFaceAttached,
              onCheckInOrSave: onIdentityCheckIn,
              onCheckOut: onIdentityCheckOut,
              onMarkVip: onIdentityMarkVip,
              onMarkBlacklist: onIdentityMarkBlacklist,
              onDismiss: onDismissIdentityReport,
            ),
            const SizedBox(height: 10),
          ],
          _buildAiControlDarkCard(),
        ],
      );
    }

    // Trang thai mac dinh: nen toi thoang gon giong anh mau + danh sach nhanh ban ghi trong ngay
    final playable = timelineSegments.where((s) => s.isPlayable).toList();
    if (playable.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_toggle_off_rounded,
                color: Colors.white.withValues(alpha: 0.16),
                size: 40,
              ),
              const SizedBox(height: 8),
              Text(
                'Vuốt thanh thời gian phía trên để xem lại, hoặc bấm "Ghi" bên dưới để lưu đoạn video.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.35),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      itemCount: playable.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, idx) {
        final seg = playable[playable.length - 1 - idx];
        final isActive = activePlaybackSegment?.id == seg.id;
        return Material(
          color: isActive
              ? _accentBlue.withValues(alpha: 0.18)
              : const Color(0xFF171B24),
          borderRadius: BorderRadius.circular(10),
          child: ListTile(
            dense: true,
            leading: Icon(
              isActive ? Icons.play_circle_filled : Icons.play_circle_outline,
              color: _accentBlue,
            ),
            title: Text(
              seg.label.isNotEmpty ? seg.label : seg.type.displayLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'Thời lượng: ${seg.duration.inSeconds}s',
              style: const TextStyle(color: Colors.white54, fontSize: 11.5),
            ),
            onTap: () => onPlaySegment(seg),
          ),
        );
      },
    );
  }

  Widget _buildBottomActionBar() {
    return Container(
      color: _barDark,
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0xFF232834), width: 1),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.camera_alt_outlined,
                  label: 'Chụp màn hình',
                  onTap: onCaptureSnapshot,
                ),
              ),
              Expanded(
                child: _BottomBarButton(
                  icon: isRecording
                      ? Icons.stop_circle_rounded
                      : Icons.videocam_outlined,
                  label: isRecording ? 'Dừng ghi' : 'Ghi',
                  activeColor: isRecording ? AppColors.danger : null,
                  onTap: onToggleRecording,
                ),
              ),
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.control_camera_rounded,
                  label: 'PTZ',
                  activeColor:
                      activePanel == LiveBottomPanel.ptz ? _accentBlue : null,
                  onTap: onTogglePtzPanel,
                ),
              ),
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.signal_cellular_alt_rounded,
                  label: useSubStream ? 'Độ phân giải (SD)' : 'Độ phân giải',
                  onTap: onOpenResolution,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopVideoBadges() {
    return Positioned(
      left: 8,
      top: 8,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isRecording)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fiber_manual_record,
                      size: 10, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    'REC ${_fmtDuration(recordingSeconds)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          if (isAutoScanning || isScanningFrame)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _accentBlue.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isScanningFrame)
                    const SizedBox(
                      width: 11,
                      height: 11,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(AppIcons.aiSpark, size: 12, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    isScanningFrame
                        ? 'AI đang quét...'
                        : 'AI ${aiSettings.mode.shortLabel}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVideoOverlayControls({required bool showBack}) {
    return Positioned(
      left: 8,
      right: 8,
      bottom: 6,
      child: Row(
        children: [
          if (showBack)
            _OverlayIconButton(
              icon: AppIcons.fullscreenExit,
              tooltip: AppStrings.actionExitFullscreen,
              onPressed: onToggleFullscreen,
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')} '
                '${timelineTime.hour.toString().padLeft(2, '0')}:${timelineTime.minute.toString().padLeft(2, '0')}:${timelineTime.second.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          const Spacer(),
          _OverlayIconButton(
            icon: isMuted ? AppIcons.volumeOff : AppIcons.volumeOn,
            tooltip: isMuted ? AppStrings.actionUnmute : AppStrings.actionMute,
            onPressed: onToggleMute,
          ),
          const SizedBox(width: 6),
          _OverlayIconButton(
            icon: isFullscreen ? AppIcons.fullscreenExit : AppIcons.fullscreen,
            tooltip: isFullscreen
                ? AppStrings.actionExitFullscreen
                : AppStrings.actionFullscreen,
            onPressed: onToggleFullscreen,
          ),
        ],
      ),
    );
  }

  Widget _buildAiControlDarkCard() {
    final det = latestDetection;
    final supportsScan = videoController != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171B24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF283040)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.aiSpark, color: _accentBlue, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Quét AI & Giấy tờ CCCD / Hộ chiếu',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              Switch(
                value: isAutoScanning,
                activeThumbColor: _accentBlue,
                onChanged: supportsScan ? (_) => onToggleAutoScan() : null,
              ),
            ],
          ),
          Text(
            'Hồ sơ giấy tờ: $identityProfileCount • Người quen: $knownFaceCount',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: AiProcessingMode.values.map((m) {
              final selected = aiSettings.mode == m;
              return ChoiceChip(
                label: Text(
                  m.shortLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: selected ? Colors.white : Colors.white70,
                  ),
                ),
                selected: selected,
                selectedColor: _accentBlue,
                backgroundColor: const Color(0xFF232938),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onChangeAiMode(m),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: DetectionCapability.values.map((cap) {
              final enabled = aiSettings.isEnabled(cap);
              return FilterChip(
                label: Text(
                  cap.displayLabel,
                  style: TextStyle(
                    fontSize: 11,
                    color: enabled ? Colors.white : Colors.white60,
                  ),
                ),
                selected: enabled,
                selectedColor: const Color(0xFF1D4ED8),
                backgroundColor: const Color(0xFF232938),
                checkmarkColor: Colors.white,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onToggleCapability(cap),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentBlue,
                  foregroundColor: Colors.white,
                ),
                onPressed: (!supportsScan || isScanningFrame) ? null : onScanNow,
                icon: const Icon(AppIcons.qrCode, size: 17),
                label: Text(isScanningFrame ? 'Đang quét...' : 'Quét ngay'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Color(0xFF374151)),
                ),
                onPressed: onOpenAiSettings,
                icon: const Icon(AppIcons.settings, size: 16),
                label: const Text('Cài đặt AI'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Color(0xFF374151)),
                ),
                onPressed: onOpenEvents,
                icon: const Icon(AppIcons.history, size: 16),
                label: const Text('Nhật ký AI'),
              ),
            ],
          ),
          if (det != null) ...[
            const Divider(color: Color(0xFF283040), height: 20),
            Text(
              det.headlineSummary,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
            if (det.licensePlates.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: det.licensePlates
                    .map(
                      (p) => ActionChip(
                        backgroundColor: AppColors.warningLight,
                        label: Text(
                          'Biển số: $p',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () => onCopyValue(p, 'biển số'),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (det.faces.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: det.faces
                    .where((f) => !f.isKnown && f.cropBytes != null)
                    .map(
                      (f) => ActionChip(
                        avatar: const Icon(AppIcons.face, size: 16),
                        label: const Text('+ Lưu khuôn mặt người quen'),
                        onPressed: () => onSaveFace(f),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildPlayerSurface() {
    if (!camera.isOnline && isLiveMode) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.cameraOff, size: 42, color: Colors.white38),
            SizedBox(height: 8),
            Text(
              AppStrings.streamOfflineMessage,
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(AppIcons.error, size: 36, color: AppColors.danger),
              const SizedBox(height: 8),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: _accentBlue),
                onPressed: onReconnect,
                icon: const Icon(AppIcons.refresh, size: 16),
                label: const Text(AppStrings.actionRetry),
              ),
            ],
          ),
        ),
      );
    }

    if (videoController != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Video(
            controller: videoController!,
            controls: NoVideoControls,
            fit: BoxFit.contain,
          ),
          if (latestDetection != null && latestDetection!.boxes.isNotEmpty)
            IgnorePointer(
              child: CustomPaint(
                painter: DetectionOverlayPainter(
                  boxes: latestDetection!.boxes,
                  frameWidth: latestDetection!.frameWidth,
                  frameHeight: latestDetection!.frameHeight,
                ),
              ),
            ),
          if (isConnecting)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
        ],
      );
    }

    if (webViewController != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          WebViewWidget(controller: webViewController!),
          if (isConnecting)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
        ],
      );
    }

    return const Center(
      child: CircularProgressIndicator(color: Colors.white),
    );
  }

  static String _fmtDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _BottomBarButton extends StatelessWidget {
  const _BottomBarButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.activeColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final color = activeColor ?? Colors.white70;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: activeColor != null ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(20),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white, size: 18),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

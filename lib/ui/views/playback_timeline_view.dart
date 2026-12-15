import 'package:flutter/material.dart';

import '../../api/camera_recording_store.dart';

enum TimelineFilter {
  all,
  recordingsOnly,
  eventsOnly;

  String get displayLabel {
    switch (this) {
      case TimelineFilter.all:
        return 'Tất cả';
      case TimelineFilter.recordingsOnly:
        return 'Video đã ghi';
      case TimelineFilter.eventsOnly:
        return 'Sự kiện AI / Chuyển động';
    }
  }
}

/// Thanh chon ngay (MM/dd) + Timeline Scrubber tua gio phat lai voi 2 nut zoom +/-
/// thiet ke theo dung bo cuc Dark Mode cua ung dung VietSage Camera.
class PlaybackTimelineView extends StatelessWidget {
  const PlaybackTimelineView({
    super.key,
    required this.selectedDate,
    required this.currentTime,
    required this.segments,
    required this.isLiveMode,
    required this.zoomMinutesPerScreen,
    required this.filter,
    required this.onSelectDate,
    required this.onScrubTime,
    required this.onSeekCommitted,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFilterChanged,
    required this.onJumpToLive,
  });

  final DateTime selectedDate;
  final DateTime currentTime;
  final List<CameraRecordingSegment> segments;
  final bool isLiveMode;

  /// Do rong khung nhin timeline tinh bang phut (VD: 30, 60, 180, 720, 1440).
  final int zoomMinutesPerScreen;
  final TimelineFilter filter;

  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onScrubTime;
  final ValueChanged<DateTime> onSeekCommitted;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final ValueChanged<TimelineFilter> onFilterChanged;
  final VoidCallback onJumpToLive;

  static const Color _bgDateStrip = Color(0xFF12151B);
  static const Color _bgTrack = Color(0xFF1E222B);
  static const Color _accentBlue = Color(0xFF4F8CF7);
  static const Color _accentAmber = Color(0xFFF59E0B);

  List<DateTime> _buildRecentDates() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
  }

  List<CameraRecordingSegment> get _filteredSegments {
    switch (filter) {
      case TimelineFilter.all:
        return segments;
      case TimelineFilter.recordingsOnly:
        return segments
            .where(
              (s) =>
                  s.type == RecordingSegmentType.manualRecord ||
                  s.type == RecordingSegmentType.continuous,
            )
            .toList();
      case TimelineFilter.eventsOnly:
        return segments
            .where(
              (s) =>
                  s.type == RecordingSegmentType.motion ||
                  s.type == RecordingSegmentType.aiEvent,
            )
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = _buildRecentDates();
    final visibleSegments = _filteredSegments;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1) Thanh chon ngay ngang + nut bo loc
        Container(
          color: _bgDateStrip,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    children: dates.map((d) {
                      final isSelected = d.year == selectedDate.year &&
                          d.month == selectedDate.month &&
                          d.day == selectedDate.day;
                      final label =
                          '${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: GestureDetector(
                          onTap: () => onSelectDate(d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? _accentBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF6B7280),
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<TimelineFilter>(
                tooltip: 'Lọc sự kiện trên timeline',
                color: const Color(0xFF1F2430),
                onSelected: onFilterChanged,
                icon: Icon(
                  Icons.filter_alt_outlined,
                  size: 20,
                  color: filter == TimelineFilter.all
                      ? Colors.white70
                      : _accentBlue,
                ),
                itemBuilder: (_) => TimelineFilter.values
                    .map(
                      (f) => PopupMenuItem<TimelineFilter>(
                        value: f,
                        child: Row(
                          children: [
                            Icon(
                              f == filter
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              size: 16,
                              color: f == filter ? _accentBlue : Colors.white54,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              f.displayLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),

        // 2) Thanh timeline keo tua + 2 nut zoom in / zoom out ben phai
        Container(
          height: 112,
          color: _bgTrack,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = constraints.maxWidth;
              final secondsPerPixel =
                  (zoomMinutesPerScreen * 60.0) / trackWidth.clamp(1.0, 9999.0);

              return Stack(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (details) {
                      // Keo sang trai -> tien toi tuong lai; keo sang phai -> lui ve qua khu
                      final deltaSeconds =
                          (-details.delta.dx * secondsPerPixel).round();
                      final dayStart = DateTime(
                        selectedDate.year,
                        selectedDate.month,
                        selectedDate.day,
                      );
                      final dayEnd = dayStart
                          .add(const Duration(hours: 23, minutes: 59, seconds: 59));
                      final now = DateTime.now();
                      final maxAllowed = dayEnd.isAfter(now) ? now : dayEnd;

                      var next =
                          currentTime.add(Duration(seconds: deltaSeconds));
                      if (next.isBefore(dayStart)) next = dayStart;
                      if (next.isAfter(maxAllowed)) next = maxAllowed;
                      onScrubTime(next);
                    },
                    onHorizontalDragEnd: (_) => onSeekCommitted(currentTime),
                    child: CustomPaint(
                      size: Size(trackWidth, 112),
                      painter: _TimelineTrackPainter(
                        centerTime: currentTime,
                        selectedDate: selectedDate,
                        segments: visibleSegments,
                        zoomMinutesPerScreen: zoomMinutesPerScreen,
                        accentBlue: _accentBlue,
                        accentAmber: _accentAmber,
                      ),
                    ),
                  ),

                  // Nhan gio noi mau xanh o giua (VD: 18:50:17)
                  Positioned(
                    top: 6,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: isLiveMode ? null : onJumpToLive,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _accentBlue,
                                borderRadius: BorderRadius.circular(5),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black38,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _fmtClock(currentTime),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    isLiveMode
                                        ? Icons.fiber_manual_record
                                        : Icons.play_arrow_rounded,
                                    size: isLiveMode ? 8 : 13,
                                    color: isLiveMode
                                        ? const Color(0xFFFCA5A5)
                                        : Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 2 nut Zoom In / Zoom Out ben phai y het anh mau
                  Positioned(
                    right: 10,
                    top: 12,
                    bottom: 12,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _TimelineZoomButton(
                          icon: Icons.zoom_in_rounded,
                          tooltip: 'Phóng to timeline',
                          onTap: onZoomIn,
                        ),
                        _TimelineZoomButton(
                          icon: Icons.zoom_out_rounded,
                          tooltip: 'Thu nhỏ timeline',
                          onTap: onZoomOut,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  static String _fmtClock(DateTime t) {
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}:'
        '${t.second.toString().padLeft(2, '0')}';
  }
}

class _TimelineZoomButton extends StatelessWidget {
  const _TimelineZoomButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFF2B3140),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 17, color: const Color(0xFF7CA9FA)),
          ),
        ),
      ),
    );
  }
}

class _TimelineTrackPainter extends CustomPainter {
  const _TimelineTrackPainter({
    required this.centerTime,
    required this.selectedDate,
    required this.segments,
    required this.zoomMinutesPerScreen,
    required this.accentBlue,
    required this.accentAmber,
  });

  final DateTime centerTime;
  final DateTime selectedDate;
  final List<CameraRecordingSegment> segments;
  final int zoomMinutesPerScreen;
  final Color accentBlue;
  final Color accentAmber;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    const barTop = 44.0;
    const barHeight = 20.0;
    final totalSeconds = zoomMinutesPerScreen * 60.0;
    final pxPerSecond = size.width / totalSeconds;

    // 1) Nen thanh timeline
    final trackPaint = Paint()..color = const Color(0xFF2D3341);
    canvas.drawRect(
      Rect.fromLTWH(0, barTop, size.width, barHeight),
      trackPaint,
    );

    // 2) Ve cac doan ban ghi (xanh duong) & su kien AI/chuyen dong (vang cam)
    final bluePaint = Paint()..color = accentBlue;
    final amberPaint = Paint()..color = accentAmber;

    for (final seg in segments) {
      final startOffsetSec =
          seg.startTime.difference(centerTime).inSeconds.toDouble();
      final endOffsetSec =
          seg.endTime.difference(centerTime).inSeconds.toDouble();

      var x1 = centerX + startOffsetSec * pxPerSecond;
      var x2 = centerX + endOffsetSec * pxPerSecond;
      if (x2 < 0 || x1 > size.width) continue;

      x1 = x1.clamp(0.0, size.width);
      x2 = x2.clamp(0.0, size.width);
      if (x2 - x1 < 3.0) {
        x2 = (x1 + 3.0).clamp(0.0, size.width);
      }

      final isEvent = seg.type == RecordingSegmentType.motion ||
          seg.type == RecordingSegmentType.aiEvent;

      canvas.drawRect(
        Rect.fromLTRB(x1, barTop, x2, barTop + barHeight),
        isEvent ? amberPaint : bluePaint,
      );
    }

    // 3) Vach chia thoi gian & nhan HH:mm
    final majorStepMinutes = switch (zoomMinutesPerScreen) {
      <= 30 => 5,
      <= 60 => 10,
      <= 180 => 30,
      <= 720 => 120,
      _ => 240,
    };
    final minorStepMinutes = (majorStepMinutes / 5).clamp(1, 60).round();

    final dayStart =
        DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final windowStart =
        centerTime.subtract(Duration(seconds: (totalSeconds / 2).round()));
    final windowEnd =
        centerTime.add(Duration(seconds: (totalSeconds / 2).round()));

    var firstMinute =
        windowStart.difference(dayStart).inMinutes - minorStepMinutes;
    if (firstMinute < 0) firstMinute = 0;
    firstMinute = (firstMinute ~/ minorStepMinutes) * minorStepMinutes;
    final lastMinute =
        windowEnd.difference(dayStart).inMinutes.clamp(0, 1440);

    final majorTickPaint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1.2;
    final minorTickPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.0;

    for (var m = firstMinute; m <= lastMinute; m += minorStepMinutes) {
      final tickTime = dayStart.add(Duration(minutes: m));
      final dx = centerX +
          tickTime.difference(centerTime).inSeconds.toDouble() * pxPerSecond;
      if (dx < 0 || dx > size.width) continue;

      final isMajor = m % majorStepMinutes == 0;
      canvas.drawLine(
        Offset(dx, barTop + barHeight),
        Offset(dx, barTop + barHeight + (isMajor ? 10 : 5)),
        isMajor ? majorTickPaint : minorTickPaint,
      );

      if (isMajor) {
        final hh = (m ~/ 60).toString().padLeft(2, '0');
        final mm = (m % 60).toString().padLeft(2, '0');
        final tp = TextPainter(
          text: TextSpan(
            text: '$hh:$mm',
            style: const TextStyle(
              color: Color(0xFF8B94A6),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(dx - tp.width / 2, barTop + barHeight + 13));
      }
    }

    // 4) Kim dung chi vi tri giua mau xanh duong
    final needlePaint = Paint()
      ..color = accentBlue
      ..strokeWidth = 2.2;
    canvas.drawLine(
      Offset(centerX, 28),
      Offset(centerX, barTop + barHeight + 8),
      needlePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TimelineTrackPainter oldDelegate) {
    return oldDelegate.centerTime != centerTime ||
        oldDelegate.zoomMinutesPerScreen != zoomMinutesPerScreen ||
        oldDelegate.segments != segments ||
        oldDelegate.selectedDate != selectedDate;
  }
}

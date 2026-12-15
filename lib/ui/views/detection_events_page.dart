import 'dart:io';

import 'package:flutter/material.dart';

import '../../ai/ai_models.dart';
import '../../ai/detection_event_store.dart';
import '../resources/app_resources.dart';

class DetectionEventsPage extends StatefulWidget {
  const DetectionEventsPage({super.key, this.cameraId});

  final String? cameraId;

  @override
  State<DetectionEventsPage> createState() => _DetectionEventsPageState();
}

class _DetectionEventsPageState extends State<DetectionEventsPage> {
  List<DetectionEventModel> _events = const [];
  bool _loading = true;
  AlertSeverity? _filterSeverity;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data =
        await DetectionEventStore.instance.loadEvents(cameraId: widget.cameraId);
    if (!mounted) return;
    setState(() {
      _events = data;
      _loading = false;
    });
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa toàn bộ nhật ký?'),
        content: const Text(
          'Tất cả sự kiện phát hiện AI và ảnh chụp sự kiện sẽ bị xóa.',
        ),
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
    await DetectionEventStore.instance.clearAll();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filterSeverity == null
        ? _events
        : _events.where((e) => e.severity == _filterSeverity).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhật ký Quét AI'),
        actions: [
          if (_events.isNotEmpty)
            IconButton(
              tooltip: 'Xóa tất cả',
              onPressed: _clearAll,
              icon: const Icon(AppIcons.delete),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.cardBg,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.paddingMd,
              vertical: AppDimens.paddingSm,
            ),
            child: Row(
              children: [
                _chip('Tất cả', _filterSeverity == null,
                    () => setState(() => _filterSeverity = null)),
                const SizedBox(width: 6),
                _chip('Cảnh báo', _filterSeverity == AlertSeverity.danger,
                    () => setState(() => _filterSeverity = AlertSeverity.danger)),
                const SizedBox(width: 6),
                _chip(
                  'Cần chú ý',
                  _filterSeverity == AlertSeverity.attention,
                  () => setState(() => _filterSeverity = AlertSeverity.attention),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.brand),
                  )
                : filtered.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(AppDimens.paddingLg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.history,
                                size: AppDimens.iconLg,
                                color: AppColors.textLight,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Chưa có sự kiện nào được ghi nhận',
                                style: AppStyles.cardTitle,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Mở trực tiếp camera và bật Quét AI để tự động ghi lại các phát hiện quan trọng.',
                                textAlign: TextAlign.center,
                                style: AppStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(AppDimens.paddingMd),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) =>
                              _buildEventCard(filtered[index]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.brandLight,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildEventCard(DetectionEventModel event) {
    final (badgeColor, badgeBg) = switch (event.severity) {
      AlertSeverity.danger => (AppColors.danger, AppColors.dangerLight),
      AlertSeverity.attention => (AppColors.warning, AppColors.warningLight),
      AlertSeverity.normal => (AppColors.success, AppColors.successLight),
    };

    final timeStr =
        '${event.timestamp.hour.toString().padLeft(2, '0')}:${event.timestamp.minute.toString().padLeft(2, '0')}:${event.timestamp.second.toString().padLeft(2, '0')} '
        '${event.timestamp.day.toString().padLeft(2, '0')}/${event.timestamp.month.toString().padLeft(2, '0')}';

    final hasThumb = event.thumbnailPath.isNotEmpty &&
        File(event.thumbnailPath).existsSync();

    return Card(
      margin: const EdgeInsets.only(bottom: AppDimens.paddingSm),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.paddingSm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.radiusSm),
              child: hasThumb
                  ? Image.file(
                      File(event.thumbnailPath),
                      width: 92,
                      height: 68,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 92,
                      height: 68,
                      color: AppColors.playerBg,
                      child: const Icon(
                        AppIcons.camera,
                        color: Colors.white54,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.cameraName,
                          style: AppStyles.cardTitle.copyWith(fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          event.severity.displayLabel,
                          style: AppStyles.badge.copyWith(color: badgeColor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$timeStr${event.usedCloud ? ' • Cloud AI' : ' • Offline'}',
                    style: AppStyles.caption.copyWith(fontSize: 11.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.summary,
                    style: AppStyles.body.copyWith(fontSize: 13),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (event.alertReason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Cảnh báo: ${event.alertReason}',
                      style: AppStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (event.tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: event.tags.take(5).map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            tag,
                            style: const TextStyle(fontSize: 10.5),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

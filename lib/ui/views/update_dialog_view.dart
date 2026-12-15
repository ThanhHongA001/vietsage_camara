import 'package:flutter/material.dart';

import '../../updater/app_update_service.dart';
import '../resources/app_resources.dart';

class UpdateDialogView extends StatefulWidget {
  const UpdateDialogView({
    super.key,
    required this.info,
  });

  final AppUpdateInfo info;

  @override
  State<UpdateDialogView> createState() => _UpdateDialogViewState();
}

class _UpdateDialogViewState extends State<UpdateDialogView> {
  bool _isDownloading = false;
  double _progress = 0.0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedPath;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _startUpdate() async {
    if (_downloadedPath != null) {
      await _triggerInstall(_downloadedPath!);
      return;
    }

    setState(() {
      _isDownloading = true;
      _progress = 0;
      _receivedBytes = 0;
      _totalBytes = widget.info.apkSizeBytes;
      _errorMessage = null;
      _statusMessage = 'Đang tải bản cập nhật APK từ GitHub...';
    });

    try {
      final path = await AppUpdateService.instance.downloadApk(
        widget.info,
        onProgress: (p, rec, tot) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _receivedBytes = rec;
            _totalBytes = tot;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadedPath = path;
        _statusMessage = 'Tải xong! Đang mở trình cài đặt Android...';
      });
      await _triggerInstall(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _errorMessage = 'Lỗi tải cập nhật: $e';
      });
    }
  }

  Future<void> _triggerInstall(String path) async {
    try {
      final status = await AppUpdateService.instance.installApk(path);
      if (!mounted) return;
      if (status == 'NEED_PERMISSION') {
        setState(() {
          _statusMessage =
              'Vui lòng bật "Cho phép từ nguồn này" trong cài đặt vừa mở, sau đó quay lại và bấm "Cài đặt ngay".';
        });
      } else {
        setState(() {
          _statusMessage = 'Đã mở trình cài đặt phiên bản v${widget.info.latestVersion}.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể mở trình cài đặt: $e';
      });
    }
  }

  String _fmtMb(int bytes) {
    if (bytes <= 0) return '0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.system_update_rounded, color: AppColors.brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Có phiên bản mới v${info.latestVersion}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.brandLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Phiên bản hiện tại: v${info.currentVersion}  →  Mới nhất: v${info.latestVersion}',
                style: AppStyles.caption.copyWith(
                  color: AppColors.brandDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (info.apkSizeBytes > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Dung lượng gói cài đặt: ${_fmtMb(info.apkSizeBytes)}',
                style: AppStyles.caption,
              ),
            ],
            if (info.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Nội dung cập nhật:', style: AppStyles.cardTitle),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  info.releaseNotes,
                  style: AppStyles.body.copyWith(fontSize: 13),
                ),
              ),
            ],
            if (_isDownloading) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                color: AppColors.brand,
                backgroundColor: AppColors.brandLight,
              ),
              const SizedBox(height: 6),
              Text(
                _totalBytes > 0
                    ? 'Đang tải: ${(_progress * 100).round()}% (${_fmtMb(_receivedBytes)} / ${_fmtMb(_totalBytes)})'
                    : 'Đang tải: ${_fmtMb(_receivedBytes)}',
                style: AppStyles.caption,
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                style: AppStyles.caption.copyWith(
                  color: AppColors.brandDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                style: AppStyles.caption.copyWith(color: AppColors.danger),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!_isDownloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Để sau'),
          ),
        ElevatedButton.icon(
          onPressed: (_isDownloading || !info.hasApkAsset) ? null : _startUpdate,
          icon: Icon(
            _downloadedPath != null
                ? Icons.install_mobile_rounded
                : Icons.download_rounded,
            size: 18,
          ),
          label: Text(
            _isDownloading
                ? 'Đang tải...'
                : (_downloadedPath != null ? 'Cài đặt ngay' : 'Cập nhật ngay'),
          ),
        ),
      ],
    );
  }
}

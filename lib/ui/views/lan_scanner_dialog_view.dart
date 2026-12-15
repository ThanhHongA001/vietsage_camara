import 'dart:async';

import 'package:flutter/material.dart';

import '../../rtsp/lan_camera_scanner.dart';
import '../resources/app_resources.dart';

class LanScannerDialogView extends StatefulWidget {
  const LanScannerDialogView({super.key});

  @override
  State<LanScannerDialogView> createState() => _LanScannerDialogViewState();
}

class _LanScannerDialogViewState extends State<LanScannerDialogView> {
  final LanCameraScanner _scanner = LanCameraScanner();
  StreamSubscription<LanScanProgress>? _sub;
  LanScanProgress? _progress;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _startScan() {
    _sub?.cancel();
    setState(() {
      _isScanning = true;
      _progress = null;
    });

    _sub = _scanner.scan().listen(
      (event) {
        if (!mounted) return;
        setState(() {
          _progress = event;
          _isScanning = !event.isDone;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isScanning = false);
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _isScanning = false);
      },
    );
  }

  void _stopScan() {
    _sub?.cancel();
    setState(() => _isScanning = false);
  }

  @override
  Widget build(BuildContext context) {
    final cameras = _progress?.cameras ?? const <DiscoveredCamera>[];

    return AlertDialog(
      title: const Row(
        children: [
          Icon(AppIcons.radar, color: AppColors.brand),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Quét camera Wi-Fi (ONVIF/RTSP)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _progress?.statusMessage ??
                  'Đang khởi tạo quét ONVIF và cổng RTSP 554 trên mạng LAN...',
              style: AppStyles.caption,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _isScanning
                  ? (_progress != null && _progress!.totalHosts > 0
                      ? _progress!.progress
                      : null)
                  : 1.0,
              color: AppColors.brand,
              backgroundColor: AppColors.brandLight,
            ),
            const SizedBox(height: 12),
            if (cameras.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    _isScanning
                        ? 'Đang dò tìm camera trong cùng mạng Wi-Fi...'
                        : 'Không tìm thấy camera nào. Hãy đảm bảo điện thoại và camera dùng chung Wi-Fi và camera đã bật RTSP/ONVIF.',
                    textAlign: TextAlign.center,
                    style: AppStyles.caption,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: cameras.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final cam = cameras[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.brandLight,
                        child: const Icon(
                          AppIcons.camera,
                          color: AppColors.brand,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        cam.displayTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        cam.subtitle,
                        style: AppStyles.caption.copyWith(fontSize: 12),
                      ),
                      trailing: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.brand,
                      ),
                      onTap: () => Navigator.of(context).pop(cam),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (_isScanning)
          TextButton(
            onPressed: _stopScan,
            child: const Text('Dừng quét'),
          )
        else
          TextButton.icon(
            onPressed: _startScan,
            icon: const Icon(AppIcons.refresh, size: 18),
            label: const Text('Quét lại'),
          ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

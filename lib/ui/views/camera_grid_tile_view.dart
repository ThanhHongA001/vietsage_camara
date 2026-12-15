import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../api/model/camera_model.dart';
import '../resources/app_resources.dart';

class CameraGridTileView extends StatelessWidget {
  const CameraGridTileView({
    super.key,
    required this.camera,
    required this.isConnecting,
    required this.onTap,
    required this.onRetry,
    this.videoController,
    this.webViewController,
    this.errorMessage,
  });

  final CameraModel camera;
  final bool isConnecting;
  final VideoController? videoController;
  final WebViewController? webViewController;
  final String? errorMessage;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: AppColors.playerBg,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildVideoContent(),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                color: AppColors.playerOverlay,
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: camera.isOnline
                            ? AppColors.danger
                            : AppColors.textLight,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        camera.name,
                        style: AppStyles.overlayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (errorMessage != null)
              Positioned(
                right: 6,
                bottom: 6,
                child: Material(
                  color: AppColors.playerOverlay,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: onRetry,
                    borderRadius: BorderRadius.circular(20),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        AppIcons.refresh,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoContent() {
    if (!camera.isOnline) {
      return const Center(
        child: Icon(AppIcons.cameraOff, color: Colors.white54, size: 32),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            errorMessage!,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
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
            fit: BoxFit.cover,
          ),
          if (isConnecting)
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      );
    }

    if (webViewController != null) {
      return AbsorbPointer(
        child: WebViewWidget(controller: webViewController!),
      );
    }

    return const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: Colors.white,
        ),
      ),
    );
  }
}

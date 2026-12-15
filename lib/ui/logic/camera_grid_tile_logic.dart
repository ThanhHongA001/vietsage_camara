import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../api/model/camera_model.dart';
import '../resources/app_resources.dart';
import '../views/camera_grid_tile_view.dart';

class CameraGridTileLogic extends StatefulWidget {
  const CameraGridTileLogic({
    super.key,
    required this.camera,
    required this.onTap,
  });

  final CameraModel camera;
  final VoidCallback onTap;

  @override
  State<CameraGridTileLogic> createState() => _CameraGridTileLogicState();
}

class _CameraGridTileLogicState extends State<CameraGridTileLogic> {
  Player? _player;
  VideoController? _videoController;
  WebViewController? _webViewController;

  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;

  bool _isConnecting = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void didUpdateWidget(covariant CameraGridTileLogic oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.camera.gridStreamUrl != widget.camera.gridStreamUrl ||
        oldWidget.camera.streamType != widget.camera.streamType ||
        oldWidget.camera.isOnline != widget.camera.isOnline) {
      _disposePlayer();
      _initPlayer();
    }
  }

  @override
  void dispose() {
    _disposePlayer();
    super.dispose();
  }

  void _disposePlayer() {
    _bufferingSub?.cancel();
    _errorSub?.cancel();
    _bufferingSub = null;
    _errorSub = null;
    _player?.dispose();
    _player = null;
    _videoController = null;
    _webViewController = null;
  }

  Future<void> _initPlayer() async {
    if (!widget.camera.isOnline) {
      setState(() {
        _isConnecting = false;
        _errorMessage = null;
      });
      return;
    }

    final url = widget.camera.gridStreamUrl.trim();
    if (url.isEmpty) {
      setState(() {
        _isConnecting = false;
        _errorMessage = AppStrings.streamEmptyUrlMessage;
      });
      return;
    }

    setState(() {
      _isConnecting = true;
      _errorMessage = null;
    });

    if (widget.camera.streamType.usesNativePlayer) {
      await _initNativePlayer(url);
    } else {
      _initWebViewPlayer(url);
    }
  }

  Future<void> _initNativePlayer(String url) async {
    try {
      final player = Player(
        configuration: const PlayerConfiguration(
          logLevel: MPVLogLevel.error,
        ),
      );
      if (player.platform is NativePlayer) {
        final native = player.platform as NativePlayer;
        await native.setProperty('rtsp-transport', 'tcp');
        await native.setProperty('network-timeout', '10');
      }

      final controller = VideoController(player);
      _player = player;
      _videoController = controller;

      // Luoi nhieu camera mac dinh tat tieng de tranh chong am thanh.
      await player.setVolume(0);

      _bufferingSub = player.stream.buffering.listen((buffering) {
        if (!mounted) return;
        setState(() => _isConnecting = buffering);
      });

      _errorSub = player.stream.error.listen((error) {
        if (!mounted || error.trim().isEmpty) return;
        setState(() {
          _isConnecting = false;
          _errorMessage = error;
        });
      });

      await player.open(
        Media(url, httpHeaders: widget.camera.httpHeaders),
      );
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _errorMessage = 'Lỗi phát luồng: $e';
      });
    }
  }

  void _initWebViewPlayer(String url) {
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(AppColors.playerBg)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (!mounted) return;
              setState(() => _isConnecting = false);
            },
            onWebResourceError: (error) {
              if (!mounted) return;
              setState(() {
                _isConnecting = false;
                _errorMessage = error.description;
              });
            },
          ),
        )
        ..loadRequest(
          Uri.parse(url),
          headers: widget.camera.httpHeaders,
        );

      setState(() {
        _webViewController = controller;
      });
    } catch (e) {
      setState(() {
        _isConnecting = false;
        _errorMessage = 'Lỗi mở trang phát: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CameraGridTileView(
      camera: widget.camera,
      isConnecting: _isConnecting,
      videoController: _videoController,
      webViewController: _webViewController,
      errorMessage: _errorMessage,
      onTap: widget.onTap,
      onRetry: () {
        _disposePlayer();
        _initPlayer();
      },
    );
  }
}

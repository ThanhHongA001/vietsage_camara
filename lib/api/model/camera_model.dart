enum CameraStreamType {
  hls,
  rtsp,
  webrtc,
  webview;

  String get displayLabel {
    switch (this) {
      case CameraStreamType.hls:
        return 'HLS (.m3u8)';
      case CameraStreamType.rtsp:
        return 'RTSP';
      case CameraStreamType.webrtc:
        return 'WebRTC (Web)';
      case CameraStreamType.webview:
        return 'WebView Player';
    }
  }

  /// Dung MediaKit player native cho HLS / RTSP, dung WebView cho WebRTC/Web player.
  bool get usesNativePlayer =>
      this == CameraStreamType.hls || this == CameraStreamType.rtsp;

  static CameraStreamType fromString(String? value, {String? fallbackUrl}) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'hls':
      case 'm3u8':
      case 'http':
      case 'mp4':
      case 'flv':
        return CameraStreamType.hls;
      case 'rtsp':
      case 'rtsps':
        return CameraStreamType.rtsp;
      case 'webrtc':
      case 'whep':
        return CameraStreamType.webrtc;
      case 'webview':
      case 'iframe':
      case 'web':
        return CameraStreamType.webview;
      default:
        return detectFromUrl(fallbackUrl ?? '');
    }
  }

  static CameraStreamType detectFromUrl(String url) {
    final lower = url.trim().toLowerCase();
    if (lower.startsWith('rtsp://') || lower.startsWith('rtsps://')) {
      return CameraStreamType.rtsp;
    }
    if (lower.contains('.m3u8') ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.flv') ||
        lower.endsWith('.ts') ||
        lower.startsWith('rtmp://')) {
      return CameraStreamType.hls;
    }
    if (lower.contains('webrtc') || lower.contains('whep')) {
      return CameraStreamType.webrtc;
    }
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return CameraStreamType.webview;
    }
    return CameraStreamType.hls;
  }
}

class CameraModel {
  const CameraModel({
    required this.id,
    required this.name,
    required this.location,
    required this.streamUrl,
    this.subStreamUrl = '',
    this.streamType = CameraStreamType.hls,
    this.isOnline = true,
    this.isLocal = false,
    this.thumbnailUrl,
    this.httpHeaders = const <String, String>{},
  });

  final String id;
  final String name;
  final String location;
  final String streamUrl;
  final String subStreamUrl;
  final CameraStreamType streamType;
  final bool isOnline;
  final bool isLocal;
  final String? thumbnailUrl;
  final Map<String, String> httpHeaders;

  bool get hasSubStream => subStreamUrl.trim().isNotEmpty;

  /// Uu tien luong phu nhe khi xem luoi nhieu camera cung luc.
  String get gridStreamUrl => hasSubStream ? subStreamUrl : streamUrl;

  CameraModel copyWith({
    String? id,
    String? name,
    String? location,
    String? streamUrl,
    String? subStreamUrl,
    CameraStreamType? streamType,
    bool? isOnline,
    bool? isLocal,
    String? thumbnailUrl,
    Map<String, String>? httpHeaders,
  }) {
    return CameraModel(
      id: id ?? this.id,
      name: name ?? this.name,
      location: location ?? this.location,
      streamUrl: streamUrl ?? this.streamUrl,
      subStreamUrl: subStreamUrl ?? this.subStreamUrl,
      streamType: streamType ?? this.streamType,
      isOnline: isOnline ?? this.isOnline,
      isLocal: isLocal ?? this.isLocal,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      httpHeaders: httpHeaders ?? this.httpHeaders,
    );
  }

  factory CameraModel.fromJson(Map<String, dynamic> json) {
    final mainUrl = (json['streamUrl'] ??
            json['stream_url'] ??
            json['hlsUrl'] ??
            json['rtspUrl'] ??
            '')
        .toString();
    final subUrl = (json['subStreamUrl'] ??
            json['sub_stream_url'] ??
            json['sdUrl'] ??
            '')
        .toString();

    final rawHeaders = json['httpHeaders'] ?? json['headers'];
    final headers = <String, String>{};
    if (rawHeaders is Map) {
      rawHeaders.forEach((key, value) {
        if (key != null && value != null) {
          headers[key.toString()] = value.toString();
        }
      });
    }

    return CameraModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Camera').toString(),
      location: (json['location'] ?? json['area'] ?? '').toString(),
      streamUrl: mainUrl,
      subStreamUrl: subUrl,
      streamType: CameraStreamType.fromString(
        (json['streamType'] ?? json['stream_type'] ?? json['protocol'])
            ?.toString(),
        fallbackUrl: mainUrl,
      ),
      isOnline: json['isOnline'] == null && json['is_online'] == null
          ? true
          : (json['isOnline'] == true || json['is_online'] == true),
      isLocal: json['isLocal'] == true,
      thumbnailUrl: (json['thumbnailUrl'] ?? json['thumbnail_url'])?.toString(),
      httpHeaders: headers,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'location': location,
        'streamUrl': streamUrl,
        'subStreamUrl': subStreamUrl,
        'streamType': streamType.name,
        'isOnline': isOnline,
        'isLocal': isLocal,
        'thumbnailUrl': thumbnailUrl,
        'httpHeaders': httpHeaders,
      };
}

class CameraStreamPayload {
  const CameraStreamPayload({
    required this.streamUrl,
    this.subStreamUrl = '',
    this.streamType,
    this.httpHeaders = const <String, String>{},
  });

  final String streamUrl;
  final String subStreamUrl;
  final CameraStreamType? streamType;
  final Map<String, String> httpHeaders;
}

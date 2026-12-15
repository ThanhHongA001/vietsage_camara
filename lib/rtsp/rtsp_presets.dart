import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

enum CameraBrand {
  ezviz,
  imou,
  hikvision,
  dahua,
  tapo,
  yoosee,
  kbvision,
  xiaomi,
  custom;

  String get displayName {
    switch (this) {
      case CameraBrand.ezviz:
        return 'EZVIZ';
      case CameraBrand.imou:
        return 'Imou';
      case CameraBrand.hikvision:
        return 'Hikvision / HiLook';
      case CameraBrand.dahua:
        return 'Dahua';
      case CameraBrand.tapo:
        return 'TP-Link Tapo';
      case CameraBrand.yoosee:
        return 'Yoosee';
      case CameraBrand.kbvision:
        return 'KBVision';
      case CameraBrand.xiaomi:
        return 'Xiaomi / Yi';
      case CameraBrand.custom:
        return 'Khác (Tùy chỉnh)';
    }
  }
}

class RtspBrandPreset {
  const RtspBrandPreset({
    required this.brand,
    required this.defaultUsername,
    required this.defaultPort,
    required this.passwordHint,
    required this.helpNote,
    required this.mainPathBuilder,
    required this.subPathBuilder,
  });

  final CameraBrand brand;
  final String defaultUsername;
  final int defaultPort;
  final String passwordHint;
  final String helpNote;
  final String Function(int channel) mainPathBuilder;
  final String Function(int channel) subPathBuilder;

  String buildUrl({
    required String host,
    int? port,
    String username = '',
    String password = '',
    int channel = 1,
    bool subStream = false,
    String customPath = '',
  }) {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty) return '';

    final effectivePort = port ?? defaultPort;
    final auth = _buildAuthSegment(username.trim(), password);
    final rawPath = brand == CameraBrand.custom && customPath.trim().isNotEmpty
        ? customPath.trim()
        : (subStream ? subPathBuilder(channel) : mainPathBuilder(channel));
    final path = rawPath.startsWith('/') ? rawPath : '/$rawPath';

    return 'rtsp://$auth$cleanHost:$effectivePort$path';
  }

  static String _buildAuthSegment(String username, String password) {
    if (username.isEmpty && password.isEmpty) return '';
    final encodedUser = Uri.encodeComponent(username);
    if (password.isEmpty) {
      return '$encodedUser@';
    }
    final encodedPass = Uri.encodeComponent(password);
    return '$encodedUser:$encodedPass@';
  }

  static const Map<CameraBrand, RtspBrandPreset> presets = {
    CameraBrand.ezviz: RtspBrandPreset(
      brand: CameraBrand.ezviz,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mã xác thực 6 chữ in hoa dưới đáy cam',
      helpNote: 'Bật RTSP trong app EZVIZ (Cài đặt > Mạng cục bộ > RTSP).',
      mainPathBuilder: _ezvizMain,
      subPathBuilder: _ezvizSub,
    ),
    CameraBrand.imou: RtspBrandPreset(
      brand: CameraBrand.imou,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Safety Code (mã an toàn dưới đáy cam)',
      helpNote: 'Mật khẩu mặc định là mã Safety Code in trên tem camera Imou.',
      mainPathBuilder: _dahuaMain,
      subPathBuilder: _dahuaSub,
    ),
    CameraBrand.hikvision: RtspBrandPreset(
      brand: CameraBrand.hikvision,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu tài khoản admin / mã xác thực',
      helpNote: 'Kênh 1: /Streaming/Channels/101 (HD) và 102 (SD).',
      mainPathBuilder: _hikvisionMain,
      subPathBuilder: _hikvisionSub,
    ),
    CameraBrand.dahua: RtspBrandPreset(
      brand: CameraBrand.dahua,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu tài khoản quản trị Dahua',
      helpNote: 'Hỗ trợ cả camera đơn lẻ và đầu ghi NVR/DVR theo số kênh.',
      mainPathBuilder: _dahuaMain,
      subPathBuilder: _dahuaSub,
    ),
    CameraBrand.tapo: RtspBrandPreset(
      brand: CameraBrand.tapo,
      defaultUsername: '',
      defaultPort: 554,
      passwordHint: 'Mật khẩu Camera Account tạo trong app Tapo',
      helpNote:
          'Trong app Tapo: Cài đặt thiết bị > Nâng cao > Tài khoản Camera.',
      mainPathBuilder: _tapoMain,
      subPathBuilder: _tapoSub,
    ),
    CameraBrand.yoosee: RtspBrandPreset(
      brand: CameraBrand.yoosee,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu RTSP đặt trong app Yoosee',
      helpNote: 'Bật công tắc RTSP trong Cài đặt > Cài đặt kết nối của Yoosee.',
      mainPathBuilder: _yooseeMain,
      subPathBuilder: _yooseeSub,
    ),
    CameraBrand.kbvision: RtspBrandPreset(
      brand: CameraBrand.kbvision,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu camera / đầu ghi KBVision',
      helpNote: 'Dùng chuẩn RTSP realmonitor tương thích tốt qua TCP.',
      mainPathBuilder: _dahuaMain,
      subPathBuilder: _dahuaSub,
    ),
    CameraBrand.xiaomi: RtspBrandPreset(
      brand: CameraBrand.xiaomi,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu RTSP (nếu đã cấu hình)',
      helpNote: 'Dành cho camera Xiaomi/Yi đã bật firmware hoặc dịch vụ RTSP.',
      mainPathBuilder: _xiaomiMain,
      subPathBuilder: _xiaomiSub,
    ),
    CameraBrand.custom: RtspBrandPreset(
      brand: CameraBrand.custom,
      defaultUsername: 'admin',
      defaultPort: 554,
      passwordHint: 'Mật khẩu camera (nếu có)',
      helpNote: 'Nhập đường dẫn stream tùy chỉnh, ví dụ /live/ch0 hoặc /stream1.',
      mainPathBuilder: _customMain,
      subPathBuilder: _customSub,
    ),
  };

  static RtspBrandPreset of(CameraBrand brand) => presets[brand]!;

  static CameraBrand guessBrandFromText(String? text) {
    final lower = (text ?? '').toLowerCase();
    if (lower.contains('ezviz') || lower.contains('cs-c')) {
      return CameraBrand.ezviz;
    }
    if (lower.contains('imou') || lower.contains('ipc-a') || lower.contains('ipc-c')) {
      return CameraBrand.imou;
    }
    if (lower.contains('hikvision') || lower.contains('hilook') || lower.contains('ds-2')) {
      return CameraBrand.hikvision;
    }
    if (lower.contains('dahua') || lower.contains('dh-')) {
      return CameraBrand.dahua;
    }
    if (lower.contains('tapo') || lower.contains('tp-link') || lower.contains('tplink')) {
      return CameraBrand.tapo;
    }
    if (lower.contains('yoosee') || lower.contains('gwell')) {
      return CameraBrand.yoosee;
    }
    if (lower.contains('kbvision') || lower.contains('kx-')) {
      return CameraBrand.kbvision;
    }
    if (lower.contains('xiaomi') || lower.contains('mijia') || lower.contains('yi')) {
      return CameraBrand.xiaomi;
    }
    return CameraBrand.custom;
  }

  static String _ezvizMain(int ch) => '/h264/ch$ch/main/av_stream';
  static String _ezvizSub(int ch) => '/h264/ch$ch/sub/av_stream';
  static String _hikvisionMain(int ch) => '/Streaming/Channels/${ch}01';
  static String _hikvisionSub(int ch) => '/Streaming/Channels/${ch}02';
  static String _dahuaMain(int ch) => '/cam/realmonitor?channel=$ch&subtype=0';
  static String _dahuaSub(int ch) => '/cam/realmonitor?channel=$ch&subtype=1';
  static String _tapoMain(int ch) => '/stream1';
  static String _tapoSub(int ch) => '/stream2';
  static String _yooseeMain(int ch) => '/onvif1';
  static String _yooseeSub(int ch) => '/onvif2';
  static String _xiaomiMain(int ch) => '/live/ch00_1';
  static String _xiaomiSub(int ch) => '/live/ch00_0';
  static String _customMain(int ch) => '/stream1';
  static String _customSub(int ch) => '/stream2';
}

class RtspProbeResult {
  const RtspProbeResult({
    required this.isReachable,
    required this.isRtsp,
    required this.requiresAuth,
    required this.message,
    this.statusLine,
    this.serverHeader,
    this.latencyMs,
  });

  final bool isReachable;
  final bool isRtsp;
  final bool requiresAuth;
  final String message;
  final String? statusLine;
  final String? serverHeader;
  final int? latencyMs;
}

/// Kiem tra cong va phan hoi giao thuc RTSP (OPTIONS handshake) ma khong can mo trinh phat.
Future<RtspProbeResult> probeRtspConnection(
  String rtspUrl, {
  Duration timeout = const Duration(seconds: 4),
}) async {
  final uri = Uri.tryParse(rtspUrl.trim());
  if (uri == null || uri.host.isEmpty) {
    return const RtspProbeResult(
      isReachable: false,
      isRtsp: false,
      requiresAuth: false,
      message: 'Đường dẫn RTSP không hợp lệ.',
    );
  }

  final port = uri.hasPort ? uri.port : 554;
  final sw = Stopwatch()..start();
  Socket? socket;

  try {
    socket = await Socket.connect(uri.host, port, timeout: timeout);
    final sanitizedUri = uri.replace(userInfo: '');
    final request = 'OPTIONS $sanitizedUri RTSP/1.0\r\n'
        'CSeq: 1\r\n'
        'User-Agent: VietSageCamera/1.0\r\n\r\n';
    socket.add(utf8.encode(request));
    await socket.flush();

    final responseBytes = await socket
        .timeout(const Duration(seconds: 2))
        .first
        .catchError((_) => Uint8List(0));
    sw.stop();

    final responseText = utf8.decode(responseBytes, allowMalformed: true);
    final lines = responseText
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final statusLine = lines.isNotEmpty ? lines.first : null;
    String? serverHeader;
    for (final line in lines) {
      if (line.toLowerCase().startsWith('server:')) {
        serverHeader = line.substring(7).trim();
        break;
      }
    }

    final isRtsp =
        statusLine != null && statusLine.toUpperCase().startsWith('RTSP/');
    final requiresAuth =
        statusLine != null && statusLine.contains('401');

    if (isRtsp) {
      return RtspProbeResult(
        isReachable: true,
        isRtsp: true,
        requiresAuth: requiresAuth,
        statusLine: statusLine,
        serverHeader: serverHeader,
        latencyMs: sw.elapsedMilliseconds,
        message: requiresAuth
            ? 'Kết nối RTSP thành công (${sw.elapsedMilliseconds}ms) • Camera yêu cầu xác thực user/pass.'
            : 'Kết nối RTSP sẵn sàng (${sw.elapsedMilliseconds}ms)${serverHeader != null ? ' • $serverHeader' : ''}.',
      );
    }

    return RtspProbeResult(
      isReachable: true,
      isRtsp: false,
      requiresAuth: false,
      statusLine: statusLine,
      serverHeader: serverHeader,
      latencyMs: sw.elapsedMilliseconds,
      message:
          'Cổng $port đang mở (${sw.elapsedMilliseconds}ms), nhưng thiết bị chưa phản hồi header RTSP chuẩn.',
    );
  } on SocketException catch (e) {
    return RtspProbeResult(
      isReachable: false,
      isRtsp: false,
      requiresAuth: false,
      message: 'Không kết nối được tới ${uri.host}:$port (${e.message}).',
    );
  } on TimeoutException {
    return RtspProbeResult(
      isReachable: false,
      isRtsp: false,
      requiresAuth: false,
      message:
          'Quá thời gian kết nối tới ${uri.host}:$port. Kiểm tra cùng mạng Wi-Fi hoặc bật RTSP trên camera.',
    );
  } catch (e) {
    return RtspProbeResult(
      isReachable: false,
      isRtsp: false,
      requiresAuth: false,
      message: 'Lỗi kiểm tra RTSP: $e',
    );
  } finally {
    socket?.destroy();
  }
}

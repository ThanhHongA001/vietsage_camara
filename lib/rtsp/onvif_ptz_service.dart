import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

enum PtzDirection {
  up,
  down,
  left,
  right,
  zoomIn,
  zoomOut,
  home,
  stop,
}

class PtzCommandResult {
  const PtzCommandResult({
    required this.success,
    required this.message,
  });

  final bool success;
  final String message;
}

/// Dieu khien PTZ (Pan / Tilt / Zoom) cho camera IP gia dinh qua ONVIF SOAP
/// (lay truc tiep host/user/pass tu link RTSP cua camera).
class OnvifPtzService {
  OnvifPtzService({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;
  final Map<String, _OnvifEndpointInfo> _cachedEndpoints = {};

  Future<PtzCommandResult> sendCommand({
    required String rtspUrl,
    required PtzDirection direction,
    double speed = 0.5,
  }) async {
    final uri = Uri.tryParse(rtspUrl.trim());
    if (uri == null || uri.host.isEmpty) {
      return const PtzCommandResult(
        success: false,
        message: 'Camera chưa có địa chỉ IP RTSP hợp lệ để điều khiển PTZ.',
      );
    }

    final host = uri.host;
    String username = '';
    String password = '';
    if (uri.userInfo.isNotEmpty) {
      final parts = uri.userInfo.split(':');
      username = Uri.decodeComponent(parts.first);
      if (parts.length > 1) {
        password = Uri.decodeComponent(parts.sublist(1).join(':'));
      }
    }

    final endpoint = await _resolveEndpoint(host, username, password);
    if (endpoint == null) {
      return PtzCommandResult(
        success: false,
        message:
            'Không kết nối được dịch vụ ONVIF PTZ trên $host (kiểm tra đã bật ONVIF trên camera).',
      );
    }

    final body = _buildPtzSoap(
      profileToken: endpoint.profileToken,
      direction: direction,
      speed: speed.clamp(0.1, 1.0),
      username: username,
      password: password,
    );

    try {
      final res = await _client
          .post(
            Uri.parse(endpoint.ptzUrl),
            headers: const {
              'Content-Type': 'application/soap+xml; charset=utf-8',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return const PtzCommandResult(
          success: true,
          message: 'Đã gửi lệnh PTZ tới camera.',
        );
      }

      if (res.statusCode == 401) {
        return const PtzCommandResult(
          success: false,
          message: 'Camera từ chối PTZ (401): kiểm tra tài khoản/mật khẩu ONVIF.',
        );
      }

      return PtzCommandResult(
        success: false,
        message: 'Camera phản hồi PTZ HTTP ${res.statusCode}.',
      );
    } on TimeoutException {
      return const PtzCommandResult(
        success: false,
        message: 'Quá thời gian gửi lệnh PTZ tới camera.',
      );
    } catch (e) {
      return PtzCommandResult(
        success: false,
        message: 'Lỗi gửi lệnh PTZ: $e',
      );
    }
  }

  Future<_OnvifEndpointInfo?> _resolveEndpoint(
    String host,
    String username,
    String password,
  ) async {
    if (_cachedEndpoints.containsKey(host)) {
      return _cachedEndpoints[host];
    }

    // Cac cong ONVIF pho bien tren camera gia dinh (80, 8000, 8899, 5000, 2020)
    const ports = [80, 8000, 8899, 2020, 5000];
    for (final port in ports) {
      final mediaUrl = 'http://$host:$port/onvif/media_service';
      final ptzUrl = 'http://$host:$port/onvif/ptz_service';
      try {
        final soap = _wrapSoap(
          username: username,
          password: password,
          body: '<trt:GetProfiles xmlns:trt="http://www.onvif.org/ver10/media/wsdl"/>',
        );
        final res = await _client
            .post(
              Uri.parse(mediaUrl),
              headers: const {
                'Content-Type': 'application/soap+xml; charset=utf-8',
              },
              body: soap,
            )
            .timeout(const Duration(milliseconds: 900));

        if (res.statusCode == 200 || res.statusCode == 401) {
          final tokenMatch = RegExp(
            r'Profiles[^>]*token="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(res.body);
          final info = _OnvifEndpointInfo(
            ptzUrl: ptzUrl,
            profileToken: tokenMatch?.group(1) ?? 'Profile_1',
          );
          _cachedEndpoints[host] = info;
          return info;
        }
      } catch (_) {}
    }

    // Fallback mac dinh cong 80
    final fallback = _OnvifEndpointInfo(
      ptzUrl: 'http://$host:80/onvif/ptz_service',
      profileToken: 'Profile_1',
    );
    _cachedEndpoints[host] = fallback;
    return fallback;
  }

  static String _buildPtzSoap({
    required String profileToken,
    required PtzDirection direction,
    required double speed,
    required String username,
    required String password,
  }) {
    final s = speed.toStringAsFixed(2);
    String body;

    switch (direction) {
      case PtzDirection.stop:
        body = '''
<tptz:Stop xmlns:tptz="http://www.onvif.org/ver20/ptz/wsdl">
  <tptz:ProfileToken>$profileToken</tptz:ProfileToken>
  <tptz:PanTilt>true</tptz:PanTilt>
  <tptz:Zoom>true</tptz:Zoom>
</tptz:Stop>''';
      case PtzDirection.home:
        body = '''
<tptz:GotoHomePosition xmlns:tptz="http://www.onvif.org/ver20/ptz/wsdl">
  <tptz:ProfileToken>$profileToken</tptz:ProfileToken>
</tptz:GotoHomePosition>''';
      case PtzDirection.up:
      case PtzDirection.down:
      case PtzDirection.left:
      case PtzDirection.right:
      case PtzDirection.zoomIn:
      case PtzDirection.zoomOut:
        final x = direction == PtzDirection.right
            ? s
            : (direction == PtzDirection.left ? '-$s' : '0');
        final y = direction == PtzDirection.up
            ? s
            : (direction == PtzDirection.down ? '-$s' : '0');
        final z = direction == PtzDirection.zoomIn
            ? s
            : (direction == PtzDirection.zoomOut ? '-$s' : '0');
        body = '''
<tptz:ContinuousMove xmlns:tptz="http://www.onvif.org/ver20/ptz/wsdl" xmlns:tt="http://www.onvif.org/ver10/schema">
  <tptz:ProfileToken>$profileToken</tptz:ProfileToken>
  <tptz:Velocity>
    <tt:PanTilt x="$x" y="$y"/>
    <tt:Zoom x="$z"/>
  </tptz:Velocity>
</tptz:ContinuousMove>''';
    }

    return _wrapSoap(username: username, password: password, body: body);
  }

  static String _wrapSoap({
    required String username,
    required String password,
    required String body,
  }) {
    var header = '';
    if (username.isNotEmpty) {
      final rnd = Random.secure();
      final nonceBytes = List<int>.generate(16, (_) => rnd.nextInt(256));
      final nonceB64 = base64Encode(nonceBytes);
      final created = DateTime.now().toUtc().toIso8601String();
      final digestBytes = sha1.convert([
        ...nonceBytes,
        ...utf8.encode(created),
        ...utf8.encode(password),
      ]).bytes;
      final digestB64 = base64Encode(digestBytes);

      header = '''
  <s:Header>
    <Security s:mustUnderstand="1" xmlns="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-wssecurity-secext-1.0.xsd">
      <UsernameToken>
        <Username>$username</Username>
        <Password Type="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-username-token-profile-1.0#PasswordDigest">$digestB64</Password>
        <Nonce EncodingType="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-soap-message-security-1.0#Base64Binary">$nonceB64</Nonce>
        <Created xmlns="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-wssecurity-utility-1.0.xsd">$created</Created>
      </UsernameToken>
    </Security>
  </s:Header>''';
    }

    return '''<?xml version="1.0" encoding="UTF-8"?>
<s:Envelope xmlns:s="http://www.w3.org/2003/05/soap-envelope">
$header
  <s:Body>
    $body
  </s:Body>
</s:Envelope>''';
  }

  void dispose() {
    _client.close();
  }
}

class _OnvifEndpointInfo {
  const _OnvifEndpointInfo({
    required this.ptzUrl,
    required this.profileToken,
  });

  final String ptzUrl;
  final String profileToken;
}

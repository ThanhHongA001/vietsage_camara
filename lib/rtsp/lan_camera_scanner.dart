import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'rtsp_presets.dart';

class DiscoveredCamera {
  const DiscoveredCamera({
    required this.ip,
    this.rtspPort = 554,
    this.name = '',
    this.manufacturer = '',
    this.model = '',
    this.onvifUrl,
    this.serverBanner,
    this.suggestedBrand = CameraBrand.custom,
    this.fromOnvif = false,
    this.fromPortScan = false,
  });

  final String ip;
  final int rtspPort;
  final String name;
  final String manufacturer;
  final String model;
  final String? onvifUrl;
  final String? serverBanner;
  final CameraBrand suggestedBrand;
  final bool fromOnvif;
  final bool fromPortScan;

  String get displayTitle {
    if (name.trim().isNotEmpty) return name.trim();
    if (model.trim().isNotEmpty) return model.trim();
    if (suggestedBrand != CameraBrand.custom) {
      return 'Camera ${suggestedBrand.displayName}';
    }
    return 'Camera RTSP ($ip)';
  }

  String get subtitle {
    final parts = <String>[
      '$ip:$rtspPort',
      if (manufacturer.isNotEmpty) manufacturer,
      if (serverBanner != null && serverBanner!.isNotEmpty) serverBanner!,
      if (fromOnvif) 'ONVIF',
      if (fromPortScan) 'RTSP',
    ];
    return parts.join(' • ');
  }

  DiscoveredCamera merge(DiscoveredCamera other) {
    final mergedBrand = suggestedBrand != CameraBrand.custom
        ? suggestedBrand
        : other.suggestedBrand;
    return DiscoveredCamera(
      ip: ip,
      rtspPort: fromPortScan ? rtspPort : other.rtspPort,
      name: name.isNotEmpty ? name : other.name,
      manufacturer:
          manufacturer.isNotEmpty ? manufacturer : other.manufacturer,
      model: model.isNotEmpty ? model : other.model,
      onvifUrl: onvifUrl ?? other.onvifUrl,
      serverBanner: serverBanner ?? other.serverBanner,
      suggestedBrand: mergedBrand,
      fromOnvif: fromOnvif || other.fromOnvif,
      fromPortScan: fromPortScan || other.fromPortScan,
    );
  }
}

class LanScanProgress {
  const LanScanProgress({
    required this.cameras,
    required this.scannedHosts,
    required this.totalHosts,
    required this.isDone,
    required this.statusMessage,
    this.localSubnet,
  });

  final List<DiscoveredCamera> cameras;
  final int scannedHosts;
  final int totalHosts;
  final bool isDone;
  final String statusMessage;
  final String? localSubnet;

  double get progress =>
      totalHosts > 0 ? (scannedHosts / totalHosts).clamp(0.0, 1.0) : 0.0;
}

/// Quet camera IP gia dinh trong cung mang Wi-Fi bang 2 co che song song:
/// 1) ONVIF WS-Discovery (UDP multicast 239.255.255.250:3702)
/// 2) Quet cong RTSP 554 (va 8554) tren dai /24 cua mang LAN hien tai.
class LanCameraScanner {
  static const String _wsDiscoveryGroup = '239.255.255.250';
  static const int _wsDiscoveryPort = 3702;

  Stream<LanScanProgress> scan({
    Duration onvifDuration = const Duration(seconds: 4),
    Duration portTimeout = const Duration(milliseconds: 420),
    int concurrency = 32,
  }) {
    late StreamController<LanScanProgress> controller;
    var cancelled = false;
    RawDatagramSocket? udpSocket;

    controller = StreamController<LanScanProgress>(
      onCancel: () {
        cancelled = true;
        udpSocket?.close();
      },
    );

    Future<void> run() async {
      final found = <String, DiscoveredCamera>{};
      var scanned = 0;
      var total = 254;
      String? subnet;

      void emit(String status, {bool done = false}) {
        if (cancelled || controller.isClosed) return;
        final list = found.values.toList()
          ..sort((a, b) => _ipSortKey(a.ip).compareTo(_ipSortKey(b.ip)));
        controller.add(
          LanScanProgress(
            cameras: list,
            scannedHosts: scanned,
            totalHosts: total,
            isDone: done,
            statusMessage: status,
            localSubnet: subnet,
          ),
        );
      }

      void upsert(DiscoveredCamera cam) {
        final existing = found[cam.ip];
        found[cam.ip] = existing == null ? cam : existing.merge(cam);
      }

      emit('Đang dò tìm mạng Wi-Fi cục bộ và gửi lệnh ONVIF...');

      // 1) Tim IP LAN cua thiet bi
      final localIp = await _findLocalIpv4();
      if (localIp != null) {
        final parts = localIp.split('.');
        if (parts.length == 4) {
          subnet = '${parts[0]}.${parts[1]}.${parts[2]}';
        }
      }

      // 2) Chay ONVIF WS-Discovery song song
      final onvifFuture = _runOnvifDiscovery(
        duration: onvifDuration,
        onSocketCreated: (s) => udpSocket = s,
        isCancelled: () => cancelled,
        onCameraFound: (cam) {
          upsert(cam);
          emit('Đã tìm thấy ${found.length} camera (ONVIF)...');
        },
      );

      // 3) Quet cong RTSP tren mang LAN /24
      if (subnet == null) {
        total = 0;
        emit('Đang quét ONVIF (không xác định được dải IP LAN)...');
        await onvifFuture;
      } else {
        final targetIps = <String>[
          for (var i = 1; i <= 254; i++)
            if ('$subnet.$i' != localIp) '$subnet.$i',
        ];
        total = targetIps.length;
        emit('Đang quét dải $subnet.1-254 (ONVIF + cổng RTSP 554)...');

        final portScanFuture = _scanSubnetRtsp(
          ips: targetIps,
          portTimeout: portTimeout,
          concurrency: concurrency,
          isCancelled: () => cancelled,
          onHostScanned: (cam) {
            scanned++;
            if (cam != null) {
              upsert(cam);
            }
            if (cam != null || scanned % 16 == 0 || scanned == total) {
              emit(
                'Đã quét $scanned/$total thiết bị trong $subnet.x • Tìm thấy ${found.length} camera',
              );
            }
          },
        );

        await Future.wait([onvifFuture, portScanFuture]);
      }

      emit(
        found.isEmpty
            ? 'Quét xong. Không thấy camera RTSP/ONVIF nào mở cổng 554 trong mạng hiện tại.'
            : 'Quét xong! Tìm thấy ${found.length} camera trong mạng Wi-Fi.',
        done: true,
      );

      if (!controller.isClosed) {
        await controller.close();
      }
    }

    run();
    return controller.stream;
  }

  Future<String?> _findLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') || ip.startsWith('10.')) {
            return ip;
          }
          if (ip.startsWith('172.')) {
            fallback ??= ip;
          }
        }
      }
      return fallback;
    } catch (_) {
      return null;
    }
  }

  Future<void> _runOnvifDiscovery({
    required Duration duration,
    required void Function(RawDatagramSocket) onSocketCreated,
    required bool Function() isCancelled,
    required void Function(DiscoveredCamera) onCameraFound,
  }) async {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      onSocketCreated(socket);

      final messageId =
          'uuid:vietsage-${DateTime.now().millisecondsSinceEpoch}';
      final probeXml = '''<?xml version="1.0" encoding="UTF-8"?>
<e:Envelope xmlns:e="http://www.w3.org/2003/05/soap-envelope"
            xmlns:w="http://schemas.xmlsoap.org/ws/2004/08/addressing"
            xmlns:d="http://schemas.xmlsoap.org/ws/2005/04/discovery"
            xmlns:dn="http://www.onvif.org/ver10/network/wsdl">
  <e:Header>
    <w:MessageID>$messageId</w:MessageID>
    <w:To>urn:schemas-xmlsoap-org:ws:2005:04:discovery</w:To>
    <w:Action>http://schemas.xmlsoap.org/ws/2005/04/discovery/Probe</w:Action>
  </e:Header>
  <e:Body>
    <d:Probe>
      <d:Types>dn:NetworkVideoTransmitter</d:Types>
    </d:Probe>
  </e:Body>
</e:Envelope>''';

      final data = utf8.encode(probeXml);
      final target = InternetAddress(_wsDiscoveryGroup);
      socket.send(data, target, _wsDiscoveryPort);
      // Gui lap lai sau 700ms vi UDP co the rot goi tren Wi-Fi gia dinh.
      Timer(const Duration(milliseconds: 700), () {
        if (!isCancelled()) {
          try {
            socket?.send(data, target, _wsDiscoveryPort);
          } catch (_) {}
        }
      });

      final completer = Completer<void>();
      late StreamSubscription<RawSocketEvent> sub;
      sub = socket.listen(
        (event) {
          if (event != RawSocketEvent.read || isCancelled()) return;
          final datagram = socket?.receive();
          if (datagram == null) return;
          final xml = utf8.decode(datagram.data, allowMalformed: true);
          final parsed = parseOnvifProbeMatch(
            xml,
            fallbackIp: datagram.address.address,
          );
          if (parsed != null) {
            onCameraFound(parsed);
          }
        },
        onError: (_) {},
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
      );

      await Future.any([
        Future<void>.delayed(duration),
        completer.future,
      ]);
      await sub.cancel();
    } catch (_) {
      // Bo qua neu thiet bi/mang chan UDP multicast, van con quet cong LAN.
    } finally {
      socket?.close();
    }
  }

  Future<void> _scanSubnetRtsp({
    required List<String> ips,
    required Duration portTimeout,
    required int concurrency,
    required bool Function() isCancelled,
    required void Function(DiscoveredCamera? camera) onHostScanned,
  }) async {
    var cursor = 0;

    Future<void> worker() async {
      while (!isCancelled()) {
        final idx = cursor++;
        if (idx >= ips.length) break;
        final ip = ips[idx];
        final found = await _probeHostRtsp(ip, portTimeout);
        if (!isCancelled()) {
          onHostScanned(found);
        }
      }
    }

    final workers = List.generate(
      concurrency.clamp(1, 64),
      (_) => worker(),
    );
    await Future.wait(workers);
  }

  Future<DiscoveredCamera?> _probeHostRtsp(
    String ip,
    Duration timeout,
  ) async {
    for (final port in const [554, 8554]) {
      Socket? socket;
      try {
        socket = await Socket.connect(ip, port, timeout: timeout);
        // Thu doc nhanh banner RTSP OPTIONS
        String? serverBanner;
        try {
          socket.add(
            utf8.encode(
              'OPTIONS rtsp://$ip:$port/ RTSP/1.0\r\nCSeq: 1\r\n\r\n',
            ),
          );
          await socket.flush();
          final bytes = await socket
              .timeout(const Duration(milliseconds: 350))
              .first
              .catchError((_) => Uint8List(0));
          if (bytes.isNotEmpty) {
            final text = utf8.decode(bytes, allowMalformed: true);
            for (final line in text.split(RegExp(r'\r?\n'))) {
              if (line.toLowerCase().startsWith('server:')) {
                serverBanner = line.substring(7).trim();
                break;
              }
            }
          }
        } catch (_) {}

        final brand = RtspBrandPreset.guessBrandFromText(serverBanner);
        return DiscoveredCamera(
          ip: ip,
          rtspPort: port,
          serverBanner: serverBanner,
          suggestedBrand: brand,
          fromPortScan: true,
        );
      } catch (_) {
        // Cong dong hoac timeout
      } finally {
        socket?.destroy();
      }
    }
    return null;
  }

  static DiscoveredCamera? parseOnvifProbeMatch(
    String xml, {
    required String fallbackIp,
  }) {
    if (!xml.toLowerCase().contains('probematch')) return null;

    final xaddrsMatch = RegExp(
      r'<[^:>]*:?XAddrs>([^<]+)</[^:>]*:?XAddrs>',
      caseSensitive: false,
    ).firstMatch(xml);
    final scopesMatch = RegExp(
      r'<[^:>]*:?Scopes>([^<]+)</[^:>]*:?Scopes>',
      caseSensitive: false,
    ).firstMatch(xml);

    final xaddrs = xaddrsMatch?.group(1)?.trim() ?? '';
    final scopes = scopesMatch?.group(1)?.trim() ?? '';

    var ip = fallbackIp;
    String? onvifUrl;
    for (final token in xaddrs.split(RegExp(r'\s+'))) {
      final uri = Uri.tryParse(token);
      if (uri != null && uri.host.isNotEmpty) {
        onvifUrl ??= token;
        if (InternetAddress.tryParse(uri.host)?.type ==
            InternetAddressType.IPv4) {
          ip = uri.host;
          break;
        }
      }
    }

    String extractScope(String prefix) {
      for (final token in scopes.split(RegExp(r'\s+'))) {
        final lower = token.toLowerCase();
        final idx = lower.indexOf(prefix.toLowerCase());
        if (idx >= 0) {
          final raw = token.substring(idx + prefix.length);
          return Uri.decodeComponent(raw).trim();
        }
      }
      return '';
    }

    final hardware = extractScope('/hardware/');
    final name = extractScope('/name/');
    final combined = '$name $hardware $scopes $xaddrs';
    final brand = RtspBrandPreset.guessBrandFromText(combined);

    return DiscoveredCamera(
      ip: ip,
      rtspPort: 554,
      name: name,
      model: hardware,
      manufacturer: brand != CameraBrand.custom ? brand.displayName : '',
      onvifUrl: onvifUrl,
      suggestedBrand: brand,
      fromOnvif: true,
    );
  }

  static int _ipSortKey(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return 0;
    var value = 0;
    for (final p in parts) {
      value = (value << 8) + (int.tryParse(p) ?? 0);
    }
    return value;
  }
}

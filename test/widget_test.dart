import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietsage_camara/ai/ai_models.dart';
import 'package:vietsage_camara/ai/cloud_vision_service.dart';
import 'package:vietsage_camara/ai/motion_and_face_utils.dart';
import 'package:vietsage_camara/api/camera_recording_store.dart';
import 'package:vietsage_camara/api/model/camera_model.dart';
import 'package:vietsage_camara/auth/auth_store.dart';
import 'package:vietsage_camara/identity/document_parser.dart';
import 'package:vietsage_camara/identity/identity_models.dart';
import 'package:vietsage_camara/identity/identity_verifier.dart';
import 'package:vietsage_camara/main.dart';
import 'package:vietsage_camara/rtsp/lan_camera_scanner.dart';
import 'package:vietsage_camara/rtsp/rtsp_presets.dart';
import 'package:vietsage_camara/ui/resources/app_resources.dart';
import 'package:vietsage_camara/updater/app_update_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Hiển thị màn hình chính, nút quét Wi-Fi và nạp cam demo HLS',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const VietSageCameraApp(autoLoadCameras: false, requireAuth: false),
    );

    expect(find.text(AppStrings.homeTitle), findsOneWidget);
    expect(find.text(AppStrings.emptyCameraTitle), findsOneWidget);
    expect(find.text(AppStrings.actionScanLan), findsOneWidget);

    await tester.tap(find.text(AppStrings.actionLoadDemo));
    await tester.pumpAndSettle();

    expect(find.text('Cam 01 - Sảnh lễ tân (Demo HLS)'), findsOneWidget);
    expect(find.text('Cam 02 - Bãi giữ xe (Demo HLS)'), findsOneWidget);
  });

  test('Tự động nhận diện định dạng luồng từ URL', () {
    expect(
      CameraStreamType.detectFromUrl('rtsp://192.168.1.10:554/stream1'),
      CameraStreamType.rtsp,
    );
    expect(
      CameraStreamType.detectFromUrl('https://vietsage.com/live/cam1.m3u8'),
      CameraStreamType.hls,
    );
    expect(
      CameraStreamType.detectFromUrl('https://vietsage.com/player/cam1'),
      CameraStreamType.webview,
    );
  });

  test('Tạo link RTSP chuẩn theo hãng và mã hóa ký tự đặc biệt mật khẩu', () {
    final ezviz = RtspBrandPreset.of(CameraBrand.ezviz);
    expect(
      ezviz.buildUrl(
        host: '192.168.1.50',
        username: 'admin',
        password: 'P@ss#1',
      ),
      'rtsp://admin:P%40ss%231@192.168.1.50:554/h264/ch1/main/av_stream',
    );

    final hik = RtspBrandPreset.of(CameraBrand.hikvision);
    expect(
      hik.buildUrl(
        host: '192.168.1.64',
        username: 'admin',
        password: '123',
        channel: 2,
        subStream: true,
      ),
      'rtsp://admin:123@192.168.1.64:554/Streaming/Channels/202',
    );
  });

  test('Phân tích gói tin ONVIF ProbeMatch tìm IP và đoán hãng', () {
    const sampleXml = '''
<s:Envelope xmlns:s="http://www.w3.org/2003/05/soap-envelope">
  <s:Body>
    <d:ProbeMatches xmlns:d="http://schemas.xmlsoap.org/ws/2005/04/discovery">
      <d:ProbeMatch>
        <d:Scopes>onvif://www.onvif.org/hardware/IPC-A22EP onvif://www.onvif.org/name/Imou%20Ranger%202</d:Scopes>
        <d:XAddrs>http://192.168.1.88:80/onvif/device_service</d:XAddrs>
      </d:ProbeMatch>
    </d:ProbeMatches>
  </s:Body>
</s:Envelope>
''';
    final cam = LanCameraScanner.parseOnvifProbeMatch(
      sampleXml,
      fallbackIp: '192.168.1.1',
    );
    expect(cam, isNotNull);
    expect(cam!.ip, '192.168.1.88');
    expect(cam.suggestedBrand, CameraBrand.imou);
    expect(cam.name, 'Imou Ranger 2');
    expect(cam.fromOnvif, isTrue);
  });

  test('Nhận diện biển số xe Việt Nam từ chuỗi OCR (1 dòng và 2 dòng)', () {
    final plates = VietnamLicensePlateParser.extractPlates(
      'Xe vào cổng 30A-123.45 và xe máy\n29B1\n456.78 lúc 17h',
    );
    expect(plates, containsAll(['30A-123.45', '29B1-456.78']));
  });

  test('Phát hiện chuyển động giữa 2 khung hình', () {
    final detector = MotionDetector();
    final frame1 = img.Image(width: 128, height: 72);
    img.fill(frame1, color: img.ColorRgb8(20, 20, 20));

    // Khung dau tien lam baseline -> 0%
    expect(detector.computeMotionPercent(frame1), 0.0);
    // Khung giong het -> 0%
    expect(detector.computeMotionPercent(frame1), 0.0);

    // Khung thay doi manh -> > 50%
    final frame2 = img.Image(width: 128, height: 72);
    img.fill(frame2, color: img.ColorRgb8(220, 220, 220));
    expect(detector.computeMotionPercent(frame2), greaterThan(90.0));
  });

  test('So khớp đặc trưng khuôn mặt trả về độ tương đồng cao cho ảnh giống nhau',
      () {
    final faceImg = img.Image(width: 64, height: 64);
    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        faceImg.setPixelRgb(x, y, x * 3, y * 3, 120);
      }
    }
    final sig1 = FaceDescriptorUtils.extractSignatureFromImage(faceImg);
    final sig2 = FaceDescriptorUtils.extractSignatureFromImage(faceImg);
    expect(FaceDescriptorUtils.cosineSimilarity(sig1, sig2), closeTo(1.0, 1e-4));
  });

  test('Phân tích JSON trả về từ Cloud Vision (kể cả bọc markdown)', () {
    const raw = '''```json
{
  "summary": "Có 1 người đứng trước cổng và 1 ô tô đỗ sát lề.",
  "objects": ["Người", "Ô tô"],
  "licensePlates": ["30A-123.45"],
  "alertLevel": "attention",
  "alertReason": "Phát hiện người lạ đứng trước cửa quá lâu"
}
```''';
    final parsed = CloudVisionService.parseAnalysisJson(raw);
    expect(parsed.severity, AlertSeverity.attention);
    expect(parsed.objects, ['Người', 'Ô tô']);
    expect(parsed.licensePlates, ['30A-123.45']);
    expect(parsed.alertReason, contains('người lạ'));
  });

  test('Bóc tách chuẩn QR CCCD Việt Nam & tính tuổi / hạn sử dụng', () {
    const qr =
        '001099012345|012345678|NGUYEN VAN AN|15051999|Nam|Cau Giay, Ha Noi|10012022';
    final doc = IdentityDocumentParser.parseQrPayload(qr);
    expect(doc, isNotNull);
    expect(doc!.documentType, IdentityDocumentType.cccd);
    expect(doc.documentNumber, '001099012345');
    expect(doc.oldIdNumber, '012345678');
    expect(doc.fullName, 'NGUYEN VAN AN');
    expect(doc.formattedDob, '15/05/1999');
    expect(doc.gender, 'Nam');
    expect(doc.expiryDate?.year, 2024); // Cap nam 22 tuoi -> moc 25 tuoi (2024)
  });

  test('Bóc tách MRZ Hộ chiếu chuẩn ICAO 9303 và kiểm tra checksum', () {
    // Check digits tinh theo trong so 7-3-1:
    // C1234567< -> 9, 950820 -> 6, 300820 -> 4
    const mrz = 'P<VNMTRAN<<THI<BINH<<<<<<<<<<<<<<<<<<<<<<<<<\n'
        'C1234567<9VNM9508206F3008204<<<<<<<<<<<<<<00';
    final doc = IdentityDocumentParser.parsePassportMrz(mrz);
    expect(doc, isNotNull);
    expect(doc!.documentType, IdentityDocumentType.passport);
    expect(doc.documentNumber, 'C1234567');
    expect(doc.fullName, 'TRAN THI BINH');
    expect(doc.nationality, 'VNM');
    expect(doc.gender, 'Nữ');
    expect(doc.formattedDob, '20/08/1995');
    expect(doc.formattedExpiryDate, '20/08/2030');
  });

  test('Kiểm tra cảnh báo Danh sách đen, giấy tờ hết hạn và dưới 18 tuổi', () {
    final doc = IdentityDocumentParser.parseQrPayload(
      '079211005678||LE MINH KHOI|20102011|Nam|Quan 1, TP HCM|15052025',
    )!;
    final blacklistProfile = IdentityProfileModel(
      id: 'p1',
      documentType: IdentityDocumentType.cccd,
      documentNumber: '079211005678',
      fullName: 'LE MINH KHOI',
      status: IdentityProfileStatus.blacklisted,
      note: 'Vi phạm nội quy',
      createdAt: DateTime(2026, 1, 1),
    );

    final report = IdentityVerifier.verify(
      document: doc,
      existingProfiles: [blacklistProfile],
      now: DateTime(2026, 12, 13),
    );

    expect(report.overallLevel, VerificationLevel.blocked);
    expect(report.issues.any((i) => i.code == 'BLACKLISTED'), isTrue);
    expect(report.issues.any((i) => i.code == 'UNDER_18'), isTrue);
  });

  test('Phân quyền Camera chỉ dành cho Chủ khách sạn tenant@vietsage.vn',
      () async {
    final owner = await AuthStore.instance.login(
      email: 'tenant@vietsage.vn',
      password: 'secret',
    );
    expect(owner.canAccessCamera, isTrue);
    expect(owner.role, UserRole.hotelOwner);

    final staff = await AuthStore.instance.login(
      email: 'staff@vietsage.vn',
      password: 'secret',
    );
    expect(staff.canAccessCamera, isFalse);
    expect(staff.role, UserRole.staff);
  });

  test('Đoạn ghi hình Timeline kiểm tra đúng khoảng thời gian phát lại', () {
    final start = DateTime(2026, 12, 14, 18, 40, 0);
    final end = DateTime(2026, 12, 14, 18, 50, 17);
    final seg = CameraRecordingSegment(
      id: 'rec_1',
      cameraId: 'cam_1',
      startTime: start,
      endTime: end,
      type: RecordingSegmentType.manualRecord,
      streamUrl: 'https://example.com/rec.m3u8',
    );
    expect(seg.containsTime(DateTime(2026, 12, 14, 18, 45, 0)), isTrue);
    expect(seg.containsTime(DateTime(2026, 12, 14, 19, 0, 0)), isFalse);
    expect(seg.isPlayable, isTrue);
  });

  test('So sánh phiên bản SemVer và đọc bản phát hành GitHub Release', () {
    expect(AppUpdateService.compareVersions('1.0.1', '1.0.0'), greaterThan(0));
    expect(AppUpdateService.compareVersions('v1.0.10', 'v1.0.2'), greaterThan(0));
    expect(AppUpdateService.compareVersions('1.0.0', '1.0.0'), 0);
    expect(AppUpdateService.compareVersions('1.0.0', '1.1.0'), lessThan(0));

    final info = AppUpdateService.parseGitHubRelease(
      {
        'tag_name': 'v1.0.2',
        'name': 'VietSage Camera v1.0.2',
        'body': '- Sửa lỗi RTSP\n- Tối ưu Timeline',
        'html_url': 'https://github.com/ThanhHongA001/vietsage_camara/releases/tag/v1.0.2',
        'assets': [
          {
            'name': 'vietsage-camera-v1.0.2-release.apk',
            'size': 52428800,
            'browser_download_url':
                'https://github.com/ThanhHongA001/vietsage_camara/releases/download/v1.0.2/vietsage-camera-v1.0.2-release.apk',
          },
        ],
      },
      currentVersion: '1.0.0',
    );
    expect(info.hasUpdate, isTrue);
    expect(info.hasApkAsset, isTrue);
    expect(info.latestVersion, '1.0.2');
    expect(info.apkFileName, 'vietsage-camera-v1.0.2-release.apk');
  });
}

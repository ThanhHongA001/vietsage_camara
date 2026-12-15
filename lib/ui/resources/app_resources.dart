import 'package:flutter/material.dart';

/// File quản lý tập trung toàn bộ tài nguyên giao diện:
/// màu sắc (AppColors), chuỗi hiển thị (AppStrings),
/// kích thước/bo góc (AppDimens), biểu tượng (AppIcons) và kiểu chữ/Theme (AppStyles).

class AppColors {
  AppColors._();

  static const Color brand = Color(0xFF0F766E);
  static const Color brandDark = Color(0xFF115E59);
  static const Color brandLight = Color(0xFFCCFBF1);

  static const Color background = Color(0xFFEAEFF5);
  static const Color surface = Color(0xFFF4F7F6);
  static const Color cardBg = Colors.white;
  static const Color playerBg = Color(0xFF0B1120);
  static const Color playerOverlay = Color(0x99000000);

  static const Color textDark = Color(0xFF0F172A);
  static const Color textBody = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textLight = Color(0xFF94A3B8);

  static const Color border = Color(0xFFD7E3E0);
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFFDCFCE7);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerLight = Color(0xFFFEE2E2);
  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFFDBEAFE);
}

class AppStrings {
  AppStrings._();

  static const String appTitle = 'VietSage Camera';
  static const String homeTitle = 'VietSage Camera';
  static const String homeSubtitle = 'RTSP Gia đình • AI Quét & Nhận diện';

  static const String searchHint = 'Tìm tên camera hoặc khu vực...';
  static const String filterAll = 'Tất cả';
  static const String filterOnline = 'Trực tuyến';
  static const String filterOffline = 'Ngoại tuyến';

  static const String viewModeList = 'Danh sách';
  static const String viewModeGrid = 'Lưới 2x2';

  static const String statusOnline = 'Trực tuyến';
  static const String statusOffline = 'Ngoại tuyến';
  static const String statusConnecting = 'Đang kết nối...';
  static const String statusPlaying = 'Đang phát trực tiếp';
  static const String badgeLive = 'LIVE';
  static const String badgeHd = 'HD (Chính)';
  static const String badgeSd = 'SD (Phụ)';
  static const String badgeLocal = 'Trên máy';
  static const String badgeServer = 'VietSage';

  static const String actionRefresh = 'Tải lại';
  static const String actionRetry = 'Thử lại';
  static const String actionAddCamera = 'Thêm camera';
  static const String actionEdit = 'Sửa';
  static const String actionDelete = 'Xóa';
  static const String actionSave = 'Lưu';
  static const String actionCancel = 'Hủy';
  static const String actionLoadDemo = 'Nạp cam demo HLS';
  static const String actionScanLan = 'Quét Wi-Fi (ONVIF/RTSP)';
  static const String actionAiSettings = 'Cài đặt AI';
  static const String actionEventHistory = 'Nhật ký AI';
  static const String actionServerSettings = 'Kết nối VietSage';
  static const String actionSyncServer = 'Đồng bộ từ VietSage';
  static const String actionMute = 'Tắt tiếng';
  static const String actionUnmute = 'Bật tiếng';
  static const String actionReconnect = 'Kết nối lại';
  static const String actionSnapshot = 'Chụp ảnh';
  static const String actionFullscreen = 'Toàn màn hình';
  static const String actionExitFullscreen = 'Thu nhỏ';

  static const String emptyCameraTitle = 'Chưa có camera nào';
  static const String emptyCameraSubtitle =
      'Bấm "Thêm camera" để nhập link RTSP / HLS / WebView, hoặc nạp cam demo để test phát video trực tiếp ngay.';
  static const String gridEmptySubtitle =
      'Chưa có camera trực tuyến để phát ở chế độ lưới.';

  static const String streamConnecting = 'Đang kết nối luồng video...';
  static const String streamOfflineMessage =
      'Camera đang ngoại tuyến, không thể phát trực tiếp.';
  static const String streamEmptyUrlMessage =
      'Camera chưa có đường dẫn luồng stream.';
  static const String snapshotSavedPrefix = 'Đã lưu ảnh chụp tại: ';
  static const String snapshotUnsupported =
      'Chụp ảnh trực tiếp chỉ hỗ trợ khi phát bằng trình phát Native (HLS/RTSP).';
  static const String snapshotFailed = 'Không thể chụp khung hình hiện tại.';

  // Form them / sua camera
  static const String formAddTitle = 'Thêm camera mới';
  static const String formEditTitle = 'Chỉnh sửa camera';
  static const String fieldNameLabel = 'Tên camera *';
  static const String fieldNameHint = 'VD: Cam 01 - Sảnh lễ tân';
  static const String fieldLocationLabel = 'Vị trí / Khu vực';
  static const String fieldLocationHint = 'VD: Tầng 1 - Quầy lễ tân';
  static const String fieldMainUrlLabel = 'Link luồng chính (HLS / RTSP / Web) *';
  static const String fieldMainUrlHint =
      'rtsp://... hoặc https://.../stream.m3u8';
  static const String fieldSubUrlLabel = 'Link luồng phụ SD (tùy chọn cho lưới 2x2)';
  static const String fieldSubUrlHint = 'Để trống nếu dùng chung luồng chính';
  static const String fieldStreamTypeLabel = 'Định dạng luồng';
  static const String fieldOnlineLabel = 'Camera đang hoạt động (Trực tuyến)';
  static const String validationRequiredName = 'Vui lòng nhập tên camera';
  static const String validationRequiredUrl = 'Vui lòng nhập đường dẫn stream';
  static const String validationInvalidUrl =
      'Đường dẫn phải bắt đầu bằng rtsp://, rtmp://, http:// hoặc https://';

  // Cau hinh ket noi server VietSage
  static const String serverDialogTitle = 'Cấu hình kết nối VietSage';
  static const String serverUrlLabel = 'Địa chỉ Server VietSage';
  static const String serverUrlHint = 'https://vietsage.com';
  static const String serverTokenLabel = 'Access Token (Bearer)';
  static const String serverTokenHint = 'Nhập token xác thực nếu có';
  static const String serverHotelIdLabel = 'Mã khách sạn (Hotel ID - tùy chọn)';
  static const String serverHotelIdHint = 'VD: hotel_01';
  static const String serverSavedNotice = 'Đã lưu cấu hình server VietSage.';
  static const String serverSyncSuccessPrefix = 'Đã đồng bộ ';
  static const String serverSyncSuccessSuffix = ' camera từ VietSage.';
}

class AppDimens {
  AppDimens._();

  static const double paddingXs = 6;
  static const double paddingSm = 10;
  static const double paddingMd = 16;
  static const double paddingLg = 24;

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;

  static const double iconSm = 18;
  static const double iconMd = 24;
  static const double iconLg = 44;
}

class AppIcons {
  AppIcons._();

  static const IconData camera = Icons.videocam_rounded;
  static const IconData cameraOff = Icons.videocam_off_rounded;
  static const IconData live = Icons.sensors_rounded;
  static const IconData refresh = Icons.refresh_rounded;
  static const IconData location = Icons.location_on_outlined;
  static const IconData play = Icons.play_arrow_rounded;
  static const IconData add = Icons.add_rounded;
  static const IconData edit = Icons.edit_outlined;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData settings = Icons.settings_outlined;
  static const IconData cloudSync = Icons.cloud_sync_outlined;
  static const IconData search = Icons.search_rounded;
  static const IconData clear = Icons.close_rounded;
  static const IconData listView = Icons.view_list_rounded;
  static const IconData gridView = Icons.grid_view_rounded;
  static const IconData volumeOn = Icons.volume_up_rounded;
  static const IconData volumeOff = Icons.volume_off_rounded;
  static const IconData snapshot = Icons.camera_alt_outlined;
  static const IconData quality = Icons.hd_outlined;
  static const IconData fullscreen = Icons.fullscreen_rounded;
  static const IconData fullscreenExit = Icons.fullscreen_exit_rounded;
  static const IconData error = Icons.error_outline_rounded;
  static const IconData demo = Icons.play_circle_outline_rounded;
  static const IconData radar = Icons.radar_rounded;
  static const IconData aiSpark = Icons.auto_awesome_rounded;
  static const IconData face = Icons.face_retouching_natural_rounded;
  static const IconData qrCode = Icons.qr_code_scanner_rounded;
  static const IconData history = Icons.history_rounded;
  static const IconData shield = Icons.shield_outlined;
}

class AppStyles {
  AppStyles._();

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.brand,
        primary: AppColors.brand,
        onPrimary: Colors.white,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.brand,
          side: const BorderSide(color: AppColors.brand, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          borderSide: const BorderSide(color: AppColors.brand, width: 1.8),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
      ),
    );
  }

  static const TextStyle titleBold = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.bold,
    color: AppColors.textDark,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    color: AppColors.textDark,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    color: AppColors.textBody,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12.5,
    color: AppColors.textMuted,
  );

  static const TextStyle badge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
  );

  static const TextStyle overlayTitle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
}

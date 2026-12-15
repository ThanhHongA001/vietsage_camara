# VietSage Camera

Ứng dụng giám sát Camera IP (RTSP / ONVIF / HLS) dành riêng cho tài khoản **Chủ khách sạn (`tenant@vietsage.vn`)**, tích hợp AI nhận diện trực tiếp, kiểm tra giấy tờ **CCCD / VNeID / Hộ chiếu** và cơ chế **Tự cập nhật phiên bản mới qua GitHub Releases**.

## Tính năng chính
- **Phân quyền Chủ khách sạn**: Chỉ tài khoản `tenant@vietsage.vn` (hoặc vai trò `owner`/`tenant`) mới truy cập được hệ thống Camera.
- **Kết nối Camera gia đình (RTSP & ONVIF)**:
  - Tự động quét camera trong mạng Wi-Fi (ONVIF WS-Discovery + quét cổng RTSP 554/8554).
  - Bộ ghép link RTSP nhanh theo hãng (EZVIZ, Imou, Hikvision, Dahua, TP-Link Tapo, Yoosee, KBVision, Xiaomi) + kiểm tra kết nối cổng RTSP.
  - Xem danh sách & lưới 2x2 nhiều camera cùng lúc.
- **Màn hình Live & Phát lại Dark Mode**:
  - Thanh chọn ngày, bộ lọc sự kiện, thanh tua thời gian **Timeline Scrubber** có phóng to/thu nhỏ (`+`/`-`).
  - 4 nút điều khiển nhanh dưới cùng: **Chụp màn hình**, **Ghi** (lưu video xem lại ngay trên timeline), **PTZ** (điều khiển xoay/zoom ONVIF), **Độ phân giải** (HD/SD).
- **Quét AI & Xác minh CCCD / VNeID / Hộ chiếu**:
  - Offline (Google ML Kit + Motion Detection), Cloud AI (Gemini Vision / Custom API) và Kết hợp.
  - Bóc tách QR CCCD/VNeID & MRZ Hộ chiếu (ICAO 9303), kiểm tra hạn dùng, tuổi < 18, Danh sách đen/VIP, đối chiếu khuôn mặt trực tiếp và xuất file CSV (Excel).
- **Tự cập nhật (Auto-Update)**:
  - Tự kiểm tra phiên bản mới từ [GitHub Releases](https://github.com/ThanhHongA001/vietsage_camara/releases) mỗi khi mở app (hoặc kiểm tra thủ công trong menu).
  - Tải APK trực tiếp trong app và mở trình cài đặt Android tự động.

## Phát hành phiên bản cập nhật mới
1. Tăng `version` trong `pubspec.yaml` (ví dụ `1.0.1+2`).
2. Commit và gắn tag phiên bản:
   ```bash
   git tag v1.0.1
   git push origin main --tags
   ```
3. GitHub Actions (`.github/workflows/release-apk.yml`) sẽ tự động build `app-release.apk` và tạo GitHub Release. App trên điện thoại sẽ tự phát hiện bản mới và hiện hộp thoại cập nhật.

class ApiConfig {
  ApiConfig._();

  static const String defaultBaseUrl = 'https://vietsage.com';
  static const Duration requestTimeout = Duration(seconds: 15);

  // Endpoints (cap nhat theo tai lieu API phia VietSage)
  static const String camerasPath = '/api/cameras';

  static String cameraStreamPath(String cameraId) =>
      '/api/cameras/$cameraId/stream';

  static String normalizeBaseUrl(String? value) {
    var url = (value ?? '').trim();
    if (url.isEmpty) return defaultBaseUrl;
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }
}

import 'package:flutter/material.dart';

import '../../api/api_config.dart';
import '../../auth/auth_store.dart';
import '../resources/app_resources.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onLoggedIn,
  });

  final ValueChanged<AuthSession> onLoggedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController =
      TextEditingController(text: AuthStore.ownerAccountEmail);
  final _passwordController = TextEditingController();
  final _serverController =
      TextEditingController(text: ApiConfig.defaultBaseUrl);

  bool _obscurePassword = true;
  bool _showServerOption = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _submit({String? quickEmail}) async {
    if (quickEmail != null) {
      _emailController.text = quickEmail;
      if (_passwordController.text.isEmpty) {
        _passwordController.text = '123456';
      }
    } else if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final session = await AuthStore.instance.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        serverUrl: _serverController.text.trim(),
        tryRemoteApi: _showServerOption,
      );
      if (!mounted) return;
      widget.onLoggedIn(session);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                color: const Color(0xFF171C26),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFF273042)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.brand.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              AppIcons.camera,
                              color: Color(0xFF2DD4BF),
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'VietSage Camera',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Module giám sát Camera chỉ dành cho tài khoản Chủ khách sạn (tenant@vietsage.vn)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Colors.white),
                          decoration: _darkInputDecoration(
                            label: 'Tài khoản Email',
                            hint: AuthStore.ownerAccountEmail,
                            icon: Icons.person_outline_rounded,
                          ),
                          validator: (v) {
                            final text = (v ?? '').trim();
                            if (text.isEmpty || !text.contains('@')) {
                              return 'Vui lòng nhập email hợp lệ';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: const TextStyle(color: Colors.white),
                          decoration: _darkInputDecoration(
                            label: 'Mật khẩu',
                            hint: 'Nhập mật khẩu tài khoản VietSage',
                            icon: Icons.lock_outline_rounded,
                            suffix: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: Colors.white60,
                                size: 20,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Vui lòng nhập mật khẩu';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => setState(
                              () => _showServerOption = !_showServerOption,
                            ),
                            child: Text(
                              _showServerOption
                                  ? 'Ẩn cấu hình Server'
                                  : 'Cấu hình Server VietSage',
                              style: const TextStyle(
                                color: Color(0xFF60A5FA),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                        if (_showServerOption) ...[
                          TextFormField(
                            controller: _serverController,
                            keyboardType: TextInputType.url,
                            style: const TextStyle(color: Colors.white),
                            decoration: _darkInputDecoration(
                              label: 'Server VietSage',
                              hint: ApiConfig.defaultBaseUrl,
                              icon: Icons.dns_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 6),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _isSubmitting ? null : () => _submit(),
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Đăng nhập',
                                  style: TextStyle(fontSize: 15),
                                ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(color: Color(0xFF273042)),
                        const SizedBox(height: 8),
                        const Text(
                          'Truy cập nhanh để kiểm tra phân quyền:',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 11.5),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF38BDF8),
                            side: const BorderSide(color: Color(0xFF2563EB)),
                          ),
                          onPressed: _isSubmitting
                              ? null
                              : () => _submit(
                                    quickEmail: AuthStore.ownerAccountEmail,
                                  ),
                          icon: const Icon(Icons.verified_user_outlined, size: 17),
                          label: const Text(
                            'Chủ khách sạn (tenant@vietsage.vn)',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _isSubmitting
                              ? null
                              : () => _submit(quickEmail: 'staff@vietsage.vn'),
                          child: const Text(
                            'Thử tài khoản nhân viên (bị khóa Camera)',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _darkInputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white70),
      hintStyle: const TextStyle(color: Colors.white38),
      prefixIcon: Icon(icon, color: Colors.white60, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF10141C),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF273042)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.6),
      ),
    );
  }
}

/// Man hinh khoa quyen khi dang nhap bang tai khoan khong phai Chu khach san.
class CameraRestrictedPage extends StatelessWidget {
  const CameraRestrictedPage({
    super.key,
    required this.session,
    required this.onLogout,
  });

  final AuthSession session;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141820),
        title: const Text('VietSage Camera'),
        actions: [
          TextButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, color: Colors.white70, size: 18),
            label: const Text('Đổi tài khoản', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_person_rounded,
                    color: AppColors.danger,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Không có quyền truy cập Camera',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tài khoản hiện tại (${session.email} • ${session.role.displayLabel}) không có quyền xem hệ thống camera giám sát.\n\nTính năng này chỉ khả dụng trong tài khoản Chủ khách sạn (${AuthStore.ownerAccountEmail}).',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onPressed: onLogout,
                  icon: const Icon(Icons.switch_account_rounded),
                  label: const Text('Đăng nhập bằng tenant@vietsage.vn'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

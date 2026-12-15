import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'auth/auth_store.dart';
import 'ui/logic/home_logic.dart';
import 'ui/resources/app_resources.dart';
import 'ui/views/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const VietSageCameraApp());
}

class VietSageCameraApp extends StatelessWidget {
  const VietSageCameraApp({
    super.key,
    this.autoLoadCameras = true,
    this.requireAuth = true,
  });

  final bool autoLoadCameras;
  final bool requireAuth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppStyles.lightTheme,
      home: requireAuth
          ? _HotelOwnerAuthGate(autoLoadCameras: autoLoadCameras)
          : CameraHomePage(autoLoad: autoLoadCameras),
    );
  }
}

class _HotelOwnerAuthGate extends StatefulWidget {
  const _HotelOwnerAuthGate({required this.autoLoadCameras});

  final bool autoLoadCameras;

  @override
  State<_HotelOwnerAuthGate> createState() => _HotelOwnerAuthGateState();
}

class _HotelOwnerAuthGateState extends State<_HotelOwnerAuthGate> {
  AuthSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final saved = await AuthStore.instance.loadSession();
    if (!mounted) return;
    setState(() {
      _session = saved;
      _loading = false;
    });
  }

  Future<void> _handleLogout() async {
    await AuthStore.instance.logout();
    if (!mounted) return;
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0E1117),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF4F8CF7)),
        ),
      );
    }

    final session = _session;
    if (session == null) {
      return LoginPage(
        onLoggedIn: (newSession) => setState(() => _session = newSession),
      );
    }

    if (!session.canAccessCamera) {
      return CameraRestrictedPage(
        session: session,
        onLogout: _handleLogout,
      );
    }

    return CameraHomePage(
      autoLoad: widget.autoLoadCameras,
      session: session,
      onLogout: _handleLogout,
    );
  }
}

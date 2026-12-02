import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/app_lock.dart';
import '../core/push_service.dart';
import '../core/realtime.dart';
import '../core/theme.dart';
import '../features/auth/auth_controller.dart';

/// Menutup seluruh aplikasi dengan layar kunci selama [AppLock.locked] dan pengguna sudah login.
/// Aplikasi di bawahnya tetap hidup (tidak dibangun ulang), hanya tertutup.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  static const _lockAfter = Duration(seconds: 60);

  late final AuthController _auth;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthController>();
    WidgetsBinding.instance.addObserver(this);
    AppLock.instance.addListener(_rebuild);
    _auth.addListener(_onAuth);
    AppLock.instance.load();
    _syncRealtime();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppLock.instance.removeListener(_rebuild);
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onAuth() {
    // Belum login / sudah logout: tidak ada yang perlu dikunci.
    if (_auth.status == AuthStatus.unauthenticated) AppLock.instance.release();
    _syncRealtime();
    _rebuild();
  }

  /// Sambungkan realtime selama pengguna login; putuskan saat logout.
  void _syncRealtime() {
    final u = _auth.user;
    if (_auth.status == AuthStatus.authenticated && u != null) {
      Realtime.instance.connect(context.read<ApiClient>(), u.id);
      PushService.instance.start(context.read<ApiClient>());
    } else if (_auth.status == AuthStatus.unauthenticated) {
      Realtime.instance.disconnect();
      PushService.instance.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = AppLock.instance;
    if (lock.prompting) return;
    if (state == AppLifecycleState.paused) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      Realtime.instance.ensureConnected();
      final at = _pausedAt;
      _pausedAt = null;
      if (at != null && _auth.status == AuthStatus.authenticated && DateTime.now().difference(at) > _lockAfter) {
        lock.lock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = AppLock.instance;
    final show = _auth.status == AuthStatus.authenticated && lock.locked && (!lock.loaded || (lock.enabled && lock.supported));
    return Stack(
      children: [
        widget.child,
        if (show) const Positioned.fill(child: _LockOverlay()),
      ],
    );
  }
}

class _LockOverlay extends StatefulWidget {
  const _LockOverlay();

  @override
  State<_LockOverlay> createState() => _LockOverlayState();
}

class _LockOverlayState extends State<_LockOverlay> {
  bool _busy = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _try());
  }

  Future<void> _try() async {
    final lock = AppLock.instance;
    if (_busy || !mounted) return;
    if (!lock.loaded) {
      // Pengaturan belum terbaca; tunggu sebentar lalu coba lagi.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) _try();
      return;
    }
    _started = true;
    setState(() => _busy = true);
    final ok = await lock.verify();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) lock.release();
  }

  bool _confirmLogout = false;

  // Tanpa dialog: layar kunci berada di luar Navigator, jadi konfirmasi dibuat langsung di tombol.
  Future<void> _logout() async {
    if (!_confirmLogout) {
      setState(() => _confirmLogout = true);
      return;
    }
    await context.read<AuthController>().logout();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Material(
        color: AppColors.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(color: Color(0xFFE8F0FE), shape: BoxShape.circle),
                  child: const Icon(Icons.lock_rounded, color: AppColors.blue, size: 42),
                ),
                const SizedBox(height: 22),
                Text('MIND-HUB terkunci', style: AppTheme.heading(22)),
                const SizedBox(height: 8),
                const Text(
                  'Verifikasi dengan sidik jari, wajah, atau PIN HP untuk melanjutkan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.gray, height: 1.45),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _try,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: Text(_started ? 'Coba lagi' : 'Buka'),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _busy ? null : _logout,
                  child: Text(
                    _confirmLogout ? 'Ketuk lagi untuk keluar' : 'Keluar dan login dengan email',
                    style: TextStyle(color: _confirmLogout ? AppColors.red : null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

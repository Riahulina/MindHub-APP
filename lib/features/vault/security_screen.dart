import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../../core/app_lock.dart';
import 'biometric_service.dart';
import 'vault_repository.dart';
import '../../core/api_exception.dart';

/// Keamanan akun: aktif/nonaktifkan biometrik untuk membuka Private Vault.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late final VaultRepository _repo;
  late final int _uid;
  bool _loading = true;
  bool _busy = false;
  bool _enabled = false;
  bool _deviceReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = VaultRepository(context.read<ApiClient>());
    _uid = context.read<AuthController>().user!.id;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final server = await _repo.biometricEnabled();
      final secret = await BiometricService.secret(_uid);
      _enabled = server && secret != null;
      _deviceReady = await BiometricService.deviceReady();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Gagal memuat pengaturan.';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _askPassword(String title) async {
    final ctrl = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, obscureText: true, autofocus: true, decoration: const InputDecoration(hintText: 'Password akunmu')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(d, ctrl.text), child: const Text('Lanjut')),
        ],
      ),
    );
    // controller tidak di-dispose di sini: dialog masih beranimasi menutup dan masih memakainya.
    return (pw == null || pw.isEmpty) ? null : pw;
  }

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    if (on) {
      if (!_deviceReady) {
        _toast('Daftarkan sidik jari / wajah di pengaturan HP dulu.');
        return;
      }
      final pw = await _askPassword('Aktifkan biometrik');
      if (pw == null || !mounted) return;
      final ok = await BiometricService.authenticate('Konfirmasi untuk mengaktifkan biometrik');
      if (!ok || !mounted) {
        if (mounted) _toast('Verifikasi dibatalkan.');
        return;
      }
      setState(() => _busy = true);
      try {
        final secret = await _repo.enableBiometric(pw);
        await BiometricService.saveSecret(_uid, secret);
        _enabled = true;
        if (mounted) _toast('Biometrik aktif untuk Private Vault.');
      } on ApiException catch (e) {
        if (mounted) _toast(e.message);
      } catch (_) {
        if (mounted) _toast('Gagal mengaktifkan biometrik.');
      }
    } else {
      final pw = await _askPassword('Nonaktifkan biometrik');
      if (pw == null || !mounted) return;
      setState(() => _busy = true);
      try {
        await _repo.disableBiometric(pw);
        await BiometricService.deleteSecret(_uid);
        _enabled = false;
        if (mounted) _toast('Biometrik dinonaktifkan.');
      } on ApiException catch (e) {
        if (mounted) _toast(e.message);
      } catch (_) {
        if (mounted) _toast('Gagal menonaktifkan biometrik.');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Keamanan akun', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, style: const TextStyle(color: AppColors.gray)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Container(
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.line)),
                      child: SwitchListTile(
                        value: _enabled,
                        onChanged: _busy ? null : _toggle,
                        activeThumbColor: AppColors.blue,
                        title: const Text('Biometrik untuk Private Vault', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          _deviceReady
                              ? 'Buka Vault dengan sidik jari / wajah (atau PIN HP) tanpa mengetik password.'
                              : 'HP ini belum punya sidik jari / wajah terdaftar. Daftarkan di pengaturan HP.',
                          style: const TextStyle(height: 1.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: AppLock.instance,
                      builder: (context, _) {
                        final lock = AppLock.instance;
                        return Container(
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.line)),
                          child: SwitchListTile(
                            value: lock.enabled && lock.supported,
                            onChanged: (v) {
                              if (v && !lock.supported) {
                                _toast('Pasang PIN / pola / sidik jari di pengaturan HP dulu.');
                                return;
                              }
                              lock.setEnabled(v);
                            },
                            activeThumbColor: AppColors.blue,
                            title: const Text('Kunci aplikasi', style: TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: const Text(
                              'Minta sidik jari / wajah / PIN HP setiap membuka aplikasi lagi (juga setelah ditinggal lebih dari 1 menit).',
                              style: TextStyle(height: 1.4),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Data sidik jari / wajahmu tidak pernah dikirim ke server. Aplikasi hanya menyimpan kunci acak di penyimpanan aman HP, '
                      'yang baru terbaca setelah biometrik lolos. Menyalakan biometrik di HP lain akan mematikannya di HP ini.',
                      style: TextStyle(color: AppColors.gray, fontSize: 13, height: 1.5),
                    ),
                  ],
                ),
    );
  }
}

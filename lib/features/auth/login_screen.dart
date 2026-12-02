import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import 'auth_controller.dart';
import 'auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  int _cooldown = 0; // detik tersisa sebelum boleh mencoba lagi
  bool _blocked = false; // akun diblokir (hanya admin yang bisa membuka)
  bool _requestSent = false;
  Timer? _timer;

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown = _cooldown - 1);
      if (_cooldown <= 0) {
        t.cancel();
        setState(() => _error = null);
      }
    });
  }

  String get _cooldownLabel {
    final m = _cooldown ~/ 60;
    final s = _cooldown % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _requestUnblock() async {
    final msg = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Ajukan buka blokir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Admin akan meninjau permintaanmu untuk email ini.'),
            const SizedBox(height: 12),
            TextField(
              controller: msg,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Pesan untuk admin (opsional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (send != true || !mounted) return;
    try {
      await context.read<ApiClient>().dio.post(
        '/login/unblock-request',
        data: {
          'email': _email.text.trim(),
          if (msg.text.trim().isNotEmpty) 'message': msg.text.trim(),
        },
      );
      if (mounted) setState(() => _requestSent = true);
    } on DioException catch (e) {
      if (mounted) setState(() => _error = ApiException.fromDio(e).message);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_cooldown > 0) return;
    setState(() {
      _busy = true;
      _error = null;
      _blocked = false;
      _requestSent = false;
    });
    try {
      await context.read<AuthController>().login(
        _email.text.trim(),
        _password.text,
      );
      // Router otomatis memindahkan ke /home saat status berubah.
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'login_cooldown' && (e.retryAfter ?? 0) > 0) {
        setState(
          () => _error =
              'Terlalu banyak percobaan. Tunggu sebentar sebelum mencoba lagi.',
        );
        _startCooldown(e.retryAfter!);
      } else if (e.code == 'account_blocked') {
        setState(() {
          _blocked = true;
          _error = e.message;
        });
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Selamat datang kembali',
      subtitle: 'Masuk untuk melanjutkan belajarmu.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => (v == null || !v.contains('@'))
                  ? 'Masukkan email yang valid'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Password',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Password wajib diisi' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error != null) ErrorBanner(_error!),
            if (_blocked) ...[
              const SizedBox(height: 10),
              if (_requestSent)
                const Text(
                  'Permintaan terkirim. Admin akan meninjaunya.',
                  style: TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: _requestUnblock,
                  icon: const Icon(Icons.mark_email_read_outlined),
                  label: const Text('Ajukan buka blokir'),
                ),
            ],
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: (_busy || _cooldown > 0 || _blocked) ? null : _submit,
              child: _busy
                  ? const ButtonSpinner()
                  : Text(
                      _cooldown > 0
                          ? 'Coba lagi dalam $_cooldownLabel'
                          : 'Masuk',
                    ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Belum punya akun?',
                  style: TextStyle(color: AppColors.gray),
                ),
                TextButton(
                  onPressed: () => context.go('/register'),
                  child: const Text('Daftar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import 'auth_controller.dart';
import 'auth_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  Map<String, String> _fe = {};

  @override
  void dispose() {
    for (final c in [_name, _username, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_fe.containsKey(key)) setState(() => _fe = Map.of(_fe)..remove(key));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fe = {};
    });
    try {
      await context.read<AuthController>().register(
            name: _name.text.trim(),
            username: _username.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            passwordConfirmation: _confirm.text,
          );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _fe = e.fieldErrors;
          _error = e.fieldErrors.isEmpty ? e.message : null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Buat akun MIND-HUB',
      subtitle: 'Belajar, berbagi, dan berkembang bersama.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama lengkap'),
              forceErrorText: _fe['name'],
              onChanged: (_) => _clearFieldError('name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _username,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Username', prefixText: '@'),
              forceErrorText: _fe['username'],
              onChanged: (_) => _clearFieldError('username'),
              validator: (v) {
                if (v == null || v.trim().length < 3) return 'Minimal 3 karakter';
                if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(v.trim())) return 'Hanya huruf, angka, _ dan -';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              forceErrorText: _fe['email'],
              onChanged: (_) => _clearFieldError('email'),
              validator: (v) => (v == null || !v.contains('@')) ? 'Masukkan email yang valid' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: 'Minimal 8 karakter, ada huruf dan angka',
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              forceErrorText: _fe['password'],
              onChanged: (_) => _clearFieldError('password'),
              validator: (v) {
                if (v == null || v.length < 8) return 'Minimal 8 karakter';
                if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) return 'Harus mengandung huruf dan angka';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _obscure,
              decoration: const InputDecoration(labelText: 'Ulangi password'),
              validator: (v) => v != _password.text ? 'Password tidak sama' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error != null) ErrorBanner(_error!),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy ? const ButtonSpinner() : const Text('Daftar'),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Sudah punya akun?', style: TextStyle(color: AppColors.gray)),
                TextButton(onPressed: () => context.go('/login'), child: const Text('Masuk')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';

/// Ganti password dan kelola perangkat yang sedang masuk.
class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _Session {
  _Session(this.id, this.name, this.lastUsed, this.isCurrent);

  final int id;
  final String name;
  final DateTime? lastUsed;
  final bool isCurrent;
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  final _cur = TextEditingController();
  final _new = TextEditingController();
  final _conf = TextEditingController();
  bool _show = false;
  bool _saving = false;
  bool _loading = true;
  String? _loadError;
  List<_Session> _sessions = [];

  Dio get _dio => context.read<ApiClient>().dio;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _cur.dispose();
    _new.dispose();
    _conf.dispose();
    super.dispose();
  }

  String _msg(Object e) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map) {
        final errs = d['errors'];
        if (errs is Map && errs.isNotEmpty) {
          final f = errs.values.first;
          if (f is List && f.isNotEmpty) return '${f.first}';
        }
        if (d['message'] is String) return d['message'] as String;
      }
      if (e.response == null) return 'Tidak ada koneksi ke server.';
    }
    return 'Terjadi kesalahan. Coba lagi.';
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final res = await _dio.get('/account/sessions');
      final list = (res.data as Map)['data'] as List;
      _sessions = list.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return _Session(
          (m['id'] as num).toInt(),
          '${m['name'] ?? 'Perangkat'}',
          DateTime.tryParse('${m['last_used_at'] ?? m['created_at'] ?? ''}')?.toLocal(),
          m['is_current'] == true,
        );
      }).toList();
    } catch (e) {
      _loadError = _msg(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _changePassword() async {
    if (_cur.text.isEmpty || _new.text.isEmpty) {
      _toast('Isi password saat ini dan password baru.');
      return;
    }
    if (_new.text != _conf.text) {
      _toast('Konfirmasi password baru tidak sama.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _dio.post('/account/password', data: {
        'current_password': _cur.text,
        'password': _new.text,
        'password_confirmation': _conf.text,
      });
      _cur.clear();
      _new.clear();
      _conf.clear();
      _toast('Password diganti. Perangkat lain sudah dikeluarkan.');
      await _load();
    } catch (e) {
      _toast(_msg(e));
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes, style: const TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _revoke(_Session s) async {
    if (!await _confirm('Keluarkan perangkat?', '${s.name} akan keluar dari akunmu.', 'Keluarkan')) return;
    try {
      await _dio.delete('/account/sessions/${s.id}');
      await _load();
    } catch (e) {
      _toast(_msg(e));
    }
  }

  Future<void> _revokeOthers() async {
    if (!await _confirm('Keluarkan semua perangkat lain?', 'Semua perangkat selain ini akan keluar dari akunmu.', 'Keluarkan semua')) return;
    try {
      await _dio.post('/account/sessions/revoke-others');
      _toast('Perangkat lain sudah dikeluarkan.');
      await _load();
    } catch (e) {
      _toast(_msg(e));
    }
  }

  String _fmt(DateTime? t) {
    if (t == null) return 'belum pernah dipakai';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final others = _sessions.where((s) => !s.isCurrent).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Password & perangkat')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('Ganti password', style: AppTheme.heading(18)),
            const SizedBox(height: 4),
            const Text(
              'Minimal 8 karakter, berisi huruf dan angka. Setelah diganti, semua perangkat lain keluar otomatis.',
              style: TextStyle(color: AppColors.gray, height: 1.4),
            ),
            const SizedBox(height: 14),
            _field(_cur, 'Password saat ini'),
            _field(_new, 'Password baru'),
            _field(_conf, 'Ulangi password baru'),
            Row(
              children: [
                Checkbox(value: _show, onChanged: (v) => setState(() => _show = v ?? false)),
                const Text('Tampilkan password'),
                const Spacer(),
                FilledButton(
                  onPressed: _saving ? null : _changePassword,
                  child: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Simpan'),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text('Perangkat yang masuk', style: AppTheme.heading(18)),
            const SizedBox(height: 4),
            const Text(
              'Kalau ada perangkat yang tidak kamu kenal, keluarkan lalu ganti password.',
              style: TextStyle(color: AppColors.gray, height: 1.4),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (_loadError != null)
              Column(children: [
                Text(_loadError!, style: const TextStyle(color: AppColors.gray)),
                TextButton(onPressed: _load, child: const Text('Coba lagi')),
              ])
            else ...[
              for (final s in _sessions)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Icon(s.isCurrent ? Icons.smartphone_rounded : Icons.devices_other_rounded,
                          color: s.isCurrent ? AppColors.green : AppColors.gray),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.isCurrent ? '${s.name} (perangkat ini)' : s.name,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text('Terakhir dipakai ${_fmt(s.lastUsed)}',
                                style: const TextStyle(color: AppColors.gray, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      if (!s.isCurrent)
                        TextButton(
                          onPressed: () => _revoke(s),
                          child: const Text('Keluarkan', style: TextStyle(color: AppColors.red)),
                        ),
                    ],
                  ),
                ),
              if (others > 0)
                OutlinedButton(onPressed: _revokeOthers, child: const Text('Keluarkan semua perangkat lain')),
            ],
          ],
        ),
      ),
    );
  }
}

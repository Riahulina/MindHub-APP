import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_widgets.dart';
import 'profile_repository.dart';

/// Edit profil: nama, username, bio, kampus, jurusan, semester, siapa yang boleh melihat profilmu.
/// Foto profil belum bisa diganti di tahap ini (butuh paket pemilih gambar).
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  static const _visibilities = <(String, String, String)>[
    ('public', 'Publik', 'Semua pengguna bisa melihat profilmu'),
    ('members', 'Sesama anggota', 'Hanya yang satu komunitas denganmu'),
    ('private', 'Privat', 'Hanya kamu sendiri'),
  ];

  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _bio;
  late final TextEditingController _university;
  late final TextEditingController _major;
  int? _semester;
  late String _visibility;

  bool _busy = false;
  String? _error;
  Map<String, String> _fe = {};

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthController>().user;
    _name = TextEditingController(text: u?.name ?? '');
    _username = TextEditingController(text: u?.username ?? '');
    _bio = TextEditingController(text: u?.bio ?? '');
    _university = TextEditingController(text: u?.university ?? '');
    _major = TextEditingController(text: u?.major ?? '');
    _semester = u?.semester;
    _visibility = u?.visibility ?? 'public';
  }

  @override
  void dispose() {
    for (final c in [_name, _username, _bio, _university, _major]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_fe.containsKey(key)) setState(() => _fe = Map.of(_fe)..remove(key));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthController>();
    final refresh = context.read<AppRefresh>();
    final repo = ProfileRepository(context.read<ApiClient>());
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    setState(() {
      _busy = true;
      _error = null;
      _fe = {};
    });
    try {
      final updated = await repo.update({
        'name': _name.text.trim(),
        'username': _username.text.trim(),
        'bio': _bio.text.trim(),
        'university': _university.text.trim(),
        'major': _major.text.trim(),
        'semester': _semester,
        'profile_visibility': _visibility,
      });
      auth.updateUser(updated); // sapaan di Home dan seluruh aplikasi ikut berubah
      refresh.bump(); // tab Profile memuat ulang
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profil diperbarui.')));
      if (nav.canPop()) nav.pop();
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
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit Profil', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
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
                  controller: _bio,
                  maxLines: 4,
                  minLines: 3,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Bio', alignLabelWithHint: true),
                  forceErrorText: _fe['bio'],
                  onChanged: (_) => _clearFieldError('bio'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _university,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Kampus'),
                  forceErrorText: _fe['university'],
                  onChanged: (_) => _clearFieldError('university'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _major,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Jurusan'),
                  forceErrorText: _fe['major'],
                  onChanged: (_) => _clearFieldError('major'),
                ),
                const SizedBox(height: 14),
                const Text('Semester', style: TextStyle(color: AppColors.gray, fontSize: 14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 1; i <= 8; i++)
                      ChoiceChip(
                        label: Text('$i'),
                        selected: _semester == i,
                        showCheckmark: false,
                        selectedColor: AppColors.blue,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: _semester == i ? AppColors.blue : AppColors.line),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _semester == i ? Colors.white : AppColors.gray,
                        ),
                        onSelected: (on) {
                          _clearFieldError('semester');
                          setState(() => _semester = on ? i : null);
                        },
                      ),
                  ],
                ),
                if (_fe['semester'] != null) ErrorBanner(_fe['semester']!),
                const SizedBox(height: 22),
                Text('Siapa yang boleh melihat profilmu?', style: AppTheme.heading(16)),
                const SizedBox(height: 10),
                for (final (value, title, note) in _visibilities)
                  _VisibilityTile(
                    selected: _visibility == value,
                    title: title,
                    note: note,
                    onTap: () => setState(() => _visibility = value),
                  ),
                if (_fe['profile_visibility'] != null) ErrorBanner(_fe['profile_visibility']!),
                if (_error != null) ErrorBanner(_error!),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: _busy ? null : _save,
                  child: _busy ? const ButtonSpinner() : const Text('Simpan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VisibilityTile extends StatelessWidget {
  const _VisibilityTile({required this.selected, required this.title, required this.note, required this.onTap});

  final bool selected;
  final String title;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppColors.pale : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? AppColors.blue : AppColors.line, width: selected ? 1.6 : 1.2),
            ),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: selected ? AppColors.blue : AppColors.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(note, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                    ],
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

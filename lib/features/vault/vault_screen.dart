import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/secure_screen.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'vault_controller.dart';
import 'vault_models.dart';
import 'vault_note_editor_screen.dart';
import 'vault_repository.dart';

const _vaultExtensions = ['pdf', 'jpg', 'jpeg', 'png', 'docx', 'xlsx', 'pptx', 'txt'];
const _vaultMaxBytes = 10 * 1024 * 1024;

class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthController>().user!.id;
    return ChangeNotifierProvider(
      create: (c) => VaultController(VaultRepository(c.read<ApiClient>()), uid)..init(),
      child: const _VaultView(),
    );
  }
}

class _VaultView extends StatefulWidget {
  const _VaultView();

  @override
  State<_VaultView> createState() => _VaultViewState();
}

class _VaultViewState extends State<_VaultView> with WidgetsBindingObserver {
  final _password = TextEditingController();
  bool _autoTried = false;
  // true saat membuka pemilih berkas / aplikasi lain; mencegah Vault terkunci sendiri saat app pindah ke latar belakang.
  bool _external = false;
  int _tab = 0; // 0 = Dokumen, 1 = Catatan

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SecureScreen.enable();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SecureScreen.disable();
    _password.dispose();
    super.dispose();
  }

  // Aplikasi ke latar belakang -> Vault langsung terkunci,
  // KECUALI saat kita sendiri membuka pemilih berkas atau aplikasi pembuka dokumen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _external = false;
      return;
    }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_external) return;
      context.read<VaultController>().lock();
      _autoTried = false;
    }
  }

  /// Tandai bahwa app akan sementara keluar (pemilih berkas dsb). Penanda dibersihkan saat app kembali.
  void _leaveApp() => _external = true;

  void _leaveAppDone() {
    // pengaman: bila app ternyata tidak sempat ke latar belakang, penanda tidak menempel selamanya
    Future.delayed(const Duration(seconds: 2), () => _external = false);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _upload() async {
    final c = context.read<VaultController>();
    try {
      _leaveApp();
      final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _vaultExtensions);
      _leaveAppDone();
      if (picked.isEmpty || !mounted) return;
      final f = picked.first;
      final size = await f.length() ?? 0;
      if (size > _vaultMaxBytes) {
        _toast('Ukuran dokumen maksimal 10 MB.');
        return;
      }
      final err = await c.upload(f);
      if (mounted) _toast(err ?? 'Dokumen disimpan terenkripsi.');
    } catch (_) {
      _leaveAppDone();
      if (mounted) _toast('Tidak bisa memilih berkas.');
    }
  }

  Future<void> _delete(VaultItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Hapus dokumen?'),
        content: Text('"${item.name}" akan dihapus permanen dari Vault.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await context.read<VaultController>().delete(item);
    if (err != null && mounted) _toast(err);
  }

  Future<void> _openItem(VaultItem item) async {
    _toast('Membuka dokumen...');
    _leaveApp();
    final err = await context.read<VaultController>().open(item);
    _leaveAppDone();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (err != null) _toast(err);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VaultController>();

    // Coba biometrik otomatis sekali saat layar kunci pertama tampil.
    if (!c.loading && !c.unlocked && c.biometricReady && !_autoTried && !c.busy) {
      _autoTried = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<VaultController>().unlockWithBiometric();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Private Vault', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (c.unlocked)
            IconButton(
              tooltip: 'Kunci sekarang',
              icon: const Icon(Icons.lock_outline_rounded),
              onPressed: () {
                _autoTried = true; // jangan langsung buka lagi
                c.lock();
              },
            ),
        ],
      ),
      floatingActionButton: c.unlocked
          ? FloatingActionButton.extended(
              onPressed: c.busy ? null : (_tab == 0 ? _upload : () => _openEditor(null)),
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              icon: Icon(_tab == 0 ? Icons.add_rounded : Icons.edit_note_rounded),
              label: Text(_tab == 0 ? 'Tambah dokumen' : 'Catatan baru'),
            )
          : null,
      body: c.loading ? const Center(child: CircularProgressIndicator()) : (c.unlocked ? _unlockedBody(c) : _lockPanel(c)),
    );
  }

  Future<void> _openEditor(VaultNote? n) async {
    final c = context.read<VaultController>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VaultNoteEditorScreen(controller: c, noteId: n?.id)),
    );
  }

  Widget _unlockedBody(VaultController c) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, icon: Icon(Icons.description_outlined), label: Text('Dokumen')),
                ButtonSegment(value: 1, icon: Icon(Icons.sticky_note_2_outlined), label: Text('Catatan')),
              ],
              selected: {_tab},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
        ),
        Expanded(child: _tab == 0 ? _list(c) : _notes(c)),
      ],
    );
  }

  String _noteDate(DateTime? d) {
    if (d == null) return '';
    String t(int n) => n.toString().padLeft(2, '0');
    return '${t(d.day)}/${t(d.month)}/${d.year} ${t(d.hour)}:${t(d.minute)}';
  }

  Future<void> _deleteNote(VaultNote n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: const Text('Catatan ini akan dihapus permanen dari Vault.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await context.read<VaultController>().deleteNote(n.id);
    if (err != null && mounted) _toast(err);
  }

  Widget _notes(VaultController c) {
    if (c.notes.isEmpty) {
      return RefreshIndicator(
        onRefresh: c.loadNotes,
        child: ListView(children: const [
          SizedBox(height: 120),
          Icon(Icons.sticky_note_2_outlined, size: 56, color: AppColors.muted),
          SizedBox(height: 12),
          Center(
            child: Text('Belum ada catatan.\nKetuk "Catatan baru" untuk menulis.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, height: 1.5)),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: c.loadNotes,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: c.notes.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final n = c.notes[i];
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openEditor(n),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n.title.isEmpty ? 'Tanpa judul' : n.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      if (n.body.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.gray, height: 1.35)),
                      ],
                      const SizedBox(height: 4),
                      Text(_noteDate(n.updatedAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  IconButton(onPressed: () => _deleteNote(n), icon: const Icon(Icons.delete_outline_rounded, color: AppColors.gray)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _lockPanel(VaultController c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(color: Color(0xFFE8F0FE), shape: BoxShape.circle),
            child: const Icon(Icons.lock_rounded, color: AppColors.blue, size: 40),
          ),
        ),
        const SizedBox(height: 20),
        Center(child: Text('Vault terkunci', style: AppTheme.heading(22))),
        const SizedBox(height: 8),
        const Text(
          'Dokumen pribadimu disimpan terenkripsi dan tidak pernah dibaca AI. Buka kunci untuk melihatnya.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.gray, height: 1.45),
        ),
        const SizedBox(height: 26),
        if (c.biometricReady) ...[
          ElevatedButton.icon(
            onPressed: c.busy ? null : () => c.unlockWithBiometric(),
            icon: const Icon(Icons.fingerprint_rounded),
            label: const Text('Buka dengan biometrik'),
          ),
          const SizedBox(height: 18),
          const Center(child: Text('atau pakai password', style: TextStyle(color: AppColors.muted))),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _password,
          obscureText: true,
          enabled: !c.busy,
          onSubmitted: (_) => _submitPassword(c),
          decoration: const InputDecoration(hintText: 'Password akunmu', prefixIcon: Icon(Icons.key_rounded)),
        ),
        if (c.error != null) ...[
          const SizedBox(height: 10),
          Text(c.error!, style: const TextStyle(color: AppColors.red, fontSize: 13.5)),
        ],
        const SizedBox(height: 14),
        c.biometricReady
            ? OutlinedButton(onPressed: c.busy ? null : () => _submitPassword(c), child: _busyOr(c, 'Buka dengan password'))
            : ElevatedButton(onPressed: c.busy ? null : () => _submitPassword(c), child: _busyOr(c, 'Buka Vault')),
        if (!c.biometricReady) ...[
          const SizedBox(height: 18),
          const Text(
            'Tips: aktifkan biometrik di Profil > Keamanan akun supaya tidak perlu mengetik password.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4),
          ),
        ],
      ],
    );
  }

  Widget _busyOr(VaultController c, String label) => c.busy
      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
      : Text(label);

  void _submitPassword(VaultController c) {
    final pw = _password.text;
    if (pw.isEmpty || c.busy) return;
    _password.clear();
    c.unlockWithPassword(pw);
  }

  Widget _list(VaultController c) {
    if (c.files.isEmpty) {
      return RefreshIndicator(
        onRefresh: c.loadFiles,
        child: ListView(children: [
          const SizedBox(height: 120),
          const Icon(Icons.folder_open_rounded, size: 56, color: AppColors.muted),
          const SizedBox(height: 12),
          Center(child: Text(c.error ?? 'Belum ada dokumen.\nKetuk "Tambah dokumen" untuk menyimpan.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, height: 1.5))),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: c.loadFiles,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: c.files.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final f = c.files[i];
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openItem(f),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: const Color(0xFFE8F0FE), borderRadius: BorderRadius.circular(12)),
                    child: Icon(f.isImage ? Icons.image_outlined : Icons.description_outlined, color: AppColors.blue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(chatFileSize(f.size), style: const TextStyle(color: AppColors.gray, fontSize: 12.5)),
                    ]),
                  ),
                  IconButton(onPressed: () => _delete(f), icon: const Icon(Icons.delete_outline_rounded, color: AppColors.gray)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

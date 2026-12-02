import 'package:flutter/material.dart';

import '../../core/secure_screen.dart';
import '../../core/theme.dart';
import 'vault_controller.dart';

/// Menulis atau mengubah satu catatan Vault. Isi dikirim ke server dan disimpan terenkripsi (AES).
/// Bila Vault terkunci (mis. app ke latar belakang), layar ini otomatis tertutup.
class VaultNoteEditorScreen extends StatefulWidget {
  const VaultNoteEditorScreen({super.key, required this.controller, this.noteId});

  final VaultController controller;
  final int? noteId; // null = catatan baru

  @override
  State<VaultNoteEditorScreen> createState() => _VaultNoteEditorScreenState();
}

class _VaultNoteEditorScreenState extends State<VaultNoteEditorScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    SecureScreen.enable();
    widget.controller.addListener(_onController);
    if (widget.noteId != null) {
      _loading = true;
      _load();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    SecureScreen.disable();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _onController() {
    if (!widget.controller.unlocked && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load() async {
    final n = await widget.controller.fetchNote(widget.noteId!);
    if (!mounted) return;
    if (n == null) {
      _toast(widget.controller.lastError ?? 'Catatan tidak bisa dibuka.');
      Navigator.of(context).maybePop();
      return;
    }
    _title.text = n.title;
    _body.text = n.body;
    setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty && _body.text.trim().isEmpty) {
      _toast('Catatan masih kosong.');
      return;
    }
    setState(() => _saving = true);
    final err = await widget.controller.saveNote(id: widget.noteId, title: _title.text, body: _body.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      _toast(err);
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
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
    final err = await widget.controller.deleteNote(widget.noteId!);
    if (!mounted) return;
    if (err != null) {
      _toast(err);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(widget.noteId == null ? 'Catatan baru' : 'Catatan', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (widget.noteId != null)
            IconButton(tooltip: 'Hapus', onPressed: _loading || _saving ? null : _delete, icon: const Icon(Icons.delete_outline_rounded)),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _loading || _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  TextField(
                    controller: _title,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                      hintText: 'Judul',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      counterText: '',
                      filled: false,
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: TextField(
                      controller: _body,
                      maxLength: 20000,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                      decoration: const InputDecoration(
                        hintText: 'Tulis catatanmu di sini...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        counterText: '',
                        filled: false,
                      ),
                    ),
                  ),
                  const Text(
                    'Disimpan terenkripsi. Tekan Simpan sebelum keluar.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
    );
  }
}

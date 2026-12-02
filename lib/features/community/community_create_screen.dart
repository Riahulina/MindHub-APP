import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'community_models.dart';
import 'community_repository.dart';
import 'community_widgets.dart';

/// Buat posting baru. Hanya bisa memilih komunitas yang sudah kamu ikuti.
class CommunityCreateScreen extends StatefulWidget {
  const CommunityCreateScreen({super.key, this.initialCommunityId});

  final int? initialCommunityId;

  @override
  State<CommunityCreateScreen> createState() => _CommunityCreateScreenState();
}

class _CommunityCreateScreenState extends State<CommunityCreateScreen> {
  late final CommunityRepository _repo;
  final _content = TextEditingController();
  List<CommunityInfo> _joined = const [];
  int? _selected;
  String _type = 'discussion';
  String? _error;
  String? _contentError;
  bool _loading = true;
  bool _sending = false;
  final List<PlatformFile> _files = [];
  final Map<PlatformFile, int> _sizes = {};

  @override
  void initState() {
    super.initState();
    _repo = CommunityRepository(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _repo.communities();
      final isAdmin = context.read<AuthController>().user?.isAdmin ?? false;
      // Komunitas mode Pengumuman hanya bisa diposting admin; admin boleh memilih komunitas mana pun.
      _joined = all.where((c) => isAdmin || (c.isMember && !c.announcementOnly)).toList();
      if (_joined.isNotEmpty) {
        final init = widget.initialCommunityId;
        _selected = _joined.any((c) => c.id == init) ? init : _joined.first.id;
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickFiles() async {
    if (_files.length >= 5) {
      showSnack(context, 'Maksimal 5 lampiran.');
      return;
    }
    try {
      final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: postFileExtensions);
      for (final f in picked) {
        if (_files.length >= 5) break;
        final size = await f.length() ?? 0;
        if (size > maxUploadBytes) {
          if (mounted) showSnack(context, '${f.name} lebih dari 5 MB.');
          continue;
        }
        _files.add(f);
        _sizes[f] = size;
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) showSnack(context, 'Tidak bisa memilih berkas.');
    }
  }

  Future<void> _submit() async {
    final text = _content.text.trim();
    if (text.isEmpty) {
      setState(() => _contentError = 'Isi posting tidak boleh kosong.');
      return;
    }
    setState(() {
      _sending = true;
      _contentError = null;
    });
    try {
      await _repo.createPost(_selected!, _type, text, files: _files);
      if (mounted) context.pop(true);
      return;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _contentError = e.fieldErrors['content']);
        if (e.fieldErrors['content'] == null) showSnack(context, e.message);
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Buat Posting', style: AppTheme.heading(20)),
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
              : _joined.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('Kamu belum bergabung ke komunitas mana pun.\nJoin dulu di tab Jelajahi untuk memposting.',
                              textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, height: 1.45)),
                          const SizedBox(height: 16),
                          ElevatedButton(onPressed: () => context.pop(), child: const Text('Kembali')),
                        ]),
                      ),
                    )
                  : _form(),
    );
  }

  Widget _form() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Text('Komunitas', style: AppTheme.heading(15)),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          value: _selected,
          isExpanded: true,
          items: [for (final c in _joined) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis))],
          onChanged: _sending ? null : (v) => setState(() => _selected = v),
        ),
        const SizedBox(height: 20),
        Text('Jenis posting', style: AppTheme.heading(15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final t in communityPostTypes)
              ChoiceChip(
                label: Text(communityPostTypeLabel(t)),
                selected: _type == t,
                showCheckmark: false,
                selectedColor: AppColors.blue,
                backgroundColor: Colors.white,
                side: BorderSide(color: _type == t ? AppColors.blue : AppColors.line),
                shape: const StadiumBorder(),
                labelStyle: TextStyle(fontWeight: FontWeight.w600, color: _type == t ? Colors.white : AppColors.gray),
                onSelected: _sending ? null : (_) => setState(() => _type = t),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Isi posting', style: AppTheme.heading(15)),
        const SizedBox(height: 8),
        TextField(
          controller: _content,
          minLines: 6,
          maxLines: 12,
          maxLength: 10000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Tulis pertanyaan, pengalaman, atau ide diskusimu...',
            hintStyle: const TextStyle(color: AppColors.muted),
            errorText: _contentError,
          ),
        ),
        const SizedBox(height: 12),
        for (final f in _files)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insert_drive_file_outlined, color: AppColors.blue),
            title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(fileSizeLabel(_sizes[f] ?? 0)),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: _sending ? null : () => setState(() => _files.remove(f)),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _sending ? null : _pickFiles,
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(_files.isEmpty ? 'Lampirkan modul / berkas' : 'Tambah berkas (${_files.length}/5)'),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Text('Posting'),
        ),
      ],
    );
  }
}

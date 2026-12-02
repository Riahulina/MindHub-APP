import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_widgets.dart';

/// Kolom cari pengguna + daftar hasil dengan kotak centang. Dipakai saat membuat grup dan menambah anggota.
class UserSearchPicker extends StatefulWidget {
  const UserSearchPicker({
    super.key,
    required this.repo,
    required this.selected,
    required this.onToggle,
    this.excludeIds = const {},
  });

  final ChatRepository repo;

  /// Pengguna yang sudah dipilih (id -> pengguna).
  final Map<int, ChatUser> selected;
  final void Function(ChatUser) onToggle;

  /// Pengguna yang tidak perlu ditampilkan (diri sendiri, anggota yang sudah ada).
  final Set<int> excludeIds;

  @override
  State<UserSearchPicker> createState() => _UserSearchPickerState();
}

class _UserSearchPickerState extends State<UserSearchPicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<ChatUser> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        _results = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    try {
      final r = await widget.repo.searchUsers(q);
      if (!mounted || _q.text.trim() != q) return;
      setState(() {
        _results = r.where((u) => !widget.excludeIds.contains(u.id)).toList();
        _error = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || _q.text.trim() != q) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _q,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari nama atau @username...',
            hintStyle: const TextStyle(color: AppColors.muted),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gray),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
          ),
        ),
        const SizedBox(height: 8),
        if (_loading) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)))
        else if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: AppColors.gray)))
        else if (_q.text.trim().length < 2) const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Ketik minimal 2 huruf. Hanya profil publik yang bisa ditemukan.', style: TextStyle(color: AppColors.gray, height: 1.4)),
        )
        else if (_results.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Tidak ada pengguna yang cocok.', style: TextStyle(color: AppColors.gray)))
        else
          for (final u in _results)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: widget.selected.containsKey(u.id),
              onChanged: (_) {
                widget.onToggle(u);
                setState(() {});
              },
              controlAffinity: ListTileControlAffinity.trailing,
              secondary: ChatAvatar(name: u.name, url: u.avatarUrl, radius: 21),
              title: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: u.username == null ? null : Text('@${u.username}'),
            ),
      ],
    );
  }
}

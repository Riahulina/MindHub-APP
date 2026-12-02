import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_widgets.dart';

/// Cari pengguna (nama atau username) lalu mulai chat. Menutup layar dengan id percakapan sebagai hasil.
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  late final ChatRepository _repo;
  final _q = TextEditingController();
  Timer? _debounce;
  List<ChatUser> _results = const [];
  bool _loading = false;
  bool _starting = false;
  String? _error;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _repo = ChatRepository(context.read<ApiClient>(), context.read<AuthController>().user!.id);
  }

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
        _lastQuery = '';
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    try {
      final r = await _repo.searchUsers(q);
      // Abaikan jawaban lama bila pengguna sudah mengetik hal lain.
      if (!mounted || _q.text.trim() != q) return;
      setState(() {
        _results = r;
        _error = null;
        _lastQuery = q;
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

  Future<void> _start(ChatUser u) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final conv = await _repo.startDirect(u.id);
      if (mounted) context.pop(conv.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _newGroup() async {
    final id = await context.push<int>('/chat/new-group');
    if (id != null && mounted) context.pop(id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Chat baru', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: TextField(
              controller: _q,
              autofocus: true,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama atau @username...',
                hintStyle: const TextStyle(color: AppColors.muted),
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gray),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
              ),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const CircleAvatar(radius: 24, backgroundColor: AppColors.pale, child: Icon(Icons.groups_rounded, color: AppColors.blue)),
            title: const Text('Grup baru', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Ngobrol bareng beberapa orang'),
            onTap: _newGroup,
          ),
          if (_starting) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _content()),
        ],
      ),
    );
  }

  Widget _content() {
    if (_error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray))));
    }
    if (_q.text.trim().length < 2) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Ketik minimal 2 huruf untuk mencari pengguna.\nHanya profil publik yang bisa ditemukan.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, height: 1.5)),
        ),
      );
    }
    if (_loading && _results.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_results.isEmpty) {
      return Center(child: Text('Tidak ada pengguna untuk "$_lastQuery".', style: const TextStyle(color: AppColors.gray)));
    }
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      itemCount: _results.length,
      itemBuilder: (context, i) {
        final u = _results[i];
        return ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          leading: ChatAvatar(name: u.name, url: u.avatarUrl, radius: 24),
          title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: u.username == null ? null : Text('@${u.username}', style: const TextStyle(color: AppColors.blue)),
          onTap: _starting ? null : () => _start(u),
        );
      },
    );
  }
}

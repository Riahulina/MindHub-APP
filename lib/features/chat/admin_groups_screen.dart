import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';

/// Khusus admin MIND-HUB: semua grup (bawaan komunitas dan buatan pengguna) untuk dipantau dan dimoderasi.
class AdminGroupsScreen extends StatefulWidget {
  const AdminGroupsScreen({super.key});

  @override
  State<AdminGroupsScreen> createState() => _AdminGroupsScreenState();
}

class _AdminGroupsScreenState extends State<AdminGroupsScreen> {
  late final ChatRepository _repo;
  final _q = TextEditingController();
  Timer? _debounce;
  List<ConversationItem> _items = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user!;
    _repo = ChatRepository(context.read<ApiClient>(), user.id);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.adminGroups(q: _q.text.trim());
      _items = r.items;
      _page = 1;
      _hasMore = r.hasMore;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final r = await _repo.adminGroups(q: _q.text.trim(), page: _page + 1);
      _items = [..._items, ...r.items];
      _page += 1;
      _hasMore = r.hasMore;
    } on ApiException {
      // tombol "Muat lagi" tetap ada
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthController>().user?.isAdmin ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text('Kelola grup', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: !isAdmin
          ? const Center(child: Text('Hanya untuk admin MIND-HUB.', style: TextStyle(color: AppColors.gray)))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                  child: TextField(
                    controller: _q,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: 'Cari nama grup...',
                      hintStyle: const TextStyle(color: AppColors.muted),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gray),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
                    ),
                  ),
                ),
                Expanded(child: _content()),
              ],
            ),
    );
  }

  Widget _content() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: const TextStyle(color: AppColors.gray)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
        ]),
      );
    }
    if (_items.isEmpty) return const Center(child: Text('Belum ada grup.', style: TextStyle(color: AppColors.gray)));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final g in _items)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: g.isCommunityGroup ? const Color(0xFFE8F0FE) : AppColors.pale,
                child: Icon(g.isCommunityGroup ? Icons.forum_rounded : Icons.groups_rounded, color: AppColors.blue),
              ),
              title: Text(g.title ?? 'Grup', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${g.memberCount} anggota${g.isCommunityGroup ? '  ·  komunitas' : (g.creatorName != null ? '  ·  oleh ${g.creatorName}' : '')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(chatListTime(g.last?.sentAt), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              onTap: () => context.push('/chat/${g.id}'),
            ),
          if (_hasMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: _loadingMore ? const CircularProgressIndicator() : TextButton(onPressed: _more, child: const Text('Muat lagi')),
              ),
            ),
        ],
      ),
    );
  }
}

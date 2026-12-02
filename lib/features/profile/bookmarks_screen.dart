import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import '../home/home_repository.dart';
import '../home/models.dart';
import '../home/post_widgets.dart';
import 'profile_repository.dart';

/// Konten Home yang kamu simpan (Bookmark). Melepas bookmark langsung menghapusnya dari daftar.
class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  late final ProfileRepository _repo;
  late final HomeRepository _home;
  late final AppRefresh _refresh;
  List<LearningPost> _items = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final api = context.read<ApiClient>();
    _repo = ProfileRepository(api);
    _home = HomeRepository(api);
    _refresh = context.read<AppRefresh>();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await _repo.bookmarks();
      if (!mounted) return;
      _items = list;
      _error = null;
    } on ApiException catch (e) {
      if (!mounted) return;
      if (!silent || _items.isEmpty) _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _like(LearningPost p) async {
    final prevLiked = p.liked;
    final prevCount = p.likesCount;
    setState(() {
      p.liked = !prevLiked;
      p.likesCount += prevLiked ? -1 : 1;
    });
    try {
      final r = await _home.toggleLike(p.id);
      if (!mounted) return;
      setState(() {
        p.liked = r.liked;
        p.likesCount = r.count;
      });
      _refresh.bump();
    } on ApiException {
      if (!mounted) return;
      setState(() {
        p.liked = prevLiked;
        p.likesCount = prevCount;
      });
      _toast('Gagal memperbarui Like. Coba lagi.');
    }
  }

  Future<void> _unbookmark(LearningPost p) async {
    final index = _items.indexOf(p);
    setState(() => _items = List.of(_items)..remove(p));
    try {
      await _home.toggleBookmark(p.id);
      _refresh.bump();
    } on ApiException {
      if (!mounted) return;
      setState(
        () =>
            _items = List.of(_items)
              ..insert(index.clamp(0, _items.length).toInt(), p),
      );
      _toast('Gagal melepas bookmark. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Bookmark', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: const TextStyle(color: AppColors.gray)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: () => _load(silent: true),
              child: _items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
                      children: const [
                        Icon(
                          Icons.bookmark_border_rounded,
                          size: 56,
                          color: AppColors.muted,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'Belum ada bookmark',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tekan ikon bookmark pada konten di Home untuk menyimpannya di sini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.gray, height: 1.45),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      children: [
                        for (final p in _items)
                          PostCard(
                            key: ValueKey(p.id),
                            post: p,
                            onTap: () async {
                              await context.push('/posts/${p.id}');
                              // Di halaman detail bookmark bisa saja dilepas; muat ulang daftar.
                              if (mounted) _load(silent: true);
                            },
                            onLike: () => _like(p),
                            onBookmark: () => _unbookmark(p),
                          ),
                      ],
                    ),
            ),
    );
  }
}

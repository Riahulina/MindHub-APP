import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import 'home_repository.dart';
import 'models.dart';
import 'post_widgets.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final int postId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late final HomeRepository _repo;
  LearningPost? _post;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = HomeRepository(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _post = await _repo.post(widget.postId);
    } on ApiException catch (e) {
      _error = e.status == 404 ? 'Konten tidak ditemukan atau sudah dihapus.' : e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _like() async {
    final p = _post!;
    final prevLiked = p.liked, prevCount = p.likesCount;
    setState(() {
      p.liked = !prevLiked;
      p.likesCount += prevLiked ? -1 : 1;
    });
    try {
      final r = await _repo.toggleLike(p.id);
      if (mounted) setState(() {
        p.liked = r.liked;
        p.likesCount = r.count;
      });
    } on ApiException {
      if (mounted) setState(() {
        p.liked = prevLiked;
        p.likesCount = prevCount;
      });
    }
  }

  Future<void> _bookmark() async {
    final p = _post!;
    final prev = p.bookmarked;
    setState(() => p.bookmarked = !prev);
    try {
      final v = await _repo.toggleBookmark(p.id);
      if (mounted) setState(() => p.bookmarked = v);
    } on ApiException {
      if (mounted) setState(() => p.bookmarked = prev);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
                        const SizedBox(height: 16),
                        TextButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  ),
                )
              : _body(_post!),
    );
  }

  Widget _body(LearningPost p) {
    final (fg, bg) = typeColors(p.postType);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          Wrap(
            spacing: 8,
            children: [
              if (p.fieldName != null) Pill(p.fieldName!, fg: AppColors.blue, bg: AppColors.pale),
              Pill(postTypeLabel(p.postType), fg: fg, bg: bg),
            ],
          ),
          const SizedBox(height: 16),
          Text(p.title, style: AppTheme.heading(24)),
          const SizedBox(height: 16),
          Row(
            children: [
              AvatarInitials(p.authorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.authorName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(timeAgo(p.publishedAt), style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(color: AppColors.line),
          const SizedBox(height: 12),
          SelectableText(p.content, style: const TextStyle(fontSize: 16, height: 1.6)),
          const SizedBox(height: 20),
          const Divider(color: AppColors.line),
          LikeBookmarkBar(post: p, onLike: _like, onBookmark: _bookmark),
        ],
      ),
    );
  }
}

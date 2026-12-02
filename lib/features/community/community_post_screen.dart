import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../home/post_widgets.dart' show AvatarInitials;
import 'community_models.dart';
import 'community_repository.dart';
import 'community_widgets.dart';

/// Detail satu posting: isi lengkap, Like, dan komentar (dengan balasan).
class CommunityPostScreen extends StatefulWidget {
  const CommunityPostScreen({super.key, required this.postId});

  final int postId;

  @override
  State<CommunityPostScreen> createState() => _CommunityPostScreenState();
}

class _CommunityPostScreenState extends State<CommunityPostScreen> {
  late final CommunityRepository _repo;
  final _input = TextEditingController();
  CommunityPost? _post;
  List<CommentItem> _comments = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;
  String? _error;
  bool _loading = true;
  bool _sending = false;
  bool _joining = false;
  CommentItem? _replyTo;

  @override
  void initState() {
    super.initState();
    _repo = CommunityRepository(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait<Object>([
        _repo.post(widget.postId),
        _repo.comments(widget.postId, 1),
      ]);
      _post = results[0] as CommunityPost;
      final c = results[1] as PageResult<CommentItem>;
      _comments = c.items;
      _page = c.page;
      _hasMore = c.hasMore;
      _error = null;
    } on ApiException catch (e) {
      if (!silent || _post == null)
        _error = e.status == 404
            ? 'Posting tidak ditemukan atau sudah dihapus.'
            : e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final c = await _repo.comments(widget.postId, _page + 1);
      _comments = [..._comments, ...c.items];
      _page = c.page;
      _hasMore = c.hasMore;
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  Future<void> _like() async {
    final p = _post!;
    final prevLiked = p.liked;
    final prevCount = p.likesCount;
    setState(() {
      p.liked = !prevLiked;
      p.likesCount += prevLiked ? -1 : 1;
    });
    try {
      final r = await _repo.toggleLike(p.id);
      if (mounted) {
        setState(() {
          p.liked = r.liked;
          p.likesCount = r.count;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          p.liked = prevLiked;
          p.likesCount = prevCount;
        });
        showSnack(context, e.message);
      }
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await _repo.join(_post!.communityId);
      _post!.isMember = true;
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
    if (mounted) setState(() => _joining = false);
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _repo.addComment(widget.postId, text, parentId: _replyTo?.id);
      _input.clear();
      _replyTo = null;
      FocusManager.instance.primaryFocus?.unfocus();
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.fieldErrors['content'] ?? e.message);
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _deleteComment(CommentItem c) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus komentar?',
      body: 'Komentar ini akan dihapus.',
      action: 'Hapus',
    );
    if (!ok) return;
    try {
      await _repo.deleteComment(c.id);
      if (_replyTo?.id == c.id) _replyTo = null;
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _deletePost() async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus posting?',
      body: 'Posting dan komentarnya akan dihapus permanen.',
      action: 'Hapus',
    );
    if (!ok) return;
    try {
      await _repo.deletePost(widget.postId);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = context.watch<AuthController>().user?.id;
    final p = _post;
    return Scaffold(
      appBar: AppBar(
        title: Text('Diskusi', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.gray),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _load(silent: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      children: [
                        CommunityPostCard(
                          post: p!,
                          full: true,
                          onLike: _like,
                          onDelete:
                              (p.authorId == myId ||
                                  (context
                                          .read<AuthController>()
                                          .user
                                          ?.isAdmin ??
                                      false))
                              ? _deletePost
                              : null,
                          onReport: p.authorId == myId
                              ? null
                              : () => showReportSheet(
                                  context,
                                  targetType: 'post',
                                  targetId: p.id,
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Komentar (${p.commentsCount})',
                          style: AppTheme.heading(17),
                        ),
                        const SizedBox(height: 12),
                        if (_comments.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'Belum ada komentar. Mulai percakapan!',
                                style: TextStyle(color: AppColors.gray),
                              ),
                            ),
                          )
                        else
                          for (final c in _comments)
                            _CommentTile(
                              comment: c,
                              myId: myId,
                              onReply: p.isMember == true
                                  ? () => setState(() => _replyTo = c)
                                  : null,
                              onDelete: _deleteComment,
                              onReport: (x) => showReportSheet(
                                context,
                                targetType: 'comment',
                                targetId: x.id,
                              ),
                            ),
                        if (_hasMore)
                          Center(
                            child: _loadingMore
                                ? const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: CircularProgressIndicator(),
                                  )
                                : TextButton(
                                    onPressed: _loadMore,
                                    child: const Text('Muat komentar lainnya'),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
                _bottomBar(p!),
              ],
            ),
    );
  }

  Widget _bottomBar(CommunityPost p) {
    final isAdmin = context.read<AuthController>().user?.isAdmin ?? false;
    if (p.commentsEnabled == false && !isAdmin) {
      return SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: const Text(
            'Komentar dinonaktifkan oleh admin untuk komunitas ini.',
            style: TextStyle(
              color: AppColors.gray,
              fontSize: 13.5,
              height: 1.35,
            ),
          ),
        ),
      );
    }
    if (p.isMember != true) {
      return SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Join komunitas ini untuk ikut berkomentar dan memberi Like.',
                  style: TextStyle(
                    color: AppColors.gray,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                onPressed: _joining ? null : _join,
                child: const Text('Join'),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyTo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Membalas ${_replyTo!.authorName}',
                        style: const TextStyle(
                          color: AppColors.blue,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() => _replyTo = null),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.gray,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 3000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: _replyTo == null
                          ? 'Tulis komentar...'
                          : 'Tulis balasan...',
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: const BorderSide(
                          color: AppColors.blue,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.myId,
    required this.onDelete,
    required this.onReport,
    this.onReply,
    this.isReply = false,
  });

  final CommentItem comment;
  final int? myId;
  final VoidCallback? onReply;
  final void Function(CommentItem) onDelete;
  final void Function(CommentItem) onReport;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final c = comment;
    final own = c.authorId == myId;
    return Padding(
      padding: EdgeInsets.only(left: isReply ? 40 : 0, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarInitials(c.authorName, radius: isReply ? 14 : 17),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              c.authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            timeAgo(c.createdAt),
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(c.content, style: const TextStyle(height: 1.4)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 46, top: 2),
            child: Row(
              children: [
                if (onReply != null && !isReply) _MiniButton('Balas', onReply!),
                if (own)
                  _MiniButton('Hapus', () => onDelete(c))
                else
                  _MiniButton('Laporkan', () => onReport(c)),
              ],
            ),
          ),
          for (final r in c.replies)
            _CommentTile(
              comment: r,
              myId: myId,
              onDelete: onDelete,
              onReport: onReport,
              isReply: true,
            ),
        ],
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 14, top: 4, bottom: 4),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.gray,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

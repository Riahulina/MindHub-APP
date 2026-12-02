import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../home/post_widgets.dart' show AvatarInitials, Pill;
import '../learn/learn_style.dart';
import 'community_models.dart';
import 'community_repository.dart';
import 'post_feed.dart';

(Color, Color) postTypeStyle(String type) {
  switch (type) {
    case 'question':
      return (const Color(0xFFB45309), const Color(0xFFFEF3C7));
    case 'experience':
      return (const Color(0xFF047857), const Color(0xFFD1FAE5));
    case 'project':
      return (const Color(0xFF6D28D9), const Color(0xFFEDE9FE));
    default:
      return (const Color(0xFF475569), const Color(0xFFF1F5F9));
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirmDialog(BuildContext context, {required String title, required String body, required String action}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ],
    ),
  );
  return ok == true;
}

const _reportReasons = ['Spam', 'Konten tidak pantas', 'Pelecehan atau perundungan', 'Informasi menyesatkan', 'Lainnya'];

/// Lembar pilihan alasan laporan, lalu kirim ke server.
Future<void> showReportSheet(BuildContext context, {required String targetType, required int targetId}) async {
  final repo = CommunityRepository(context.read<ApiClient>());
  final reason = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Laporkan konten', style: AppTheme.heading(18)),
          ),
          for (final r in _reportReasons)
            ListTile(title: Text(r), onTap: () => Navigator.pop(c, r)),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return;
  try {
    await repo.report(targetType, targetId, reason);
    if (context.mounted) showSnack(context, 'Laporan terkirim. Terima kasih.');
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  }
}

class CommunityPostCard extends StatelessWidget {
  const CommunityPostCard({
    super.key,
    required this.post,
    required this.onLike,
    this.onTap,
    this.onDelete,
    this.onReport,
    this.onPin,
    this.full = false,
  });

  final CommunityPost post;
  final VoidCallback onLike;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  /// Hanya untuk admin.
  final VoidCallback? onPin;

  /// true = tampilkan seluruh isi (halaman detail).
  final bool full;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = postTypeStyle(post.postType);
    final fieldColor0 = fieldColor(post.fieldIcon);
    final hasMenu = onDelete != null || onReport != null || onPin != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AvatarInitials(post.authorName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(post.authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          Text(timeAgo(post.createdAt), style: const TextStyle(color: AppColors.gray, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    if (hasMenu)
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_horiz_rounded, color: AppColors.gray),
                        onSelected: (v) {
                          if (v == 'delete') onDelete?.call();
                          if (v == 'report') onReport?.call();
                          if (v == 'pin') onPin?.call();
                        },
                        itemBuilder: (c) => [
                          if (onPin != null) PopupMenuItem(value: 'pin', child: Text(post.isPinned ? 'Lepas sematan' : 'Sematkan')),
                          if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('Hapus posting')),
                          if (onReport != null) const PopupMenuItem(value: 'report', child: Text('Laporkan')),
                        ],
                      )
                    else
                      const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (post.isPinned) const Pill('Disematkan', fg: AppColors.blue, bg: Color(0xFFE8F0FE)),
                      if (post.fieldName != null)
                        Pill(post.fieldName!, fg: fieldColor0, bg: Color.alphaBlend(fieldColor0.withAlpha(30), Colors.white)),
                      Pill(communityPostTypeLabel(post.postType), fg: fg, bg: bg),
                    ],
                  ),
                ),
                if (post.files.any((f) => f.isImage)) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PostImageGallery(images: post.files.where((f) => f.isImage).toList(), tall: full),
                  ),
                ],
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    post.content,
                    maxLines: full ? null : 5,
                    overflow: full ? TextOverflow.visible : TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, height: 1.45),
                  ),
                ),
                for (final f in post.files.where((f) => !f.isImage)) _FileChip(file: f),
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.line),
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: onLike,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                        child: Row(children: [
                          Icon(post.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 22, color: post.liked ? AppColors.red : AppColors.gray),
                          const SizedBox(width: 6),
                          Text('${post.likesCount}',
                              style: const TextStyle(color: AppColors.gray, fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 22),
                    const Icon(Icons.chat_bubble_outline_rounded, size: 21, color: AppColors.gray),
                    const SizedBox(width: 6),
                    Text('${post.commentsCount}',
                        style: const TextStyle(color: AppColors.gray, fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FileChip extends StatefulWidget {
  const _FileChip({required this.file});

  final PostFile file;

  @override
  State<_FileChip> createState() => _FileChipState();
}

class _FileChipState extends State<_FileChip> {
  bool _busy = false;

  PostFile get file => widget.file;

  Future<void> _open() async {
    final url = file.url;
    if (url == null || _busy) return;
    setState(() => _busy = true);
    final err = await FileCache.open(context.read<ApiClient>().dio, url, key: 'p${file.id}', name: file.name);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) showSnack(context, err);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _open,
      child: Container(
      margin: const EdgeInsets.only(top: 12, right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.pale,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4FF)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: AppColors.blue, borderRadius: BorderRadius.circular(12)),
            child: _busy
                ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Icon(Icons.insert_drive_file_outlined, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(fileSizeLabel(file.size), style: const TextStyle(color: AppColors.gray, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

/// Isi daftar posting untuk satu PostFeed: loading, error, kosong, kartu, dan tombol "Muat lagi".
List<Widget> feedChildren(
  BuildContext context,
  PostFeed feed, {
  required String emptyText,
  required int? myId,
  bool isAdmin = false,
  required Future<void> Function(CommunityPost) onOpen,
  Widget? emptyAction,
}) {
  if (feed.loading) {
    return const [Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))];
  }
  if (feed.error != null) {
    return [
      Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(children: [
          Text(feed.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: () => feed.load(), child: const Text('Coba lagi')),
        ]),
      ),
    ];
  }
  if (feed.items.isEmpty) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 60, 16, 0),
        child: Column(children: [
          Text(emptyText, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, height: 1.45)),
          if (emptyAction != null) ...[const SizedBox(height: 16), emptyAction],
        ]),
      ),
    ];
  }

  return [
    for (final p in feed.items)
      CommunityPostCard(
        post: p,
        onTap: () => onOpen(p),
        onLike: () async {
          final err = await feed.toggleLike(p);
          if (err != null && context.mounted) showSnack(context, err);
        },
        onPin: isAdmin
            ? () async {
                final err = await feed.togglePin(p);
                if (err != null && context.mounted) showSnack(context, err);
              }
            : null,
        onDelete: (p.authorId == myId || isAdmin)
            ? () async {
                final ok = await confirmDialog(context,
                    title: 'Hapus posting?', body: 'Posting dan komentarnya akan dihapus permanen.', action: 'Hapus');
                if (!ok || !context.mounted) return;
                final err = await feed.delete(p);
                if (err != null && context.mounted) showSnack(context, err);
              }
            : null,
        onReport: p.authorId == myId ? null : () => showReportSheet(context, targetType: 'post', targetId: p.id),
      ),
    if (feed.hasMore)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: feed.loadingMore
              ? const CircularProgressIndicator()
              : TextButton(onPressed: feed.loadMore, child: const Text('Muat lagi')),
        ),
      ),
  ];
}


/// Foto di posting, gaya Instagram: langsung tampil. Banyak foto = geser ke samping dengan penanda halaman.
class PostImageGallery extends StatefulWidget {
  const PostImageGallery({super.key, required this.images, this.tall = false});

  final List<PostFile> images;

  /// true = halaman detail (lebih tinggi).
  final bool tall;

  @override
  State<PostImageGallery> createState() => _PostImageGalleryState();
}

class _PostImageGalleryState extends State<PostImageGallery> {
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _openViewer(int start) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _ImageViewer(images: widget.images, start: start),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images;
    final ratio = imgs.length == 1 ? (widget.tall ? 1.0 : 4 / 5) : 1.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _page,
              itemCount: imgs.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _openViewer(i),
                child: _NetImage(url: imgs[i].url, fit: BoxFit.cover),
              ),
            ),
            if (imgs.length > 1) ...[
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                  child: Text('${_index + 1}/${imgs.length}', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < imgs.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _index ? 8 : 6,
                        height: i == _index ? 8 : 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _index ? Colors.white : Colors.white54,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NetImage extends StatelessWidget {
  const _NetImage({required this.url, required this.fit});

  final String? url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final u = url;
    if (u == null) return _placeholder(Icons.broken_image_outlined);
    return Image.network(
      u,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (c, child, progress) => progress == null ? child : _placeholder(null),
      errorBuilder: (c, e, s) => _placeholder(Icons.broken_image_outlined),
    );
  }

  Widget _placeholder(IconData? icon) => Container(
        color: AppColors.pale,
        alignment: Alignment.center,
        child: icon == null
            ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Icon(icon, color: AppColors.muted, size: 36),
      );
}

/// Layar penuh: ketuk foto untuk memperbesar, geser untuk foto lain, cubit untuk zoom.
class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.images, required this.start});

  final List<PostFile> images;
  final int start;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final PageController _c = PageController(initialPage: widget.start);
  late int _i = widget.start;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.images.length > 1 ? '${_i + 1} / ${widget.images.length}' : widget.images.first.name,
            style: const TextStyle(fontSize: 15)),
      ),
      body: PageView.builder(
        controller: _c,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(child: _NetImage(url: widget.images[i].url, fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

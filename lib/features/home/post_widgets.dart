import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import 'models.dart';

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.fg, required this.bg});

  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

(Color, Color) typeColors(String type) {
  switch (type) {
    case 'tutorial':
      return (AppColors.blue, AppColors.pale);
    case 'project':
      return (const Color(0xFF6D28D9), const Color(0xFFEDE9FE));
    case 'reference':
      return (const Color(0xFFB45309), const Color(0xFFFEF3C7));
    default:
      return (const Color(0xFF047857), const Color(0xFFD1FAE5));
  }
}

class AvatarInitials extends StatelessWidget {
  const AvatarInitials(this.name, {super.key, this.radius = 20});

  final String name;
  final double radius;

  static const _palette = [AppColors.blue, Color(0xFF8B5CF6), AppColors.green, Color(0xFFF59E0B), Color(0xFFEC4899)];

  @override
  Widget build(BuildContext context) {
    final color = _palette[name.codeUnits.fold(0, (a, b) => a + b) % _palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(initialsOf(name),
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.72)),
    );
  }
}

class LikeBookmarkBar extends StatelessWidget {
  const LikeBookmarkBar({super.key, required this.post, required this.onLike, required this.onBookmark});

  final LearningPost post;
  final VoidCallback onLike;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onLike,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                Icon(post.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 22, color: post.liked ? AppColors.red : AppColors.gray),
                const SizedBox(width: 6),
                Text('${post.likesCount}', style: const TextStyle(color: AppColors.gray, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
        const Spacer(),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onBookmark,
          icon: Icon(post.bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: post.bookmarked ? AppColors.blue : AppColors.gray),
        ),
      ],
    );
  }
}

class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, required this.onTap, required this.onLike, required this.onBookmark});

  final LearningPost post;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = typeColors(post.postType);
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
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 6),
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
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          Text('membagikan ${postTypeLabel(post.postType).toLowerCase()}  ·  ${timeAgo(post.publishedAt)}',
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.gray, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Pill(postTypeLabel(post.postType), fg: fg, bg: bg),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(post.title, style: AppTheme.heading(16.5)),
                ),
                if (post.preview.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(post.preview,
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.gray, fontSize: 14, height: 1.4)),
                  ),
                ],
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.line),
                LikeBookmarkBar(post: post, onLike: onLike, onBookmark: onBookmark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

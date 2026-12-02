import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import 'notification_models.dart';
import 'notification_store.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _scroll = ScrollController();
  List<AppNotification> _items = [];
  bool _loading = true;
  bool _more = false;
  bool _loadingMore = false;
  int _page = 1;
  String? _error;

  Dio get _dio => context.read<ApiClient>().dio;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<List<AppNotification>> _fetch(int page) async {
    try {
      final res = await _dio.get('/notifications', queryParameters: {'page': page});
      final m = res.data as Map;
      _more = m['next_page_url'] != null;
      return (m['data'] as List).map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      _page = 1;
      _items = await _fetch(1);
      NotificationStore.instance.refresh();
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    if (!_more || _loadingMore || _loading) return;
    _loadingMore = true;
    try {
      final next = await _fetch(_page + 1);
      _page++;
      if (mounted) setState(() => _items = [..._items, ...next]);
    } on ApiException {
      // coba lagi saat digulir berikutnya
    }
    _loadingMore = false;
  }

  Future<void> _open(AppNotification n) async {
    if (!n.isRead) {
      setState(() => n.readAt = DateTime.now());
      NotificationStore.instance.setUnread(NotificationStore.instance.unread - 1);
      _dio.post('/notifications/${n.id}/read').catchError((_) => Response(requestOptions: RequestOptions()));
    }
    final postId = n.data['post_id'];
    final roadmapId = n.data['roadmap_id'];
    final fieldId = n.data['field_id'];
    if (postId != null) {
      context.push('/community-posts/$postId');
    } else if (roadmapId != null) {
      context.push('/class/roadmaps/$roadmapId');
    } else if (fieldId != null) {
      context.push('/class/fields/$fieldId');
    }
  }

  Future<void> _readAll() async {
    setState(() {
      for (final n in _items) {
        n.readAt ??= DateTime.now();
      }
    });
    NotificationStore.instance.setUnread(0);
    try {
      await _dio.post('/notifications/read-all');
    } catch (_) {}
  }

  IconData _icon(String type) {
    switch (type) {
      case 'post_comment':
      case 'comment_reply':
        return Icons.chat_bubble_rounded;
      case 'post_like':
        return Icons.favorite_rounded;
      case 'roadmap_new':
        return Icons.route_rounded;
      case 'material_approved':
      case 'material_new':
        return Icons.menu_book_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _color(String type) {
    switch (type) {
      case 'post_like':
        return AppColors.red;
      case 'roadmap_new':
      case 'material_approved':
      case 'material_new':
        return AppColors.green;
      default:
        return AppColors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((n) => !n.isRead);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop()),
        title: Text('Notifications', style: AppTheme.heading(20)),
        actions: [
          if (hasUnread) TextButton(onPressed: _readAll, child: const Text('Tandai dibaca')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _items.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, style: const TextStyle(color: AppColors.gray)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                  ]),
                )
              : _items.isEmpty
                  ? _empty()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final n = _items[i];
                          return Material(
                            color: n.isRead ? Colors.white : AppColors.pale,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _open(n),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(color: _color(n.type).withValues(alpha: 0.12), shape: BoxShape.circle),
                                      child: Icon(_icon(n.type), color: _color(n.type), size: 22),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700, height: 1.3)),
                                          if ((n.body ?? '').isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(n.body!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.gray, fontSize: 13.5, height: 1.35)),
                                          ],
                                          const SizedBox(height: 5),
                                          Text(timeAgo(n.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                    if (!n.isRead)
                                      Container(margin: const EdgeInsets.only(top: 6, left: 6), width: 9, height: 9, decoration: const BoxDecoration(color: AppColors.blue, shape: BoxShape.circle)),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _empty() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        const SizedBox(height: 90),
        Center(
          child: Container(
            width: 190,
            height: 190,
            decoration: const BoxDecoration(color: Color(0xFFEEF4FF), shape: BoxShape.circle),
            child: Center(
              child: Container(
                width: 130,
                height: 130,
                decoration: const BoxDecoration(color: Color(0xFFDBEAFE), shape: BoxShape.circle),
                child: const Icon(Icons.notifications_rounded, size: 70, color: AppColors.blue),
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Center(child: Text('Belum ada notifikasi', style: AppTheme.heading(20))),
        const SizedBox(height: 10),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'Info baru dari komunitas, chat, dan progres belajarmu akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.gray, height: 1.45, fontSize: 15),
          ),
        ),
      ]),
    );
  }
}

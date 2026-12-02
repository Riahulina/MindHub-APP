import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../learn/learn_style.dart';
import 'community_models.dart';
import 'community_repository.dart';
import 'community_widgets.dart';
import 'post_feed.dart';

/// Halaman satu komunitas: info, Join/Leave, dan posting di dalamnya.
class CommunityDetailScreen extends StatefulWidget {
  const CommunityDetailScreen({super.key, required this.communityId});

  final int communityId;

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  late final CommunityRepository _repo;
  late final PostFeed _feed;
  CommunityInfo? _info;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _repo = CommunityRepository(context.read<ApiClient>());
    _feed = PostFeed(_repo, (p) => _repo.communityPosts(widget.communityId, p));
    _load();
  }

  @override
  void dispose() {
    _feed.dispose();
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
      _info = await _repo.community(widget.communityId);
      _error = null;
    } on ApiException catch (e) {
      _error = e.status == 404 ? 'Komunitas tidak ditemukan.' : e.message;
    }
    if (mounted) setState(() => _loading = false);
    if (_error == null) await _feed.load(silent: silent);
  }

  Future<void> _setMember(bool join) async {
    final info = _info!;
    if (!join) {
      final ok = await confirmDialog(context,
          title: 'Keluar dari komunitas?',
          body: 'Kamu tidak akan bisa memposting, berkomentar, atau memberi Like sampai bergabung lagi.',
          action: 'Keluar');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      if (join) {
        await _repo.join(info.id);
      } else {
        await _repo.leave(info.id);
      }
      info.isMember = join;
      info.membersCount += join ? 1 : -1;
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _settings() async {
    final info = _info;
    if (info == null) return;
    var mode = info.mode;
    var comments = info.commentsEnabled;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pengaturan komunitas', style: AppTheme.heading(18)),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mode Pengumuman'),
                  subtitle: const Text('Hanya admin MIND-HUB yang dapat memposting. Anggota tetap bisa Like.'),
                  value: mode == 'announcement',
                  onChanged: (v) => setS(() => mode = v ? 'announcement' : 'open'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Izinkan komentar'),
                  subtitle: const Text('Matikan agar materi admin tidak tertimpa komentar.'),
                  value: comments,
                  onChanged: (v) => setS(() => comments = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await _repo.updateSettings(info.id, mode: mode, commentsEnabled: comments);
      info.mode = mode;
      info.commentsEnabled = comments;
      if (mounted) setState(() {});
      if (mounted) showSnack(context, 'Pengaturan disimpan.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _openGroup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = await _repo.openGroup(widget.communityId);
      if (mounted) context.push('/chat/$id');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _create() async {
    final ok = await context.push<bool>('/community-new?community=${widget.communityId}');
    if (ok == true && mounted) _feed.load(silent: true);
  }

  Future<void> _openPost(CommunityPost p) async {
    await context.push('/community-posts/${p.id}');
    if (mounted) _feed.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final isAdmin = context.watch<AuthController>().user?.isAdmin ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(info?.name ?? 'Komunitas', style: AppTheme.heading(18)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (isAdmin && info != null)
            IconButton(tooltip: 'Pengaturan komunitas', icon: const Icon(Icons.tune_rounded), onPressed: _settings),
        ],
      ),
      floatingActionButton: (isAdmin || ((info?.isMember ?? false) && !(info?.announcementOnly ?? false)))
          ? FloatingActionButton(
              onPressed: _create,
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 32),
            )
          : null,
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
              : _body(info!),
    );
  }

  Widget _body(CommunityInfo info) {
    final myId = context.watch<AuthController>().user?.id;
    final isAdmin = context.watch<AuthController>().user?.isAdmin ?? false;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListenableBuilder(
        listenable: _feed,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
          children: [
            Row(
              children: [
                FieldIconBox(icon: info.fieldIcon, size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(info.name, style: AppTheme.heading(18)),
                      const SizedBox(height: 4),
                      Text('${memberLabel(info.membersCount)} anggota',
                          style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
            if ((info.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(info.description!, style: const TextStyle(color: AppColors.gray, height: 1.45)),
            ],
            if (info.announcementOnly) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFE8F0FE), borderRadius: BorderRadius.circular(16)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.campaign_rounded, color: AppColors.blue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Komunitas pengumuman: hanya admin MIND-HUB yang dapat memposting.'
                        '${info.commentsEnabled ? ' Kamu tetap bisa memberi Like dan berkomentar.' : ' Komentar dinonaktifkan.'}',
                        style: const TextStyle(color: AppColors.ink, height: 1.4, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (info.isMember)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                  foregroundColor: AppColors.gray,
                ),
                onPressed: _busy ? null : () => _setMember(false),
                icon: const Icon(Icons.check_rounded, color: AppColors.green),
                label: const Text('Joined  ·  ketuk untuk keluar'),
              )
            else
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _busy ? null : () => _setMember(true),
                child: const Text('Join'),
              ),
            if (info.isMember || isAdmin) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: const StadiumBorder()),
                onPressed: _busy ? null : _openGroup,
                icon: const Icon(Icons.forum_rounded),
                label: const Text('Buka grup obrolan'),
              ),
            ],
            const SizedBox(height: 22),
            Text(info.announcementOnly ? 'Pengumuman' : 'Diskusi', style: AppTheme.heading(18)),
            const SizedBox(height: 12),
            ...feedChildren(
              context,
              _feed,
              myId: myId,
              isAdmin: isAdmin,
              onOpen: _openPost,
              emptyText: info.announcementOnly ? 'Belum ada pengumuman.' : 'Belum ada diskusi di komunitas ini.',
            ),
          ],
        ),
      ),
    );
  }
}

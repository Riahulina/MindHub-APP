import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../learn/learn_style.dart';
import 'community_controller.dart';
import 'community_models.dart';
import 'community_repository.dart';
import 'community_widgets.dart';

/// Tab "Community": Untukmu, Komunitasku, Jelajahi (sesuai desain).
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => CommunityController(CommunityRepository(c.read<ApiClient>()))..loadAll(),
      child: const _CommunityView(),
    );
  }
}

class _CommunityView extends StatefulWidget {
  const _CommunityView();

  @override
  State<_CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<_CommunityView> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final c = context.read<CommunityController>();
    if (c.joined.isEmpty) {
      showSnack(context, 'Join sebuah komunitas dulu untuk mulai memposting.');
      _tabs.animateTo(2);
      return;
    }
    final ok = await context.push<bool>('/community-new');
    if (ok == true && mounted) c.refreshFeeds();
  }

  Future<void> _openPost(CommunityPost p) async {
    await context.push('/community-posts/${p.id}');
    if (mounted) context.read<CommunityController>().refreshFeeds();
  }

  Future<void> _openCommunity(CommunityInfo c) async {
    await context.push('/communities/${c.id}');
    if (mounted) context.read<CommunityController>().loadAll(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<CommunityController>();
    final myId = context.watch<AuthController>().user?.id;

    return Scaffold(
      floatingActionButton: _tabs.index == 2
          ? null
          : FloatingActionButton(
              onPressed: _create,
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 32),
            ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Row(
                children: [
                  Expanded(child: Text('Community', style: AppTheme.heading(26))),
                  _RoundIcon(icon: Icons.search_rounded, onTap: () => _tabs.animateTo(2)),
                  const SizedBox(width: 10),
                  _RoundIcon(icon: Icons.notifications_rounded, onTap: () => context.push('/notifications')),
                ],
              ),
            ),
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              labelColor: AppColors.blue,
              unselectedLabelColor: AppColors.gray,
              indicatorColor: AppColors.blue,
              dividerColor: AppColors.line,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
              tabs: const [Tab(text: 'Untukmu'), Tab(text: 'Komunitasku'), Tab(text: 'Jelajahi')],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _ForYouTab(c: c, myId: myId, onOpen: _openPost),
                  _MineTab(c: c, myId: myId, onOpen: _openPost, onOpenCommunity: _openCommunity, onExplore: () => _tabs.animateTo(2)),
                  _ExploreTab(c: c, onOpen: _openCommunity),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 48, height: 48, child: Icon(icon)),
      ),
    );
  }
}

class _ForYouTab extends StatelessWidget {
  const _ForYouTab({required this.c, required this.myId, required this.onOpen});

  final CommunityController c;
  final int? myId;
  final Future<void> Function(CommunityPost) onOpen;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => c.loadAll(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
        children: feedChildren(
          context,
          c.forYou,
          myId: myId,
          onOpen: onOpen,
          emptyText: 'Belum ada diskusi untukmu.\nPilih bidang di tab Class atau Join komunitas di tab Jelajahi.',
        ),
      ),
    );
  }
}

class _MineTab extends StatelessWidget {
  const _MineTab({
    required this.c,
    required this.myId,
    required this.onOpen,
    required this.onOpenCommunity,
    required this.onExplore,
  });

  final CommunityController c;
  final int? myId;
  final Future<void> Function(CommunityPost) onOpen;
  final Future<void> Function(CommunityInfo) onOpenCommunity;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final joined = c.joined;
    return RefreshIndicator(
      onRefresh: () => c.loadAll(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
        children: [
          if (joined.isNotEmpty) ...[
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: joined.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final com = joined[i];
                  return ActionChip(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.line),
                    shape: const StadiumBorder(),
                    avatar: Icon(fieldIcon(com.fieldIcon), size: 18, color: fieldColor(com.fieldIcon)),
                    label: Text(com.name.replaceFirst('Komunitas ', ''), style: const TextStyle(fontWeight: FontWeight.w600)),
                    onPressed: () => onOpenCommunity(com),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
          ...feedChildren(
            context,
            c.mine,
            myId: myId,
            onOpen: onOpen,
            emptyText: joined.isEmpty
                ? 'Kamu belum bergabung ke komunitas mana pun.'
                : 'Belum ada posting di komunitasmu. Jadilah yang pertama memulai diskusi!',
            emptyAction: joined.isEmpty ? ElevatedButton(onPressed: onExplore, child: const Text('Jelajahi Community')) : null,
          ),
        ],
      ),
    );
  }
}

class _ExploreTab extends StatelessWidget {
  const _ExploreTab({required this.c, required this.onOpen});

  final CommunityController c;
  final Future<void> Function(CommunityInfo) onOpen;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => c.loadAll(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          TextField(
            onChanged: c.setQuery,
            decoration: InputDecoration(
              hintText: 'Cari komunitas bidang...',
              hintStyle: const TextStyle(color: AppColors.muted),
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gray),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
              enabledBorder:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
            ),
          ),
          const SizedBox(height: 16),
          if (c.communitiesLoading)
            const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
          else if (c.communitiesError != null)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(children: [
                Text(c.communitiesError!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: c.loadCommunities, child: const Text('Coba lagi')),
              ]),
            )
          else if (c.filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: Text('Tidak ada komunitas yang cocok.', style: TextStyle(color: AppColors.gray))),
            )
          else
            for (final com in c.filtered) _CommunityTile(community: com, onOpen: () => onOpen(com)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.pale,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD6E4FF)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.blue),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Memilih bidang belajar tidak otomatis membuatmu bergabung.\nTekan Join untuk ikut berdiskusi.',
                    style: TextStyle(color: AppColors.navy, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  const _CommunityTile({required this.community, required this.onOpen});

  final CommunityInfo community;
  final VoidCallback onOpen;

  Future<void> _set(BuildContext context, bool join) async {
    final c = context.read<CommunityController>();
    if (!join) {
      final ok = await confirmDialog(context,
          title: 'Keluar dari komunitas?',
          body: 'Kamu tidak akan bisa memposting, berkomentar, atau memberi Like di ${community.name} sampai bergabung lagi.',
          action: 'Keluar');
      if (!ok || !context.mounted) return;
    }
    final err = await c.setMember(community, join);
    if (err != null && context.mounted) showSnack(context, err);
  }

  @override
  Widget build(BuildContext context) {
    final com = community;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.line)),
            child: Row(
              children: [
                FieldIconBox(icon: com.fieldIcon, size: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(com.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.heading(15.5)),
                      const SizedBox(height: 3),
                      Text('${memberLabel(com.membersCount)} anggota',
                          style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w500, fontSize: 13)),
                      if ((com.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(com.description!,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (com.isMember)
                  InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: () => _set(context, false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(30)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.check_rounded, size: 18, color: Color(0xFF047857)),
                        SizedBox(width: 4),
                        Text('Joined', style: TextStyle(color: Color(0xFF047857), fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    onPressed: () => _set(context, true),
                    child: const Text('Join'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

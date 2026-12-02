import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_widgets.dart' show CircleIconButton;
import 'chat_list_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_widgets.dart';

/// Tab "Chat" (sesuai desain). [active] true saat tab ini sedang dibuka.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => ChatListController(
        ChatRepository(c.read<ApiClient>(), c.read<AuthController>().user!.id),
      )..load(),
      child: _ChatView(active: active),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView({required this.active});

  final bool active;

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> with WidgetsBindingObserver {
  bool _searching = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Setelah frame pertama, agar controller sudah tersedia lewat provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted)
        context.read<ChatListController>().setTabVisible(widget.active);
    });
  }

  @override
  void didUpdateWidget(covariant _ChatView old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active)
      context.read<ChatListController>().setTabVisible(widget.active);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    context.read<ChatListController>().setForeground(
      state == AppLifecycleState.resumed,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  Future<void> _openRoom(int id) async {
    final c = context.read<ChatListController>();
    c.setRoomOpen(true);
    await context.push('/chat/$id');
    c.setRoomOpen(false);
  }

  Future<void> _newChat() async {
    final id = await context.push<int>('/chat/new');
    if (id != null && mounted) _openRoom(id);
  }

  void _toggleSearch() {
    final c = context.read<ChatListController>();
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _search.clear();
        c.setQuery('');
      }
    });
  }

  void _soon() => context.push('/ai');

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ChatListController>();
    final list = c.visible;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              children: [
                Expanded(child: Text('Chat', style: AppTheme.heading(26))),
                if (context.watch<AuthController>().user?.isAdmin ?? false) ...[
                  CircleIconButton(
                    icon: Icons.admin_panel_settings_outlined,
                    tooltip: 'Kelola grup',
                    onTap: () => context.push('/admin/groups'),
                  ),
                  const SizedBox(width: 12),
                ],
                CircleIconButton(
                  icon: _searching ? Icons.close_rounded : Icons.search_rounded,
                  tooltip: 'Cari',
                  onTap: _toggleSearch,
                ),
                const SizedBox(width: 12),
                Material(
                  color: AppColors.blue,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _newChat,
                    child: const SizedBox(
                      width: 52,
                      height: 52,
                      child: Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: c.setQuery,
                decoration: InputDecoration(
                  hintText: 'Cari percakapan...',
                  hintStyle: const TextStyle(color: AppColors.muted),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.gray,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: const BorderSide(
                      color: AppColors.blue,
                      width: 1.6,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: ChatListController.chips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final label = ChatListController.chips[i];
                final active = label == c.chip;
                return GestureDetector(
                  onTap: () => c.setChip(label),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: active ? AppColors.blue : Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: active ? AppColors.blue : AppColors.line,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : AppColors.gray,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => c.load(silent: true),
              child: c.loading
                  ? ListView(
                      children: const [
                        Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ],
                    )
                  : c.error != null && c.items.isEmpty
                  ? ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(32, 60, 32, 0),
                          child: Column(
                            children: [
                              Text(
                                c.error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.gray),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: () => c.load(),
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      children: [
                        if (c.showAiRow) _AiRow(onTap: _soon),
                        for (final conv in list)
                          _ConversationRow(
                            conv: conv,
                            onTap: () => _openRoom(conv.id),
                          ),
                        if (list.isEmpty && !c.showAiRow)
                          _EmptyState(
                            chip: c.chip,
                            searching: c.query.trim().isNotEmpty,
                          ),
                        if (list.isEmpty &&
                            c.showAiRow &&
                            c.chip == 'All' &&
                            c.query.trim().isEmpty)
                          const _EmptyHint(),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiRow extends StatelessWidget {
  const _AiRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: const Color(0xFFE8F0FE),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.blue,
                  ),
                  child: const Icon(
                    Icons.smart_toy_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'AI Learning Assistant',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.heading(
                                16,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'AI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Ada yang bisa aku bantu?',
                        style: TextStyle(color: AppColors.gray, fontSize: 14.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conv, required this.onTap});

  final ConversationItem conv;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final myId = context.read<AuthController>().user!.id;
    final last = conv.last;
    final mine = last != null && last.senderId == myId;
    final unread = conv.unread > 0;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                conv.isGroup
                    ? const CircleAvatar(
                        radius: 27,
                        backgroundColor: AppColors.pale,
                        child: Icon(
                          Icons.groups_rounded,
                          color: AppColors.blue,
                          size: 28,
                        ),
                      )
                    : ChatAvatar(
                        name: conv.displayName,
                        url: conv.other?.avatarUrl,
                        radius: 27,
                      ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conv.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.heading(
                          16.5,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (mine && last != null) ...[
                            ReadTicks(read: last.readByOther),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              conv.previewLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: unread ? AppColors.ink : AppColors.gray,
                                fontWeight: unread
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      chatListTime(last?.sentAt),
                      style: TextStyle(
                        color: unread ? AppColors.blue : AppColors.muted,
                        fontSize: 13,
                        fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (unread)
                      Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        height: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.blue,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          conv.unread > 99 ? '99+' : '${conv.unread}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 22),
                  ],
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 82, right: 14),
            child: Divider(height: 1, color: AppColors.line),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.chip, required this.searching});

  final String chip;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final msg = searching
        ? 'Tidak ada percakapan yang cocok.'
        : chip == 'Grup'
        ? 'Belum ada grup.\nTekan + lalu pilih "Grup baru".'
        : chip == 'AI Assistant'
        ? 'AI Learning Assistant dibuat di tahap berikutnya.'
        : 'Belum ada percakapan.\nTekan + untuk mulai chat.';
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Text(
        msg,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.gray, height: 1.5),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 60),
    child: Text(
      'Belum ada percakapan pribadi.\nTekan + untuk mulai chat.',
      textAlign: TextAlign.center,
      style: TextStyle(color: AppColors.gray, height: 1.5),
    ),
  );
}
